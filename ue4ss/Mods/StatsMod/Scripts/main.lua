-- StatsMod: character stats, console only (open the game console with ~)
--   skills                         show the life skill levels of all own characters
--   skills <level> [#n | name]     raise life skills to <level> (all own characters, or one)
--                                  (Construction, Mining, Cooking, Crafting, Farming, Healing,
--                                   Intellect, Taming, Artwork, Diplomacy, + animal training)
-- Numbers from 'qiinfo list' (QiMod) work here as #n.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

-- attribute name in the game -> name in the Skill tab
local SKILLS = {
    { "ConstructionLevel",   "Construction" },
    { "MiningLevel",         "Mining" },
    { "CookingLevel",        "Cooking" },
    { "MakeLevel",           "Crafting" },
    { "FarmingLevel",        "Farming" },
    { "CureLevel",           "Healing" },
    { "IntelligenceLevel",   "Intellect" },
    { "AnimalLevel",         "Taming" },
    { "ArtLevel",            "Artwork" },
    { "SocialContactLevel",  "Diplomacy" },
    { "AnimalTrainingLevel", "AnimalTraining" },
}

local GameFullNameFn = nil
local function CharName(ch)
    local n = "?"
    pcall(function()
        if not GameFullNameFn or not GameFullNameFn:IsValid() then
            GameFullNameFn = StaticFindObject("/Script/EastRimWorld.EastRimWorldCharacter:GetFullName")
        end
        n = GameFullNameFn(ch):ToString()
    end)
    return n
end

local function OwnList()
    local list = {}
    for _, ch in ipairs(FindAllOf("BP_EastRimWorldCharacter_Human_C") or {}) do
        local ok, own = pcall(function() return ch:IsValid() and ch:IsPlayerTeam() end)
        if ok and own then list[#list + 1] = ch end
    end
    return list
end

local function Pick(list, who)
    if not who or who == "" then return list end
    local idx = tonumber((who:gsub("^#", "")))
    if idx then return { list[idx] } end
    local w = string.lower(who:gsub("%s", ""))
    for _, ch in ipairs(list) do
        if string.find(string.lower(CharName(ch):gsub("%s", "")), w, 1, true) then return { ch } end
    end
    return {}
end

local function GrowUpSet(ch)
    local gs = nil
    pcall(function() gs = ch.GrowUpSet end)
    if not gs or not pcall(function() return gs:IsValid() end) then
        pcall(function() gs = ch.GrowUpComponent.GrowUpSet end)
    end
    return gs
end

local function Val(attr)
    local v = nil
    pcall(function() v = attr.CurrentValue end)
    return v
end

RegisterConsoleCommandHandler("skills", function(FullCommand, Parameters, Ar)
    local level, who = nil, nil
    for _, p in ipairs(Parameters) do
        if not level and tonumber(p) then level = tonumber(p) else who = (who and (who .. p)) or p end
    end
    local list = Pick(OwnList(), who)
    if #list == 0 or not list[1] then Out(Ar, "skills: no own character matches") return true end
    local changed = 0
    for _, ch in ipairs(list) do
        local gs = GrowUpSet(ch)
        if gs then
            local bits = {}
            for _, s in ipairs(SKILLS) do
                pcall(function()
                    local a = gs[s[1]]
                    local cur = Val(a) or 0
                    if level and cur < level then
                        a.BaseValue = level
                        a.CurrentValue = level
                        changed = changed + 1
                    end
                    bits[#bits + 1] = s[2] .. "=" .. string.format("%.0f", Val(a) or -1)
                end)
            end
            if #list <= 3 or not level then Out(Ar, "  " .. CharName(ch) .. ": " .. table.concat(bits, " ")) end
        end
    end
    if level then Out(Ar, string.format("skills %d: raised %d skill values on %d characters", level, changed, #list)) end
    return true
end)

---------------------------------------------------------------------------
-- needs on | off     keep Fullness, Rest, Relaxation, Insight and Happiness of all own
--                    characters at maximum (refreshed every 5 s)
-- needs              fill once and show the values of the first characters
---------------------------------------------------------------------------
-- value attribute -> max attribute (HealthSet)
local NEEDS = {
    { "NutritionValue", "MaxNutritionValue", "Fullness" },
    { "TiredValue",     "MaxTiredValue",     "Rest" },
    { "HappyValue",     "MaxHappyValue",     "Relaxation" },
    { "Inspiration",    "MaxInspiration",    "Insight" },
}
local MOOD_MAX = 100

local function HealthSet(ch)
    local hs = nil
    pcall(function() hs = ch.HealthSet end)
    return hs
end

local function FillNeeds(ch)
    local hs = HealthSet(ch)
    if not hs or not pcall(function() return hs:IsValid() end) then return nil end
    local bits = {}
    for _, n in ipairs(NEEDS) do
        pcall(function()
            local mx = Val(hs[n[2]])
            if mx and mx > 0 then
                hs[n[1]].BaseValue = mx
                hs[n[1]].CurrentValue = mx
            end
            bits[#bits + 1] = string.format("%s %.0f/%.0f", n[3], Val(hs[n[1]]) or -1, mx or -1)
        end)
    end
    pcall(function()
        hs.MoodValue.BaseValue = MOOD_MAX
        hs.MoodValue.CurrentValue = MOOD_MAX
        hs.MoodTargetValue.BaseValue = MOOD_MAX
        hs.MoodTargetValue.CurrentValue = MOOD_MAX
        bits[#bits + 1] = string.format("Happiness %.0f", Val(hs.MoodValue) or -1)
    end)
    return table.concat(bits, ", ")
end

local NeedsOn, NeedsBusy = false, false
LoopAsync(5000, function()
    if NeedsOn and not NeedsBusy then
        NeedsBusy = true
        ExecuteInGameThread(function()
            pcall(function() for _, ch in ipairs(OwnList()) do pcall(FillNeeds, ch) end end)
            NeedsBusy = false
        end)
    end
    return false
end)

RegisterConsoleCommandHandler("needs", function(FullCommand, Parameters, Ar)
    local a = string.lower(Parameters[1] or "")
    if a == "on" then NeedsOn = true elseif a == "off" then NeedsOn = false end
    local list = OwnList()
    for i, ch in ipairs(list) do
        local r = FillNeeds(ch)
        if i <= 3 and r then Out(Ar, "  " .. CharName(ch) .. ": " .. r) end
    end
    Out(Ar, string.format("needs %s: %d characters", NeedsOn and "ON" or "OFF (filled once)", #list))
    return true
end)
