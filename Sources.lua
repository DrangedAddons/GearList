---------------------------------------------------------
--  GearList - where a listed item comes from and what it costs
--  Author: Dranged
---------------------------------------------------------
-- The export names items and nothing else, so this is put together in game:
--   Vendor costs (gold, currencies, token items): the built-in table in
--     Data/Vendors.lua (every currency's price list from Wowhead), and whatever
--     is read off a merchant window when you open one. What the game shows wins,
--     is remembered for the whole account, and covers anything the table lacks.
--   Crafted items and enchants: CraftRoute's recipes (profession, skill,
--     pattern, materials), priced with Auctionator.
--   Dungeon drops and quest rewards: DungeonJournal's loot tables.
--   Every other quest reward, and drops outside those dungeons: Questie's
--     database (which quests give the item, which creatures or objects drop it).
--   Bind on equip: Auctionator's price.
--   Reputation and profession requirements: the item's own tooltip. The game
--     colours a requirement red while you don't meet it.
-- Every source is optional. Without its addon that part just isn't shown.

local ADDON, NS = ...

---------------------------------------------------------
--  SECTION: Small helpers
---------------------------------------------------------
-- Money the way vendors show it: a number and the coin's icon, no letters.
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:1:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:1:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:1:0|t"

local function Gold(g)
    return (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. GOLD
end

-- The two biggest coins that matter: gold alone from 100, else gold and silver,
-- else silver and copper.
local function Money(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g >= 100 then return Gold(g) end
    if g > 0 then return Gold(g) .. " " .. s .. SILVER end
    if s > 0 then return s .. SILVER .. " " .. c .. COPPER end
    return c .. COPPER
end
NS.Money = Money

-- For a narrow column: whole gold from 10 gold up.
local function ShortMoney(copper)
    copper = math.floor((copper or 0) + 0.5)
    if copper < 100000 then return Money(copper) end
    return Gold(math.floor(copper / 10000 + 0.5))
end
NS.ShortMoney = ShortMoney

local function AHPrice(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemID) then return nil end
    local ok, price = pcall(api.GetAuctionPriceByItemID, ADDON, id)
    if ok and type(price) == "number" and price > 0 then return price end
end

-- What one costs to buy for a recipe or a hand-in: the cheaper of the auction
-- price and the vendor price Auctionator saw at a merchant (thread, dye, rods).
local function BuyPrice(id)
    local ah = AHPrice(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    local vendor
    if api and api.GetVendorPriceByItemID then
        local ok, p = pcall(api.GetVendorPriceByItemID, ADDON, id)
        if ok and type(p) == "number" and p > 0 then vendor = p end
    end
    if ah and vendor then return math.min(ah, vendor) end
    return ah or vendor
end

local function ItemName(id, names)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or (names and names[id]) or ("item " .. id)
end

-- "(have 12)", green when that's enough.
local function Have(have, need)
    return (" |cff%s(have %d)|r"):format(have >= need and "40ff40" or "ff6060", have)
end

---------------------------------------------------------
--  SECTION: Vendor costs, read at the merchant
---------------------------------------------------------
local function CostHave(c)
    if c.cur and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, c.cur)
        if ok and type(info) == "table" and type(info.quantity) == "number" then return info.quantity end
    end
    if c.id then return NS.Count(c.id, true) end
    return nil
end

-- The currency's or token's icon as inline text, or nil when there's none to show.
local function CostTexture(c)
    local tex = c.tex
    if not tex and c.id and C_Item and C_Item.GetItemIconByID then tex = C_Item.GetItemIconByID(c.id) end
    if not tex and c.cur and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, c.cur)
        tex = ok and type(info) == "table" and info.iconFileID or nil
    end
    if type(tex) == "number" or type(tex) == "string" then return tex end
end

local function CostIcon(c)
    local tex = CostTexture(c)
    return tex and ("|T%s:12:12:0:0|t"):format(tostring(tex)) or nil
end

-- The little icon beside a source says what kind it is, so the text doesn't have to.
local ICON = {
    drop = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",  -- a boss or creature
    chest = "Interface\\Icons\\INV_Box_01",                        -- a chest or other object
    world = "Interface\\Icons\\INV_Misc_Bag_10",                   -- drops from many creatures
    quest = "Interface\\GossipFrame\\AvailableQuestIcon",
    vendor = "Interface\\GossipFrame\\VendorGossipIcon",
    craft = "Interface\\Icons\\Trade_BlackSmithing",
    auction = "Interface\\MoneyFrame\\UI-GoldIcon",
}
NS.SOURCE_ICON = ICON
local PROFESSION_ICON = {
    Alchemy = "Interface\\Icons\\Trade_Alchemy", Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    Enchanting = "Interface\\Icons\\Trade_Engraving", Engineering = "Interface\\Icons\\Trade_Engineering",
    Leatherworking = "Interface\\Icons\\Trade_LeatherWorking", Tailoring = "Interface\\Icons\\Trade_Tailoring",
    Cooking = "Interface\\Icons\\INV_Misc_Food_15", Mining = "Interface\\Icons\\Trade_Mining",
}

-- A cost's name: stored for currencies, asked of the game for token items.
local function CostName(c)
    if c.name then return c.name end
    if c.id then return ItemName(c.id) end
    return "?"
end

-- What a currency's vendor is called in the Source column: "Tarnished Real vendor".
local CURRENCY_SHORT = { [3469] = "Tarnished Real", [1792] = "Honor", [515] = "Darkmoon" }

-- The vendor's zone, in the game's own words when it's stored by ID.
local function VendorZone(v)
    if v.zoneID and C_Map and C_Map.GetAreaInfo then
        local ok, name = pcall(C_Map.GetAreaInfo, v.zoneID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return (v.zone and v.zone ~= "") and v.zone or nil
end

local function IsGear(id)
    local fn = C_Item and C_Item.IsEquippableItem
    if not fn then return false end
    local ok, yes = pcall(fn, id)
    return ok and yes and true or false
end

-- Listed items and any other gear on sale here get their price written down.
local function ScanMerchant()
    if not (NS.db and GetMerchantNumItems and GetMerchantItemID) then return end
    local listed, changed = NS.ItemIndex(), false
    for i = 1, GetMerchantNumItems() or 0 do
        local id = GetMerchantItemID(i)
        if id and (listed[id] or IsGear(id)) then
            local gold
            if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
                local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
                gold = ok and type(info) == "table" and info.price or nil
            elseif GetMerchantItemInfo then
                gold = select(3, GetMerchantItemInfo(i))
            end
            local costs = {}
            if GetMerchantItemCostInfo and GetMerchantItemCostItem then
                for k = 1, GetMerchantItemCostInfo(i) or 0 do
                    local tex, value, link, curName = GetMerchantItemCostItem(i, k)
                    if type(value) == "number" and value > 0 then
                        local isLink = type(link) == "string"
                        costs[#costs + 1] = {
                            id = isLink and tonumber(link:match("item:(%d+)")) or nil,
                            cur = isLink and tonumber(link:match("currency:(%d+)")) or nil,
                            name = (isLink and link:match("%[(.-)%]")) or curName or "?",
                            n = value, tex = (type(tex) == "number" or type(tex) == "string") and tex or nil,
                        }
                    end
                end
            end
            NS.db.vendors[id] = {
                npc = UnitName("npc"), zone = GetRealZoneText and GetRealZoneText() or nil,
                gold = (type(gold) == "number" and gold > 0) and gold or nil,
                costs = costs, t = time(),
            }
            if listed[id] then changed = true end
        end
    end
    if changed then NS.Changed() end
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "MERCHANT_SHOW")
pcall(ev.RegisterEvent, ev, "MERCHANT_UPDATE")
ev:SetScript("OnEvent", function() pcall(ScanMerchant) end)

---------------------------------------------------------
--  SECTION: CraftRoute recipes
---------------------------------------------------------
-- CraftRoute marks faction-only text as {A:...} / {H:...}; keep your side's.
local function FactionText(text)
    local mine = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    text = text:gsub("{(%a):([^}]*)}", function(f, t) return f == mine and t or "" end)
    text = text:gsub("%s*/%s*/%s*", " / "):gsub("^%s*/%s*", ""):gsub("%s*/%s*$", "")
    return text
end

local function Professions()
    local CR = _G.CraftRoute
    local profs = type(CR) == "table" and CR.professions
    return type(profs) == "table" and profs or nil
end

-- The recipe that makes this item.
local function RecipeForItem(id)
    for profName, p in pairs(Professions() or {}) do
        local spell = type(p.byItem) == "table" and p.byItem[id]
        local r = spell and type(p.recipes) == "table" and p.recipes[spell]
        if type(r) == "table" then return r, profName, p.names end
    end
end

-- The recipe cast as this spell (enchants are their own recipe).
local function RecipeForSpell(spell)
    if not spell then return nil end
    for profName, p in pairs(Professions() or {}) do
        local r = type(p.recipes) == "table" and p.recipes[spell]
        if type(r) == "table" then return r, profName, p.names end
    end
end

-- "Reagents:" in the client's own words, from its format string ("Reagents: |n%s").
local REAGENTS = (type(SPELL_REAGENTS) == "string" and SPELL_REAGENTS:match("^([^:]+:)")) or "Reagents:"
NS.REAGENTS = REAGENTS

-- A priced list for NS.TipTable from { { id, n, price }, ... }; have counts on your own list.
local function ReagentTable(title, mats, names, own)
    local rows = {}
    for _, m in ipairs(mats) do
        rows[#rows + 1] = { n = m.n, name = ItemName(m.id, names), each = m.price, have = own and NS.Count(m.id, true) or nil }
    end
    return { title = title, rows = rows }
end

-- Adds a recipe to out: one short part, a tooltip line for the profession and
-- one for the pattern, and the materials as a priced table. The table goes in
-- the tooltip lines when inline, else in out.reagents for the caller to place.
local function AddRecipe(out, r, profName, names, own, inline)
    local total, unpriced = 0, 0
    local mats = {}
    for _, m in ipairs(type(r.reagents) == "table" and r.reagents or {}) do
        local id, n = m[1], m[2] or 1
        if type(id) == "number" then
            local price = BuyPrice(id)
            if price then total = total + price * n else unpriced = unpriced + 1 end
            mats[#mats + 1] = { id = id, n = n, price = price }
        end
    end
    -- A profession and skill already says "made"; no label in front.
    local head = profName .. (r.learn and (" " .. r.learn) or "")
    out.parts[#out.parts + 1] = head
    if out.kinds then out.kinds[#out.parts] = "craft" end
    if #out.parts == 1 then out.icon, out.kind = PROFESSION_ICON[profName] or ICON.craft, "craft" end
    out.tip[#out.tip + 1] = { head }
    out.recipe = { r = r, prof = profName, mats = total > 0 and total or nil, unpriced = unpriced, list = mats, names = names }
    if type(r.pattern) == "string" then
        local from = type(r.src) == "string" and FactionText(r.src) or ""
        if from == "Pattern" or from == "Unknown" then from = "" end
        out.tip[#out.tip + 1] = { "  " .. r.pattern, from ~= "" and from or nil }
    end
    if #mats > 0 then
        local t = ReagentTable(REAGENTS, mats, names, own)
        if inline then out.tip[#out.tip + 1] = { table = t } else out.reagents = t end
    end
end

---------------------------------------------------------
--  SECTION: DungeonJournal loot tables
---------------------------------------------------------
local journal -- itemID -> { { kind = "drop" / "quest", who, where }, ... }; false = not installed

local function BuildJournal()
    local FDJ = _G.ForeverDungeonJournal_NS
    local DB = type(FDJ) == "table" and FDJ.DB
    if type(DB) ~= "table" then return false end
    local mine = UnitFactionGroup("player")
    local idx = {}
    local Shared = type(FDJ.GetBossSharedLoot) == "function" and FDJ.GetBossSharedLoot or function() end
    -- ord: the boss's place in the dungeon's own order; quests after the bosses.
    local function Add(id, kind, who, where, ord)
        id = tonumber(id)
        if not id or id <= 0 then return end
        who, where = tostring(who or "?"), tostring(where)
        idx[id] = idx[id] or {}
        for _, have in ipairs(idx[id]) do
            if have.kind == kind and have.who == who and have.where == where then return end
        end
        table.insert(idx[id], { kind = kind, who = who, where = where, ord = ord })
    end
    -- The journal also keeps pages of its own in this table as if they were
    -- dungeons: its loot filter's results ("Loot Filter Results") and its recipe
    -- search, each a list of bosses borrowed from the real dungeons. Those are
    -- told by what they are: a flag, a "__" name, or a borrowed boss (it names
    -- its real dungeon in fdjDungeon). Every other page counts. The journal
    -- files dungeons (ORDER), raids (RAIDS) and quest chains in separate lists,
    -- so no one list of its pages is read here: 0.13.1 went by ORDER and lost
    -- every raid drop.
    local function IsPage(name, d)
        if d.lootFilterPage or d.recipeSearch then return true end
        if type(name) == "string" and name:sub(1, 2) == "__" then return true end
        for _, boss in ipairs(type(d.bosses) == "table" and d.bosses or {}) do
            if type(boss) == "table" and boss.fdjDungeon ~= nil then return true end
        end
        return false
    end
    for dungeon, d in pairs(DB) do
        if type(d) == "table" and not IsPage(dungeon, d) then
            for n, boss in ipairs(type(d.bosses) == "table" and d.bosses or {}) do
                -- A recipeTab "boss" repeats the dungeon's recipe drops; the real bosses have them.
                local loots = type(boss) == "table" and not boss.recipeTab and type(boss.loot) == "table" and boss.loot or {}
                for _, loot in ipairs(loots) do
                    if type(loot) == "table" then Add(loot[1], "drop", boss.name, dungeon, n) end
                end
                -- Loot several bosses share is taken out of their own lists and kept apart.
                if type(boss) == "table" and not boss.recipeTab then
                    local ok, shared = pcall(Shared, dungeon, boss)
                    for _, loot in ipairs(ok and type(shared) == "table" and shared or {}) do
                        if type(loot) == "table" then Add(loot[1], "drop", boss.name, dungeon, n) end
                    end
                end
            end
            for n, q in ipairs(type(d.quests) == "table" and d.quests or {}) do
                -- A quest for the other faction is no use to you.
                if type(q) == "table" and (q.faction == nil or q.faction == "Both" or q.faction == "Neutral" or q.faction == mine) then
                    for _, key in ipairs({ "rewardItems", "additionalRewardItems" }) do
                        for _, reward in ipairs(type(q[key]) == "table" and q[key] or {}) do
                            if type(reward) == "table" then Add(reward[1], "quest", q.name, dungeon, 1000 + n) end
                        end
                    end
                end
            end
        end
    end
    return idx
end

local function Journal(id)
    if journal == nil then
        local ok, idx = pcall(BuildJournal)
        journal = ok and idx or false
    end
    return journal and journal[id] or nil
end

---------------------------------------------------------
--  SECTION: Quests that trade one piece of gear for another
---------------------------------------------------------
-- A quest that takes a piece of gear and gives one for the same slot: the Tier
-- 0.5 line takes each Tier 0 piece for its upgrade. What such a reward needs is
-- the piece the quest takes, so its row shows where that one comes from.
--
-- Read from DungeonJournal's quest chains: what each step takes and gives, a
-- reward box opened to the pieces inside it. A reward is paired with the
-- hand-in for the same equipment slot.
local trades   -- rewardID -> { from = itemID, name, quest, id = questID, page, chain }; false = no journal
local tradedIn -- hand-in itemID -> { rewardID, ... }

local function EquipSlot(id)
    local Instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not Instant then return nil end
    local _, _, _, loc = Instant(id)
    if type(loc) ~= "string" or loc == "" or loc == "INVTYPE_NON_EQUIP_IGNORE" then return nil end
    return loc == "INVTYPE_ROBE" and "INVTYPE_CHEST" or loc
end

local function BuildTrades()
    local FDJ = _G.ForeverDungeonJournal_NS
    local DB = type(FDJ) == "table" and FDJ.DB
    if type(DB) ~= "table" then return false end
    local function T(v) return type(v) == "table" and v or {} end
    local mine = UnitFactionGroup("player")
    local boxes, chains = T(FDJ.BOX_CONTENTS), T(FDJ.QUEST_PREREQ_CHAINS)
    local details, rewards = T(FDJ.QUEST_PREREQ_DETAILS), T(FDJ.PREREQ_REWARD_ITEMS_FALLBACK)
    local out = {}
    local function Pair(questID, quest, page, gives, takes, ours, chain)
        local bySlot, names = {}, {}
        for _, item in ipairs(T(takes)) do
            local id = type(item) == "table" and tonumber(item[1])
            local slot = id and EquipSlot(id)
            if slot and not bySlot[slot] then bySlot[slot], names[id] = id, item[2] end
        end
        if not next(bySlot) then return end
        local function Reward(id)
            id = tonumber(id)
            local from = id and bySlot[EquipSlot(id) or 0]
            -- Each faction has the quest under its own id: yours wins, for the done check.
            if from and from ~= id and (not out[id] or (ours and not out[id].ours)) then
                out[id] = { from = from, name = names[from], quest = tostring(quest or "?"), id = questID, page = tostring(page),
                    ours = ours, chain = chain }
            end
        end
        for _, item in ipairs(T(gives)) do
            if type(item) == "table" then
                Reward(item[1])
                for _, inside in ipairs(T(boxes[tonumber(item[1]) or 0])) do Reward(inside) end
            end
        end
    end
    for page, d in pairs(DB) do
        for _, q in ipairs(T(type(d) == "table" and d.quests)) do
            if type(q) == "table" then
                local ours = q.faction == nil or q.faction == "Both" or q.faction == "Neutral" or q.faction == mine
                local chain = d.questChainPage == true
                Pair(q.id, q.name, page, q.rewardItems, q.requiredItems or { q.requiredItem }, ours, chain)
                -- The steps before it are kept apart from the page's own quests.
                for _, step in ipairs(T(chains[q.id])) do
                    local id = type(step) == "table" and step.id
                    if id and type(details[id]) == "table" and type(rewards[id]) == "table" then
                        Pair(id, step.name or details[id].name, page, rewards[id].items, details[id].requiredItems, ours, chain)
                    end
                end
            end
        end
    end
    return out
end

local function Trade(id)
    if trades == nil then
        local ok, t = pcall(BuildTrades)
        trades = ok and t or false
        tradedIn = {}
        for reward, t in pairs(trades or {}) do
            tradedIn[t.from] = tradedIn[t.from] or {}
            table.insert(tradedIn[t.from], reward)
        end
    end
    return trades and trades[id] or nil
end

local function QuestDone(id)
    local Done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    if not Done or type(id) ~= "number" then return false end
    local ok, done = pcall(Done, id)
    return ok and done == true
end

-- The trade that still stands between you and the item: none once its quest is done.
local function OpenTrade(id, own)
    local t = Trade(id)
    if t and own and QuestDone(t.id) then return nil end
    return t
end

-- The listed items a piece of gear is handed in for: { rewardID, ... }.
function NS.TradedInFor(id)
    Trade(0)
    local list = {}
    for _, reward in ipairs(tradedIn[id] or {}) do
        if OpenTrade(reward, true) then list[#list + 1] = reward end
    end
    return list
end

---------------------------------------------------------
--  SECTION: Requirements from the item's tooltip
---------------------------------------------------------
local reqCache = {} -- itemID -> { t, list }
local reqPatterns, levelPattern

local function ToPattern(fmt)
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("%%%d?%$?[sd]", "(.+)")
    return "^" .. p .. "$"
end

-- { { text, unmet, kind, a, b }, ... }: reputation and profession lines. nil until the item has loaded.
local function Requirements(id)
    local hit = reqCache[id]
    if hit and (GetTime() - hit.t) < 30 then return hit.list end
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    if not reqPatterns then
        reqPatterns = {}
        -- Reputation first: the plain "Requires %s" line would match those too.
        for _, def in ipairs({ { "rep", ITEM_REQ_REPUTATION }, { "skill", ITEM_MIN_SKILL }, { "other", ITEM_REQ_SKILL } }) do
            if type(def[2]) == "string" then
                reqPatterns[#reqPatterns + 1] = { kind = def[1], pattern = ToPattern(def[2]) }
            end
        end
        levelPattern = type(ITEM_MIN_LEVEL) == "string" and ToPattern(ITEM_MIN_LEVEL) or nil
    end
    local ok, list = pcall(function()
        local data = C_TooltipInfo.GetItemByID(id)
        if type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines < 2 then return nil end
        local out = {}
        for i = 2, #data.lines do
            local line = data.lines[i]
            local text = type(line) == "table" and line.leftText
            if type(text) == "string" and not (levelPattern and text:match(levelPattern)) then
                for _, p in ipairs(reqPatterns) do
                    local a, b = text:match(p.pattern)
                    if a then
                        local c = line.leftColor
                        local red = type(c) == "table" and c.r > 0.9 and c.g < 0.3 and c.b < 0.3
                        -- rep: a = faction, b = standing. skill: a = profession, b = skill level.
                        out[#out + 1] = { text = text, unmet = red and true or false, kind = p.kind, a = a, b = b }
                        break
                    end
                end
            end
        end
        return out
    end)
    if not ok or not list then return nil end
    reqCache[id] = { t = GetTime(), list = list }
    return list
end

---------------------------------------------------------
--  SECTION: Questie's database
---------------------------------------------------------
-- QuestieDB keeps, for every item, the quests that reward it and the creatures,
-- objects and vendors it comes from. It's read through the globals it sets up
-- (ItemDB, QuestDB, NpcDB, ObjectDB), one field function per column.
local questie = {} -- itemID -> { quests = { { id, name, text, zone } }, drops = { { text, chest, zone } }, world, vendor, vendorZone }
local MAX_DROPPERS = 5 -- dropped by more creatures than this, it's a world drop

local function QField(db, field, id)
    local d = _G[db]
    local fn = type(d) == "table" and d[field]
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, id)
    if ok then return value end
end

local function AreaName(id)
    if type(id) ~= "number" or id <= 0 or not (C_Map and C_Map.GetAreaInfo) then return nil end
    local ok, name = pcall(C_Map.GetAreaInfo, id)
    if ok and type(name) == "string" and name ~= "" then return name end
end

-- "Zone, text", or the text alone when the zone isn't known.
local function Placed(zone, text)
    return zone and (zone .. ", " .. text) or text
end

local function Questie(id)
    if questie[id] then return questie[id] end
    if type(_G.ItemDB) ~= "table" then return nil end -- not loaded (yet): ask again next time
    local q = { quests = {}, drops = {} }
    local mine = UnitFactionGroup("player")
    local masks = type(LibQuestieDB) == "table" and type(LibQuestieDB.Enum) == "table"
        and LibQuestieDB.Enum.factionRaceMasks
    local myMask = type(masks) == "table" and masks[mine] or nil

    local seen = {}
    for _, questID in ipairs(QField("ItemDB", "questRewards", id) or {}) do
        local name = QField("QuestDB", "name", questID)
        -- requiredRaces is a race bitmask, 0 for everyone. A quest for the other faction is no use to you.
        local races = QField("QuestDB", "requiredRaces", questID)
        local other = myMask and bit and type(races) == "number" and races ~= 0 and bit.band(races, myMask) == 0
        if type(name) == "string" and not other and not seen[name] then
            seen[name] = true
            -- zoneOrSort is a zone ID when positive.
            local zone = AreaName(QField("QuestDB", "zoneOrSort", questID))
            q.quests[#q.quests + 1] = { id = questID, name = name, text = Placed(zone, "Quest: " .. name), zone = zone }
        end
    end

    local npcs = QField("ItemDB", "npcDrops", id) or {}
    local objects = QField("ItemDB", "objectDrops", id) or {}
    if #npcs + #objects > MAX_DROPPERS then
        q.world = true
    else
        local had = {}
        local function Dropper(db, dropID)
            local name = QField(db, "name", dropID)
            if type(name) ~= "string" then return end
            local zone = AreaName(QField(db, "zoneID", dropID))
            local text = Placed(zone, name)
            if not had[text] then
                had[text] = true
                q.drops[#q.drops + 1] = { text = text, chest = (db == "ObjectDB"), zone = zone }
            end
        end
        for _, npcID in ipairs(npcs) do Dropper("NpcDB", npcID) end
        for _, objectID in ipairs(objects) do Dropper("ObjectDB", objectID) end
    end

    -- A vendor on your side. Questie knows who sells it, not for how much.
    local side = (mine == "Horde") and "H" or "A"
    for _, npcID in ipairs(QField("ItemDB", "vendors", id) or {}) do
        local friendly = QField("NpcDB", "friendlyToFaction", npcID)
        local name = QField("NpcDB", "name", npcID)
        if type(name) == "string" and (type(friendly) ~= "string" or friendly:find(side, 1, true)) then
            q.vendorZone = AreaName(QField("NpcDB", "zoneID", npcID))
            q.vendor = Placed(q.vendorZone, name)
            break
        end
    end
    questie[id] = q
    return q
end

---------------------------------------------------------
--  SECTION: Where you are
---------------------------------------------------------
-- The names of where you're standing: the instance's inside a dungeon or raid, and the zone's.
function NS.Here()
    local names = {}
    if IsInInstance and GetInstanceInfo then
        local inside, kind = IsInInstance()
        if inside and (kind == "party" or kind == "raid") then
            local name = GetInstanceInfo()
            if type(name) == "string" and name ~= "" then names[#names + 1] = name end
        end
    end
    local zone = GetRealZoneText and GetRealZoneText()
    if type(zone) == "string" and zone ~= "" and zone ~= names[1] then names[#names + 1] = zone end
    return names
end

local function Norm(name)
    return (name:lower():gsub("^%s*the%s+", ""):gsub("%s+$", ""))
end

-- The game and the journal don't always name a dungeon alike ("Stratholme" and
-- "Stratholme: Living", "Blackrock Spire" and "Lower Blackrock Spire", "The Temple of
-- Atal'Hakkar" and "Sunken Temple"). So a place matches when the names are the same,
-- when the part before a colon is, when one holds the other, or through one of the
-- journal's own search aliases. Every wing of a dungeon matches while you're in it.
local function SamePlace(place, here)
    local a, b = Norm(place), Norm(here)
    if a == b or a:match("^(.-):") == b then return true end
    if #a >= 6 and #b >= 6 and (a:find(b, 1, true) or b:find(a, 1, true)) then return true end
    local FDJ = _G.ForeverDungeonJournal_NS
    local all = type(FDJ) == "table" and FDJ.DUNGEON_SEARCH_ALIASES
    local aliases = type(all) == "table" and all[place]
    for _, alias in ipairs(type(aliases) == "table" and aliases or {}) do
        if type(alias) == "string" and #alias >= 6 and Norm(alias) == b then return true end
    end
    return false
end

-- Is any of these places (a source's, or one dungeon's name) where you are? names = NS.Here().
function NS.IsHere(places, names)
    for _, place in ipairs(places or {}) do
        for _, here in ipairs(names or {}) do
            if SamePlace(place, here) then return true end
        end
    end
    return false
end

---------------------------------------------------------
--  SECTION: Putting it together
---------------------------------------------------------
-- own = the list belongs to the character you're on, so "have" counts and
-- unmet requirements mean something.
-- Returns, for the row: parts (where it comes from) with kinds beside them, icon and kind (the first
-- part's: "drop", "chest", "world", "quest", "vendor", "currency", "craft",
-- "auction"), cost (gold or token amounts) and rep (reputation needed), each
-- short text. For sorting by cost: costSort = { group, name, amount }, group 1
-- currencies, 2 token items, 3 gold. places = every dungeon or zone it can be
-- got in, for NS.IsHere. For the tooltip:
-- tip = { { left, right }, ... }, where a line can instead be { table = t }, a
-- priced list for NS.TipTable. And the pieces themselves: vendor,
-- recipe ({ r, prof, mats, unpriced }), journal, auction (price), reqs, and
-- plan: "vendor", or the cheaper of "craft" and "auction".
-- trade, when a quest gives the item for another piece of gear: { from, name,
-- quest, id, page, have, source = that piece's own ItemSource }.
-- inner: the call is for a trade's hand-in, which isn't followed any further.
function NS.ItemSource(id, own, inner)
    local out = { parts = {}, kinds = {}, tip = {}, costs = {}, places = {} }
    -- Every part keeps its kind; the first part's icon and kind are the row's.
    local function Part(text, icon, kind)
        out.parts[#out.parts + 1] = text
        out.kinds[#out.parts] = kind
        if #out.parts == 1 then out.icon, out.kind = icon, kind end
    end

    -- A piece a quest trades up from another: the row is about getting that
    -- other piece. A vendor that also sells the reward stays in the tooltip and
    -- out of the row: on Forever it sells the Tier 0.5 pieces once the quest
    -- line is done, which is when OpenTrade stops returning the trade.
    local trade = not inner and OpenTrade(id, own) or nil
    local vendorLine
    if trade then
        local from = NS.ItemSource(trade.from, own, true)
        local name = ItemName(trade.from, { [trade.from] = trade.name })
        local have = own and NS.Count(trade.from, true) or nil
        -- "Tier 0.5: Scholomance, Darkmaster Gandling": the quest line by its page in
        -- the journal (a lone quest by its own name), then where the piece it takes
        -- drops. The piece's name is in the tooltip; here it would push the place out
        -- of the column.
        local label = (trade.chain and trade.page or trade.quest) .. ": "
        if have and have > 0 then
            Part(label .. "hand in " .. name, ICON.quest, "quest")
        else
            Part(label .. (from.parts[1] or (name .. ", no source found")), ICON.quest, "quest")
        end
        out.tip[#out.tip + 1] = { trade.page .. ", Quest: " .. trade.quest }
        out.tip[#out.tip + 1] = { "Takes " .. name .. (have and Have(have, 1) or "") .. ((have and have > 0) and "" or ", which comes from:") }
        if not (have and have > 0) then
            for _, line in ipairs(from.tip) do
                out.tip[#out.tip + 1] = line.table and line or { "  " .. tostring(line[1]), line[2] }
            end
            for _, place in ipairs(from.places) do out.places[#out.places + 1] = place end
            out.cost, out.costSort = from.cost, from.costSort
        end
        out.trade = { from = trade.from, name = name, quest = trade.quest, id = trade.id, page = trade.page, have = have, source = from }
    end

    -- What a merchant window showed you beats the built-in table.
    local v = NS.db.vendors[id] or (NS.VENDORS and NS.VENDORS[id])
    if v and trade then
        local zone = VendorZone(v)
        local bits = {}
        for _, c in ipairs(v.costs or {}) do bits[#bits + 1] = c.n .. " " .. CostName(c) end
        if v.gold then bits[#bits + 1] = Money(v.gold) end
        vendorLine = { "Sold by " .. (v.npc or "a vendor") .. (zone and (" (" .. zone .. ")") or ""),
            #bits > 0 and table.concat(bits, " + ") or nil }
        out.vendor = v
    elseif v then
        local zone = VendorZone(v)
        local bits = {}
        for _, c in ipairs(v.costs or {}) do
            local have = own and CostHave(c)
            bits[#bits + 1] = c.n .. " " .. CostName(c) .. (have and Have(have, c.n) or "")
            out.costs[#out.costs + 1] = c
        end
        if v.gold then
            bits[#bits + 1] = Money(v.gold)
            out.gold = v.gold
        end
        local cost = table.concat(bits, " + ")
        -- A currency says which vendor it is, so that's all the row needs: "Tarnished Real
        -- vendor", with the currency's own icon. Others get place then name; the vendor
        -- icon is what tells them from a boss. The tooltip has the seller either way.
        local currency, paidIn
        for _, c in ipairs(v.costs or {}) do
            if c.cur then currency, paidIn = CURRENCY_SHORT[c.cur] or c.name, c break end
        end
        if currency then
            Part(currency .. " vendor", CostTexture(paidIn) or ICON.vendor, "currency")
            out.costSort = { 1, CostName(paidIn), paidIn.n }
        else
            Part(v.npc and ((zone and (zone .. ", ") or "") .. v.npc) or "Vendor", ICON.vendor, "vendor")
            local token = v.costs and v.costs[1]
            if token then
                out.costSort = { 2, CostName(token), token.n }
            elseif v.gold then
                out.costSort = { 3, "", v.gold }
            end
        end
        local who = "Sold by " .. (v.npc or "a vendor")
        if zone then
            who = who .. " (" .. zone .. ")"
            out.places[#out.places + 1] = zone
        end
        out.tip[#out.tip + 1] = { who, cost ~= "" and cost or nil }
        out.vendor = v

        -- The cost column: each amount with its icon, red while you're short of it.
        local short = {}
        for _, c in ipairs(v.costs or {}) do
            local have = own and CostHave(c)
            local n = tostring(c.n)
            if have then n = (have >= c.n and "|cff40ff40" or "|cffff6060") .. n .. "|r" end
            short[#short + 1] = n .. (CostIcon(c) or (" " .. CostName(c)))
        end
        if v.gold then short[#short + 1] = ShortMoney(v.gold) end
        out.cost = table.concat(short, " ")
    end

    local r, profName, names = RecipeForItem(id)
    if r then AddRecipe(out, r, profName, names, own, true) end

    out.journal = Journal(id)
    local first = true
    for _, j in ipairs(out.journal or {}) do
        -- A drop: the place first, then who, "Stratholme, Ramstein the Gorger". A quest:
        -- its name alone, since the icon says it's a quest. The tooltip spells both out.
        -- The trade's own quest has been said already.
        if not (trade and j.kind == "quest" and j.who == trade.quest) then
            local text = j.where .. ", " .. (j.kind == "quest" and "Quest: " or "") .. j.who
            out.places[#out.places + 1] = j.where
            if first then
                if j.kind == "quest" then Part(j.who, ICON.quest, "quest") else Part(text, ICON.drop, "drop") end
            end
            first = false
            out.tip[#out.tip + 1] = { text }
        end
    end
    if vendorLine then out.tip[#out.tip + 1] = vendorLine end

    -- Questie fills in what the journal doesn't have: quests outside its dungeons,
    -- drops it doesn't list, and who sells an item whose price isn't known yet.
    local q = Questie(id)
    if q then
        local inJournal, journalDrop = {}, false
        if trade then inJournal[trade.quest] = true end
        for _, j in ipairs(out.journal or {}) do
            if j.kind == "quest" then inJournal[j.who] = true else journalDrop = true end
        end
        local first = true
        for _, quest in ipairs(q.quests) do
            if not inJournal[quest.name] then
                if first then Part(quest.name, ICON.quest, "quest") end
                first = false
                out.tip[#out.tip + 1] = { quest.text }
                out.places[#out.places + 1] = quest.zone
            end
        end
        if not journalDrop then
            if q.world then
                Part("World drop", ICON.world, "world")
                out.tip[#out.tip + 1] = { "World drop" }
            end
            for n, drop in ipairs(q.drops) do
                if n == 1 then Part(drop.text, drop.chest and ICON.chest or ICON.drop, drop.chest and "chest" or "drop") end
                out.tip[#out.tip + 1] = { drop.text }
                out.places[#out.places + 1] = drop.zone
            end
        end
        if not v and q.vendor then
            Part(q.vendor, ICON.vendor, "vendor")
            out.tip[#out.tip + 1] = { "Sold by " .. q.vendor }
            out.places[#out.places + 1] = q.vendorZone
        end
    end

    local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local bind = select(14, GetInfo(id))
    if bind == 2 then
        local price = AHPrice(id)
        Part("BoE", ICON.auction, "auction")
        out.tip[#out.tip + 1] = { "Binds when equipped", price and (Money(price) .. " (Auction)") or "|cff808080no auction price|r" }
        out.auction = price
    end

    -- How you'd pay for it: the vendor if one sells it, else the cheaper of making and buying.
    if trade then
        out.plan = "trade"
    elseif out.vendor then
        out.plan = "vendor"
    elseif out.recipe and (not out.auction or (out.recipe.mats and out.recipe.mats <= out.auction)) then
        out.plan = "craft"
        if out.recipe.mats then
            -- The amount first, what it buys after: the column reads as a column of prices.
            out.cost = ShortMoney(out.recipe.mats) .. (out.recipe.unpriced > 0 and "+" or "") .. " (Materials)"
            out.costSort = { 3, "", out.recipe.mats }
        end
    elseif out.auction then
        out.plan = "auction"
        out.cost = ShortMoney(out.auction) .. " (Auction)"
        out.costSort = { 3, "", out.auction }
    end

    out.reqs = Requirements(id)
    local reps = {}
    for _, q in ipairs(out.reqs or {}) do
        local color = own and (q.unmet and "|cffff6060" or "|cff40ff40") or nil
        local text = color and (color .. q.text .. "|r") or q.text
        out.tip[#out.tip + 1] = { text }
        if q.kind == "rep" then
            -- The rep column: faction and standing, without "Requires".
            local short = q.a .. " - " .. q.b
            reps[#reps + 1] = color and (color .. short .. "|r") or short
        else
            Part(text, nil)
        end
    end
    if #reps > 0 then out.rep = table.concat(reps, ", ") end
    return out
end

---------------------------------------------------------
--  SECTION: Enchants: what one takes, and whether you have it
---------------------------------------------------------
-- An enchant on a list is one of two things. A profession's spell, cast by an
-- enchanter: it takes the recipe's materials. Or an item you use on the gear
-- (an arcanum, an armor kit, a shoulder enchant): it takes the item, and the
-- item comes from a quest hand-in, a recipe, a drop or a vendor like any other.
--
-- The export names the enchant and its spell. The item is found by that name,
-- which it shares, among CraftRoute's recipes and Questie's items, and settled
-- by the spell the item casts when the game says which that is.

local GREEN, RED, GREY = "|cff40ff40", "|cffff6060", "|cff808080"

-- Adds the verdict for a list of { id, n, price } (n = nil when the amount
-- isn't known): ready, or what's still to get and whether your gold buys it.
local function Verdict(tip, mats, names)
    local missing, cost, unpriced, unknown = {}, 0, 0, 0
    for _, m in ipairs(mats) do
        if not m.n then
            unknown = unknown + 1
        else
            local short = m.n - NS.Count(m.id, true)
            if short > 0 then
                missing[#missing + 1] = short .. " " .. ItemName(m.id, names)
                if m.price then cost = cost + m.price * short else unpriced = unpriced + 1 end
            end
        end
    end
    if #missing == 0 then
        if unknown == 0 then
            tip[#tip + 1] = { GREEN .. "Ready: you have everything it takes|r" }
        else
            tip[#tip + 1] = { GREY .. "The game hasn't given the amounts marked ?, so this can't be called ready|r" }
        end
        return #missing == 0 and unknown == 0
    end
    tip[#tip + 1] = { RED .. "Still to get: " .. table.concat(missing, ", ") .. "|r" }
    local noPrice = unpriced > 0 and (" (%d of them with no auction price)"):format(unpriced) or ""
    if cost > 0 then
        local gold = (GetMoney and GetMoney()) or 0
        if gold >= cost then
            tip[#tip + 1] = { GREEN .. "Your gold covers buying them|r" .. noPrice, Money(cost) }
        else
            tip[#tip + 1] = { RED .. "Buying them takes " .. Money(cost - gold) .. " more than you have|r" .. noPrice, Money(cost) }
        end
    elseif unpriced > 0 then
        tip[#tip + 1] = { GREY .. "No auction price for them|r" }
    end
    return false
end

-- Questie's item names, indexed. The index is a pass over every item, so it's
-- built a few hundred at a time between frames where Questie offers that.
local indexState -- nil = not asked for, "building", "ready"
local function StartIndex()
    if indexState then return end
    local db = _G.ItemDB
    if type(db) ~= "table" or type(db.IdsByName) ~= "function" then return end
    if type(db.BuildNameIndexAsync) ~= "function" then
        indexState = "ready"
        return
    end
    indexState = "building"
    local co = coroutine.create(function() db.BuildNameIndexAsync(400) end)
    local function Step()
        local ok = coroutine.resume(co)
        if ok and coroutine.status(co) ~= "dead" then
            C_Timer.After(0, Step)
            return
        end
        indexState = "ready" -- after an error IdsByName builds it in one go instead
        NS.Changed()
    end
    Step()
end

-- The items that put this enchant on: every item sharing its name, cut down to
-- those whose use casts the enchant's spell once the game has told us any.
local function Appliers(ench)
    local ids, seen = {}, {}
    local function Add(id)
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    for _, p in pairs(Professions() or {}) do
        for _, r in pairs(type(p.recipes) == "table" and p.recipes or {}) do
            if type(r) == "table" and r.name == ench.name then Add(r.item) end
        end
    end
    StartIndex()
    if indexState == "ready" then
        local found = QField("ItemDB", "IdsByName", ench.name)
        for _, id in ipairs(type(found) == "table" and found or {}) do Add(id) end
    end
    local GetSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if ench.spell and GetSpell and #ids > 1 then
        local exact = {}
        for _, id in ipairs(ids) do
            local ok, _, spell = pcall(GetSpell, id)
            if ok and spell == ench.spell then exact[#exact + 1] = id end
        end
        if #exact > 0 then return exact end
    end
    return ids
end

-- What a quest wants handed in: { { id, n, price }, ... }. Questie knows the
-- items but not how many. The amounts come from the game's own objectives for
-- the quest when it gives them (asking also makes it fetch them for next
-- time), else from the quest's objective text ("4 Large Brilliant Shards").
local handIns = {} -- questID -> list, kept once every amount is known for sure
local function HandIns(questID)
    if handIns[questID] then return handIns[questID] end
    local list, seen = {}, {}
    local function Add(id)
        if type(id) == "number" and id > 0 and not seen[id] then
            seen[id] = true
            list[#list + 1] = { id = id, price = BuyPrice(id) }
        end
    end
    local objectives = QField("QuestDB", "objectives", questID)
    for _, it in ipairs(type(objectives) == "table" and type(objectives[3]) == "table" and objectives[3] or {}) do
        Add(type(it) == "table" and it[1])
    end
    for _, id in ipairs(QField("QuestDB", "requiredSourceItems", questID) or {}) do Add(id) end
    if #list == 0 then return list end

    local rows = {}
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, got = pcall(C_QuestLog.GetQuestObjectives, questID)
        for _, row in ipairs(ok and type(got) == "table" and got or {}) do
            if type(row) == "table" and row.type == "item" and type(row.numRequired) == "number" and row.numRequired > 0 then
                rows[#rows + 1] = row
            end
        end
    end
    local text = ""
    local lines = QField("QuestDB", "objectivesText", questID)
    if type(lines) == "table" then text = table.concat(lines, " "):lower() elseif type(lines) == "string" then text = lines:lower() end

    -- A game row that names the item is that item's.
    local used, left = {}, {}
    for _, m in ipairs(list) do
        local name = ItemName(m.id):lower()
        for r, row in ipairs(rows) do
            if not used[r] and type(row.text) == "string" and row.text:lower():find(name, 1, true) then
                m.n, used[r] = row.numRequired, true
                break
            end
        end
        if not m.n then left[#left + 1] = m end
    end
    -- The rows nothing claimed go to the items still without an amount, in
    -- order (Questie lists them as the game does), when there's one each.
    local spare = {}
    for r, row in ipairs(rows) do
        if not used[r] then spare[#spare + 1] = row end
    end
    local byPlace = #left > 0 and #spare == #left
    if byPlace then
        for i, m in ipairs(left) do m.n = spare[i].numRequired end
    end

    local known = 0
    for _, m in ipairs(list) do
        if not m.n then
            local name = ItemName(m.id):lower()
            local at = text:find(name, 1, true)
            local before = at and text:sub(1, at - 1)
            if before then
                m.n = tonumber(before:match("(%d+)%s+$"))
                    or ((before:match("%f[%a]an?%s+$") or before:match("%f[%a]the%s+$")) and 1) or nil
            end
        end
        if m.n then known = known + 1 end
    end
    -- Matched by place is asked again next time, in case the names settle it then.
    if known == #list and not byPlace then handIns[questID] = list end
    return list
end

local function ApplierSource(ench, own, check)
    local ids = Appliers(ench)
    if #ids == 0 then
        if indexState == "building" then
            return { parts = {}, costs = {}, tip = { { GREY .. "Looking up the item this comes as. Hover again in a moment.|r" } } }
        end
        return nil
    end
    local id = ids[1]
    local out = { parts = {}, tip = {}, costs = {}, item = id }
    out.tip[1] = { "Put on with an item: " .. ItemName(id) }
    if own then
        local have, carried = 0, 0
        for _, i in ipairs(ids) do
            have, carried = have + NS.Count(i, true), carried + NS.Count(i)
        end
        if have > 0 then
            out.ready = true
            out.tip[2] = { GREEN .. "Ready: you have it" .. (carried > 0 and "" or " in the bank") .. "|r" }
            return out
        end
    end

    -- Not in hand: where the item comes from, the same as a gear row would say.
    local src = NS.ItemSource(id, own)
    for _, line in ipairs(src.tip) do out.tip[#out.tip + 1] = line end
    if check and src.recipe and #src.recipe.list > 0 then Verdict(out.tip, src.recipe.list, src.recipe.names) end
    if check and src.auction then
        local gold = (GetMoney and GetMoney()) or 0
        if gold >= src.auction then
            out.tip[#out.tip + 1] = { GREEN .. "Your gold covers the auction price|r" }
        else
            out.tip[#out.tip + 1] = { RED .. "The auction price is " .. Money(src.auction - gold) .. " more than you have|r" }
        end
    end

    local q = Questie(id)
    for n, quest in ipairs(q and q.quests or {}) do
        if n > 2 then break end
        local items = HandIns(quest.id)
        if #items > 0 then
            out.tip[#out.tip + 1] = { table = ReagentTable("To hand in for " .. quest.name .. ":", items, nil, own) }
            if check then Verdict(out.tip, items) end
        end
    end
    if #out.tip == 1 then out.tip[2] = { GREY .. "No source on record for it.|r" } end
    return out
end

-- For the enchant half of a row. own = the list is this character's, so what
-- you have counts; the verdict is left off an enchant that's already on.
function NS.EnchSource(e, own)
    if not e.ench then return nil end
    local check = own and not NS.EnchDone(e)
    local r, profName, names = RecipeForSpell(e.ench.spell)
    if r then
        local out = { parts = {}, tip = {}, costs = {} }
        AddRecipe(out, r, profName, names, own)
        if check and #out.recipe.list > 0 then out.ready = Verdict(out.tip, out.recipe.list, names) end
        return out
    end
    return ApplierSource(e.ench, own, check)
end

-- Starts the name index early when a list has an enchant that isn't a recipe,
-- so the first hover doesn't have to wait for it.
function NS.WarmEnchants()
    for _, sets in pairs(NS.db and NS.db.sets or {}) do
        for _, set in ipairs(sets) do
            for _, e in ipairs(set.items) do
                if e.ench and not RecipeForSpell(e.ench.spell) then
                    StartIndex()
                    return
                end
            end
        end
    end
end

---------------------------------------------------------
--  SECTION: The list's missing items, by dungeon
---------------------------------------------------------
-- Rows for the Dungeons view: the dungeon with the most wanted items first,
-- and under each its bosses in the dungeon's own order (quests after them)
-- with the item each one gives.
--   { dungeon = name, count = wanted items there }
--   { who = boss or "Quest: name", first = first row for that boss, e = the list entry,
--     via = { id, name } when what drops there is the piece a quest trades for it }
-- Also returns how many missing items have no dungeon source. nil when
-- DungeonJournal isn't loaded.
function NS.DungeonRows(set, own)
    Journal(0)
    if not journal then return nil end
    local byName, dungeons, others, seq = {}, {}, 0, 0
    for _, e in ipairs(set.items) do
        if not NS.ItemDone(e) then
            local drops, via = journal[e.id], nil
            local trade = OpenTrade(e.id, own)
            if trade then
                -- Nothing left to farm once you hold the piece to hand in.
                local held = own and NS.Count(trade.from, true) > 0
                drops = not held and journal[trade.from] or nil
                via = { id = trade.from, name = ItemName(trade.from, { [trade.from] = trade.name }) }
            end
            if not drops then others = others + 1 end
            for _, j in ipairs(drops or {}) do
                local d = byName[j.where]
                if not d then
                    d = { name = j.where, entries = {}, seen = {}, count = 0 }
                    byName[j.where] = d
                    dungeons[#dungeons + 1] = d
                end
                -- An item two bosses drop is still one item wanted from this dungeon.
                if not d.seen[e] then
                    d.seen[e] = true
                    d.count = d.count + 1
                end
                seq = seq + 1
                d.entries[#d.entries + 1] = {
                    who = (j.kind == "quest" and "Quest: " or "") .. j.who, ord = j.ord or 0, seq = seq, e = e, via = via,
                }
            end
        end
    end
    table.sort(dungeons, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    local rows = {}
    for _, d in ipairs(dungeons) do
        rows[#rows + 1] = { dungeon = d.name, count = d.count }
        table.sort(d.entries, function(a, b)
            if a.ord ~= b.ord then return a.ord < b.ord end
            if a.who ~= b.who then return a.who < b.who end
            return a.seq < b.seq
        end)
        local last
        for _, x in ipairs(d.entries) do
            rows[#rows + 1] = { who = x.who, first = x.who ~= last, e = x.e, via = x.via }
            last = x.who
        end
    end
    return rows, others
end
