-- ImmortalSect v5: heals own characters through the game's own GameplayEffects
-- (writing attributes directly only changed the picture, not the real HP).
-- Console (open with ~):
--   immortal          toggle
--   immortal on|off
--   immortal status   diagnostics
-- Starts OFF; enable after the save has loaded.

local INTERVAL_MS   = 500
local HEAL_BELOW    = 0.95   -- heal when HP falls below 95% of max
local SHIELD_BELOW  = 0.95
local MIN_GAP_MS    = 300    -- at most one heal per character per 0.3 s

local GE_HEAL   = "/Game/Blueprints/AbilitySystem/GameplayEffect/GE_Heal30P.GE_Heal30P_C"
local GE_HEAL2  = "/Game/Blueprints/AbilitySystem/GameplayEffect/GE_Healing.GE_Healing_C"
local GE_SHIELD = "/Game/Blueprints/AbilitySystem/GameplayEffect/Book/SkillGE/Common/GE_Common_ShieldAdd_4000.GE_Common_ShieldAdd_4000_C"

local CLASSES = {
    "BP_EastRimWorldCharacter_Human_C",
    "BP_SummonsBase_C",
    "BP_AnimalBase_C",
    "ERW_FightPawn",
    "EastRimWorldCharacter_Human",
    "EastRimWorldCharacter_Summons",
    "EastRimWorldCharacter_Animal",
}

local Enabled = false
local LastHeal = {}
local Classes = {}
local Stats = { found = 0, own = 0, heals = 0, shields = 0, lastError = nil }
local LastOwn = -1

local function Log(msg) print("[ImmortalSect] " .. msg .. "\n") end

local function Now() return os.clock() * 1000 end

local function NameOfChar(ch)
    local ok, n = pcall(function() return ch:GetFullName() end)
    if ok and n then return (n:match("([^%.:]+)$") or n) end
    return "?"
end

local function GetClass(path)
    if Classes[path] and Classes[path]:IsValid() then return Classes[path] end
    local c = StaticFindObject(path)
    if (not c or not c:IsValid()) and LoadAsset then
        pcall(function() LoadAsset(path) end)
        c = StaticFindObject(path)
    end
    if c and c:IsValid() then Classes[path] = c return c end
    return nil
end

local function IsOwn(ch)
    local ok, v = pcall(function() return ch:IsPlayerTeam() end)
    if ok and v ~= nil then return v end
    local sub = FindFirstOf("EastRimWorldTeamSubsystem")
    if sub and sub:IsValid() then
        ok, v = pcall(function() return sub:IsPlayerFaction(ch) end)
        if ok then return v end
    end
    return false
end

local function Val(attr)
    local ok, v = pcall(function() return attr.CurrentValue end)
    if ok then return v end
    return nil
end

local function Apply(asc, path)
    local cls = GetClass(path)
    if not cls then Stats.lastError = "effect not found: " .. path return false end
    local ok, err = pcall(function()
        local ctx = asc:MakeEffectContext()
        asc:BP_ApplyGameplayEffectToSelf(cls, 1.0, ctx)
    end)
    if not ok then Stats.lastError = "apply: " .. tostring(err) end
    return ok
end

-- identity of own characters, to recognise their sparring/arena copies
local OwnIds = {}
local OwnNames = {}
local function NameText(ch)
    local n = nil
    pcall(function() n = ch.Name:ToString() end)
    if n == "" then return nil end
    return n
end
local function IdOf(ch)
    local id = nil
    pcall(function() id = ch.CharacterID:ToString() end)
    if (not id or id == "" or id == "None") then
        pcall(function() id = ch.Name:ToString() end)
    end
    if id == "" or id == "None" then return nil end
    return id
end

local function IsArenaCopy(ch)
    local t = false
    pcall(function() t = ch.bSectArenaTransientActor end)
    if not t then pcall(function() t = ch:IsSectArenaTransientActor() end) end
    if not t then pcall(function() t = ch.bPresentationCloneActor end) end
    return t == true
end

-- compact dump of every body-part / health value that is below its max
local PARTS_LOG = { "Body", "Head", "Viscera", "Dantian", "XiaYin", "LeftArm", "RightArm",
    "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftEye", "RightEye", "LeftEar", "RightEar", "Nose", "Mouth" }
