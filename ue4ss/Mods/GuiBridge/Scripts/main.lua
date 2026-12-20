-- GuiBridge (spike): runs commands written by the GUI window into a file
--   cmd.txt  - one console command per line, written by the window
--   out.txt  - what the bridge did (only the last 10 lines are kept)
-- Special lines (answered by the bridge itself, not sent to the console):
--   ping  -> "pong"
--   get   -> "val rep=<sect reputation> fcoin=<sect money> prosper=<city prosperity> coin=<city treasury>"
-- Test from the console:  bridge immortal status
--   (runs 'immortal status' the same way the window will)

local DIRS = { "ue4ss\\Mods\\GuiBridge\\", "Mods\\GuiBridge\\" }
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

local function GetValues()
    local rep, fcoin, prosper, coin = "?", "?", "?", "?"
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

local Busy = false
local BusySince = 0
LoopAsync(500, function()
    -- a queued game-thread job can be dropped while a world loads: do not wait for it forever
    if Busy and os.time() - BusySince < 5 then return false end
    Busy = false
    local d = FindDir()
    if not d then return false end
    local f = io.open(d .. "cmd.txt", "r")
    if not f then return false end
    local text = f:read("*a") f:close()
    if not text or text == "" then return false end
    local w = io.open(d .. "cmd.txt", "w") if w then w:close() end
    Busy = true
    BusySince = os.time()
    ExecuteInGameThread(function()
        for line in text:gmatch("[^\r\n]+") do
            local l = line:gsub("^%s+", ""):gsub("%s+$", "")
            if l == "ping" then
                Append("pong")
            elseif l == "get" then
                Append(GetValues())
            elseif l ~= "" then
                local ok, how = Run(l)
                Append((ok and "ok " or "FAILED ") .. l)
            end
        end
        Busy = false
    end)
    return false
end)
