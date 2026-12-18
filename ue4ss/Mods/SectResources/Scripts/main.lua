-- SectResources v8: console commands only (open the game console with ~)
--   items                          list all items in the sect with total counts
--   give <ID|part of name> [n=20] [disciple]
--                                  everything arrives at the post (or your own trading
--                                  area, if you have one); with a disciple name
--                                  resources go to that disciple's backpack instead
-- Output goes to the console only, nothing is written to UE4SS.log.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

---------------------------------------------------------------------------
-- items
---------------------------------------------------------------------------
local function NameOf(inst)
    local ok, name = pcall(function()
        return inst:GetInventoryGeneralData().ItemName:ToString()
    end)
    if ok and name then return name end
    return nil
end

RegisterConsoleCommandHandler("items", function(FullCommand, Parameters, Ar)
    local totals = {}
    for _, inst in ipairs(FindAllOf("InventoryItemInstance") or {}) do
        pcall(function()
            if inst:IsValid() then
                local name = NameOf(inst)
                if name then totals[name] = (totals[name] or 0) + (inst.ItemCount or 0) end
            end
        end)
    end
    local names = {}
    for n in pairs(totals) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do Out(Ar, n .. " = " .. totals[n]) end
    Out(Ar, "items: " .. #names)
    return true
end)

---------------------------------------------------------------------------
-- give
---------------------------------------------------------------------------
local CATALOG_PATHS = {
    "ue4ss\\Mods\\SectResources\\item_catalog.txt",
    "Mods\\SectResources\\item_catalog.txt",
    "item_catalog.txt",
}
local Catalog = nil   -- array of { id, type, name }

local function EnsureCatalog()
    if Catalog and #Catalog > 0 then return true end
    for _, p in ipairs(CATALOG_PATHS) do
        local f = io.open(p, "r")
        if f then
            local list = {}
            for line in f:lines() do
                local id, typ, name = line:match("^([^\t]+)\t(%d+)\t([^\t]*)")
                if id then list[#list + 1] = { id = id, type = tonumber(typ), name = name } end
            end
            f:close()
            if #list > 0 then Catalog = list return true end
        end
    end
    return false
end

local function PlayerInventory()
    local all = FindAllOf("InventoryManagerComponent") or {}
    for _, m in ipairs(all) do
        local ok, full = pcall(function() return m:IsValid() and m:GetFullName() end)
        if ok and full and string.find(full, "PlayerController", 1, true) then return m end
    end
    return nil
end

local GameFullNameFn = nil
local function CharName(ch)
    local n = ""
    pcall(function()
        if not GameFullNameFn or not GameFullNameFn:IsValid() then
            GameFullNameFn = StaticFindObject("/Script/EastRimWorld.EastRimWorldCharacter:GetFullName")
        end
        n = GameFullNameFn(ch):ToString()
    end)
    return n or ""
end

local function PickCarrier(who)
    local list = {}
    for _, ch in ipairs(FindAllOf("BP_EastRimWorldCharacter_Human_C") or {}) do
        local ok, own = pcall(function() return ch:IsValid() and ch:IsPlayerTeam() end)
        if ok and own then list[#list + 1] = ch end
    end
    if who and who ~= "" then
        local w = string.lower(who)
        for _, ch in ipairs(list) do
            if string.find(string.lower(CharName(ch)), w, 1, true) then return ch end
        end
    end
    return list[1]
end

local function Total(inv, id)
    local n = nil
    if inv then pcall(function() n = inv:GetItemTotalNum(FName(id)) end) end
    return n
end

local function Give(Ar, items, count, who)
    local inv = PlayerInventory()
    local carrier, wd = nil, nil
    local okN, failed = 0, 0
    for _, it in ipairs(items) do
        -- resources go to a backpack only when a disciple was named
        local bag = (it.type or 1) == 1 and who ~= nil and who ~= ""
        if bag and not carrier then
            carrier = PickCarrier(who)
            if not carrier then Out(Ar, "no own character found - load a save first") return end
        end
        if not bag and not wd then
            wd = FindFirstOf("WorldDirector")
            if not wd or not wd:IsValid() then Out(Ar, "WorldDirector not found") return end
        end
        local before = Total(inv, it.id)
        local ok, err = pcall(function()
            if bag then
                carrier:AddItemToBackpackByID(FName(it.id), count, true)
            else
                wd:AddItemBySimpleData({ ID = FName(it.id), Type = it.type or 1, Num = count, bRandomAttribute = false })
            end
        end)
        if ok then okN = okN + 1 else failed = failed + 1 end
        if #items <= 10 then
            if not ok then
                Out(Ar, string.format("  %s (%s): ERROR %s", it.name, it.id, tostring(err)))
            elseif bag then
                Out(Ar, string.format("  %s (%s): sect total %s -> %s", it.name, it.id,
                    tostring(before), tostring(Total(inv, it.id))))
            else
                Out(Ar, string.format("  %s (%s): sent to the post", it.name, it.id))
            end
        end
    end
    Out(Ar, string.format("give: %d ok, %d errors", okN, failed))
end

RegisterConsoleCommandHandler("give", function(FullCommand, Parameters, Ar)
    if #Parameters < 1 then
        Out(Ar, "usage: give <ID or part of name> [count] [disciple]   e.g. give 10106 20")
        return true
    end
    if not EnsureCatalog() then Out(Ar, "item_catalog.txt not found") return true end
    local needle = string.lower(Parameters[1])
    local count = tonumber(Parameters[2] or "") or 20
    local pick = {}
    for _, it in ipairs(Catalog) do
        if it.id == Parameters[1] then pick = { it } break end
        if string.find(string.lower(it.id), needle, 1, true)
            or string.find(string.lower(it.name), needle, 1, true) then
            pick[#pick + 1] = it
        end
    end
    if #pick == 0 then pick = { { id = Parameters[1], type = 1, name = "?" } } end
    if #pick > 20 then Out(Ar, #pick .. " items match '" .. needle .. "', be more specific") return true end
    Give(Ar, pick, count, Parameters[3])
    return true
end)
