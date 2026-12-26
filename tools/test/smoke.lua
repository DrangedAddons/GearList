-- Runs GearList against the mock. Globals in: ADDON_DIR, HERE, MOCK, LOOK
dofile(MOCK)

FAILS = 0
local function Check(cond, what)
    if cond then Say("  ok   " .. what) else FAILS = FAILS + 1; Say("  FAIL " .. what) end
end
Say("== look: " .. LOOK)

---------------------------------------------------------
-- The parts of the game GearList reads
---------------------------------------------------------
time, date = os.time, os.date
function GetTime() return 100 end
PLAYER_NAME = "Testdruñ"
function UnitFullName() return PLAYER_NAME, "TestRealm" end
function UnitClass() return "Druid", "DRUID" end
function UnitFactionGroup() return "Alliance" end
function UnitLevel() return 60 end
function GetRealmName() return "TestRealm" end
function GetRealZoneText() return "Booty Bay" end
RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
LOCALIZED_CLASS_NAMES_MALE = { DRUID = "Druid", MAGE = "Mage" }
ITEM_QUALITY_COLORS = { [4] = { hex = "|cffa335ee" } }
ITEM_REQ_REPUTATION = "Requires %s - %s"
ITEM_MIN_SKILL = "Requires %s (%d)"
ITEM_REQ_SKILL = "Requires %s"
ITEM_MIN_LEVEL = "Requires Level %d"
YES, NO, OKAY, CANCEL = "Yes", "No", "Okay", "Cancel"
GameFontHighlightSmall = NewObj("Font")
StaticPopupDialogs = {}
function StaticPopup_Show(which, _, _, data) POPUP = { which = which, data = data } end

local NAMES = {
    [252561] = "Living Crown", [22272] = "Forest's Embrace", [18470] = "Royal Seal of Eldre'Thalas",
    [252551] = "Mender's Leather Gauntlets", [16058] = "Fordring's Seal", [8170] = "Rugged Leather",
    [12803] = "Living Essence", [16204] = "Illusion Dust", [18723] = "Animated Chain Necklace",
    -- Enchants that come as an item, and what their quests want handed in.
    [18330] = "Arcanum of Focus", [18333] = "Libram of Focus", [18335] = "Pristine Black Diamond",
    [14344] = "Large Brilliant Shard", [12753] = "Skin of Shadow",
    [11645] = "Lesser Arcanum of Voracity", [11647] = "Lesser Arcanum of Voracity", [11737] = "Libram of Voracity",
    [11754] = "Black Diamond", [11951] = "Whipper Root Tuber", [11563] = "Crystal Force",
    [16716] = "Wildheart Belt",
}
-- Equipment slots, for pairing what a quest takes with what it gives.
local EQUIPLOC = {
    [226780] = "INVTYPE_WAIST", [16716] = "INVTYPE_WAIST", [226784] = "INVTYPE_HAND", [16717] = "INVTYPE_HAND",
    [226783] = "INVTYPE_ROBE", [16706] = "INVTYPE_CHEST", [226786] = "INVTYPE_HEAD",
}
local BOE = { [252561] = true }
local function Link(id, ench)
    return ("|cffa335ee|Hitem:%d:%s:0:0:0|h[%s]|h|r"):format(id, ench or "", NAMES[id] or ("Item " .. id))
end
local function IdOf(link) return link and tonumber(link:match("item:(%d+)")) end

EQUIPPED, BAGS, BANK = {}, { [0] = {} }, {}
function GetInventoryItemID(_, slot) return IdOf(EQUIPPED[slot]) end
function GetInventoryItemLink(_, slot) return EQUIPPED[slot] end
C_Container = {
    GetContainerNumSlots = function(bag) return BAGS[bag] and 16 or 0 end,
    GetContainerItemLink = function(bag, slot) return BAGS[bag] and BAGS[bag][slot] end,
}
C_Item = {
    GetItemCount = function(id, bank)
        local n = 0
        for _, link in pairs(EQUIPPED) do if IdOf(link) == id then n = n + 1 end end
        for _, bag in pairs(BAGS) do
            for _, link in pairs(bag) do if IdOf(link) == id then n = n + 1 end end
        end
        return n + (bank and (BANK[id] or 0) or 0)
    end,
    GetItemInfo = function(id)
        local n = NAMES[id]
        if not n then return nil end
        return n, Link(id), 4, 60, 60, "Armor", "Leather", 1, "INVTYPE_HEAD", 1, 0, 4, 2, BOE[id] and 2 or 1
    end,
    GetItemIconByID = function() return 12345 end,
    GetItemInfoInstant = function(id) return id, "Armor", "Leather", EQUIPLOC[id] or "", 12345 end,
    GetItemSpell = function(id) -- the spell an item's use casts
        local spell = ({ [18330] = 22844, [11645] = 15404, [11647] = 15406 })[id]
        if spell then return "Use", spell end
    end,
    GetItemNameByID = function(id) return NAMES[id] end,
    RequestLoadItemDataByID = function() end,
    IsEquippableItem = function() return true end,
}
Enum = { TooltipDataType = { Item = 0 } }
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) TIP_HOOK = fn end, AddLinePreCall = function(_, fn) LINE_HOOK = fn end }
C_TooltipInfo = {
    GetItemByID = function(id)
        if id ~= 272413 then return { lines = { { leftText = "x" }, { leftText = "Requires Level 60" } } } end
        return { lines = {
            { leftText = "Drape of Recovery" },
            { leftText = "Requires Level 60", leftColor = { r = 1, g = 1, b = 1 } },
            { leftText = "Requires Argent Dawn - Revered", leftColor = { r = 1, g = 0.1, b = 0.1 } },
        } }
    end,
}
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id)
    return ({ [8170] = 5000, [12803] = 20000, [252561] = 3800000, [16204] = 9000 })[id]
end } } }
CraftRoute = { professions = {
    Leatherworking = { names = {}, byItem = { [252561] = 1255016 }, recipes = { [1255016] = {
        name = "Living Crown", item = 252561, learn = 300, src = "Sold by {A:Elf Vendor (Darnassus)} / {H:Orc Vendor (Orgrimmar)}",
        pattern = "Pattern: Living Crown", reagents = { { 8170, 20 }, { 12803, 20 }, { 99999, 1 } },
    } } },
    Enchanting = { names = {}, byItem = {}, recipes = { [23802] = { name = "Enchant Bracer - Healing Power", learn = 300, reagents = { { 16204, 2 } } } } },
} }
ForeverDungeonJournal_NS = { DB = { Scholomance = {
    bosses = { { name = "Darkmaster Gandling", loot = { { 18386, "Padre's Trousers", "Legs", 3 } } } },
}, Stratholme = {
    bosses = {
        { name = "Baroness Anastari", loot = { { 13360, "Gift of the Elven Magi", "Main Hand", 3 }, { 16716, "Wildheart Belt", "Waist, Leather", 3 } } },
        { name = "Ramstein the Gorger", loot = { { 18723, "Animated Chain Necklace", "Neck", 3 } } },
    },
    quests = {
        { name = "Horde Only", faction = "Horde", rewardItems = { { 13954, "Verdant Footpads", 3 } } },
        { name = "For Everyone", faction = "Both", rewardItems = { { 13178, "Rosewine Circle", 3 } } },
    },
} } }
-- The journal's own pages sit in the same table as the dungeons: a flagged loot
-- filter page, a recipe search page known only by its borrowed bosses, a page
-- its dungeon list doesn't have, and a "Recipes" row repeating a dungeon's drops.
do
    local DB = ForeverDungeonJournal_NS.DB
    local function Borrowed()
        return {
            { name = "Baroness Anastari", fdjDungeon = "Stratholme", loot = { { 13360, "Gift of the Elven Magi", "Main Hand", 3 } } },
            { name = "Ramstein the Gorger", fdjDungeon = "Stratholme", loot = { { 18723, "Animated Chain Necklace", "Neck", 3 } } },
            { name = "Darkmaster Gandling", fdjDungeon = "Scholomance", loot = { { 18386, "Padre's Trousers", "Legs", 3 } } },
            { name = "Quest giver", fdjDungeon = "Stratholme", loot = { { 13178, "Rosewine Circle", "Finger", 3 } } },
        }
    end
    DB["Loot Filter Results"] = { quests = {}, bosses = Borrowed(), lootFilterPage = true }
    DB["__FDJ_RECIPE_SEARCH__"] = { bosses = Borrowed() }
    -- Raids and quest chains are pages the journal's dungeon list (ORDER) doesn't have.
    DB["Hyjal Summit"] = { raidPage = true, bosses = {
        { name = "Elder Minderel", loot = { { 278317, "Shroud of Vitality", "Back", 4 } } },
        { name = "Trash Drops", trash = true, loot = { { 279518, "Nordrassil's Ward", "Finger", 4 } } },
    }, quests = {} }
    DB["Onyxia Attunement"] = { questChainPage = true, quests = {
        { name = "Blood of the Black Dragon Champion", additionalRewardItems = { { 16309, "Drakefire Amulet", 4 } } },
    } }
    -- A quest line that trades gear for gear, each faction under its own quest
    -- ids. The last step is on the page; the step before it is in the chain
    -- tables, and its reward is a box of two pieces. Done until a test undoes it.
    QDONE = { [8905] = true, [8999] = true }
    local function Last(id, faction)
        return { id = id, name = "Saving the Best for Last", faction = faction, classOnly = "DRUID",
            requiredItems = { { 16706, "Wildheart Vest", 3, "Tier 0" } }, rewardItems = { { 227387, "Mender's Helm and Chestpiece Set", 3 } } }
    end
    DB["Tier 0.5"] = { questChainPage = true, bosses = {}, quests = { Last(9000, "Horde"), Last(8999, "Alliance") } }
    local FDJ = ForeverDungeonJournal_NS
    FDJ.BOX_CONTENTS = { [227387] = { 226786, 226783 }, [227340] = { 226784, 226780 } }
    FDJ.QUEST_PREREQ_CHAINS = { [9000] = { { id = 8906, name = "Just Compensation" } }, [8999] = { { id = 8905, name = "Just Compensation" } } }
    local step = { requiredItems = { { 16716, "Wildheart Belt", 3, "Tier 0" }, { 16717, "Wildheart Gloves", 3, "Tier 0" } } }
    FDJ.QUEST_PREREQ_DETAILS = { [8906] = step, [8905] = step }
    local box = { items = { { 227340, "Mender's Gloves and Belt Set", 3 } }, choice = true }
    FDJ.PREREQ_REWARD_ITEMS_FALLBACK = { [8906] = box, [8905] = box }
    -- Loot several bosses share isn't in any boss's own list.
    ForeverDungeonJournal_NS.GetBossSharedLoot = function(dungeon, boss)
        if dungeon == "Scholomance" and boss.name == "Darkmaster Gandling" then
            return { { 271718, "Linken's Boots of Iron", "Feet, Mail", 3 } }
        end
    end
    table.insert(DB.Stratholme.bosses, { name = "Recipes", trash = true, recipeTab = true,
        loot = { { 18723, "Animated Chain Necklace", "Neck", 3 } } })
    ForeverDungeonJournal_NS.ORDER = { "Scholomance", "Stratholme", "Loot Filter Results", "__FDJ_RECIPE_SEARCH__" }
