-- XpMod: experience gain multipliers (GrowUpSet *ExperienceBonus), console only (~)
--   xp [#n | name]           show the experience bonuses (first 3 characters, or one)
--   xp <N> [#n | name]       raise every experience bonus below N to N (all own characters, or one)
--   xp on <N> | xp off       keep them at least N (refreshed every 5 s) / stop
--   xp reset                 put back the values from before the first change (this game run only)
-- Look at the values with 'xp' first to see the scale the game uses.
-- Numbers from 'qiinfo list' (QiMod) work here as #n.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

local BONUS = {
    "GlobalExperienceBonus",
    "ConstructionExperienceBonus", "MiningExperienceBonus", "CookingExperienceBonus",
    "MakeExperienceBonus", "FarmingExperienceBonus", "CureExperienceBonus",
    "IntelligenceExperienceBonus", "AnimalExperienceBonus", "AnimalTrainingBonus",
    "ArtExperienceBonus", "SocialContactExperienceBonus",
    "CombatExperienceBonus", "InternalStrengthExperienceBonus", "DanTianExperienceBonus",
    "SwordsExperienceBonus", "BladeStabsExperienceBonus", "SpearAndHalberdExperienceBonus",
    "AxeClubsExperienceBonus", "HammersAndMacesExperienceBonus", "FistsAndPalmsExperienceBonus",
    "HiddenWeaponsExperienceBonus", "LongRangeExperienceBonus",
    "HardSkillExperienceBonus", "LightSkillExperienceBonus",
    "YinExperienceBonus", "PositiveExperienceBonus", "NeutralExperienceBonus",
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

local Originals = {}

local function Raise(ch, level)
    local gs = GrowUpSet(ch)
    if not gs then return 0 end
    local cname = CharName(ch)
    Originals[cname] = Originals[cname] or {}
    local orig = Originals[cname]
    local changed = 0
    for _, name in ipairs(BONUS) do
        pcall(function()
            local a = gs[name]
            local cur = Val(a)
            if cur and cur < level then
                if orig[name] == nil then orig[name] = a.BaseValue end
                a.BaseValue = level
                a.CurrentValue = level
                changed = changed + 1
            end
        end)
    end
    return changed
end

local function Show(ch)
    local gs = GrowUpSet(ch)
    if not gs then return "no GrowUpSet" end
    local bits = {}
    for _, name in ipairs(BONUS) do
        pcall(function()
            bits[#bits + 1] = string.format("%s=%g", name:gsub("ExperienceBonus", ""):gsub("Bonus", ""), Val(gs[name]) or -1)
        end)
    end
    return table.concat(bits, " ")
end

local KeepOn, KeepLevel, KeepBusy = false, 0, false
LoopAsync(5000, function()
    if KeepOn and not KeepBusy then
        KeepBusy = true
        ExecuteInGameThread(function()
            pcall(function() for _, ch in ipairs(OwnList()) do pcall(Raise, ch, KeepLevel) end end)
            KeepBusy = false
        end)
    end
    return false
end)

RegisterConsoleCommandHandler("xp", function(FullCommand, Parameters, Ar)
    local first = string.lower(Parameters[1] or "")

    if first == "off" then KeepOn = false Out(Ar, "xp keep: OFF") return true end

    if first == "on" then
        local n = tonumber(Parameters[2] or "")
        if not n then Out(Ar, "usage: xp on <N>   (look at the values with 'xp' first)") return true end
        KeepLevel, KeepOn = n, true
        local list, changed = OwnList(), 0
        for _, ch in ipairs(list) do changed = changed + Raise(ch, n) end
        Out(Ar, string.format("xp keep ON at %g: raised %d values on %d characters", n, changed, #list))
        return true
    end

    if first == "reset" then
        KeepOn = false
        local restored = 0
        for _, ch in ipairs(OwnList()) do
            local orig, gs = Originals[CharName(ch)], GrowUpSet(ch)
            if orig and gs then
                for name, v in pairs(orig) do
                    pcall(function()
                        gs[name].BaseValue = v
                        gs[name].CurrentValue = v
                        restored = restored + 1
                    end)
                end
            end
        end
        Originals = {}
        Out(Ar, string.format("xp reset: %d values restored, keep OFF", restored))
        return true
    end

    local level, who = nil, nil
    for _, p in ipairs(Parameters) do
        if not level and tonumber(p) then level = tonumber(p) else who = (who and (who .. p)) or p end
    end
    local list = Pick(OwnList(), who)
    if #list == 0 or not list[1] then Out(Ar, "xp: no own character matches") return true end

    if not level then
        for i, ch in ipairs(list) do
            if i > 3 and not who then break end
            Out(Ar, "  " .. CharName(ch) .. ": " .. Show(ch))
        end
        return true
    end

    local changed = 0
    for _, ch in ipairs(list) do changed = changed + Raise(ch, level) end
    if #list <= 3 then
        for _, ch in ipairs(list) do Out(Ar, "  " .. CharName(ch) .. ": " .. Show(ch)) end
    end
    Out(Ar, string.format("xp %g: raised %d values on %d characters", level, changed, #list))
    return true
end)
