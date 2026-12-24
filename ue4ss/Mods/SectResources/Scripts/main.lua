-- SectResources v8: console commands only (open the game console with ~)
--   items                          list all items in the sect with total counts
--   give <ID|part of name> [n=20] [disciple]
--                                  everything arrives at the post (or your own trading
--                                  area, if you have one); with a disciple name
--                                  resources go to that disciple's backpack instead
--   itemnames                      write item_names.txt with the names the game shows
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
local function ScriptDir()
    local ok, src = pcall(function() return debug.getinfo(1, "S").source end)
    if not ok or type(src) ~= "string" then return nil end
    src = src:gsub("^@", ""):gsub("/", "\\")
    return src:match("^(.*\\)Scripts\\[^\\]+$")
end
local CATALOG_PATHS = {
    "ue4ss\\Mods\\SectResources\\item_catalog.txt",
    "Mods\\SectResources\\item_catalog.txt",
    "item_catalog.txt",
}
do local d = ScriptDir() if d then table.insert(CATALOG_PATHS, 1, d .. "item_catalog.txt") end end
local Catalog = nil   -- array of { id, type, name }
local CatalogPath = nil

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
            if #list > 0 then Catalog = list CatalogPath = p return true end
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

---------------------------------------------------------------------------
-- itemnames: ask the game for the real names of all items and write
-- item_names.txt next to item_catalog.txt (ID, type, name as shown in game)
---------------------------------------------------------------------------
RegisterConsoleCommandHandler("itemnames", function(FullCommand, Parameters, Ar)
    if not EnsureCatalog() then Out(Ar, "item_catalog.txt not found") return true end
    -- the live game mode, not the class default object
    local gm = nil
    for _, g in ipairs(FindAllOf("ERW_GameModeBase") or {}) do
        local ok, full = pcall(function() return g:IsValid() and g:GetFullName() end)
        if ok and full and not string.find(full, "Default__", 1, true) then gm = g break end
    end
    if not gm then Out(Ar, "game mode not found - load a save first") return true end
    pcall(function() Out(Ar, "game mode: " .. gm:GetFullName()) end)
    local errors = 0
    local function Name(id, typ)
        local n = nil
        local ok, err = pcall(function()
            local d = gm:GetInventoryGeneralDataByItemID(FName(id), typ)
            local t = d.ItemName
            if type(t) == "userdata" or type(t) == "table" then n = t:ToString() else n = tostring(t) end
        end)
        if not ok and errors < 5 then
            errors = errors + 1
            Out(Ar, string.format("  %s/%s: %s", id, tostring(typ), tostring(err)))
        end
        if n and n ~= "" and n ~= "nil" then return n end
        return nil
    end
    -- best source: the game's own item table DT_InventoryItem (row name = item ID)
    local dt = nil
    for _, t in ipairs(FindAllOf("DataTable") or {}) do
        local ok, full = pcall(function() return t:GetFullName() end)
        if ok and full and string.find(full, "DT_InventoryItem", 1, true) then dt = t break end
    end
    if dt then
        local rows, how = {}, "?"
        local function Text(v)
            local ok, str = pcall(function() return v:ToString() end)
            if ok and str then return str end
            return nil
        end
        local function AddRow(name, data)
            local id = (type(name) == "string") and name or Text(name) or tostring(name)
            local n, typ = nil, ""
            pcall(function() n = Text(data.ItemName) end)
            pcall(function() typ = tostring(data.GroundInventoryType) end)
            if n and n ~= "" then rows[#rows + 1] = id .. "\t" .. typ .. "\t" .. n end
        end
        local ok1 = pcall(function()
            dt:ForEachRow(function(name, data) AddRow(name, data) end)
        end)
        how = ok1 and "ForEachRow" or "none"
        Out(Ar, string.format("DT_InventoryItem: %d named rows (%s)", #rows, how))
        if Parameters[1] == "test" then
            for i = 1, math.min(5, #rows) do Out(Ar, "  " .. rows[i]) end
        elseif #rows > 0 then
            local out = (CatalogPath or "item_catalog.txt"):gsub("item_catalog%.txt$", "item_names.txt")
            local f = io.open(out, "w")
            if f then
                for _, r in ipairs(rows) do f:write(r, "\n") end
                f:close()
                Out(Ar, string.format("itemnames: %d items written to %s", #rows, out))
                return true
            end
        end
    else
        Out(Ar, "DT_InventoryItem not loaded")
    end
    -- quick test on a few known items first; stop if the call does not work at all
    local test = Name("10000", 1)
    Out(Ar, "test 10000/1 -> " .. tostring(test))
    if Parameters[1] == "test" then
        -- what does the call return, and which item tables are loaded
        pcall(function()
            local d = gm:GetInventoryGeneralDataByItemID(FName("10000"), 1)
            Out(Ar, "  return type: " .. type(d) .. " / " .. tostring(d))
            if type(d) == "table" then
                local keys = {}
                for k, v in pairs(d) do keys[#keys + 1] = tostring(k) .. "=" .. type(v) if #keys >= 12 then break end end
                Out(Ar, "  keys: " .. table.concat(keys, ", "))
            end
            local ok, t = pcall(function() return d.ItemName end)
            Out(Ar, "  ItemName: " .. tostring(ok) .. " " .. type(t) .. " " .. tostring(t))
            if ok and t then
                local ok2, str = pcall(function() return t:ToString() end)
                Out(Ar, "  ToString: " .. tostring(ok2) .. " '" .. tostring(str) .. "'")
            end
            local ok3, m = pcall(function() return d.MaxStackSize end)
            Out(Ar, "  MaxStackSize: " .. tostring(ok3) .. " " .. tostring(m))
        end)
        local shown = 0
        for _, dt in ipairs(FindAllOf("DataTable") or {}) do
            local ok, full = pcall(function() return dt:GetFullName() end)
            if ok and full and (string.find(full, "Item", 1, true) or string.find(full, "Inventory", 1, true)) then
                Out(Ar, "  table: " .. full)
                shown = shown + 1
                if shown >= 20 then break end
            end
        end
        Out(Ar, "  item tables: " .. shown)
        return true
    end
    local seen, rows = {}, {}
    local function Try(id, types)
        if seen[id] then return end
        for _, t in ipairs(types) do
            local n = Name(id, t)
            if n then
                seen[id] = true
                rows[#rows + 1] = id .. "\t" .. t .. "\t" .. n
                return
            end
        end
    end
    for _, it in ipairs(Catalog) do Try(it.id, { it.type or 1, 5, 4, 1, 6, 2, 3 }) end
    -- numeric IDs that are not in the catalog yet (items added in newer versions)
    for pre = 10, 60 do
        for k = 0, 199 do Try(tostring(pre * 1000 + k), { 1, 5, 4 }) end
    end
    for k = 1000, 1099 do Try(tostring(k), { 1 }) end
    local out = (CatalogPath or "item_catalog.txt"):gsub("item_catalog%.txt$", "item_names.txt")
    local f = io.open(out, "w")
    if not f then Out(Ar, "cannot write " .. out) return true end
    for _, r in ipairs(rows) do f:write(r, "\n") end
    f:close()
    Out(Ar, string.format("itemnames: %d items written to %s", #rows, out))
    return true
end)