local function PartsInfo(hs)
    if not hs then return "" end
    local out = {}
    for _, p in ipairs(PARTS_LOG) do
        local cur = Val(hs[p])
        local mx = Val(hs["Cur" .. p .. "MaxLife"]) or Val(hs[p .. "MaxLife"])
        if cur then out[#out + 1] = p .. " " .. string.format("%.0f", cur) .. "/" .. tostring(mx and string.format("%.0f", mx)) end
    end
    return table.concat(out, ", ")
end

local function Heal(ch)
    if not ch or not ch:IsValid() then return end
    Stats.found = Stats.found + 1
    local own = IsOwn(ch)
    if own then
        local id = IdOf(ch)
        if id then OwnIds[id] = true end
    end
    if not own then
        -- sparring copies carry the same CharacterID as our disciple (no flags, empty name)
        local id = IdOf(ch)
        own = id ~= nil and OwnIds[id] == true
        if own then
        end
    end
    if not own and IsArenaCopy(ch) then
        local id = IdOf(ch)
        own = id ~= nil and OwnIds[id] == true
    end
    if not own then
        -- sparring copy that is not flagged: same display name as one of our disciples
        local n = NameText(ch)
        if n and OwnNames[n] then
            own = true
        end
    end
    if not own then return end
    Stats.own = Stats.own + 1

    local okD, dead = pcall(function() return ch.bIsDeath end)
    if okD and dead then return end

    local key = tostring(ch:GetAddress())
    local who = NameOfChar(ch)

    local asc = nil
    pcall(function() asc = ch.AbilitySystemComponent end)
    if not asc or not asc:IsValid() then
        pcall(function() asc = ch:GetAbilitySystemComponent() end)
    end
    if not asc or not asc:IsValid() then
        pcall(function()
            local lib = StaticFindObject("/Script/GameplayAbilities.Default__AbilitySystemBlueprintLibrary")
            asc = lib:GetAbilitySystemComponent(ch)
        end)
    end
    local hs = nil
    pcall(function() hs = ch.HealthSet end)

    local hp0 = hs and hs:IsValid() and Val(hs.Health)
    local ownName = "?"
    pcall(function() ownName = ch.Name:ToString() end)
    if not asc or not asc:IsValid() or not hs or not hs:IsValid() then return end
    local t = Now()
    if LastHeal[key] and t - LastHeal[key] < MIN_GAP_MS then return end

    local hp = Val(hs.Health)
    local maxHp = Val(hs.CurMaxHealth)
    if not maxHp or maxHp <= 0 then maxHp = Val(hs.MaxHealth) end
    if hp and maxHp and maxHp > 0 and hp < maxHp * HEAL_BELOW then
        local ok = Apply(asc, GE_HEAL) or Apply(asc, GE_HEAL2)
        if ok then
            Stats.heals = Stats.heals + 1
            LastHeal[key] = t
        end
        local after = Val(hs.Health)
    end

    -- direct top-up (works on the fighting copy; GE heal above is kept as well)
    pcall(function()
        local mh = Val(hs.CurMaxHealth)
        if not mh or mh <= 0 then mh = Val(hs.MaxHealth) end
        if mh and mh > 0 and (Val(hs.Health) or mh) < mh then hs.Health.BaseValue = mh hs.Health.CurrentValue = mh end
    end)
    for _, p in ipairs(PARTS_LOG) do
        pcall(function()
            local mx = Val(hs["Cur" .. p .. "MaxLife"])
            if not mx or mx <= 0 then mx = Val(hs[p .. "MaxLife"]) end
            local cur = Val(hs[p])
            if mx and mx > 0 and cur and cur < mx then
                hs[p].BaseValue = mx
                hs[p].CurrentValue = mx
            end
        end)
    end

    local sh = Val(hs.DamageShield)
    local maxSh = Val(hs.DamageShieldMaxLife)
    if sh and maxSh and maxSh > 0 and sh < maxSh * SHIELD_BELOW then
        local ok = pcall(function() hs.DamageShield.BaseValue = maxSh hs.DamageShield.CurrentValue = maxSh end)
        if ok then
            Stats.shields = Stats.shields + 1
            LastHeal[key] = t
        end
    end
end

local LastCounts = {}
local function CollectOwnIds()
    for _, className in ipairs({ "BP_EastRimWorldCharacter_Human_C", "EastRimWorldCharacter_Human" }) do
        local all = FindAllOf(className)
        if all then
            for _, ch in ipairs(all) do
                pcall(function()
                    if ch:IsValid() and not IsArenaCopy(ch) and IsOwn(ch) then
                        local id = IdOf(ch)
                        if id then OwnIds[id] = true end
                        local n = NameText(ch)
                        if n then OwnNames[n] = true end
                    end
                end)
            end
        end
    end
end

local function Tick()
    pcall(CollectOwnIds)
    Stats.found, Stats.own = 0, 0
    local seen = {}
    for _, className in ipairs(CLASSES) do
        local all = FindAllOf(className)
        local n = all and #all or 0
        if all then
            for _, ch in ipairs(all) do
                local okA, addr = pcall(function() return ch:GetAddress() end)
                local k = okA and addr or ch
                if not seen[k] then
                    seen[k] = true
                    local ok, err = pcall(Heal, ch)
                    if not ok then Stats.lastError = tostring(err) end
                end
            end
        end
    end
end

LoopAsync(INTERVAL_MS, function()
    if Enabled then ExecuteInGameThread(function() pcall(Tick) end) end
    return false
end)

RegisterConsoleCommandHandler("immortal", function(FullCommand, Parameters, Ar)
    local arg = string.lower(Parameters[1] or "")
    local msg
    if arg == "status" then
        pcall(Tick)
        msg = string.format("immortal %s: characters %d, own %d, heals %d, shields %d, heal effect %s, error: %s",
            Enabled and "ON" or "OFF", Stats.found, Stats.own, Stats.heals, Stats.shields,
            GetClass(GE_HEAL) and "ok" or "MISSING", tostring(Stats.lastError))
    else
        if arg == "on" then Enabled = true
        elseif arg == "off" then Enabled = false
        else Enabled = not Enabled end
        msg = Enabled and "immortal ON" or "immortal OFF"
    end
    pcall(function() Ar:Log(msg) end)
    return true
end)

