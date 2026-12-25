-- CoinMod: copper coins of YOUR places on the world map (sect, owned towns)
-- Console only (open the game console with ~):
--   coin               list your places and their copper coins
--   coin <n>           add n coins to every one of your places (negative takes away)
--   coin set <n>       set every one of your places to exactly n

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

local function PlayerPlaces()
    local list = {}
    for _, wp in ipairs(FindAllOf("WorldPlace") or {}) do
        pcall(function()
            if wp:IsValid() and wp.bPlayerPlace then list[#list + 1] = wp end
        end)
    end
    return list
end

local function PlaceName(wp)
    local n = "?"
    pcall(function() n = wp.WorldPlaceID:ToString() end)
    return n
end

RegisterConsoleCommandHandler("coin", function(FullCommand, Parameters, Ar)
    local a1 = string.lower(Parameters[1] or "")
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "coin: none of your places found (world map not open yet?)") return true end

    local setTo, delta = nil, nil
    if a1 == "set" then
        setTo = tonumber(Parameters[2] or "")
        if not setTo then Out(Ar, "usage: coin set <n>") return true end
        setTo = math.max(0, math.floor(setTo))
    elseif a1 ~= "" then
        delta = tonumber(a1)
        if not delta then Out(Ar, "usage: coin | coin <n> | coin set <n>") return true end
        delta = math.floor(delta)
    end

    for _, wp in ipairs(places) do
        local ok, err = pcall(function()
            local cur = wp.Coin or 0
            if setTo or delta then
                local new = setTo or math.max(0, cur + delta)
                wp.Coin = new
                Out(Ar, string.format("  %s: %d -> %d", PlaceName(wp), cur, wp.Coin))
            else
                Out(Ar, string.format("  %s: %d", PlaceName(wp), cur))
            end
        end)
        if not ok then Out(Ar, "  " .. PlaceName(wp) .. ": ERROR " .. tostring(err)) end
    end
    Out(Ar, "coin: " .. #places .. " places")
    return true
end)

---------------------------------------------------------------------------
-- personal money of your own characters (CharacterCoin)
--   pcoin              list your characters with their personal money
--   pcoin <n>          add n to every own character (negative takes away)
--   pcoin set <n>      set every own character to exactly n
---------------------------------------------------------------------------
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

RegisterConsoleCommandHandler("pcoin", function(FullCommand, Parameters, Ar)
    -- personal money is the float TravelerMoney on the character (CharacterCoin shown for comparison)
    local a1 = string.lower(Parameters[1] or "")
    local setTo, delta = nil, nil
    if a1 == "set" then
        setTo = tonumber(Parameters[2] or "")
        if not setTo then Out(Ar, "usage: pcoin set <n>") return true end
        setTo = math.max(0, setTo)
    elseif a1 ~= "" then
        delta = tonumber(a1)
        if not delta then Out(Ar, "usage: pcoin | pcoin <n> | pcoin set <n>") return true end
    end
    local count = 0
    for _, ch in ipairs(FindAllOf("BP_EastRimWorldCharacter_Human_C") or {}) do
        pcall(function()
            if not ch:IsValid() or not ch:IsPlayerTeam() then return end
            count = count + 1
            local cur = ch.TravelerMoney or 0
            local cc = 0
            pcall(function() cc = ch.CharacterCoin or 0 end)
            if setTo or delta then
                local new = setTo or math.max(0, cur + delta)
                ch.TravelerMoney = new
                if count <= 30 then Out(Ar, string.format("  %s: %.0f -> %.0f", CharName(ch), cur, ch.TravelerMoney)) end
            elseif count <= 30 then
                Out(Ar, string.format("  %s: money %.0f (coin %d)", CharName(ch), cur, cc))
            end
        end)
    end
    Out(Ar, "pcoin: " .. count .. " own characters")
    return true
end)

---------------------------------------------------------------------------
-- sect (force) copper money: WorldDirector.PlayerWorldForce.ForceMoney
--   fcoin            show it (plus the game's own GetPlayerCoin for comparison)
--   fcoin <n>        add n (negative takes away)
--   fcoin set <n>    set exactly n
---------------------------------------------------------------------------
local function PlayerForce()
    local f = nil
    pcall(function()
        local wd = FindFirstOf("WorldDirector")
        f = wd.PlayerWorldForce
        if not f:IsValid() then f = nil end
    end)
    return f
end

local function PlayerCoinUI()
    local n = nil
    pcall(function()
        local wd = FindFirstOf("WorldDirector")
        local wm = wd.WorldMapManage
        if not wm or not wm:IsValid() then wm = FindFirstOf("WorldMapManage") end
        n = wm:GetPlayerCoin()
    end)
    return n
end

RegisterConsoleCommandHandler("fcoin", function(FullCommand, Parameters, Ar)
    local f = PlayerForce()
    if not f then Out(Ar, "fcoin: player force not found (world map not open yet?)") return true end
    local cur = f.ForceMoney or 0
    local a1 = string.lower(Parameters[1] or "")
    if a1 == "" then
        Out(Ar, string.format("fcoin: ForceMoney %.0f, GetPlayerCoin %s", cur, tostring(PlayerCoinUI())))
        return true
    end
    local new
    if a1 == "set" then
        new = tonumber(Parameters[2] or "")
        if not new then Out(Ar, "usage: fcoin set <n>") return true end
    else
        local d = tonumber(a1)
        if not d then Out(Ar, "usage: fcoin | fcoin <n> | fcoin set <n>") return true end
        new = cur + d
    end
    if new < 0 then new = 0 end
    f.ForceMoney = new
    Out(Ar, string.format("fcoin: ForceMoney %.0f -> %.0f, GetPlayerCoin %s", cur, f.ForceMoney, tostring(PlayerCoinUI())))
    return true
end)

---------------------------------------------------------------------------
-- slots            show building slots (Construction x/y) of your places
-- slots <n>        set the max building slots of all your places to n (only raises)
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("slots", function(FullCommand, Parameters, Ar)
    local n = tonumber(Parameters[1] or "")
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "slots: none of your places found") return true end
    for _, wp in ipairs(places) do
        pcall(function()
            local cur = wp.TotalCanBuildNum or 0
            local used = 0
            pcall(function() used = wp.WorldPlaceBuilds:GetArrayNum() end)
            if n and n > cur then
                wp.TotalCanBuildNum = math.floor(n)
                Out(Ar, string.format("  %s: slots %d -> %d (built %d)", PlaceName(wp), cur, wp.TotalCanBuildNum, used))
            else
                Out(Ar, string.format("  %s: slots %d (built %d)", PlaceName(wp), cur, used))
            end
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- prosper            show Prosperity / Population / city level of your places
-- prosper <n>        add n Prosperity to every one of your places (through the game's own
--                    PlaceProsperityChange, so the city levels up the normal way when it reaches the bar)
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("prosper", function(FullCommand, Parameters, Ar)
    local n = tonumber(Parameters[1] or "")
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "prosper: none of your places found") return true end
    for _, wp in ipairs(places) do
        pcall(function()
            local before = wp.Prosperity or 0
            if n then
                local ok = pcall(function() wp:PlaceProsperityChange(n) end)
                if not ok then wp.Prosperity = before + n end
            end
            Out(Ar, string.format("  %s: level %s, prosperity %.0f -> %.0f, population %s",
                PlaceName(wp), tostring(wp.PlaceLevel), before, wp.Prosperity or 0, tostring(wp.Population)))
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- cityup           ask the game whether each of your places can level up and why not;
--                  if it can (Satisfy), level it up through the game's own UpgradePlaceLevel
---------------------------------------------------------------------------
local UPGRADE_REASON = { [0] = "OK", [1] = "not enough Prosperity", [2] = "max level",
    [3] = "not enough resources", [4] = "not enough GrowScore", [5] = "not enough Copper" }

RegisterConsoleCommandHandler("cityup", function(FullCommand, Parameters, Ar)
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "cityup: none of your places found") return true end
    for _, wp in ipairs(places) do
        pcall(function()
            local before = wp.PlaceLevel
            local r = nil
            pcall(function() r = wp:CheckUpgradePlaceLevel() end)
            local reason = UPGRADE_REASON[tonumber(r) or -1] or tostring(r)
            if tonumber(r) == 0 then
                pcall(function() wp:UpgradePlaceLevel() end)
            end
            Out(Ar, string.format("  %s: level %s -> %s, check: %s", PlaceName(wp), tostring(before), tostring(wp.PlaceLevel), reason))
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- rep              show sect reputation (PlayerWorldForce.TotalReputation)
-- rep <n>          add n reputation through the game's own AddForceReputation
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("rep", function(FullCommand, Parameters, Ar)
    local f = PlayerForce()
    if not f then Out(Ar, "rep: player force not found") return true end
    local before = f.TotalReputation or 0
    local n = tonumber(Parameters[1] or "")
    if n then
        local ok = pcall(function() f:AddForceReputation(n) end)
        if not ok or (f.TotalReputation or 0) == before then f.TotalReputation = before + n end
    end
    Out(Ar, string.format("rep: %.0f -> %.0f", before, f.TotalReputation or 0))
    return true
end)

---------------------------------------------------------------------------
-- popul            show Population / max population of your places
-- popul <n>        add n Population to every one of your places (through the game's own
--                  PlacePopulationChange; set: popul set <n> puts the exact value)
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("popul", function(FullCommand, Parameters, Ar)
    local set = Parameters[1] == "set"
    local n = tonumber(Parameters[set and 2 or 1] or "")
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "popul: none of your places found") return true end
    for _, wp in ipairs(places) do
        pcall(function()
            local before = wp.Population or 0
            local max = "?"
            pcall(function() max = tostring(wp.WorldPlaceInfo.MaxPopulation) end)
            if n then
                local delta = set and (n - before) or n
                local ok = pcall(function() wp:PlacePopulationChange(delta) end)
                if not ok then wp.Population = before + delta end
            end
            Out(Ar, string.format("  %s: population %d -> %d (max %s)",
                PlaceName(wp), before, wp.Population or 0, max))
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- order            show Security (order, 0..100) of your places
-- order <n>        add n Security to every one of your places (game's own AddOrder)
-- order set <n>    put the exact value (max 100); a running riot is cleared when security is 50+ (flag only, no rebellion)
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("order", function(FullCommand, Parameters, Ar)
    local set = Parameters[1] == "set"
    local n = tonumber(Parameters[set and 2 or 1] or "")
    local places = PlayerPlaces()
    if #places == 0 then Out(Ar, "order: none of your places found") return true end
    for _, wp in ipairs(places) do
        pcall(function()
            local before = wp.Order or 0
            if n then
                local target = set and n or (before + n)
                if target > 100 then target = 100 end
                if target < 0 then target = 0 end
                local ok = pcall(function() wp:AddOrder(target - before) end)
                if not ok then wp.Order = target end
            end
            -- a riot keeps going on its own timer even at 100 security: end it when raising security
            local riot = ""
            local inRiot = false
            pcall(function() inRiot = wp:IsInRiot() end)
            if inRiot then
                if n and (wp.Order or 0) >= 50 then
                    -- do NOT call the game's EndRiot: when a riot ends that way the town rebels
                    -- and goes neutral; just clear the riot flag so it never reaches its end
                    local ok = pcall(function() wp.RiotState.bInRiot = false end)
                    local still = true
                    pcall(function() still = wp:IsInRiot() end)
                    riot = (ok and not still) and ", riot cleared" or ", riot (could not clear)"
                else
                    riot = ", riot"
                end
            end
            Out(Ar, string.format("  %s: security %.0f -> %.0f%s", PlaceName(wp), before, wp.Order or 0, riot))
        end)
    end
    return true
end)

---------------------------------------------------------------------------
-- members          show the disciple limit of your sect (ForceMaxCharacterNum) and the
--                  battle limit (MaxBattleDiscipleNum)
-- members <n>      raise the disciple limit to n (only raises). Changes the copy the sect
--                  uses now and the level table, so it survives a level up; after loading
--                  a save enter it again.
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("members", function(FullCommand, Parameters, Ar)
    local n = tonumber(Parameters[1] or "")
    local wd = FindFirstOf("WorldDirector")
    if not wd or not wd:IsValid() then Out(Ar, "members: WorldDirector not found - load a save") return true end
    local ok, err = pcall(function()
        local info = wd.PlayerWorldForce.ForceLevelInfo
        local cur = info.ForceMaxCharacterNum or 0
        local battle = info.MaxBattleDiscipleNum or 0
        if n and n > cur then
            info.ForceMaxCharacterNum = math.floor(n)
            Out(Ar, string.format("members: limit %d -> %d (battle %d)", cur, info.ForceMaxCharacterNum, battle))
        else
            Out(Ar, string.format("members: limit %d (battle %d)", cur, battle))
        end
    end)
    if not ok then Out(Ar, "members: " .. tostring(err)) return true end
    if n then
        -- the level table, so the next level up / recalculation does not bring the old number back
        local rows = 0
        for _, t in ipairs(FindAllOf("DataTable") or {}) do
            local okn, full = pcall(function() return t:GetFullName() end)
            if okn and full and string.find(full, "ForceLevel", 1, true) then
                pcall(function()
                    t:ForEachRow(function(name, data)
                        pcall(function()
                            if (data.ForceMaxCharacterNum or 0) < n then
                                data.ForceMaxCharacterNum = math.floor(n)
                                rows = rows + 1
                            end
                        end)
                    end)
                end)
            end
        end
        Out(Ar, "members: level table rows raised: " .. rows)
    end
    return true
end)
