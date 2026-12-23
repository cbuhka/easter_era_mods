-- GuiBridge (spike): runs commands written by the GUI window into a file
--   cmd.txt  - one console command per line, written by the window
--   out.txt  - what the bridge did (only the last 10 lines are kept)
-- Before every map change (leaving the game, loading a save) all modes are switched off.
-- Special lines (answered by the bridge itself, not sent to the console):
--   ping  -> "pong"
--   get   -> "val rep=<sect reputation> fcoin=<sect money> prosper=<city prosperity> coin=<city treasury>"
-- Test from the console:  bridge immortal status
--   (runs 'immortal status' the same way the window will)

-- the mod's own folder, taken from this script's path, so the bridge works however the
-- game was started (the working folder differs when the Shipping exe is run directly)
local function ScriptDir()
    local ok, src = pcall(function() return debug.getinfo(1, "S").source end)
    if not ok or type(src) ~= "string" then return nil end
    src = src:gsub("^@", ""):gsub("/", "\\")
    return src:match("^(.*\\)Scripts\\[^\\]+$")
end
local DIRS = { "ue4ss\\Mods\\GuiBridge\\", "Mods\\GuiBridge\\" }
do local d = ScriptDir() if d then table.insert(DIRS, 1, d) end end
local Dir = nil
local function FindDir()
    if Dir then return Dir end
    for _, d in ipairs(DIRS) do
        local f = io.open(d .. "Scripts\\main.lua", "r")
        if f then f:close() Dir = d return d end
    end
    return nil
end

