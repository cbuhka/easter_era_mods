-- NewGameMod: new game start settings, console only (open the console with ~ in the main menu,
-- BEFORE you start creating a new game)
--   newgame                       show the current values
--   newgame max                   resources 9999, script points 9999, skill points 500,
--                                 starting team 15, traits 5
--   newgame <key> <n> [<key> <n> ...]
--        keys: res (resource points), script (script/story points), skill (protagonist skill points),
--              team (starting team members), traits (selectable traits)
--        e.g.  newgame res 5000 skill 40
--   newgame diag                  (on the new game screens) list number fields of the new-game widgets
-- Values live only in memory: they are lost when the game is closed; run the command again.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

-- key -> { field in NewGameConfigAsset, field in LevelConfigData rows }
local KEYS = {
    res    = { "InitNewGameResourceCoinNum", "ResourceCoinNum" },
    script = { "InitNewGameStoryCoinNum",    "StoryCoinNum" },
    skill  = { "ProtagonistSkillPoint",      "ProtagonistSkillPoint" },
    team   = { "InitNewGameTeamMemberNum",   nil },
    traits = { nil,                          "SelectFeatureNum" },
}
local ORDER = { "res", "script", "skill", "team", "traits" }
local MAX = { res = 9999, script = 9999, skill = 500, team = 15, traits = 5 }

local function Assets()
    local list = {}
    for _, a in ipairs(FindAllOf("NewGameConfigAsset") or {}) do
        if pcall(function() return a:IsValid() end) and a:IsValid() then list[#list + 1] = a end
    end
    return list
end

local function LevelTables()
    local list = {}
    for _, dt in ipairs(FindAllOf("DataTable") or {}) do
        pcall(function()
            if dt:IsValid() and dt.RowStruct and dt.RowStruct:IsValid()
                and dt.RowStruct:GetFName():ToString() == "LevelConfigData" then
                list[#list + 1] = dt
            end
        end)
    end
    return list
end

local function Show(Ar)
    local assets, tables = Assets(), LevelTables()
    Out(Ar, string.format("newgame: %d NewGameConfigAsset, %d difficulty tables", #assets, #tables))
    for _, a in ipairs(assets) do
        local bits = {}
        for _, k in ipairs(ORDER) do
            local f = KEYS[k][1]
            if f then pcall(function() bits[#bits + 1] = k .. "=" .. tostring(a[f]) end) end
        end
        Out(Ar, "  config: " .. table.concat(bits, " "))
    end
    for _, dt in ipairs(tables) do
        pcall(function()
            dt:ForEachRow(function(name, row)
                local bits = {}
                for _, k in ipairs(ORDER) do
                    local f = KEYS[k][2]
                    if f then pcall(function() bits[#bits + 1] = k .. "=" .. tostring(row[f]) end) end
                end
                Out(Ar, "  difficulty " .. tostring(name) .. ": " .. table.concat(bits, " "))
            end)
        end)
    end
end

local function Apply(Ar, values)
    local assets, tables = Assets(), LevelTables()
    local changed = 0
    for _, a in ipairs(assets) do
        for k, v in pairs(values) do
            local f = KEYS[k][1]
            if f then if pcall(function() a[f] = v end) then changed = changed + 1 end end
        end
    end
    for _, dt in ipairs(tables) do
        pcall(function()
            dt:ForEachRow(function(name, row)
                for k, v in pairs(values) do
                    local f = KEYS[k][2]
                    if f then if pcall(function() row[f] = v end) then changed = changed + 1 end end
                end
            end)
        end)
    end
    -- the new game screen keeps its own copy of the team limit in the game instance
    if values.team then
        local done = false
        for _, cls in ipairs({ "ERW_GameInstanceBase", "GameInstance" }) do
            if not done then
                for _, gi in ipairs(FindAllOf(cls) or {}) do
                    pcall(function()
                        if gi:IsValid() and gi.NewGameTeamMemberNumLimit ~= nil then
                            gi.NewGameTeamMemberNumLimit = values.team
                            changed = changed + 1
                            done = true
                        end
                    end)
                end
            end
        end
    end
    Out(Ar, string.format("newgame: %d values set (%d configs, %d difficulty tables)", changed, #assets, #tables))
    Show(Ar)
end


-- diagnostics: number fields of widgets/objects whose class name looks like the new game screens
local DIAG_WORDS = { "newgame", "creat", "startgame", "selectdifficulty", "resource", "script", "story", "skillpoint", "protagonist", "ally", "allies" }
local function Diag(Ar)
    local seen, shown = {}, 0
    for _, w in ipairs(FindAllOf("UserWidget") or {}) do
        pcall(function()
            if not w:IsValid() then return end
            local cls = w:GetClass():GetFName():ToString()
            local lc = string.lower(cls)
            local hit = false
            for _, word in ipairs(DIAG_WORDS) do if string.find(lc, word, 1, true) then hit = true break end end
            if not hit or seen[cls] then return end
            seen[cls] = true
            local bits = {}
            w:GetClass():ForEachProperty(function(prop)
                pcall(function()
                    local n = prop:GetFName():ToString()
                    local v = w[n]
                    if type(v) == "number" or type(v) == "boolean" then
                        bits[#bits + 1] = n .. "=" .. tostring(v)
                    end
                end)
            end)
            shown = shown + 1
            Out(Ar, "  " .. cls .. ": " .. table.concat(bits, " "))
        end)
    end
    Out(Ar, "newgame diag: " .. shown .. " widget classes")
end

RegisterConsoleCommandHandler("newgame", function(FullCommand, Parameters, Ar)
    local p = {}
    for _, v in ipairs(Parameters) do p[#p + 1] = string.lower(v) end
    if #p == 0 then Show(Ar) return true end
    if p[1] == "max" then Apply(Ar, MAX) return true end
    if p[1] == "diag" then Diag(Ar) return true end
    local values, i = {}, 1
    while i <= #p do
        local k, n = p[i], tonumber(p[i + 1] or "")
        if not KEYS[k] or not n then
            Out(Ar, "usage: newgame | newgame max | newgame <res|script|skill|team|traits> <n> ...")
            return true
        end
        values[k] = math.floor(n)
        i = i + 2
    end
    Apply(Ar, values)
    return true
end)
