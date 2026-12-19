-- InfiniteRes: resources are not used up, console only (open the game console with ~)
--   infres on       remember how much of every resource the sect has now and keep it
--                   (checked every 5 s; what was spent is put back)
--   infres off      stop
--   infres status   show what is being kept and how much was put back
-- Only resources (type 1 in SectResources\item_catalog.txt) are kept.
-- Spent amounts go back into an existing stack of the sect; if the whole stack is
-- gone, the missing amount is sent to the post (or your own trading area).
--   infres freeze on | off   (experimental) block resource spending right inside the game's
--                   own functions, so nothing leaves the storage and nothing is mailed;
--                   'infres status' shows how many spendings were seen / blocked
-- New resources and bigger amounts (gathered, crafted, 'give') are picked up
-- automatically: the kept amount only goes up, never down.

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

local CATALOG_PATHS = {
    "ue4ss\\Mods\\SectResources\\item_catalog.txt",
    "Mods\\SectResources\\item_catalog.txt",
}

local Resources = nil -- set of resource IDs
local function LoadResources()
    if Resources then return true end
    for _, p in ipairs(CATALOG_PATHS) do
        local f = io.open(p, "r")
        if f then
            Resources = {}
            for line in f:lines() do
                local id, typ = line:match("^([^\t]+)\t(%d+)\t")
                if id and typ == "1" then Resources[id] = true end
            end
            f:close()
            return true
        end
    end
    return false
end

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

local Keep = nil          -- [id] = amount to keep
local KeepCount = 0
local Restored = 0
local Mailed = 0
local On, Busy = false, false
local BadInst = {}        -- instances whose change does not count for the sect
local Pending = {}        -- [id] = amount sent to the post and not yet counted
local LastTotal = {}      -- [id] = sect total at the previous check

local function Snapshot(inv)
    Keep, KeepCount, BadInst, Pending, LastTotal = {}, 0, {}, {}, {}
    for id in pairs(Resources) do
        local n = Total(inv, id)
        if n and n > 0 then Keep[id] = n KeepCount = KeepCount + 1 end
    end
end

local function Tick()
    local inv = PlayerInventory()
    if not inv or not Keep then return end
    local need = {}
    local any = false
    -- pick up new resources and raised amounts
    for id in pairs(Resources) do
        local cur = Total(inv, id)
        if cur and cur > 0 then
            if not Keep[id] then KeepCount = KeepCount + 1 end
            if cur > (Keep[id] or 0) then Keep[id] = cur end
        end
    end
    for id, want in pairs(Keep) do
        local cur = Total(inv, id)
        if cur then
            -- what arrived from the post since the last check is no longer pending
            local last = LastTotal[id]
            if Pending[id] and last and cur > last then
                Pending[id] = Pending[id] - (cur - last)
                if Pending[id] <= 0 then Pending[id] = nil end
            end
            LastTotal[id] = cur
            local miss = want - cur - (Pending[id] or 0)
            if miss > 0 then need[id] = miss any = true end
        end
    end
    if not any then return end

    -- put it back into an existing stack of the sect
    for _, inst in ipairs(FindAllOf("InventoryItemInstance") or {}) do
        if not next(need) then break end
        pcall(function()
            if not inst:IsValid() then return end
            local id = inst.ItemId:ToString()
            local miss = need[id]
            if not miss then return end
            local key = inst:GetFullName()
            if BadInst[key] then return end
            local cnt = inst.ItemCount
            if not cnt or cnt <= 0 then return end
            local before = Total(inv, id) or 0
            pcall(function() inst:ChangeItemCount(miss, inst.ResidueItemShelfLife or 0) end)
            local after = Total(inv, id) or before
            if after > before then
                Restored = Restored + (after - before)
                LastTotal[id] = after
                local left = Keep[id] - after - (Pending[id] or 0)
                if left > 0 then need[id] = left else need[id] = nil end
            else
                if (inst.ItemCount or cnt) ~= cnt then inst.ItemCount = cnt end -- undo
                BadInst[key] = true
            end
        end)
    end

    -- whole stack gone: send the rest to the post
    if next(need) then
        local wd = FindFirstOf("WorldDirector")
        if wd and wd:IsValid() then
            for id, miss in pairs(need) do
                pcall(function()
                    wd:AddItemBySimpleData({ ID = FName(id), Type = 1, Num = miss, bRandomAttribute = false })
                    Mailed = Mailed + miss
                    Pending[id] = (Pending[id] or 0) + miss
                end)
            end
        end
    end