end
-- Questie's database: field functions on global tables.
bit = { band = function(a, b)
    local r, p = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end }
LibQuestieDB = { Enum = { factionRaceMasks = { Alliance = 77, Horde = 178 } } }
local MANY = {}
for i = 1, 40 do MANY[i] = 5000 + i end
local QITEMS = {
    [16058] = { questRewards = { 5944 } },                      -- a quest outside any dungeon
    [15805] = { questRewards = { 9001, 9002 } },                -- one quest per faction
    [13178] = { questRewards = { 9003 } },                      -- the journal has this quest already
    [18525] = { npcDrops = { 11486 } },                         -- a boss the journal mock doesn't list
    [18723] = { npcDrops = { 10439 } },                         -- the journal has this drop already
    [13954] = { npcDrops = MANY },                              -- dropped by everything
    [18470] = { objectDrops = { 179501 }, questRewards = { 7507 } },
    [272439] = { vendors = { 227853 } },
    [18386] = { vendors = { 3000, 3001 } },                     -- sold, price not known
    [18330] = { questRewards = { 7484 } },                      -- arcanums: a libram hand-in each
    [11645] = { questRewards = { 4484 } }, [11647] = { questRewards = { 4484 } },
}
ItemDB = setmetatable({}, { __index = function(_, field)
    return function(id) return QITEMS[id] and QITEMS[id][field] or nil end
end })
-- Questie finds items by name; its index is built in steps inside the caller's coroutine.
INDEX_STEPS = 0
rawset(ItemDB, "BuildNameIndexAsync", function()
    for _ = 1, 2 do
        INDEX_STEPS = INDEX_STEPS + 1
        coroutine.yield()
    end
end)
rawset(ItemDB, "IdsByName", function(name)
    local ids = {}
    for id, n in pairs(NAMES) do if n == name then ids[#ids + 1] = id end end
    table.sort(ids)
    return #ids > 0 and ids or nil
end)
-- The quest's items without amounts, as Questie has them; one quest has its objective text.
local QOBJECTIVES = {
    [7484] = { nil, nil, { { 18333, nil, 0 }, { 18335, nil, 0 }, { 14344, nil, 0 }, { 12753, nil, 0 } } },
    [4484] = { nil, nil, { { 11754, nil, 0 }, { 11737, nil, 0 }, { 11951, nil, 0 }, { 11563, nil, 0 } } },
}
local QTEXT = { [7484] = { "Bring a Libram of Focus, 1 Pristine Black Diamond, 4 Large Brilliant Shards, and 2 Skin of Shadow "
    .. "to Lorekeeper Lydros in Dire Maul to receive an Arcanum of Focus." } }
MONEY = 10000
function GetMoney() return MONEY end
GAME_OBJECTIVES = {}
C_QuestLog = { GetQuestObjectives = function(id) return GAME_OBJECTIVES[id] end,
    IsQuestFlaggedCompleted = function(id) return QDONE[id] == true end }
local QUESTS = {
    [7484] = { "Libram of Focus", 0, 2557 }, [4484] = { "Libram of Voracity", 0, 46 },
    [5944] = { "In Dreams", 0, 28 }, [9001] = { "For the Horde", 178, 0 }, [9002] = { "Penelope's Errand", 77, -22 },
    [9003] = { "For Everyone", 0, 2017 }, [7507] = { "Nostro's Compendium", 0, 2557 },
}
QuestDB = {
    name = function(id) return QUESTS[id] and QUESTS[id][1] end,
    requiredRaces = function(id) return QUESTS[id] and QUESTS[id][2] end,
    zoneOrSort = function(id) return QUESTS[id] and QUESTS[id][3] end,
    objectives = function(id) return QOBJECTIVES[id] end,
    objectivesText = function(id) return QTEXT[id] end,
}
local NPCS = {
    [11486] = { "Prince Tortheldrin", 2557 }, [10439] = { "Ramstein the Gorger", 2017 },
    [3000] = { "Horde Seller", 1637, "H" }, [3001] = { "Alliance Seller", 1519, "A" }, [227853] = { "Pix Xizzix", 33, "AH" },
}
NpcDB = {
    name = function(id) return NPCS[id] and NPCS[id][1] end,
    zoneID = function(id) return NPCS[id] and NPCS[id][2] end,
    friendlyToFaction = function(id) return NPCS[id] and NPCS[id][3] end,
}
ObjectDB = { name = function(id) return id == 179501 and "Knot Thimblejack's Cache" or nil end, zoneID = function() return 2557 end }
local AREAS = { [28] = "Western Plaguelands", [2557] = "Dire Maul", [2017] = "Stratholme", [1519] = "Stormwind City", [1637] = "Orgrimmar" }

function GetMerchantNumItems() return 1 end
function GetMerchantItemID() return 272439 end
C_MerchantFrame = { GetItemInfo = function() return { price = 150000 } end }
function GetMerchantItemCostInfo() return 1 end
function GetMerchantItemCostItem() return 1, 25, "|cffffffff|Hitem:226404::::|h[Tarnished Undermine Real]|h|r", nil end

-- Dual spec, read the way Forever gives it: two builds, each with points in the class's three trees.
SPEC = { n = 2, active = 1, spent = { { [1] = 5, [2] = 11, [3] = 35 }, { [1] = 14, [2] = 32, [3] = 5 } } }
function GetNumSpecGroups() return SPEC.n end
C_SpecializationInfo = {
    GetActiveSpecGroup = function() return SPEC.active end,
    GetCombatConfigIDForSpecGroup = function(g) return 100 + g end,
}
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 7 } } end,
    GetGroupDisplayInfoByTreeID = function() return {
        { groupID = 3, displayName = "Restoration", orderIndex = 3 },
        { groupID = 1, displayName = "Balance", orderIndex = 1 },
        { groupID = 2, displayName = "Feral Combat", orderIndex = 2 },
    } end,
    GetGroupCurrencyInfo = function(configID, ids)
        local out = {}
        for i, id in ipairs(ids) do
            out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = SPEC.spent[configID - 100][id] } } }
        end
        return out
    end,
}

local function ReadFile(path)
    local fh = assert(io.open(path, "rb"))
    local s = fh:read("*a")
    fh:close()
    return s
end
local SAMPLE = ReadFile(HERE .. "/sample.json")

---------------------------------------------------------
-- Load
---------------------------------------------------------
local NS = LoadAddon(ADDON_DIR, "GearList", {
    "Theme.lua", "Widgets.lua", "Window.lua", "Json.lua", "Core.lua", "Data/Vendors.lua", "Sources.lua", "TipTable.lua", "UI.lua", "Drops.lua", "Import.lua", "Config.lua",
})

