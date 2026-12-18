-- BooksMod: martial art / skill books by type and tier, console only (open the game console with ~)
--   books <type> <tiers...> [n=1]       send every book of that type and tiers to the post
--   booksdel <type> <tiers...> <n>      remove n copies of each of those books from the sect
--   booksdel <book ID> <n>              remove n copies of one book
--     type:  internal | moves | passive | light | skill | all
--     tiers: s a b c (one or several)
--   examples:  books internal s           books moves s a b c 1
--              books passive a b c        books light a b c
--              books skill b              booksdel moves c 1
--   old form still works:  books S [n] [internal|moves]
-- Books arrive at the post (or your own trading area, if you have one).
-- More than one copy of a book is useless. Uses SectResources\item_catalog.txt.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

local CATALOG_PATHS = {
    "ue4ss\\Mods\\SectResources\\item_catalog.txt",
    "Mods\\SectResources\\item_catalog.txt",
}

local KINDS = { internal = true, moves = true, passive = true, light = true, skill = true, all = true }

local function KindOf(id)
    if id:find("_Internal$") then return "internal" end
    if id:find("_Moves$") then return "moves" end
    if id:find("_Passive$") then return "passive" end
    if id:find("_Light$") then return "light" end
    return "skill"
end

-- tiers: set like { S = true, A = true }; kind: one of KINDS
local function LoadBooks(tiers, kind)
    for _, p in ipairs(CATALOG_PATHS) do
        local f = io.open(p, "r")
        if f then
            local list = {}
            for line in f:lines() do
                local id, typ = line:match("^([^\t]+)\t(%d+)\t")
                if id and typ == "6" then
                    local t = id:match("^([SABC])_")
                    if t and tiers[t] and (kind == "all" or KindOf(id) == kind) then
                        list[#list + 1] = id
                    end
                end
            end
            f:close()
            return list
        end
    end
    return nil
end

-- parse "<type> <tiers...> [n]" or the old "<tier> [n] [internal|moves]"
local function Parse(Parameters)
    local p = {}
    for _, v in ipairs(Parameters) do p[#p + 1] = string.lower(v) end
    local tiers, kind, count = {}, nil, nil
    if p[1] and KINDS[p[1]] then
        kind = p[1]
        for i = 2, #p do
            local v = p[i]:gsub("^#", "")
            if tonumber(v) then count = tonumber(v)
            elseif v:match("^[sabc]$") then tiers[string.upper(v)] = true end
        end
    elseif p[1] and p[1]:match("^[sabc]$") then
        tiers[string.upper(p[1])] = true
        count = tonumber(p[2] or "")
        kind = (p[3] and KINDS[p[3]]) and p[3] or "all"
    else
        return nil
    end
    if next(tiers) == nil then return nil end
    local names = {}
    for _, t in ipairs({ "S", "A", "B", "C" }) do if tiers[t] then names[#names + 1] = t end end
    return tiers, kind, count, table.concat(names, "")
end

RegisterConsoleCommandHandler("books", function(FullCommand, Parameters, Ar)
    local tiers, kind, count, label = Parse(Parameters)
    if not tiers then
        Out(Ar, "usage: books <internal|moves|passive|light|skill|all> <s a b c> [count=1]   e.g. books internal s")
        return true
    end
    count = count or 1
    if count < 1 then count = 1 elseif count > 99 then count = 99 end

    local ids = LoadBooks(tiers, kind)
    if not ids then Out(Ar, "item_catalog.txt not found (SectResources)") return true end
    if #ids == 0 then Out(Ar, "no " .. kind .. " books for tier " .. label) return true end

    local wd = FindFirstOf("WorldDirector")
    if not wd or not wd:IsValid() then Out(Ar, "WorldDirector not found - load a save first") return true end

    local okN, failed = 0, 0
    for _, id in ipairs(ids) do
        local ok = pcall(function()
            wd:AddItemBySimpleData({ ID = FName(id), Type = 6, Num = count, bRandomAttribute = false })
        end)
        if ok then okN = okN + 1 else failed = failed + 1 end
    end
    Out(Ar, string.format("books %s %s x%d: %d kinds sent to the post, %d errors", kind, label, count, okN, failed))
    return true
end)

---------------------------------------------------------------------------
-- booksdel
---------------------------------------------------------------------------
local function PlayerInventory()
    for _, m in ipairs(FindAllOf("InventoryManagerComponent") or {}) do
        local ok, full = pcall(function() return m:IsValid() and m:GetFullName() end)
        if ok and full and string.find(full, "PlayerController", 1, true) then return m end
    end
    return nil
end

local function Total(inv, id)
    local n = nil
    pcall(function() n = inv:GetItemTotalNum(FName(id)) end)
    return n
end

RegisterConsoleCommandHandler("booksdel", function(FullCommand, Parameters, Ar)
    local usage = "usage: booksdel <internal|moves|passive|light|skill|all> <s a b c> <count>  |  booksdel <book ID> <count>"
    local ids, label
    local tiers, kind, count, tl = Parse(Parameters)
    if tiers then
        ids = LoadBooks(tiers, kind)
        if not ids then Out(Ar, "item_catalog.txt not found (SectResources)") return true end
        label = kind .. " " .. tl
    elseif Parameters[1] then
        ids, label = { Parameters[1] }, Parameters[1]
        count = tonumber(Parameters[2] or "")
    end
    if not ids or not count or count < 1 then Out(Ar, usage) return true end

    local inv = PlayerInventory()
    if not inv then Out(Ar, "sect inventory not found - load a save first") return true end

    local okN, failed, removed = 0, 0, 0
    for _, id in ipairs(ids) do
        local before = Total(inv, id) or 0
        if before > 0 then
            local n = math.min(count, before)
            local ok = pcall(function() inv:RemoveInventoryItemInstance(FName(id), n) end)
            local after = Total(inv, id) or before
            if ok then okN = okN + 1 else failed = failed + 1 end
            removed = removed + (before - after)
            if #ids <= 5 then Out(Ar, string.format("  %s: %d -> %d", id, before, after)) end
        end
    end
    Out(Ar, string.format("booksdel %s: %d books removed from %d kinds, %d errors", label, removed, okN, failed))
    return true
end)
