-- QiMod: console commands only (open the game console with ~)
--   qimax <amount>   keep max Qi Shield of all own characters at least <amount> (default 12000)
--   qimax off        stop
--   qiinfo list | all | <number> | <part of name>   cultivation values of one character
--   fastbreak [mult=100] [noqi]   speed up breakthroughs; 'fastbreak off' restores

local function Log(msg) print("[QiMod] " .. msg .. "\n") end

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

-- every text we can find for a character: game's full name, first name, name, display name, id
local GameFullNameFn = nil
local function TextStr(t)
    if t == nil then return nil end
    local ok, v = pcall(function() return t:ToString() end)
    if ok and type(v) == "string" then return v end
    if type(t) == "string" then return t end
    return nil
end
local function CharLabel(ch)
    local bits, seen = {}, {}
    local function add(v)
        if v and v ~= "" and v ~= "None" and not seen[v] then seen[v] = true bits[#bits + 1] = v end
    end
    -- the game's own EastRimWorldCharacter:GetFullName (UE4SS's ch:GetFullName is the object path, so call the UFunction directly)
    pcall(function()
        if not GameFullNameFn or not GameFullNameFn:IsValid() then
            GameFullNameFn = StaticFindObject("/Script/EastRimWorld.EastRimWorldCharacter:GetFullName")
        end
        if GameFullNameFn and GameFullNameFn:IsValid() then add(TextStr(GameFullNameFn(ch))) end
    end)
    pcall(function() add(TextStr(ch.FirstName)) end)
    pcall(function() add(TextStr(ch["Name"])) end)
    pcall(function() add(TextStr(ch:GetObjectInfoName_MultiSelect())) end)
    pcall(function() add(TextStr(ch.CharacterID)) end)
    return table.concat(bits, " / ")
end