-- JSON reader
local J = NS.Json
local v = J.Decode('{"a":[1,2.5,-3e2,true,false,null],"b":"q\\"\\u00f1\\n","c":{}}')
Check(v.a[1] == 1 and v.a[2] == 2.5 and v.a[3] == -300 and v.a[4] == true and v.a[5] == false and v.a[6] == false, "json: numbers, booleans, null")
Check(v.b == 'q"\195\177\n' and type(v.c) == "table", "json: escapes and \\u codes")
Check(not pcall(J.Decode, '{"a":[1,2'), "json: cut-off text is refused")
Check(not pcall(J.Decode, '{"a":1} extra'), "json: trailing text is refused")
Check(not pcall(J.Decode, "hello"), "json: plain words are refused")

-- Money: numbers with coin icons, no g/s/c letters
local function Plain(text) return (text:gsub("|T.-|t", "#")) end
Check(Plain(NS.Money(1234567)) == "123#" and Plain(NS.Money(63095)) == "6# 30#" and Plain(NS.Money(4550)) == "45# 50#" and Plain(NS.Money(7)) == "7#",
    "money: two biggest coins, as icons")
Check(Plain(NS.ShortMoney(250000)) == "25#" and Plain(NS.ShortMoney(63095)) == "6# 30#" and NS.Money(10000):find("UI-GoldIcon", 1, true)
    and not NS.Money(1234567):find("%d[gsc]"), "money: whole gold from 10 up in the cost column, no letters")

