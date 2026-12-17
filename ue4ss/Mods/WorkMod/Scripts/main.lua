-- WorkMod: work stats of own characters (speeds, bonus output, success rates),
-- console only (open the game console with ~)
--   work [#n | name]           show the work stats (first 3 characters, or one)
--   work <N> [#n | name]       raise every work stat below N to N (all own characters, or one)
--   work on <N> | work off     keep all work stats at least N (refreshed every 5 s) / stop
--   work reset                 put back the values remembered before the first change
--                              (only for changes made since the game was started)
-- Numbers from 'qiinfo list' (QiMod) work here as #n.
-- Cooking toxicity is never raised (higher = worse).
-- Bonus output stats are capped at 999, so 'work 9999' matches the FLiNG trainer.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

-- { set, attribute, name as in the Edit Character Stats list }
local STATS = {
    { "WorkSet",   "RateOfConstruction",                  "ConstructionSpeed" },
    { "WorkSet",   "SuccessRateOfConstruction",           "ConstructionSuccess" },
    { "WorkSet",   "MiningExtraOutput",                   "MiningBonus" },
    { "WorkSet",   "MiningSpeed",                         "MiningSpeed" },
    { "WorkSet",   "CookingSpeed",                        "CookingSpeed" },
    { "WorkSet",   "SlaughterSpeed",                      "ButcherSpeed" },
    { "WorkSet",   "ExtraSlaughterYield",                 "ButcherBonus" },
    { "WorkSet",   "ManufacturingSpeed",                  "CraftingSpeed" },
    { "WorkSet",   "FarmingExtraOutput",                  "FarmingBonus" },
    { "WorkSet",   "FarmingSpeed",                        "FarmingSpeed" },
    { "WorkSet",   "PlantingSpeed",                       "PlantingSpeed" },
    { "WorkSet",   "PlantsHarvestExtraYield",             "HarvestBonus" },
    { "WorkSet",   "QualityOfTreatment",                  "TreatmentQuality" },
    { "WorkSet",   "SpeedOfTreatment",                    "TreatmentSpeed" },
    { "WorkSet",   "SurgerySpeed",                        "SurgerySpeed" },
    { "WorkSet",   "SurgerySuccessRate",                  "SurgerySuccess" },
    { "WorkSet",   "DrugMakingSpeed",                     "ElixirSpeed" },
    { "WorkSet",   "BrewingSpeed",                        "BrewingSpeed" },
    { "WorkSet",   "MeltingSpeed",                        "SmeltingSpeed" },
    { "WorkSet",   "ResearchRate",                        "ResearchSpeed" },
    { "WorkSet",   "ReadingSpeed",                        "ReadingSpeed" },
    { "WorkSet",   "AnimalCollectionSuppliesExtraOutput", "AnimalYieldBonus" },
    { "WorkSet",   "AnimalCollectionSuppliesSpeed",       "AnimalCollectSpeed" },
    { "WorkSet",   "TamingProbability",                   "TamingSuccess" },
    { "WorkSet",   "TrainingProbability",                 "TrainingSuccess" },
    { "WorkSet",   "ArtProductionSpeed",                  "ArtworkSpeed" },
    { "WorkSet",   "SpeedOfMaintain",                     "MaintainSpeed" },
    { "WorkSet",   "SuccessRateOfRepair",                 "RepairSuccess" },
    { "WorkSet",   "DisassemblySpeed",                    "DisassemblySpeed" },
    { "WorkSet",   "DisassemblyIncome",                   "DisassemblyBonus" },
    { "WorkSet",   "CollectionSuccessRate",               "CollectSuccess" },
    { "SocialSet", "TamingAbility",                       "TamingSpeed" },
    { "SocialSet", "NegotiationAbility",                  "Negotiation" },
    { "SocialSet", "BargainAbility",                      "Bargaining" },
    { "SocialSet", "Sociability",                         "Social" },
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

local function Val(attr)
    local v = nil
    pcall(function() v = attr.CurrentValue end)
    return v
end

local function GetSet(ch, name)
    local s = nil
    pcall(function() s = ch[name] end)
    if s and pcall(function() return s:IsValid() end) then return s end
    return nil
end

-- originals[charName][attribute] = BaseValue before the first change
local Originals = {}

-- bonus output stats stay at most 999 (as the FLiNG trainer does)
local BONUS_CAP = 999
local function IsBonus(name) return string.find(name, "Bonus", 1, true) ~= nil end

local function Raise(ch, level)
    local cname = CharName(ch)
    Originals[cname] = Originals[cname] or {}
    local orig = Originals[cname]
    local changed = 0
    for _, s in ipairs(STATS) do
        local set = GetSet(ch, s[1])
        if set then
            pcall(function()
                local a = set[s[2]]
                local cur = Val(a)
                local want = level
                if IsBonus(s[3]) and want > BONUS_CAP then want = BONUS_CAP end
                if cur and cur < want then
                    if orig[s[2]] == nil then orig[s[2]] = a.BaseValue end
                    a.BaseValue = want
                    a.CurrentValue = want
                    changed = changed + 1
                end
            end)
        end
    end
    return changed
end

local function Show(ch)
    local bits = {}
    for _, s in ipairs(STATS) do
        local set = GetSet(ch, s[1])
        if set then
            pcall(function()
                bits[#bits + 1] = string.format("%s=%g", s[3], Val(set[s[2]]) or -1)
            end)
        end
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

RegisterConsoleCommandHandler("work", function(FullCommand, Parameters, Ar)
    local first = string.lower(Parameters[1] or "")

    if first == "off" then
        KeepOn = false
        Out(Ar, "work keep: OFF")
        return true
    end

    if first == "on" then
        local n = tonumber(Parameters[2] or "")
        if not n then Out(Ar, "usage: work on <N>   (look at the values with 'work' first)") return true end
        KeepLevel, KeepOn = n, true
        local list, changed = OwnList(), 0
        for _, ch in ipairs(list) do changed = changed + Raise(ch, n) end
        Out(Ar, string.format("work keep ON at %g: raised %d values on %d characters", n, changed, #list))
        return true
    end

    if first == "reset" then
        KeepOn = false
        local restored = 0
        for _, ch in ipairs(OwnList()) do
            local orig = Originals[CharName(ch)]
            if orig then
                for _, s in ipairs(STATS) do
                    local v = orig[s[2]]
                    local set = GetSet(ch, s[1])
                    if v ~= nil and set then
                        pcall(function()
                            set[s[2]].BaseValue = v
                            set[s[2]].CurrentValue = v
                            restored = restored + 1
                        end)
                    end
                end
            end
        end
        Originals = {}
        Out(Ar, string.format("work reset: %d values restored, keep OFF", restored))
        return true
    end

    local level, who = nil, nil
    for _, p in ipairs(Parameters) do
        if not level and tonumber(p) then level = tonumber(p) else who = (who and (who .. p)) or p end
    end
    local list = Pick(OwnList(), who)
    if #list == 0 or not list[1] then Out(Ar, "work: no own character matches") return true end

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
    Out(Ar, string.format("work %g: raised %d values on %d characters", level, changed, #list))
    return true
end)