-- out.txt keeps only the last MAX_LINES lines (rewritten each time)
local MAX_LINES = 10
local Lines = nil
local Seq = 0
local function Append(line)
    local d = FindDir()
    if not d then return end
    if not Lines then
        Lines = {}
        local f = io.open(d .. "out.txt", "r")
        if f then for l in f:lines() do Lines[#Lines + 1] = l end f:close() end
    end
    if Seq == 0 then
        for _, l in ipairs(Lines) do
            local n = tonumber(l:match("^#(%d+) "))
            if n and n > Seq then Seq = n end
        end
    end
    Seq = Seq + 1
    Lines[#Lines + 1] = "#" .. Seq .. " " .. os.date("%H:%M:%S ") .. line
    while #Lines > MAX_LINES do table.remove(Lines, 1) end
    local f = io.open(d .. "out.txt", "w")
    if f then f:write(table.concat(Lines, "\n") .. "\n") f:close() end
end

local KSL = nil
local function Run(cmd)
    local pc = FindFirstOf("PlayerController")
    if not pc or not pc:IsValid() then return false, "no PlayerController" end
    local ok, err = pcall(function()
        if not KSL or not KSL:IsValid() then
            KSL = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        end
        KSL:ExecuteConsoleCommand(pc, cmd, pc)
    end)
    if ok then return true, "via ExecuteConsoleCommand" end
    local ok2, err2 = pcall(function() pc:ConsoleCommand(cmd, true) end)
    if ok2 then return true, "via ConsoleCommand" end
    return false, tostring(err) .. " | " .. tostring(err2)
end

RegisterConsoleCommandHandler("bridge", function(FullCommand, Parameters, Ar)
    local cmd = table.concat(Parameters, " ")
    if cmd == "" then Ar:Log("usage: bridge <console command>") return true end
    local ok, how = Run(cmd)
    Ar:Log("bridge: '" .. cmd .. "' " .. (ok and "sent " or "FAILED ") .. how)
    Append("bridge " .. cmd .. " -> " .. how)
    return true
end)

-- a new world (new PlayerController) needs time to build: do not touch its data meanwhile
local SETTLE = 20
local LastPC = nil
local WorldChangedAt = 0
local TransitionAt = 0   -- city / battlefield / world map switch inside the same world
local function WorldSettled()
    local addr = nil
    pcall(function()
        local pc = FindFirstOf("PlayerController")
        if pc and pc:IsValid() then addr = pc:GetAddress() end
    end)
    if addr ~= LastPC then LastPC = addr WorldChangedAt = os.time() end
    return addr ~= nil and os.time() - WorldChangedAt >= SETTLE and os.time() - TransitionAt >= SETTLE
end

local function GetValues()
    local rep, fcoin, prosper, coin = "?", "?", "?", "?"
    if not WorldSettled() then
        return string.format("val rep=%s fcoin=%s prosper=%s coin=%s", rep, fcoin, prosper, coin)
    end
    pcall(function()
        local wd = FindFirstOf("WorldDirector")
        local f = wd.PlayerWorldForce
        rep = string.format("%.0f", f.TotalReputation or 0)
        fcoin = string.format("%.0f", f.ForceMoney or 0)
    end)
    pcall(function()
        local p, c, found = 0, 0, false
        for _, wp in ipairs(FindAllOf("WorldPlace") or {}) do
            if wp:IsValid() and wp.bPlayerPlace then
                p = p + (wp.Prosperity or 0) c = c + (wp.Coin or 0) found = true
            end
        end
        if found then prosper = string.format("%.0f", p) coin = string.format("%.0f", c) end
    end)
    return string.format("val rep=%s fcoin=%s prosper=%s coin=%s", rep, fcoin, prosper, coin)
end

-- before a map change (leaving the game, loading a save, new game) switch every mode off,
-- so no mod loop runs while the old world is torn down; the window switches them on again later
local ALL_OFF = { "immortal off", "needs off", "work off", "qimax off", "artauto off",
                  "fastbreak off", "nospend off", "nospend post off" }
local LastAllOff = 0
local function AllOff()
    TransitionAt = os.time()
    if os.time() - LastAllOff < 5 then return end
    LastAllOff = os.time()
    for _, c in ipairs(ALL_OFF) do pcall(Run, c) end
    Append("map change: all modes off")
end
local ok_hook = pcall(function() RegisterLoadMapPreHook(function() AllOff() end) end)
if not ok_hook then print("[GuiBridge] RegisterLoadMapPreHook not available\n") end

-- going into a city or a battlefield and back to the world map does not load a new map,
-- the game switches sub-levels inside the same world: treat these the same as a map change
local TRANSITIONS = {
    "/Script/EastRimWorld.WorldDirector:EnterWorldPlace",
    "/Script/EastRimWorld.WorldDirector:ExitWorldPlace",
    "/Script/EastRimWorld.WorldDirector:OnEnterPlaceComplete",
    "/Script/EastRimWorld.WorldBattleManager:EnterBattlefield",
    "/Script/EastRimWorld.WorldBattleManager:ReturnToBase",
    "/Script/EastRimWorld.WorldBattleCoreManager:EnterBattle",
    "/Script/EastRimWorld.SaveGameDataActor:EnterSubLevel",
    "/Script/EastRimWorld.CityVisitManager:ConfirmEnterCity",
    "/Script/EastRimWorld.CityVisitManager:LeaveCityAndReturn",
    "/Script/EastRimWorld.DominionManager:LeaveCity",
    "/Script/EastRimWorld.SecretRealmManager:EnterSecretRealm",
    "/Script/EastRimWorld.TournamentManager:EnterTournament",
    "/Script/EastRimWorld.TournamentManager:ExitTournament",
}
for _, fn in ipairs(TRANSITIONS) do
    local ok = pcall(function() RegisterHook(fn, function() AllOff() end) end)
    if not ok then print("[GuiBridge] no hook for " .. fn .. "\n") end
end

local Busy = false
local BusySince = 0
LoopAsync(500, function()
    -- a queued game-thread job can be dropped while a world loads: do not wait for it forever
    if Busy and os.time() - BusySince < 30 then return false end
    Busy = false
    local d = FindDir()
    if not d then return false end
    local f = io.open(d .. "cmd.txt", "r")
    if not f then return false end
    local text = f:read("*a") f:close()
    if not text or text == "" then return false end
    local w = io.open(d .. "cmd.txt", "w") if w then w:close() end
    local work = {}
    for line in text:gmatch("[^\r\n]+") do
        local l = line:gsub("^%s+", ""):gsub("%s+$", "")
        if l == "ping" then Append("pong") elseif l ~= "" then work[#work + 1] = l end
    end
    if #work == 0 then return false end
    Busy = true
    BusySince = os.time()
    ExecuteInGameThread(function()
        for _, l in ipairs(work) do
            if l == "get" then
                Append(GetValues())
            else
                local ok, how = Run(l)
                Append((ok and "ok " or "FAILED ") .. l)
            end
        end
        Busy = false
    end)
    return false
end)