-- own humans on the map, in the same order as 'qiinfo list'
local function OwnList()
    local own, others = {}, {}
    for _, ch in ipairs(FindAllOf("BP_EastRimWorldCharacter_Human_C") or {}) do
        local ok, o = pcall(function() return ch:IsValid() and IsOwn(ch) end)
        if ok and o then own[#own + 1] = ch elseif ok then others[#others + 1] = ch end
    end
    return own, others
end

-- find one character by list number or part of name/id
local function FindChar(list, who)
    local idx = tonumber((tostring(who or ""):gsub("^#", "")))
    if idx then return list[idx] end   -- a number is always a list number, never part of a name
    local w = string.lower((who or ""):gsub("%s", ""))
    for _, ch in ipairs(list) do
        local lab = string.lower(CharLabel(ch):gsub("%s", ""))
        if w == "" or string.find(lab, w, 1, true) then return ch end
    end
    return nil
end

---------------------------------------------------------------------------
-- qimax <amount>   keep max Qi Shield (DamageShieldMaxLife) of all own characters at least <amount>
-- qimax off        stop (the game recalculates the max later)
---------------------------------------------------------------------------
local QiAll = 0

local function SetShield(ch, value)
    local hs = ch.HealthSet
    if not hs or not hs:IsValid() then return end
    local mx = Val(hs.DamageShieldMaxLife)
    if mx and mx < value then
        hs.DamageShieldMaxLife.BaseValue = value
        hs.DamageShieldMaxLife.CurrentValue = value
        hs.DamageShield.BaseValue = value
        hs.DamageShield.CurrentValue = value
    end
end

local function EnforceQiMax()
    if QiAll <= 0 then return end
    for _, ch in ipairs((OwnList())) do pcall(SetShield, ch, QiAll) end
end

local QiBusy = false
LoopAsync(5000, function()
    if QiAll > 0 and not QiBusy then
        QiBusy = true
        ExecuteInGameThread(function() pcall(EnforceQiMax) QiBusy = false end)
    end
    return false
end)

RegisterConsoleCommandHandler("qimax", function(FullCommand, Parameters, Ar)
    local arg = string.lower(Parameters[1] or "")
    local msg
    if arg == "off" or arg == "0" then
        QiAll = 0
        msg = "qimax OFF"
    else
        QiAll = tonumber(arg) or 12000
        pcall(EnforceQiMax)
        msg = string.format("qimax ON: %d", QiAll)
    end
    pcall(function() Ar:Log(msg) end)
    return true
end)

---------------------------------------------------------------------------
-- qiinfo <part of name>   print cultivation-related values of one character
-- (run, let the character meditate a bit, run again: the value that grew is the one)
---------------------------------------------------------------------------
local QI_FIELDS = {
    "DanTianExperience", "YinExperience", "NeutralExperience", "PositiveExperience",
    "InternalStrengthExperience", "LightSkillExperience", "HardSkillExperience",
    "InternalEnergyCirculation", "Comprehension", "Aptitude", "GlobalExperienceBonus",
    "CombatExperience", "CombatLevel",
}

RegisterConsoleCommandHandler("qiinfo", function(FullCommand, Parameters, Ar)
    local who = string.lower(Parameters[1] or "")
    local function out(m) Log(m) pcall(function() Ar:Log(m) end) end
    local own, others = OwnList()
    local nOwn = #own
    -- own first, then everybody else loaded on the map: numbers stay the same for 'list' and 'all'
    for _, ch in ipairs(others) do own[#own + 1] = ch end
    if who == "list" or who == "all" then
        local upto = (who == "all") and #own or nOwn
        for i = 1, upto do out(string.format("  %d: %s%s", i, CharLabel(own[i]), i > nOwn and "  (not own)" or "")) end
        out(string.format("qiinfo: %d own, %d other humans loaded on the map; use 'qiinfo <number or part of name/id>'", nOwn, #others))
        return true
    end
    local found = FindChar(own, who)
    if not found then out("qiinfo: no own character matches '" .. who .. "' - try 'qiinfo list'") return true end
    local name = CharLabel(found)
    local parts = {}
    local gs = nil
    pcall(function() gs = found.GrowUpSet end)
    if not gs then
        -- the grow-up set may live only on the ability system component
        pcall(function()
            for _, set in ipairs(FindAllOf("EastRimWorldGrowUpSet") or {}) do
                if set:GetOuter() == found or set:GetOuter():GetOuter() == found then gs = set break end
            end
        end)
    end
    if gs then
        for _, f in ipairs(QI_FIELDS) do
            local okV, v = pcall(function() return gs[f].CurrentValue end)
            if okV and v then parts[#parts + 1] = f .. "=" .. string.format("%.1f", v) end
        end
    else
        parts[#parts + 1] = "GrowUpSet not found"
    end
    -- breakthrough info
    pcall(function()
        local mgr = nil
        for _, m in ipairs(FindAllOf("BreakThroughManager") or {}) do
            if not m:GetFullName():find("Default__", 1, true) then mgr = m break end
        end
        if mgr then
            local out_ = {}
            local okB = mgr:GetCharacterBreakThroughInfo(found.SGUID, out_)
            local info = out_.OutInfo or out_[1]
            if info then
                parts[#parts + 1] = string.format("Realm=%s BreakProgress=%s Breakthroughs=%s",
                    tostring(info.RealmLevel), tostring(info.BreakThroughProgress), tostring(info.BreakthroughNumber))
            end
        end
    end)
    -- martial arts / internal arts learned (Level, CurExperience, TotalExperience)
    pcall(function()
        local comp = nil
        pcall(function() comp = found.GrowUpComponent end)
        if not comp or not comp:IsValid() then
            for _, c in ipairs(FindAllOf("EastRimWorldGrowUpComponent") or {}) do
                if c:GetOuter() == found then comp = c break end
            end
        end
        if comp and comp:IsValid() then
            local carried = ""
            pcall(function() carried = comp.CarryingInternalStrength:ToString() end)
            parts[#parts + 1] = "Realm=" .. tostring(comp.RealmLevel) .. " InternalArt=" .. carried
            pcall(function()
                parts[#parts + 1] = string.format("Reachable=%s HistHigh=%s Breakthroughs=%s Score=%s TotalScore=%s",
                    tostring(comp.ReachableRealmLevel), tostring(comp.RealmLevelHistoricHigh), tostring(comp.BreakthroughNumber),
                    tostring(comp.CurMartialArtsScore), tostring(comp.TotalScore))
            end)
            pcall(function()
                parts[#parts + 1] = "DanTianMax=" .. tostring(comp.GamePlayConfigurationAsset.DanTianExperienceMaxValue)
            end)
            comp.MartialArtsLearnData:ForEach(function(k, v)
                local id, d = "?", v:get()
                pcall(function() id = k:get():ToString() end)
                parts[#parts + 1] = string.format("[%s Lv%s cur=%.1f total=%.1f]", id,
                    tostring(d.Level), d.CurExperience or -1, d.TotalExperience or -1)
            end)
        end
    end)
    out("qiinfo " .. name .. ": " .. table.concat(parts, ", "))
    return true
end)

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

---------------------------------------------------------------------------
-- fastbreak [mult] [noqi] | fastbreak off
---------------------------------------------------------------------------
local BreakOrig = nil

local function BreakConfig()
    for _, m in ipairs(FindAllOf("BreakThroughManager") or {}) do
        local ok, full = pcall(function() return m:GetFullName() end)
        if ok and full and not full:find("Default__", 1, true) then
            local cfg = nil
            pcall(function() cfg = m.BreakThroughConfigurationAsset end)
            if cfg then
                local okG, g = pcall(function() return cfg:Get() end)
                if okG and g then cfg = g end
            end
            local okV, valid = pcall(function() return cfg:IsValid() end)
            if okV and valid then return cfg end
        end
    end
    local cfg = FindFirstOf("BreakThroughConfigurationAsset")
    if cfg and cfg:IsValid() then return cfg end
    return nil
end

RegisterConsoleCommandHandler("fastbreak", function(FullCommand, Parameters, Ar)
    local cfg = BreakConfig()
    if not cfg then Out(Ar, "breakthrough config not found - load a save") return true end
    if not BreakOrig then
        BreakOrig = { pts = cfg.BreakThroughPointsPerSecond, qi = cfg.QiConsumptionPerSecond }
    end
    local arg = string.lower(Parameters[1] or "")
    if arg == "off" then
        cfg.BreakThroughPointsPerSecond = BreakOrig.pts
        cfg.QiConsumptionPerSecond = BreakOrig.qi
        Out(Ar, "fastbreak OFF")
        return true
    end
    local mult = tonumber(arg) or 100
    local noqi = false
    for _, p in ipairs(Parameters) do if string.lower(p) == "noqi" then noqi = true end end
    cfg.BreakThroughPointsPerSecond = BreakOrig.pts * mult
    cfg.QiConsumptionPerSecond = noqi and 0 or (BreakOrig.qi * mult)
    Out(Ar, string.format("fastbreak ON x%d%s", mult, noqi and " (no Qi drain)" or ""))
    return true
end)

---------------------------------------------------------------------------
-- qifill [value]   fill Qi Source Awakening (DanTianExperience) of all own characters
--                  default 999 (full bar on the first realm is 1000); only raises, never lowers
---------------------------------------------------------------------------
local function GrowUpSetOf(ch)
    local gs = nil
    pcall(function() gs = ch.GrowUpSet end)
    local ok, valid = pcall(function() return gs:IsValid() end)
    if ok and valid then return gs end
    gs = nil
    pcall(function()
        for _, set in ipairs(FindAllOf("EastRimWorldGrowUpSet") or {}) do
            if set:GetOuter() == ch or set:GetOuter():GetOuter() == ch then gs = set break end
        end
    end)
    return gs
end

RegisterConsoleCommandHandler("qifill", function(FullCommand, Parameters, Ar)
    local value = tonumber(Parameters[1] or "") or 999
    local done, skipped = 0, 0
    for _, ch in ipairs((OwnList())) do
        local gs = GrowUpSetOf(ch)
        if gs then
            local ok = pcall(function()
                local cur = gs.DanTianExperience.CurrentValue or 0
                if cur < value then
                    gs.DanTianExperience.BaseValue = value
                    gs.DanTianExperience.CurrentValue = value
                    done = done + 1
                else
                    skipped = skipped + 1
                end
            end)
            if not ok then skipped = skipped + 1 end
        end
    end
    Out(Ar, string.format("qifill %d: filled %d, already full/skipped %d", value, done, skipped))
    return true
end)

---------------------------------------------------------------------------
-- artfill <value>   set experience of the CARRIED internal art (the Yang/Yin bar in the Realm window)
--                   of all own characters to <value>, e.g. 'artfill 1199' when the bar shows x/1200.
--                   Only raises. The game itself levels up on the next training tick.
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("artfill", function(FullCommand, Parameters, Ar)
    -- artfill <value> [#n]   #n = number from 'qiinfo list'; without #n all own characters
    -- characters whose carried internal art is already at its max level are skipped
    local value, num, who = nil, nil, nil
    for _, p in ipairs(Parameters) do
        local n = p:match("^#(%d+)$")
        if n then num = tonumber(n)
        elseif tonumber(p) and not value then value = tonumber(p)
        else who = (who and (who .. p)) or p end
    end
    if not value then Out(Ar, "usage: artfill <value> [#n | name]   e.g. artfill 2999 aa  when the bar shows x/3000") return true end
    local list = OwnList()
    if num then
        if not list[num] then Out(Ar, "artfill: no #" .. num .. " - see 'qiinfo list'") return true end
        list = { list[num] }
    elseif who then
        local ch = FindChar(list, who)
        if not ch then Out(Ar, "artfill: no own character matches '" .. who .. "' - see 'qiinfo list'") return true end
        list = { ch }
        num = 0
    end
    local done, skipped, maxed = 0, 0, 0
    for _, ch in ipairs(list) do
        pcall(function()
            local comp = ch.GrowUpComponent
            if not comp or not comp:IsValid() then skipped = skipped + 1 return end
            local carried = comp.CarryingInternalStrength:ToString()
            local atMax = false
            pcall(function() atMax = comp:CheckLearnMartialArtMaxLevel(FName(carried)) end)
            if atMax then maxed = maxed + 1 return end
            local hit = false
            comp.MartialArtsLearnData:ForEach(function(k, v)
                local id = ""
                pcall(function() id = k:get():ToString() end)
                if id == carried then
                    local d = v:get()
                    local cur = d.CurExperience or 0
                    if cur < value then
                        d.TotalExperience = (d.TotalExperience or 0) + (value - cur)
                        d.CurExperience = value
                        hit = true
                    end
                end
            end)
            if hit then
                done = done + 1
                if num then Out(Ar, "  " .. (CharLabel(ch):match("^[^/]+") or "?") .. ": " .. carried .. " -> " .. value) end
            else
                skipped = skipped + 1
            end
        end)
    end
    Out(Ar, string.format("artfill %d: filled %d, skipped %d, at max level %d", value, done, skipped, maxed))
    return true
end)

---------------------------------------------------------------------------
-- fasttrain [mult=10]   training gives experience mult times more often
--                       (divides PracticeConfigurationAsset.TrainingPointCD)
-- fasttrain off         normal speed
---------------------------------------------------------------------------
local TrainOrig = nil
local function PracticeConfig()
    local cfg = nil
    pcall(function()
        for _, ch in ipairs((OwnList())) do
            local c = ch.GrowUpComponent.PracticeConfigurationAsset
            if c and c:IsValid() then cfg = c return end
        end
    end)
    if cfg then return cfg end
    cfg = FindFirstOf("PracticeConfigurationAsset")
    if cfg and cfg:IsValid() then return cfg end
    return nil
end

RegisterConsoleCommandHandler("fasttrain", function(FullCommand, Parameters, Ar)
    local cfg = PracticeConfig()
    if not cfg then Out(Ar, "fasttrain: practice config not found - load a save") return true end
    if not TrainOrig then TrainOrig = cfg.TrainingPointCD end
    local arg = string.lower(Parameters[1] or "")
    if arg == "off" then
        cfg.TrainingPointCD = TrainOrig
        Out(Ar, string.format("fasttrain OFF (cooldown %.2f)", TrainOrig))
        return true
    end
    local mult = tonumber(arg) or 10
    if mult < 1 then mult = 1 end
    cfg.TrainingPointCD = TrainOrig / mult
    Out(Ar, string.format("fasttrain ON x%g (cooldown %.2f -> %.2f)", mult, TrainOrig, cfg.TrainingPointCD))
    return true
end)

---------------------------------------------------------------------------
-- artbonus <n>   set the cultivation bonus attributes of all own characters to n
--                (Yin/Neutral/Positive/InternalStrength/DanTian ExperienceBonus),
--                kept every 5 s; watch 'Cultivation speed' in the Realm window
-- artbonus off   stop (the game recalculates them later)
---------------------------------------------------------------------------
local ART_BONUS = { "YinExperienceBonus", "NeutralExperienceBonus", "PositiveExperienceBonus",
                    "InternalStrengthExperienceBonus", "DanTianExperienceBonus" }
local ArtBonus = nil

local function ApplyArtBonus()
    if not ArtBonus then return end
    for _, ch in ipairs((OwnList())) do
        pcall(function()
            local gs = ch.GrowUpSet
            if not gs or not gs:IsValid() then gs = ch.GrowUpComponent.GrowUpSet end
            for _, f in ipairs(ART_BONUS) do
                pcall(function()
                    gs[f].BaseValue = ArtBonus
                    gs[f].CurrentValue = ArtBonus
                end)
            end
        end)
    end
end

local BonusBusy = false
LoopAsync(5000, function()
    if ArtBonus and not BonusBusy then
        BonusBusy = true
        ExecuteInGameThread(function() pcall(ApplyArtBonus) BonusBusy = false end)
    end
    return false
end)

RegisterConsoleCommandHandler("artbonus", function(FullCommand, Parameters, Ar)
    local arg = string.lower(Parameters[1] or "")
    if arg == "off" then ArtBonus = nil Out(Ar, "artbonus OFF") return true end
    local v = tonumber(arg)
    if not v then Out(Ar, "usage: artbonus <n> | artbonus off") return true end
    ArtBonus = v
    pcall(ApplyArtBonus)
    Out(Ar, "artbonus ON: " .. v)
    return true
end)

---------------------------------------------------------------------------
-- realmfix        ask the game to recalculate Realm from the internal art level (all own characters)
-- realmset <n>    force Realm level n (also raises the Reachable cap) for all own characters
--                 Realm by art level: Lv2 Adept, Lv4 Integration, Lv7 Divine, Lv10 Apex, Lv13 Legendary, Lv16 Sage
---------------------------------------------------------------------------
local function RealmPass(Ar, setTo)
    local changed, same = 0, 0
    for _, ch in ipairs((OwnList())) do
        pcall(function()
            local comp = ch.GrowUpComponent
            if not comp or not comp:IsValid() then return end
            local before = comp.RealmLevel
            if setTo then
                if (comp.ReachableRealmLevel or 0) < setTo then comp.ReachableRealmLevel = setTo end
                pcall(function() comp:SetNewRealmLevel(setTo) end)
                if comp.RealmLevel ~= setTo then pcall(function() comp:UpdateRealmLevelData(setTo) end) end
            else
                pcall(function() comp:CalculateInternalStrengthAndRealmLevel() end)
            end
            local after = comp.RealmLevel
            if after ~= before then
                changed = changed + 1
                Out(Ar, string.format("  %s: Realm %s -> %s", CharLabel(ch):match("^[^/]+") or "?", tostring(before), tostring(after)))
            else
                same = same + 1
            end
        end)
    end
    return changed, same
end

RegisterConsoleCommandHandler("realmfix", function(FullCommand, Parameters, Ar)
    local c, s = RealmPass(Ar, nil)
    Out(Ar, string.format("realmfix: changed %d, unchanged %d", c, s))
    return true
end)

RegisterConsoleCommandHandler("realmset", function(FullCommand, Parameters, Ar)
    local n = tonumber(Parameters[1] or "")
    if not n then Out(Ar, "usage: realmset <n>   (2 Adept, 4 Integration, 7 Divine, 10 Apex, 13 Legendary, 16 Sage)") return true end
    local c, s = RealmPass(Ar, math.floor(n))
    Out(Ar, string.format("realmset %d: changed %d, unchanged %d", n, c, s))
    return true
end)

---------------------------------------------------------------------------
-- artstep [#n | name]   for each own character: set the carried internal art experience to
--                       (threshold of its CURRENT level - 1), threshold taken from the game's
--                       own level table. One level per meditation tick, never overflow.
-- artauto on | off      repeat artstep for all own characters every 3 s
---------------------------------------------------------------------------
local LevelTableCache = {}
local BookTableCache = {}   -- book id -> thresholds, so the big book table is scanned once per book   -- rowName -> { thresholds... } (lua array, 1-based)

local function LevelTable(handle)
    local dt, row = nil, nil
    pcall(function() dt = handle.DataTable end)
    pcall(function() row = handle.RowName:ToString() end)
    if not dt or not row or row == "" or row == "None" then return nil end
    if LevelTableCache[row] then return LevelTableCache[row] end
    local res = nil
    pcall(function()
        dt:ForEachRow(function(name, data)
            local n = name
            if type(n) ~= "string" then pcall(function() n = name:ToString() end) end
            if n == row then
                local t = {}
                local arr = data.Experience
                local ok = pcall(function() arr:ForEach(function(i, e) t[#t + 1] = e:get() end) end)
                if not ok or #t == 0 then
                    t = {}
                    pcall(function() for i = 1, arr:GetArrayNum() do t[#t + 1] = arr[i] end end)
                end
                res = t
            end
        end)
    end)
    if res and #res > 0 then LevelTableCache[row] = res end
    return res
end


-- book data (MartialArtsBookData row) straight from the game config table, type 42 = MartialArtsBook
local BookDT = nil
local function BookConfigRow(id)
    if not BookDT or not pcall(function() return BookDT:IsValid() end) then
        BookDT = nil
        pcall(function()
            local cc = FindFirstOf("ERW_GameConfigComponent")
            BookDT = cc:GetGameConfigByType(42)
        end)
    end
    if not BookDT then return nil end
    local res = nil
    pcall(function()
        BookDT:ForEachRow(function(name, data)
            if res then return end
            local n = name
            if type(n) ~= "string" then pcall(function() n = name:ToString() end) end
            if n == id then res = data end
        end)
    end)
    return res
end

-- returns learn-data struct, level table, carried id
local function CarriedArt(comp)
    local carried = comp.CarryingInternalStrength:ToString()
    local learn, tbl = nil, nil
    comp.MartialArtsLearnData:ForEach(function(k, v)
        local id = ""
        pcall(function() id = k:get():ToString() end)
        if id == carried then learn = v:get() end
    end)
    if not tbl then
        tbl = BookTableCache[carried]
        if not tbl then
            pcall(function()
                local row = BookConfigRow(carried)
                if row then tbl = LevelTable(row.LevelConfig) end
            end)
            if tbl then BookTableCache[carried] = tbl end
        end
    end
    return learn, tbl, carried
end

local function ArtStepOne(ch, Ar, verbose)
    local comp = ch.GrowUpComponent
    if not comp or not comp:IsValid() then return "nocomp" end
    local learn, tbl, carried = CarriedArt(comp)
    if not learn then return "noart" end
    if not tbl then return "notable" end
    local lv = learn.Level or 0
    local thr = tbl[lv + 1]          -- threshold to leave level lv (level 0 is entry 1)
    -- the last entry belongs to the max level of the book (e.g. 16 entries = Lv0..Lv15): never fill past it
    if not thr or thr <= 0 or lv + 1 >= #tbl then return "max" end
    local atMax = false
    pcall(function() atMax = comp:CheckLearnMartialArtMaxLevel(FName(carried)) end)
    if atMax then return "max" end
    local cur = learn.CurExperience or 0
    local target = thr - 1
    if cur >= target then return "ready" end
    learn.TotalExperience = (learn.TotalExperience or 0) + (target - cur)
    learn.CurExperience = target
    if verbose then
        Out(Ar, string.format("  %s: %s Lv%d %.0f -> %.0f (of %.0f)",
            CharLabel(ch):match("^[^/]+") or "?", carried, lv, cur, target, thr))
    end
    return "ok"
end

local function ArtStepAll(Ar, list, verbose)
    local cnt = {}
    for _, ch in ipairs(list) do
        local ok, r = pcall(ArtStepOne, ch, Ar, verbose)
        r = ok and r or "error"
        cnt[r] = (cnt[r] or 0) + 1
    end
    return cnt
end

RegisterConsoleCommandHandler("artstep", function(FullCommand, Parameters, Ar)
    local list = OwnList()
    local who = table.concat(Parameters, "")
    if who ~= "" then
        local ch = FindChar(list, who)
        if not ch then Out(Ar, "artstep: no own character matches '" .. who .. "'") return true end
        list = { ch }
    end
    local c = ArtStepAll(Ar, list, true)
    Out(Ar, string.format("artstep: stepped %d, waiting for meditation %d, at max %d, no table %d, errors %d",
        c.ok or 0, c.ready or 0, c.max or 0, c.notable or 0, (c.error or 0) + (c.noart or 0) + (c.nocomp or 0)))
    return true
end)

local ArtAuto = false
local ArtBusy = false
LoopAsync(10000, function()
    if ArtAuto and not ArtBusy then
        ArtBusy = true
        ExecuteInGameThread(function() pcall(function() ArtStepAll(nil, OwnList(), false) end) ArtBusy = false end)
    end
    return false
end)

RegisterConsoleCommandHandler("artauto", function(FullCommand, Parameters, Ar)
    local a = string.lower(Parameters[1] or "")
    ArtAuto = (a ~= "off")
    Out(Ar, ArtAuto and "artauto ON: every 10 s each own character gets (threshold - 1); level up happens while meditating"
                     or "artauto OFF")
    return true
end)

---------------------------------------------------------------------------
-- artdiag <#n | name>   diagnostics for artstep: where the level table lookup stops
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("artdiag", function(FullCommand, Parameters, Ar)
    local function out(m) Log(m) pcall(function() Ar:Log(m) end) end
    local ch = FindChar(OwnList(), table.concat(Parameters, ""))
    if not ch then out("artdiag: no character") return true end
    local comp = ch.GrowUpComponent
    local carried = comp.CarryingInternalStrength:ToString()
    out("artdiag " .. (CharLabel(ch):match("^[^/]+") or "?") .. " carried=" .. carried)
    local nInfos, found = 0, nil
    local ok, err = pcall(function()
        comp.MartialArtsBookDataInfos:ForEach(function(k, v)
            nInfos = nInfos + 1
            local id = "?"
            pcall(function() id = k:get():ToString() end)
            if id == carried then found = v:get() end
        end)
    end)
    out(string.format("  BookDataInfos: ok=%s err=%s entries=%d found=%s", tostring(ok), tostring(err), nInfos, tostring(found ~= nil)))
    if not found then
        local dtn = "nil"
        found = BookConfigRow(carried)
        pcall(function() dtn = BookDT:GetFullName() end)
        out("  config table (42)=" .. tostring(dtn) .. " row found=" .. tostring(found ~= nil))
        if not found then return true end
    end
    local h = nil
    ok, err = pcall(function() h = found.LevelConfig end)
    out("  LevelConfig: ok=" .. tostring(ok) .. " err=" .. tostring(err))
    local dt, row = nil, nil
    pcall(function() dt = h.DataTable end)
    pcall(function() row = h.RowName:ToString() end)
    local dtname = "nil"
    pcall(function() dtname = dt:GetFullName() end)
    out("  DataTable=" .. tostring(dtname) .. " RowName=" .. tostring(row))
    if not dt then
        dt = StaticFindObject("/Game/Configs/MartialArts/DT_MartialArtsLevelConfig.DT_MartialArtsLevelConfig")
        pcall(function() dtname = dt:GetFullName() end)
        out("  fallback DataTable=" .. tostring(dtname))
    end
    local rows, hit = 0, false
    ok, err = pcall(function()
        dt:ForEachRow(function(name, data)
            rows = rows + 1
            local n = name
            if type(n) ~= "string" then pcall(function() n = name:ToString() end) end
            if rows <= 3 then out("  row: " .. tostring(n) .. " (" .. type(name) .. ")") end
            if n == row then
                hit = true
                local vals = {}
                local okA, errA = pcall(function()
                    local arr = data.Experience
                    for i = 1, math.min(arr:GetArrayNum(), 45) do vals[#vals + 1] = tostring(arr[i]) end
                end)
                out("  Experience ok=" .. tostring(okA) .. " err=" .. tostring(errA) .. " : " .. table.concat(vals, " "))
            end
        end)
    end)
    out(string.format("  ForEachRow ok=%s err=%s rows=%d hit=%s", tostring(ok), tostring(err), rows, tostring(hit)))
    return true
end)