-- Reading the export
local set, err = NS.ParseExport(SAMPLE)
Check(set and #set.items == 17, "export: 17 items" .. (err and (" (" .. err .. ")") or ""))
Check(set.name == "resto" and set.phase == 1 and set.class == "DRUID" and set.forName == "testdruñ", "export: name, phase, class, character")
Check(set.items[1].slot == "HEAD" and set.items[4].slot == "BACK" and set.items[17].slot == "RANGED", "export: sorted into sheet order")
local nEnch, nMark = 0, 0
for _, e in ipairs(set.items) do
    if e.ench then nEnch = nEnch + 1 end
    if e.mark then nMark = nMark + 1 end
end
Check(nEnch == 10 and nMark == 3, "export: 10 enchants, 3 ticked on the site")
Check(select(2, NS.ParseExport("{}")) ~= nil and NS.ParseExport('{"items":[]}') == nil, "export: junk gives a reason, not a set")
Check(NS.ParseExport((SAMPLE:gsub("%s+", " "))) ~= nil, "export: one-line text reads the same")

-- A set typed in for a character before its first login is adopted at login.
GearListDB = {
    chars = { ["testdruñ-TestRealm"] = { name = "testdruñ", realm = "TestRealm", typed = true } },
    sets = { ["testdruñ-TestRealm"] = { set } },
}
set.imported = 1
EQUIPPED[5] = Link(22272, 8492)   -- chest, with the listed armor kit
EQUIPPED[13] = Link(18470)        -- listed as Trinket 2, worn as Trinket 1
BAGS[0][3] = Link(252551)         -- gloves in a bag, no enchant
BANK[16058] = 1                   -- ring in the bank
FireEvent("ADDON_LOADED", "GearList")
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD")
FlushTimers()
local db = GearListDB
local KEY = "Testdruñ-TestRealm"
Check(db.sets[KEY] and db.sets[KEY][1] == set and not db.sets["testdruñ-TestRealm"] and not db.chars["testdruñ-TestRealm"],
    "login: the typed-in name's list moved to the real character")
Check(db.chars[KEY] and db.chars[KEY].class == "DRUID" and not db.chars[KEY].typed, "login: character recorded")

local function Entry(id)
    for _, e in ipairs(NS.FindSet(KEY, "resto").items) do if e.id == id then return e end end
end
Check(Entry(22272).st == "equipped" and Entry(22272).est == true, "check: chest worn with the right enchant")
Check(Entry(18470).st == "equipped", "check: trinket counts in the other trinket slot")
Check(Entry(252551).st == "bags" and Entry(252551).est == false, "check: gloves in bags, enchant missing")
Check(Entry(16058).st == "bank" and Entry(16058).est == nil, "check: ring in the bank")
Check(Entry(252561).st == nil and not NS.ItemDone(Entry(252561)), "check: helm missing")
local have, total, eHave, eTotal = NS.Progress(NS.FindSet(KEY, "resto"))
Check(have == 4 and total == 17 and eHave == 1 and eTotal == 10, ("check: progress 4/17 and 1/10 (got %d/%d %d/%d)"):format(have, total, eHave, eTotal))

-- New gear and a new enchant get a chat line.
PRINTED = {}
BAGS[0][4] = Link(252561)
FireEvent("BAG_UPDATE_DELAYED")
FlushTimers()
Check(Entry(252561).st == "bags" and #PRINTED == 1 and PRINTED[1]:find("Living Crown", 1, true), "announce: helm picked up")
BAGS[0][3] = nil
EQUIPPED[10] = Link(252551, 2617)
FireEvent("PLAYER_EQUIPMENT_CHANGED", 10)
FlushTimers()
Check(Entry(252551).st == "equipped" and Entry(252551).est == true and #PRINTED == 2 and PRINTED[2]:find("Enchant Gloves", 1, true),
    "announce: gloves enchanted")
BAGS[0][4] = nil
FireEvent("BAG_UPDATE_DELAYED")
FlushTimers()

-- Sources
FireEvent("MERCHANT_SHOW")
local vend = db.vendors[272439]
Check(vend and vend.gold == 150000 and vend.costs[1].id == 226404 and vend.costs[1].n == 25 and vend.npc == "Tester",
    "sources: vendor price read at the merchant")
local src = NS.ItemSource(272439, true)
Check(src.parts[1] == "Booty Bay, Tester" and src.icon == NS.SOURCE_ICON.vendor and src.cost:find("ff606025|r|T1:", 1, true) and src.cost:find(NS.ShortMoney(150000), 1, true),
    "sources: vendor in the source text, token and gold in the cost (" .. src.cost .. ")")
src = NS.ItemSource(252561, true)
local all = table.concat(src.parts, " | ")
Check(all == "Leatherworking 300 | BoE" and src.plan == "craft" and src.cost:find(" %(Materials%)$") and src.cost:find(NS.ShortMoney(500000), 1, true) == 1,
    "sources: crafted and BoE, cost is the cheaper route (" .. src.cost .. ")")
-- A priced list among the tooltip lines, and one of its rows by name.
function TipTableOf(source, title)
    for _, l in ipairs(source and source.tip or {}) do
        if l.table and (not title or l.table.title == title) then return l.table end
    end
end
function TRow(t, name)
    for _, r in ipairs(t and t.rows or {}) do if r.name == name then return r end end
end
local tip = {}
for _, l in ipairs(src.tip) do
    if not l.table then tip[#tip + 1] = l[1] .. " = " .. tostring(l[2]) end
end
tip = table.concat(tip, "\n")
Check(tip:find("Elf Vendor", 1, true) and not tip:find("Orc Vendor", 1, true), "sources: pattern seller for your faction only")
local mats = TipTableOf(src)
Check(mats and mats.title == "Reagents:" and #mats.rows == 3 and TRow(mats, "Rugged Leather").n == 20 and TRow(mats, "Rugged Leather").each == 5000
    and TRow(mats, "Rugged Leather").have == 0 and TRow(mats, "item 99999").each == nil, "sources: materials as a priced list, the unpriced one without a price")
src = NS.ItemSource(18723, true)
Check(src.parts[1] == "Stratholme, Ramstein the Gorger" and src.icon == NS.SOURCE_ICON.drop, "sources: dungeon drop, dungeon first, skull icon")
src = NS.ItemSource(13178, true)
Check(src.parts[1] == "For Everyone" and src.icon == NS.SOURCE_ICON.quest and src.tip[1][1] == "Stratholme, Quest: For Everyone"
    and not table.concat(NS.ItemSource(13954, true).parts, " | "):find("Horde Only", 1, true), "sources: quest reward, other faction's left out")
src = NS.ItemSource(272413, true)
Check(src.rep == "|cffff6060Argent Dawn - Revered|r", "sources: unmet reputation in red, in its own text")
-- The built-in table: nobody has opened this vendor.
src = NS.ItemSource(272429, true)
Check(src.parts[1] == "Tarnished Real vendor" and src.icon == NS.SOURCE_ICON.vendor and src.tip[1][1] == "Sold by Pix Xizzix (Stranglethorn Vale)" and src.cost == "50 Tarnished Undermine Real" and src.plan == "vendor",
    "sources: built-in price for an item no merchant window has shown (" .. tostring(src.cost) .. ")")
C_Map = { GetAreaInfo = function(id) return id == 33 and "Schlingendorntal" or nil end }
Check(NS.ItemSource(12252, true).parts[1] == "Schlingendorntal, Zarena Cromwind", "sources: the game names the zone when it can")
C_Map = nil
src = NS.ItemSource(278469, true)
Check(src.parts[1] == "Honor vendor" and src.cost == "10500 Honor Points |cffff606010|r|T12345:12:12:0:0|t",
    "sources: honor and marks, the mark as a count and its icon (" .. tostring(src.cost) .. ")")
Check(NS.ItemSource(272439, true).parts[1] == "Booty Bay, Tester", "sources: what the merchant window showed beats the built-in table")
src = NS.ItemSource(226780, true)
Check(src.parts[1] == "Vendor" and src.cost == NS.ShortMoney(250000) and src.plan == "vendor", "sources: built-in gold price, seller not named (" .. tostring(src.cost) .. ")")
src = NS.ItemSource(12252, true)
Check(src.parts[1] == "Zarena Cromwind" and src.cost == NS.ShortMoney(63095), "sources: built-in gold price with its seller (" .. tostring(src.cost) .. ")")
local nBuilt = 0
for _ in pairs(NS.VENDORS) do nBuilt = nBuilt + 1 end
Check(nBuilt > 2000, "sources: built-in table has " .. nBuilt .. " items")
local es = NS.EnchSource(Entry(18525), true)
Check(es and es.parts[1]:find("^Enchanting 300"), "sources: enchant materials from its recipe")

-- Questie: quests and drops the journal doesn't have
C_Map = { GetAreaInfo = function(id) return AREAS[id] end }
src = NS.ItemSource(16058, true)
Check(src.parts[1] == "In Dreams" and src.icon == NS.SOURCE_ICON.quest and src.tip[1][1] == "Western Plaguelands, Quest: In Dreams",
    "questie: quest reward outside a dungeon, name in the row, zone in the tooltip")
src = NS.ItemSource(15805, true)
Check(#src.parts == 1 and src.parts[1] == "Penelope's Errand", "questie: your faction's quest only (" .. table.concat(src.parts, " | ") .. ")")
src = NS.ItemSource(13178, true)
Check(#src.parts == 1 and src.parts[1] == "For Everyone", "questie: a quest the journal already has isn't listed twice")
Check(NS.ItemSource(18525, true).parts[1] == "Dire Maul, Prince Tortheldrin", "questie: drop from a boss the journal doesn't list")
src = NS.ItemSource(18723, true)
Check(#src.parts == 1 and src.parts[1] == "Stratholme, Ramstein the Gorger", "questie: a drop the journal already has isn't listed twice")
Check(NS.ItemSource(13954, true).parts[1] == "World drop" and NS.ItemSource(13954, true).icon == NS.SOURCE_ICON.world, "questie: dropped by 40 creatures is a world drop")
src = NS.ItemSource(18470, true)
Check(src.parts[1] == "Nostro's Compendium" and src.parts[2] == "Dire Maul, Knot Thimblejack's Cache", "questie: quest and object drop")
src = NS.ItemSource(18386, true)
Check(src.parts[2] == "Stormwind City, Alliance Seller" and src.cost == nil, "questie: your side's vendor when no price is known")
Check(#NS.ItemSource(272439, true).parts == 1, "questie: no second vendor line when the price is known")
C_Map = nil

-- Enchants: what one takes and whether you have it
do
    local function Has(src, text)
        for _, line in ipairs(src and src.tip or {}) do
            if line[1] and line[1]:find(text, 1, true) then return line end
        end
    end
    Check(INDEX_STEPS == 2, "enchants: Questie's name index is built in steps at login, before the first hover")

    -- A spell an enchanter casts: its recipe's materials (2 Illusion Dust at 90 silver each).
    local bracer = Entry(18525)
    local es = NS.EnchSource(bracer, true)
    local dust = TRow(es.reagents, "Illusion Dust")
    Check(es.reagents.title == "Reagents:" and dust.n == 2 and dust.each == 9000 and dust.have == 0 and not TipTableOf(es),
        "enchants: an enchanter's materials as a priced list, kept apart for the spell's Reagents line")
    Check(Has(es, "Still to get: 2 Illusion Dust") and Has(es, "more than you have") and Has(es, "more than you have")[2] == NS.Money(18000)
        and not es.ready, "enchants: missing materials are named, with what buying them takes beyond your gold")
    MONEY = 500000
    es = NS.EnchSource(bracer, true)
    Check(Has(es, "Your gold covers buying them") and not Has(es, "more than you have"), "enchants: or that your gold covers them")
    BAGS[0][7], BAGS[0][8] = Link(16204), Link(16204)
    es = NS.EnchSource(bracer, true)
    Check(Has(es, "Ready: you have everything") and not Has(es, "Still to get") and es.ready == true, "enchants: ready with the materials in your bags")
    Check(TRow(es.reagents, "Illusion Dust").have == 2 and not Has(NS.EnchSource(bracer, false), "Ready")
        and TRow(NS.EnchSource(bracer, false).reagents, "Illusion Dust").have == nil, "enchants: no counts or verdict on another character's list")
    bracer.emark = true
    Check(not Has(NS.EnchSource(bracer, true), "Ready"), "enchants: no verdict once the enchant is ticked")
    bracer.emark = nil
    BAGS[0][7], BAGS[0][8] = nil, nil

    -- An item you use: found by the enchant's name, then how to get the item.
    local helm = Entry(252561)
    es = NS.EnchSource(helm, true)
    Check(es and es.item == 18330 and es.tip[1][1] == "Put on with an item: Arcanum of Focus" and Has(es, "Quest: Libram of Focus"),
        "enchants: an arcanum is found as an item, with the quest that gives it")
    local hand = TipTableOf(es, "To hand in for Libram of Focus:")
    Check(hand and TRow(hand, "Libram of Focus").n == 1 and TRow(hand, "Pristine Black Diamond").n == 1
        and TRow(hand, "Large Brilliant Shard").n == 4 and TRow(hand, "Skin of Shadow").n == 2, "enchants: hand-in amounts read from the quest's text")
    Check(Has(es, "Still to get: 1 Libram of Focus, 1 Pristine Black Diamond, 4 Large Brilliant Shard, 2 Skin of Shadow")
        and Has(es, "No auction price for them"), "enchants: what's still to hand in")
    BAGS[0][7], BAGS[0][8], BAGS[0][9] = Link(18333), Link(18335), Link(12753)
    es = NS.EnchSource(helm, true)
    hand = TipTableOf(es, "To hand in for Libram of Focus:")
    Check(Has(es, "Still to get: 4 Large Brilliant Shard") and TRow(hand, "Libram of Focus").have == 1
        and TRow(hand, "Large Brilliant Shard").have == 0, "enchants: each hand-in item says how many you have")
    BAGS[0][7], BAGS[0][8], BAGS[0][9] = nil, nil, nil
    BANK[18330] = 1
    es = NS.EnchSource(helm, true)
    Check(es.ready and Has(es, "Ready: you have it in the bank") and #es.tip == 2, "enchants: ready when you have the item itself")
    BANK[18330] = nil

    -- Five arcanums share one name; the one whose use casts the enchant's spell is the one.
    local e = { id = 1, name = "Hat", slot = "HEAD", ench = { id = 1510, spell = 15406, name = "Lesser Arcanum of Voracity" } }
    es = NS.EnchSource(e, true)
    Check(es and es.item == 11647, "enchants: same-named items are told apart by the spell they cast")
    Check(TRow(TipTableOf(es), "Whipper Root Tuber") and TRow(TipTableOf(es), "Whipper Root Tuber").n == nil
        and Has(es, "can't be called ready") and not Has(es, "Ready:"),
        "enchants: amounts nobody gives show as ?, and it isn't called ready")
    -- The game answers: two rows name their item, the other two are matched by their place.
    GAME_OBJECTIVES[4484] = {
        { text = "Black Diamond: 0/1", type = "item", numRequired = 1 },
        { text = "", type = "item", numRequired = 1 },
        { text = "Whipper Root Tuber: 0/4", type = "item", numRequired = 4 },
        { text = "", type = "item", numRequired = 4 },
    }
    es = NS.EnchSource(e, true)
    hand = TipTableOf(es, "To hand in for Libram of Voracity:")
    Check(TRow(hand, "Libram of Voracity").n == 1 and TRow(hand, "Whipper Root Tuber").n == 4 and TRow(hand, "Crystal Force").n == 4
        and Has(es, "Still to get: 1 Black Diamond, 1 Libram of Voracity, 4 Whipper Root Tuber, 4 Crystal Force"),
        "enchants: hand-in amounts from the game's own objectives")
    Check(NS.EnchSource({ id = 2, name = "x", slot = "HEAD", ench = { id = 9, spell = 9, name = "Nothing Has This Name" } }, true) == nil,
        "enchants: nothing added for an enchant no recipe or item matches")
end

-- Tooltip note
local lines = {}
GameTooltip.AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. ": " .. r end
TIP_HOOK(GameTooltip, { id = 18723 })
Check(#lines == 1 and lines[1] == "Gear list: resto, Neck", "tooltip: listed item gets a line")
TIP_HOOK(GameTooltip, { id = 1 })
Check(#lines == 1, "tooltip: other items get nothing")
db.tooltip = false
TIP_HOOK(GameTooltip, { id = 18723 })
Check(#lines == 1, "tooltip: off when unticked")
db.tooltip = true

---------------------------------------------------------
-- Windows
---------------------------------------------------------
local function ListOf(frame)
    for _, c in ipairs(frame.body._children) do if c.rows then return c end end
end
Check(SLASH_GEARLIST3 == "/gl", "slash: /gl is registered")
SlashCmdList.GEARLIST("")
Check(GearListFrame and GearListFrame:IsShown(), "window: /gearlist opens it")
local list = ListOf(GearListFrame)
Check(list and #list.data == 17, "window: 17 rows of data")
local row = list.rows[1]
Check(row.item and row.item.slot == "HEAD" and row.text:GetText():find("Living Crown", 1, true)
    and row.slot:GetText() == "Head" and row.info:GetText():find("^Leatherworking 300"),
    "window: first row is the helm with its source")
Check(row.ench:GetText() == "Arcanum of Focus" and row.enchHit:IsShown(), "window: enchant column")
Check(list.rows[6].item.slot == "WRISTS" and list.rows[6].ench:GetText() == "Bracer - Healing Power", "window: enchant names lose their first word")
Check(row.cost:GetText():find(" %(Materials%)$") and not row.cost:GetText():find("^mats") and row.rep:GetText() == "", "window: cost column")
Check(list.rows[4].item.slot == "BACK" and list.rows[4].rep:GetText():find("Argent Dawn - Revered", 1, true) and list.rows[4].info:GetText():find("^Tarnished Real vendor")
    and list.rows[4].cost:GetText():find("^75"), "window: reputation column, built-in vendor price")
Check(list.rows[5].cost:GetText() == "" and list.rows[5].rep:GetText() == "" and not list.rows[5].sicon:IsShown(), "window: finished rows have no cost, rep or source icon")
Check(row.sicon:IsShown() and list.rows[2].sicon:IsShown(), "window: source icon on rows still to get")
Check(list.rows[5].have:IsShown() and list.rows[5].ehave:IsShown() and not row.have:IsShown() and not row.ehave:IsShown(),
    "window: rows you have are tinted, missing ones aren't")
Check(list.rows[5].info:GetText() == "Equipped" and list.rows[2].info:GetText():find("^Stratholme, Ramstein the Gorger"), "window: where it is, or how to get it")
row:GetScript("OnEnter")(row)
row.enchHit:GetScript("OnEnter")(row.enchHit)

-- Hand ticks
row:Click("RightButton")
Check(Entry(252561).mark == true and row.info:GetText() == "Ticked", "window: right-click ticks by hand")
Check(row.have:IsShown() and not row.ehave:IsShown(), "window: item half tinted, enchant half waits for the enchant")
row:Click("RightButton")
Check(Entry(252561).mark == nil and row.info:GetText():find("Leatherworking", 1, true), "window: right-click again unticks")
row.enchHit:Click("RightButton")
Check(Entry(252561).emark == true, "window: enchant ticks on its own")
row.enchHit:Click("RightButton")

-- Sorting by clicking a column's name
local H = GearListFrame.sortHeaders
H.name:Click()
Check(db.sortKey == "name" and not db.sortDesc and list.rows[1].item.name == "Animated Chain Necklace", "sort: by item name")
H.name:Click()
Check(db.sortDesc and list.rows[1].item.name == "Verdant Footpads", "sort: the same header again reverses it")
H.src:Click()
Check(db.sortKey == "src" and not db.sortDesc and NS.ItemSource(list.rows[1].item.id, true).kind == "drop"
    and NS.ItemDone(list.data[#list.data]), "sort: by source kind, drops first, rows you have last")
H.src:Click()
Check(NS.ItemDone(list.data[#list.data]) and not NS.ItemDone(list.rows[1].item), "sort: rows you have stay last when reversed")
H.cost:Click()
Check(list.rows[1].item.id == 272413 and list.rows[2].item.id == 272429, "sort: by cost, currencies first and the dearest on top")
H.rep:Click()
Check(list.rows[1].item.id == 272413, "sort: by reputation, rows that need one first")
H.ench:Click()
Check(list.rows[1].item.ench and list.rows[1].item.ench.name == "Arcanum of Focus" and list.data[#list.data].ench == nil, "sort: by enchant, slots without one last")
H.info:Click()
Check(db.sortKey == "info", "sort: by details")
H.slot:Click()
Check(db.sortKey == "slot" and not db.sortDesc and list.rows[1].item.slot == "HEAD" and list.rows[17].item.slot == "RANGED", "sort: Slot puts the sheet order back")
H.slot:Click()
Check(not db.sortDesc and list.rows[1].item.slot == "HEAD", "sort: Slot never reverses")

-- Filters from a right-click on a column's name
local F, opts = GearListFrame, nil
local function Has(items, value)
    for _, it in ipairs(items) do if it.value == value then return it end end
end
H.src:Click("RightButton") -- opens the menu
opts = F.filterOptions("src")
Check(opts[1].value == false and Has(opts, "drop") and Has(opts, "quest") and Has(opts, "currency") and Has(opts, "craft")
    and not Has(opts, "@clear"), "filter: source menu offers the kinds this list has")
F.setFilter("src", "quest")
local allQuest = #list.data > 0
for _, e in ipairs(list.data) do if NS.ItemSource(e.id, true).kind ~= "quest" then allQuest = false end end
Check(allQuest and H.src.mark:IsShown() and not H.name.mark:IsShown(), "filter: only quest rows left (" .. #list.data .. "), header marked")
Check(Has(F.filterOptions("cost"), "@clear"), "filter: other menus offer Clear every filter")
F.setFilter("ench", "todo")
local n2 = #list.data
local both = true
for _, e in ipairs(list.data) do if not e.ench or NS.EnchDone(e) then both = false end end
Check(both and n2 <= 4, "filter: columns combine (" .. n2 .. " quest rows with an enchant to do)")
F.setFilter("src", "@clear")
Check(#list.data == 17 and not H.src.mark:IsShown() and not H.ench.mark:IsShown(), "filter: Clear every filter restores the list")
F.setFilter("info", "Stratholme")
Check(#list.data == 2 and Has(F.filterOptions("info"), "Scholomance") and not Has(F.filterOptions("info"), "For Everyone"),
    "filter: details by place (" .. #list.data .. " from Stratholme), quest names aren't places")
F.setFilter("info", false)
F.setFilter("cost", "Tarnished Undermine Real")
-- Two from the built-in table and the one the mock merchant sold for the same token.
Check(#list.data == 3 and Has(F.filterOptions("cost"), "gold") and Has(F.filterOptions("cost"), "any"), "filter: cost by currency (" .. #list.data .. " rows)")
F.setFilter("cost", false)
F.setFilter("rep", "Argent Dawn")
Check(#list.data == 1 and list.rows[1].item.id == 272413, "filter: reputation by faction")
F.setFilter("rep", false)
F.setFilter("name", "have")
Check(#list.data == 4, "filter: items you have (" .. #list.data .. ")")
F.setFilter("name", false)
F.setFilter("slot", "jewel")
Check(#list.data == 5, "filter: neck, rings and trinkets (" .. #list.data .. ")")
F.setFilter("src", "auction")
Check(#list.data == 0, "filter: nothing matching shows the note, not an error")
F.setFilter("slot", "@clear")
Check(#list.data == 17, "filter: all clear again")

-- Where you are: rows you can get here are washed blue
local IN, ZONE = nil, "Booty Bay"
function IsInInstance() return IN ~= nil, IN and "party" or "none" end
function GetInstanceInfo() return IN end
function GetRealZoneText() return ZONE end
local function HereRows()
    local n, ids = 0, {}
    for _, r in ipairs(list.rows) do
        if r.item and r:IsShown() and r.here:IsShown() then n = n + 1; ids[r.item.id] = true end
    end
    return n, ids
end
NS.Changed()
local nHere, hereIds = HereRows()
Check(nHere == 1 and hereIds[272439] and GearListFrame.nsTitle:GetText() == "Gear List: 1 item to get in Booty Bay",
    "here: the vendor in your zone (" .. nHere .. " row, title says so)")
IN, ZONE = "Stratholme", "Stratholme"
FireEvent("ZONE_CHANGED_NEW_AREA")
FlushTimers()
nHere, hereIds = HereRows()
Check(nHere == 3 and hereIds[13360] and hereIds[18723] and hereIds[13178] and list.rows[2].hereBar:IsShown()
    and GearListFrame.nsTitle:GetText() == "Gear List: 3 items to get in Stratholme", "here: inside a dungeon, its drops and quest reward (" .. nHere .. " rows)")
Check(not list.rows[5].here:IsShown(), "here: a row you already have isn't highlighted")
ForeverDungeonJournal_NS.DUNGEON_SEARCH_ALIASES = { ["Sunken Temple"] = { "st", "sunken", "temple of atal'hakkar" } }
Check(NS.IsHere({ "Stratholme: Living" }, { "Stratholme" }) and NS.IsHere({ "Dire Maul: East" }, { "Dire Maul" })
    and NS.IsHere({ "Lower Blackrock Spire" }, { "Blackrock Spire" }) and NS.IsHere({ "The Deadmines" }, { "Deadmines" })
    and NS.IsHere({ "Sunken Temple" }, { "The Temple of Atal'Hakkar" }), "here: the journal's dungeon names match the game's")
Check(not NS.IsHere({ "Scholomance" }, { "Stratholme" }) and not NS.IsHere({ "Blackrock Depths" }, { "Blackrock Spire" })
    and not NS.IsHere({ "Sunken Temple" }, { "st" }), "here: other dungeons don't")
db.tab = "dungeons"
NS.Changed()
local dh = GearListFrame.dungeonList
Check(dh.rows[1].text:GetText():find("Stratholme", 1, true) and dh.rows[1].text:GetText():find("you are here", 1, true)
    and dh.rows[2].band:IsShown() and dh.rows[4].band:IsShown(), "here: Dungeons tab marks the dungeon you're in and its rows")
Check(dh.rows[5].text:GetText():find("Scholomance", 1, true) and not dh.rows[5].text:GetText():find("you are here", 1, true)
    and not dh.rows[6].band:IsShown() and not dh.rows[7].band:IsShown(), "here: other dungeons and the note stay plain")
db.tab = "gear"
IN, ZONE = nil, "Elwynn Forest"
FireEvent("ZONE_CHANGED_NEW_AREA")
FlushTimers()
Check(HereRows() == 0 and GearListFrame.nsTitle:GetText() == "Gear List", "here: nothing highlighted where nothing drops")

-- Dungeons view
local rows, others = NS.DungeonRows(NS.FindSet(KEY, "resto"))
Check(rows[1].dungeon == "Stratholme" and rows[1].count == 3 and rows[5].dungeon == "Scholomance" and rows[5].count == 1,
    "dungeons: the one with the most wanted items comes first")
Check(rows[2].who == "Baroness Anastari" and rows[2].first and rows[2].e.id == 13360 and rows[3].who == "Ramstein the Gorger"
    and rows[4].who == "Quest: For Everyone" and rows[6].who == "Darkmaster Gandling", "dungeons: bosses in dungeon order, quests after")
Check(others == 9, "dungeons: " .. tostring(others) .. " missing items have no dungeon source")
local pages = 0
for _, r in ipairs(rows) do
    if r.dungeon and r.dungeon ~= "Stratholme" and r.dungeon ~= "Scholomance" then pages = pages + 1 end
    if r.who == "Recipes" then pages = pages + 1 end
end
Check(#rows == 6 and pages == 0, "dungeons: the journal's loot filter and recipe pages aren't listed as dungeons")
local cloak, ward = NS.ItemSource(278317, true), NS.ItemSource(279518, true)
Check(cloak.parts[1] == "Hyjal Summit, Elder Minderel" and cloak.kind == "drop" and cloak.places[1] == "Hyjal Summit",
    "sources: a raid boss's drop, though the journal's dungeon list has no raids: " .. tostring(cloak.parts[1]))
Check(ward.parts[1] == "Hyjal Summit, Trash Drops", "sources: a raid's trash drop")
local amulet = NS.ItemSource(16309, true)
Check(amulet.kind == "quest" and amulet.parts[1] == "Blood of the Black Dragon Champion",
    "sources: a quest chain page's reward, kept apart from its main rewards")
local boots = NS.ItemSource(271718, true)
Check(boots.parts[1] == "Scholomance, Darkmaster Gandling" and #boots.journal == 1, "sources: loot the journal keeps as shared between bosses")
local neck = NS.ItemSource(18723, true)
Check(#neck.places == 1 and neck.places[1] == "Stratholme" and #neck.journal == 1, "sources: one source for the necklace, its real dungeon")
db.tab = "dungeons"
NS.Changed()
local dl = GearListFrame.dungeonList
Check(dl:IsShown() and not list:IsShown() and #dl.data == 7, "dungeons: tab swaps the whole view (" .. #dl.data .. " rows)")
Check(dl.rows[1].text:GetText():find("Stratholme", 1, true) and dl.rows[1].count:GetText() == "3 items"
    and dl.rows[2].boss:GetText() == "Baroness Anastari" and dl.rows[2].slot:GetText() == "Main hand", "dungeons: header and boss rows")
Check(dl.rows[7].text:GetText():find("9 more missing items", 1, true), "dungeons: note for the rest")
dl.rows[2]:GetScript("OnEnter")(dl.rows[2])
dl.rows[1]:Click()
db.tab = "gear"
NS.Changed()
Check(list:IsShown() and not dl:IsShown() and #list.data == 17, "dungeons: back to the gear view")

db.showDone = false
NS.Changed()
Check(#list.data == 13, "window: the 4 finished slots hidden (" .. #list.data .. " left)")
db.showDone = true
NS.Changed()

-- Import window: paste, preview, replace
SlashCmdList.GEARLIST("import")
Check(GearListImport and GearListImport:IsShown(), "import: opens")
local edit
local function FindEdit(f)
    for _, c in ipairs(f._children) do
        if c._type == "EditBox" and c._scripts.OnTextChanged then edit = c end
        FindEdit(c)
    end
end
FindEdit(GearListImport)
Check(edit ~= nil, "import: paste box found")
Entry(13178).mark = true -- a hand tick that should survive the replace
edit:SetText(SAMPLE)
edit:GetScript("OnTextChanged")(edit)
GearListImport:GetScript("OnUpdate")(GearListImport, 1)
local importBtn, preview
for _, c in ipairs(GearListImport.body._children) do
    if c._type == "Button" and (c:GetText() == "Replace" or c:GetText() == "Import") then importBtn = c end
end
for _, r in ipairs(GearListImport.body._regions) do
    if r._type == "FontString" and tostring(r:GetText()):find("17 items", 1, true) then preview = r end
end
Check(preview and preview:GetText():find("10 enchants", 1, true) and preview:GetText():find("already has a list", 1, true), "import: preview describes the set")
Check(importBtn and importBtn:GetText() == "Replace", "import: button says Replace for a same-named list")
PRINTED = {}
importBtn:Click()
Check(#db.sets[KEY] == 1 and db.sets[KEY][1] ~= set and PRINTED[1] and PRINTED[1]:find("Replaced", 1, true), "import: replaced in place")
Check(Entry(13178).mark == true and Entry(22272).st == "equipped", "import: hand tick kept, gear checked again")
Check(not GearListImport:IsShown() and GearListFrame:IsShown(), "import: closes and shows the list")

-- A list for a character that hasn't been logged in
local alt = NS.AddTypedChar("Altmage")
local altSet = NS.ParseExport(SAMPLE)
NS.SaveSet(alt, altSet, "healing")
Check(alt == "Altmage-TestRealm" and db.sets[alt][1].name == "healing" and db.sets[alt][1].items[1].st == nil, "alt: list filed under the typed name, unchecked")
NS.ShowMain(alt, "healing")
Check(#list.data == 17 and list.rows[5].info:GetText() ~= "Equipped", "alt: its list shows without your gear")
Check(GearListFrame.nsTitle:GetText():find("Altmage, not checked", 1, true), "alt: title says it hasn't been checked")
lines = {}
TIP_HOOK(GameTooltip, { id = 18723 })
Check(#lines == 2 and lines[2] == "Gear list: Altmage: healing, Neck", "tooltip: alt's list named")
NS.DeleteSet(alt, "healing")
Check(not db.sets[alt] and not db.chars[alt], "alt: deleting its last list forgets the typed name")
Check(#list.data == 17 and list.rows[1].item == Entry(252561), "window: falls back to your own list")

-- Dual spec: lists tied to a spec, a button for each, and the list follows the spec you're in
local T = GearListFrame.specTabs
local resto = NS.FindSet(KEY, "resto")
Check(db.chars[KEY].specs.n == 2 and db.chars[KEY].specs.active == 1 and NS.SpecName(KEY, 1) == "Restoration"
    and NS.SpecName(KEY, 2) == "Feral Combat", "spec: both builds read and named after their biggest tree")
Check(T[1]:IsShown() and T[2]:IsShown() and T[1].text:GetText() == "Restoration" and T[2].text:GetText() == "Feral Combat"
    and not T[1].line:IsShown() and not T[2].line:IsShown(), "spec: a button for each, neither lit while no list is tied")
Check(resto.pointsName == "Restoration EP" and NS.GuessSpec(KEY, resto) == 1 and NS.GuessSpec(KEY, { name = "feral tank" }) == 2
    and NS.GuessSpec(KEY, { name = "pre-raid" }) == nil and NS.GuessSpec(KEY, { name = "resto and feral" }) == nil,
    "spec: guessed from the list's names, not when neither or both fit")
local so = F.specOptions(1)
Check(#so == 2 and so[1].value == "resto" and so[2].value == false, "spec: a spec's menu offers each list, then none")
T[1]:Click() -- no list yet: opens that menu
F.setSpecList(1, "resto")
Check(resto.spec == 1 and T[1].line:IsShown() and not T[2].line:IsShown(), "spec: list tied, its button lit")
T[1]:GetScript("OnEnter")(T[1])

-- A second list, imported: the spec is picked from its names, and the name typed in is kept
local FERAL = SAMPLE:gsub('"name": "resto"', '"name": "feral"'):gsub("Restoration EP", "Feral EP")
SlashCmdList.GEARLIST("import")
edit:SetText(FERAL)
edit:GetScript("OnTextChanged")(edit)
GearListImport:GetScript("OnUpdate")(GearListImport, 1)
local specDD = GearListImport.specDD
Check(specDD.text:GetText() == "Feral Combat" and specDD:IsEnabled(), "import: spec picked from the export's names (" .. tostring(specDD.text:GetText()) .. ")")
local nameEdit
for _, c in ipairs(GearListImport.body._children) do
    if c._type == "EditBox" and c._scripts.OnEnterPressed then nameEdit = c end
end
nameEdit:SetText("kitty")
nameEdit:GetScript("OnEnterPressed")(nameEdit)
for _, c in ipairs(GearListImport.body._children) do
    if c._type == "Button" and (c:GetText() == "Replace" or c:GetText() == "Import") then importBtn = c end
end
Check(importBtn:GetText() == "Import", "import: a new name is a new list")
importBtn:Click()
local kitty = NS.FindSet(KEY, "kitty")
Check(#db.sets[KEY] == 2 and kitty and kitty.spec == 2 and resto.spec == 1, "import: filed under the typed name, tied to the second spec")
Check(list.rows[1].item == kitty.items[1] and T[2].line:IsShown() and not T[1].line:IsShown(), "spec: the new list is on screen, its button lit")
T[1]:Click()
Check(list.rows[1].item == resto.items[1] and db.active[KEY] == "resto" and T[1].line:IsShown(), "spec: a click shows the other spec's list")

SPEC.active = 2
FireEvent("ACTIVE_TALENT_GROUP_CHANGED")
FlushTimers()
Check(db.chars[KEY].specs.active == 2 and db.active[KEY] == "kitty" and list.rows[1].item == kitty.items[1] and T[2].line:IsShown(),
    "spec: switching spec in game switches the list")
T[1]:Click()
FireEvent("PLAYER_TALENT_UPDATE")
FlushTimers()
Check(db.active[KEY] == "resto" and list.rows[1].item == resto.items[1], "spec: it only follows a switch, a list you opened stays up")

NS.SaveSet(KEY, NS.ParseExport(FERAL), "kitty")
kitty = NS.FindSet(KEY, "kitty")
Check(kitty.spec == 2, "spec: replacing a list keeps its spec")
F.setSpecList(1, "kitty")
Check(kitty.spec == 1 and resto.spec == nil and Has(F.specOptions(2), "kitty").label:find("Restoration", 1, true),
    "spec: one list per spec, a list given to the other spec moves")
F.setSpecList(1, false)
Check(kitty.spec == nil and not T[1].line:IsShown() and not T[2].line:IsShown(), "spec: No list unties it")
NS.DeleteSet(KEY, "kitty")
NS.ShowMain(KEY, "resto")

SPEC.n, SPEC.active = 1, 1
FireEvent("PLAYER_TALENT_UPDATE")
FlushTimers()
Check(not T[1]:IsShown() and not T[2]:IsShown() and NS.SpecCount(KEY) == 1, "spec: no buttons for a character with one spec")
SlashCmdList.GEARLIST("import")
Check(not GearListImport.specDD:IsEnabled() and GearListImport.specDD.text:GetText() == "Either spec", "import: spec choice greyed out with one spec")
GearListImport:Hide()

-- Enchant tooltip: the priced list takes the place of the spell's own Reagents line
do
    local out, owner = {}, nil
    GameTooltip.SetOwner = function(_, o) owner, out = o, {} end
    GameTooltip.GetOwner = function() return owner end
    GameTooltip.NumLines = function() return #out end
    GameTooltip.AddLine = function(_, l) out[#out + 1] = tostring(l) end
    GameTooltip.AddDoubleLine = function(_, l, r) out[#out + 1] = tostring(l) end
    GameTooltip.SetText = function(_, l) out[#out + 1] = tostring(l) end
    -- The game adding a spell's lines, each offered to the line hook first.
    local function Spell(lines)
        GameTooltip.SetSpellByID = function(self)
            for _, text in ipairs(lines or {}) do
                if not LINE_HOOK(self, { leftText = text }) then self:AddLine(text) end
            end
        end
    end
    local function At(text)
        for i, l in ipairs(out) do
            if l:find(text, 1, true) then return i end
        end
    end
    NS.ShowMain(KEY, "resto")
    local hit
    for _, r in ipairs(list.rows) do
        if r.item == Entry(18525) then hit = r.enchHit end
    end
    MONEY = 10000

    Spell({ "Enchant Bracer - Healing Power", "Tools: Runed Arcanite Rod", "Reagents: |n|cffff2020Illusion Dust (2)|r", "Permanently enchant bracers." })
    hit:GetScript("OnEnter")(hit)
    Check(out[1] == "Enchant Bracer - Healing Power" and out[2] == "Tools: Runed Arcanite Rod" and out[3] == "Reagents:"
        and out[4]:find("  2 x Illusion Dust", 1, true) and out[4]:find("(have 0)", 1, true) and out[5] == "  Total"
        and out[6] == " " and out[7] == "Permanently enchant bracers.", "enchant tooltip: priced list where the spell's Reagents line was")
    Check(not At("Illusion Dust (2)") and At("Enchanting 300") > 7 and At("Still to get: 2 Illusion Dust") > At("Enchanting 300")
        and At("Right-click"), "enchant tooltip: the game's list is gone, the profession and verdict follow the description")

    Spell({ "Enchant Bracer - Healing Power", "Reagents:", "Illusion Dust (2)", "Permanently enchant bracers." })
    hit:GetScript("OnEnter")(hit)
    Check(out[2] == "Reagents:" and out[4] == "  Total" and out[6] == "Permanently enchant bracers." and not At("Illusion Dust (2)"),
        "enchant tooltip: a header with its list on the next line is swapped the same way")

    Spell(nil)
    hit:GetScript("OnEnter")(hit)
    Check(out[1] == "Enchant Bracer - Healing Power" and out[2] == " " and out[3] == "Reagents:" and out[5] == "  Total",
        "enchant tooltip: with no spell tooltip the list goes under the name")

    hit:GetScript("OnLeave")(hit)
    Check(not LINE_HOOK(GameTooltip, { leftText = "Reagents: |nIllusion Dust (2)" }), "enchant tooltip: other spell tooltips are left alone")
end

-- Drops: a banner, a sound and a chat line when a listed item turns up as loot
local NOW = 1000
function GetTime() return NOW end
SOUNDS_PLAYED = {}
SOUNDKIT = { LFG_REWARDS = 17316, RAID_WARNING = 8959 } -- no UI_EPICLOOT_TOAST in this client
function PlaySound(kit) SOUNDS_PLAYED[#SOUNDS_PLAYED + 1] = kit; return true end
LOOT_ITEM = "%1$s receives loot: %2$s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
LOOT_ITEM_PUSHED = "%s receives item: %s."
LOOT_ITEM_SELF = "You receive loot: %s."
local SECRET = {}
function issecretvalue(v) return v == SECRET end
LOOT, ROLLS = {}, {}
function GetNumLootItems() return #LOOT end
function GetLootSlotLink(i) return LOOT[i].link end
function GetLootSourceInfo(i) return LOOT[i].guid, 1 end
function GetLootRollItemLink(id) return ROLLS[id] end
local function Banners()
    local n, last = 0, nil
    if GearListDropBanner then
        for _, c in ipairs({ GearListDropBanner:GetChildren() }) do
            if c:IsShown() then n, last = n + 1, c end
        end
    end
    return n, last
end
local helm = Entry(252561)
helm.mark = nil
Check(not NS.ItemDone(helm) and Banners() == 0, "drop: the helm is still missing and no banner is up")

PRINTED = {}
LOOT = { { link = Link(8170), guid = "Creature-1" }, { link = Link(252561), guid = "Creature-1" } }
FireEvent("LOOT_READY")
FireEvent("LOOT_OPENED")
local shown, row = Banners()
Check(shown == 1 and row.name:GetText():find("Living Crown", 1, true) and not row.name:GetText():find("[", 1, true)
    and row.note:GetText():find("Dropped", 1, true) and row.note:GetText():find("resto, Head", 1, true),
    "drop: one banner for the listed item in the loot window, with its list and slot")
Check(#SOUNDS_PLAYED == 1 and SOUNDS_PLAYED[1] == 17316, "drop: one sound, the first kit this client has")
Check(#PRINTED == 1 and PRINTED[1]:find("dropped", 1, true) and PRINTED[1]:find("resto, Head", 1, true),
    "drop: one chat line though the window fired two events")
BAGS[0][4] = Link(252561)
FireEvent("BAG_UPDATE_DELAYED")
FlushTimers()
Check(helm.st == "bags" and #PRINTED == 1, "drop: picking it up straight after adds no second line")

NOW = NOW + 60
LOOT = { { link = Link(252561), guid = "Creature-2" } }
FireEvent("LOOT_READY")
Check(#PRINTED == 1 and Banners() == 1, "drop: quiet for an item you already have")
BAGS[0][4] = nil
FireEvent("BAG_UPDATE_DELAYED")
FlushTimers()
LOOT = { { link = Link(252561), guid = "Creature-1" } }
FireEvent("LOOT_OPENED")
Check(not NS.ItemDone(helm) and #PRINTED == 1, "drop: opening the same corpse again stays quiet")

NOW = NOW + 60
ROLLS[7] = Link(252561)
FireEvent("START_LOOT_ROLL", 7, 60000)
shown, row = Banners()
Check(shown == 2 and row.note:GetText():find("Roll started", 1, true) and #PRINTED == 2
    and PRINTED[2]:find("up for a roll", 1, true) and #SOUNDS_PLAYED == 2, "drop: a roll starting gets a banner, sound and line")
LOOT = { { link = Link(252561), guid = "Creature-3" } }
FireEvent("LOOT_READY")
Check(#PRINTED == 2 and Banners() == 2, "drop: the loot window and the roll popup moments apart count once")
row:GetScript("OnUpdate")(row, 5)
Check(row:IsShown(), "drop: a banner stays up for a few seconds")
row:GetScript("OnUpdate")(row, 4)
Check(not row:IsShown() and Banners() == 1, "drop: then it fades and goes")

FireEvent("CHAT_MSG_LOOT", "Thrall-TestRealm receives loot: " .. Link(252561) .. ".")
Check(#PRINTED == 3 and PRINTED[3]:find("Thrall got", 1, true) and PRINTED[3]:find("Living Crown", 1, true)
    and PRINTED[3]:find("resto, Head", 1, true), "drop: someone else picking it up gets a chat line with their name")
FireEvent("CHAT_MSG_LOOT", "Jaina receives item: " .. Link(252561) .. ".")
Check(#PRINTED == 4 and PRINTED[4]:find("Jaina got", 1, true), "drop: so does an item handed to them")
FireEvent("CHAT_MSG_LOOT", "You receive loot: " .. Link(252561) .. ".")
FireEvent("CHAT_MSG_LOOT", "Tester receives loot: " .. Link(252561) .. ".")
FireEvent("CHAT_MSG_LOOT", "Thrall has selected Need for: " .. Link(252561))
FireEvent("CHAT_MSG_LOOT", "Thrall receives loot: " .. Link(8170) .. "x3.")
Check(#PRINTED == 4, "drop: no line for your own pick-up, a roll choice or an unlisted item")

LOOT = { { link = SECRET, guid = SECRET } }
FireEvent("LOOT_READY")
FireEvent("CHAT_MSG_LOOT", SECRET)
ROLLS[8] = SECRET
FireEvent("START_LOOT_ROLL", 8)
Check(#PRINTED == 4 and NS.dropError == nil, "drop: loot the game withholds is skipped without an error")

db.dropBanner, db.dropSound, db.dropChat = false, false, false
NOW = NOW + 60
ROLLS[9] = Link(252561)
FireEvent("START_LOOT_ROLL", 9)
FireEvent("CHAT_MSG_LOOT", "Thrall receives loot: " .. Link(252561) .. ".")
Check(#PRINTED == 4 and #SOUNDS_PLAYED == 2 and Banners() == 1, "drop: nothing with all three settings off")
db.dropBanner, db.dropSound, db.dropChat = true, false, true

NS.SaveSet(KEY, NS.ParseExport(SAMPLE), "second")
NOW = NOW + 60
SlashCmdList.GEARLIST("test")
shown, row = Banners()
Check(#PRINTED == 5 and PRINTED[5]:find("would be announced", 1, true) and row.note:GetText():find("Test", 1, true)
    and row.note:GetText():find("; ", 1, true) and #SOUNDS_PLAYED == 2,
    "drop: /gl test shows the alert, naming both lists that want the item, silent with the sound off")
NS.DeleteSet(KEY, "second")
db.dropSound = true
Check(NS.dropError == nil, "drop: no errors caught")

-- A piece a quest trades for another (Tier 0.5 for Tier 0): the row is about the piece it takes
local cord = Entry(226780)
src = NS.ItemSource(226780, true)
Check(src.parts[1] == "Vendor" and not src.trade, "trade: with its quest done the vendor is the way to get it")
QDONE = {}
src = NS.ItemSource(226780, true)
Check(src.kind == "quest" and src.parts[1] == "Tier 0.5: Stratholme, Baroness Anastari" and #src.parts == 1,
    "trade: the row names the quest line and where the piece it takes drops (" .. tostring(src.parts[1]) .. ")")
Check(src.cost == nil and src.plan == "trade" and src.places[1] == "Stratholme" and src.vendor ~= nil,
    "trade: no vendor price in the row, and the place is where the hand-in drops")
Check(src.trade.from == 16716 and src.trade.quest == "Just Compensation" and src.trade.id == 8905 and src.trade.page == "Tier 0.5",
    "trade: paired by slot out of the step's reward box, under your faction's quest id (" .. tostring(src.trade.id) .. ")")
Check(src.tip[1][1] == "Tier 0.5, Quest: Just Compensation" and src.tip[2][1]:find("Takes Wildheart Belt", 1, true)
    and src.tip[2][1]:find("have 0", 1, true) and src.tip[3][1] == "  Stratholme, Baroness Anastari"
    and src.tip[4][1] == "Sold by a vendor" and src.tip[4][2] == NS.Money(250000),
    "trade: tooltip has the quest, the hand-in, its source and the vendor last")
local other = NS.ItemSource(226780, false)
Check(other.trade and not other.tip[2][1]:find("have", 1, true), "trade: another character's list shows it without counts")
local robe = NS.ItemSource(226783, true)
Check(robe.trade and robe.trade.from == 16706 and robe.trade.quest == "Saving the Best for Last" and robe.trade.id == 8999,
    "trade: the page's own quest pairs too, a robe with a chest piece")
Check(NS.ItemSource(16716, true).trade == nil and #NS.TradedInFor(16716) == 1 and NS.TradedInFor(16716)[1] == 226780,
    "trade: the hand-in itself is an ordinary drop, and knows what it's handed in for")

local function CordRow()
    for _, r in ipairs((NS.DungeonRows(resto, true))) do
        if r.e and r.e.id == 226780 then return r end
    end
end
local cr = CordRow()
Check(cr and cr.who == "Baroness Anastari" and cr.via and cr.via.id == 16716 and cr.via.name == "Wildheart Belt",
    "trade: Dungeons lists it under the boss that drops the hand-in")
db.active[KEY], db.tab = "resto", "dungeons"
NS.Changed()
local seen
for _, r in ipairs(GearListFrame.dungeonList.rows) do
    local t = r.text:GetText() or ""
    if t:find("Wildheart Belt", 1, true) and t:find("for", 1, true) and t:find("Feralheart Cord", 1, true) then seen = true end
end
Check(seen, "trade: its Dungeons row reads as the hand-in, for the listed item")
db.tab = "gear"
NS.Changed()

NOW = NOW + 60
PRINTED = {}
LOOT = { { link = Link(16716), guid = "Creature-77" } }
FireEvent("LOOT_READY")
shown, row = Banners()
Check(#PRINTED == 1 and PRINTED[1]:find("resto, Waist (for Feralheart Cord)", 1, true) and row.name:GetText():find("Wildheart Belt", 1, true),
    "trade: the hand-in dropping gets the alert, naming what it's for (" .. tostring(PRINTED[1]) .. ")")

BANK[16716] = 1
src = NS.ItemSource(226780, true)
Check(src.parts[1] == "Tier 0.5: hand in Wildheart Belt" and #src.places == 0 and src.tip[2][1]:find("have 1", 1, true) and src.tip[3][1] == "Sold by a vendor",
    "trade: holding the hand-in, the row says to hand it in")
Check(CordRow() == nil, "trade: and it's off the Dungeons list")
NOW = NOW + 60
PRINTED = {}
LOOT = { { link = Link(16716), guid = "Creature-78" } }
FireEvent("LOOT_READY")
Check(#PRINTED == 0, "trade: no alert for a hand-in you already hold")
BANK[16716] = nil
QDONE = { [8905] = true, [8999] = true }
Check(NS.dropError == nil and not NS.ItemDone(cord), "trade: no errors caught")

-- Settings
SlashCmdList.GEARLIST("config")
Check(GearListConfig and GearListConfig:IsShown(), "settings: opens")
NOW = NOW + 60
local before = #PRINTED
GearListConfig.testDrop:Click()
Check(#PRINTED == before + 1 and PRINTED[#PRINTED]:find("would be announced", 1, true), "settings: the test button shows the drop alert")
GearList_OnCompartmentClick()
Check(not GearListFrame:IsShown(), "compartment click toggles the list")

Say(FAILS == 0 and "  all passed" or ("  " .. FAILS .. " failed"))
