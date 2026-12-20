-- GuiBridge (spike): runs commands written by the GUI window into a file
--   cmd.txt  - one console command per line, written by the window
--   out.txt  - what the bridge did (only the last 10 lines are kept)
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
local function Append(line)
    local d = FindDir()
    if not d then return end
    if not Lines then
        Lines = {}
        local f = io.open(d .. "out.txt", "r")
        if f then for l in f:lines() do Lines[#Lines + 1] = l end f:close() end
    end
    Lines[#Lines + 1] = os.date("%H:%M:%S ") .. line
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

local Busy = false
LoopAsync(500, function()
    if Busy then return false end
    local d = FindDir()
    if not d then return false end
    local f = io.open(d .. "cmd.txt", "r")
    if not f then return false end
    local text = f:read("*a") f:close()
    if not text or text == "" then return false end
    local w = io.open(d .. "cmd.txt", "w") if w then w:close() end
    Busy = true
    ExecuteInGameThread(function()
        for line in text:gmatch("[^\r\n]+") do
            local ok, how = Run(line)
            Append((ok and "ok " or "FAILED ") .. line .. " (" .. how .. ")")
        end
        Busy = false
    end)
    return false
end)