end


---------------------------------------------------------------------------
-- freeze: block spending in the game's own functions
---------------------------------------------------------------------------
local Freeze = false
local Hooked = false
local Seen = {}       -- [function] = calls seen with a decrease
local Blocked = {}    -- [function] = decreases blocked

local function IsRes(id)
    return Resources and id and Resources[id] == true
end

local function Count(t, k) t[k] = (t[k] or 0) + 1 end

local function InstallHooks(Ar)
    if Hooked then return end
    local ok1 = pcall(function()
        RegisterHook("/Script/EastRimWorld.InventoryItemInstance:ChangeItemCount", function(self, num, shelf)
            pcall(function()
                local n = num:get()
                if n < 0 then
                    local id = self:get().ItemId:ToString()
                    if IsRes(id) then
                        Count(Seen, "ChangeItemCount")
                        if Freeze then num:set(0) Count(Blocked, "ChangeItemCount") end
                    end
                end
            end)
        end)
    end)
    local ok2 = pcall(function()
        RegisterHook("/Script/EastRimWorld.InventoryManagerComponent:RemoveInventoryItemInstance", function(self, id, cnt)
            pcall(function()
                local name = id:get():ToString()
                if IsRes(name) and cnt:get() > 0 then
                    Count(Seen, "RemoveInventoryItemInstance")
                    if Freeze then cnt:set(0) Count(Blocked, "RemoveInventoryItemInstance") end
                end
            end)
        end)
    end)
    local ok3 = pcall(function()
        RegisterHook("/Script/EastRimWorld.InventoryManagerComponent:ConsumeInventoryItemInstance", function(self, items, enough)
            pcall(function() Count(Seen, "ConsumeInventoryItemInstance") end)
        end)
    end)
    Hooked = true
    Out(Ar, string.format("infres hooks: ChangeItemCount %s, RemoveInventoryItemInstance %s, ConsumeInventoryItemInstance %s",
        ok1 and "ok" or "FAILED", ok2 and "ok" or "FAILED", ok3 and "ok" or "FAILED"))
end

local function HookReport()
    local bits = {}
    for _, f in ipairs({ "ChangeItemCount", "RemoveInventoryItemInstance", "ConsumeInventoryItemInstance" }) do
        bits[#bits + 1] = string.format("%s seen %d blocked %d", f, Seen[f] or 0, Blocked[f] or 0)
    end
    return table.concat(bits, "; ")
end

LoopAsync(5000, function()
    if On and not Busy then
        Busy = true
        ExecuteInGameThread(function()
            pcall(Tick)
            Busy = false
        end)
    end
    return false
end)

RegisterConsoleCommandHandler("infres", function(FullCommand, Parameters, Ar)
    local cmd = string.lower(Parameters[1] or "status")
    if cmd == "off" then
        On = false
        Out(Ar, "infres OFF")
        return true
    end
    if cmd == "freeze" then
        local arg = string.lower(Parameters[2] or "on")
        if not LoadResources() then Out(Ar, "item_catalog.txt not found (SectResources)") return true end
        InstallHooks(Ar)
        Freeze = (arg ~= "off")
        if Freeze then On = false end   -- no mailing while freezing
        Out(Ar, "infres freeze " .. (Freeze and "ON (mail refill off)" or "OFF"))
        return true
    end
    if cmd == "on" then
        if not LoadResources() then Out(Ar, "item_catalog.txt not found (SectResources)") return true end
        local inv = PlayerInventory()
        if not inv then Out(Ar, "sect inventory not found - load a save first") return true end
        Snapshot(inv)
        Restored, Mailed = 0, 0
        On = true
        Out(Ar, string.format("infres ON: keeping %d kinds of resources at their current amounts", KeepCount))
        return true
    end
    local pend = 0
    for _, v in pairs(Pending) do pend = pend + v end
    Out(Ar, string.format("infres %s: %d kinds kept, %d put back into stacks, %d sent to the post (%d still on the way)",
        On and "ON" or "OFF", KeepCount, Restored, Mailed, pend))
    if Hooked then Out(Ar, "freeze " .. (Freeze and "ON" or "OFF") .. ": " .. HookReport()) end
    return true
end)
