-- BooksMod: martial art books by tier, console only (open the game console with ~)
--   books <S|A|B|C> [n=30] [internal|moves]
--        send every book of that tier (n copies each) to the post
--        e.g.  books S            all 66 S-tier books, 30 each
--              books S 5 internal only S-tier internal techniques, 5 each
-- Needs SectResources\item_catalog.txt (ships with the repository).

local function Out(Ar, msg)
    if Ar then pcall(function() Ar:Log(msg) end) end
end

local CATALOG_PATHS = {
    "ue4ss\\Mods\\SectResources\\item_catalog.txt",
    "Mods\\SectResources\\item_catalog.txt",
}

local function LoadBooks(tier, kind)
    for _, p in ipairs(CATALOG_PATHS) do
        local f = io.open(p, "r")
        if f then
            local list = {}
            for line in f:lines() do
                local id, typ = line:match("^([^\t]+)\t(%d+)\t")
                if id and typ == "6" and id:sub(1, 2) == tier .. "_" then
                    if not kind or string.find(string.lower(id), "_" .. kind, 1, true) then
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

RegisterConsoleCommandHandler("books", function(FullCommand, Parameters, Ar)
    local tier = string.upper(Parameters[1] or "")
    if not tier:match("^[SABC]$") then
        Out(Ar, "usage: books <S|A|B|C> [count=30] [internal|moves]")
        return true
    end
    local count = tonumber(Parameters[2] or "") or 30
    if count < 1 then count = 1 elseif count > 99 then count = 99 end
    local kind = Parameters[3] and string.lower(Parameters[3]) or nil
    if kind and kind ~= "internal" and kind ~= "moves" then kind = nil end

    local ids = LoadBooks(tier, kind)
    if not ids then Out(Ar, "item_catalog.txt not found (SectResources)") return true end
    if #ids == 0 then Out(Ar, "no books found for tier " .. tier) return true end

    local wd = FindFirstOf("WorldDirector")
    if not wd or not wd:IsValid() then Out(Ar, "WorldDirector not found - load a save first") return true end

    local okN, failed = 0, 0
    for _, id in ipairs(ids) do
        local ok = pcall(function()
            wd:AddItemBySimpleData({ ID = FName(id), Type = 6, Num = count, bRandomAttribute = false })
        end)
        if ok then okN = okN + 1 else failed = failed + 1 end
    end
    Out(Ar, string.format("books %s x%d: %d kinds sent to the post, %d errors", tier, count, okN, failed))
    return true
end)
