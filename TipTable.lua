---------------------------------------------------------
--  GearList - priced reagent table for tooltips
--  Author: Dranged
---------------------------------------------------------
-- The list TooltipExtras draws on a recipe link: a "Reagents:" header with a
-- "cost" label, a row per reagent ("8 x Soul Dust (4s 44c)") with its cost in a
-- column that lines up, and a ruled Total. The column code is TooltipExtras'
-- Money.lua cut down to one column.
--
-- Tooltip text can't line coins up: digits differ in width and a line has only
-- a left and a right text. So the right text is an invisible spacer of the
-- column's width and an overlay draws gold, silver and copper over it in
-- fixed-width slots, each coin icon at a fixed spot.

local ADDON, NS = ...

local SPACER = "Interface\\AddOns\\" .. ADDON .. "\\blank"
local ICONS = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}
local GAP, SEP = 2, 4 -- digits to icon, icon to next slot

local measure
local function DigitWidth(font, size, flags)
    if not measure then
        measure = UIParent:CreateFontString(nil, "OVERLAY")
        measure:Hide()
    end
    measure:SetFont(font, size, flags)
    local w = 0
    for d = 0, 9 do
        measure:SetText(tostring(d))
        w = math.max(w, measure:GetStringWidth())
    end
    return math.ceil(w)
end

-- Font, slot widths and total width of the column. goldDigits = 0 leaves the gold slot out.
local function Layout(goldDigits)
    local font, size, flags = (GameTooltipText or GameFontHighlight):GetFont()
    size = math.floor(size + 0.5)
    local dw = DigitWidth(font, size, flags)
    local slots = { goldDigits * dw, 2 * dw, 2 * dw }
    local first = goldDigits > 0 and 1 or 2
    local w = 0
    for i = first, 3 do w = w + slots[i] + GAP + size + (i < 3 and SEP or 0) end
    return { font = font, size = size, flags = flags, slots = slots, first = first, width = math.ceil(w) }
end

local pools = {} -- tooltip -> overlay frames, reused

local function ReleaseAll(tooltip)
    for _, o in ipairs(pools[tooltip] or {}) do
        o:Hide()
        o.used = false
    end
end

local function Overlay(tooltip)
    local pool = pools[tooltip]
    if not pool then
        pool = {}
        pools[tooltip] = pool
        tooltip:HookScript("OnHide", ReleaseAll)
        if tooltip:HasScript("OnTooltipCleared") then tooltip:HookScript("OnTooltipCleared", ReleaseAll) end
    end
    for _, o in ipairs(pool) do
        if not o.used then
            o.used = true
            return o
        end
    end
    local o = CreateFrame("Frame", nil, tooltip)
    o.text, o.icon = {}, {}
    for i = 1, 3 do
        o.text[i] = o:CreateFontString(nil, "OVERLAY")
        o.text[i]:SetJustifyH("RIGHT")
        o.icon[i] = o:CreateTexture(nil, "OVERLAY")
        o.icon[i]:SetTexture(ICONS[i])
    end
    o.label = o:CreateFontString(nil, "OVERLAY")
    o.label:SetJustifyH("RIGHT")
    o.used = true
    pool[#pool + 1] = o
    return o
end

-- The number of the line just added.
local function LastLine(tooltip)
    local n = tooltip:NumLines()
    return type(n) == "number" and n or 0
end

local function LineText(tooltip, side, n)
    local name = tooltip:GetName()
    return name and _G[name .. "Text" .. side .. n] or nil
end

-- Adds the line with a spacer for its right text and returns the overlay sitting over the spacer.
local function PlaceLine(tooltip, left, L, lr, lg, lb)
    tooltip:AddDoubleLine(left, "|T" .. SPACER .. ":" .. L.size .. ":" .. L.width .. "|t", lr, lg, lb, 1, 1, 1)
    local right = LineText(tooltip, "Right", LastLine(tooltip))
    if not right then return nil end
    local o = Overlay(tooltip)
    o:ClearAllPoints()
    o:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    o:SetSize(L.width, L.size)
    o.label:Hide()
    for i = 1, 3 do
        o.text[i]:Hide()
        o.icon[i]:Hide()
    end
    o:Show()
    return o
end

local function MoneyLine(tooltip, left, copper, goldDigits, lr, lg, lb)
    local L = Layout(goldDigits)
    local o = PlaceLine(tooltip, left, L, lr, lg, lb)
    if not (o and copper) then return end
    copper = math.max(0, math.floor(copper + 0.5))
    local parts = { math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100 }
    -- The biggest coin with a value leads: coins above it are blank (the slot is
    -- kept, so the column stays put) and it isn't zero-padded. Coins below it show two digits.
    local lead = parts[1] > 0 and 1 or (parts[2] > 0 and 2 or 3)
    local anchor, point, offset = o, "RIGHT", 0
    for i = 3, L.first, -1 do
        local t, icon = o.text[i], o.icon[i]
        icon:ClearAllPoints()
        icon:SetSize(L.size, L.size)
        icon:SetPoint("RIGHT", anchor, point, offset, 0)
        t:ClearAllPoints()
        t:SetFont(L.font, L.size, L.flags)
        t:SetWidth(L.slots[i])
        t:SetPoint("RIGHT", icon, "LEFT", -GAP, 0)
        t:SetText(i == lead and tostring(parts[i]) or string.format("%02d", parts[i]))
        t:SetTextColor(1, 1, 1)
        t:SetShown(i >= lead)
        icon:SetShown(i >= lead)
        anchor, point, offset = t, "LEFT", -SEP
    end
end

local function MoneyHeader(tooltip, left, label, goldDigits, r, g, b)
    local L = Layout(goldDigits)
    local o = PlaceLine(tooltip, left, L, r, g, b)
    if not o then return end
    o.label:ClearAllPoints()
    o.label:SetFont(L.font, L.size, L.flags)
    o.label:SetPoint("RIGHT", o, "RIGHT", 0, 0)
    o.label:SetText(label)
    o.label:SetTextColor(r, g, b)
    o.label:Show()
end

-- 1px gold rules in the gaps above and below tooltip line n, from its left text
-- to its right text. They add no lines, so the rows keep their spacing.
local rules = {}
local function Rule(tooltip, n)
    local left, right = LineText(tooltip, "Left", n), LineText(tooltip, "Right", n)
    if not (left and right) then return end
    local pair = rules[tooltip]
    if not pair then
        pair = {}
        for i = 1, 2 do
            pair[i] = tooltip:CreateTexture(nil, "ARTWORK")
            pair[i]:SetColorTexture(1, 0.82, 0, 0.6)
        end
        rules[tooltip] = pair
        local hide = function() pair[1]:Hide() pair[2]:Hide() end
        tooltip:HookScript("OnHide", hide)
        if tooltip:HasScript("OnTooltipCleared") then tooltip:HookScript("OnTooltipCleared", hide) end
    end
    local above, below = pair[1], pair[2]
    above:ClearAllPoints()
    above:SetPoint("BOTTOMLEFT", left, "TOPLEFT", 0, 1)
    above:SetPoint("BOTTOMRIGHT", right, "TOPRIGHT", 0, 1)
    below:ClearAllPoints()
    below:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -1)
    below:SetPoint("TOPRIGHT", right, "BOTTOMRIGHT", 0, -1)
    for _, tex in ipairs(pair) do
        tex:SetHeight(1)
        tex:Show()
    end
end

-- "1g 63s 97c" with coin icons, every coin, for the price each.
local function Each(copper)
    copper = math.floor(copper + 0.5)
    if GetMoneyString then return GetMoneyString(copper, true) end
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(copper) end
    return NS.Money(copper)
end

-- Draws t at the tooltip's current line:
--   t = { title = "Reagents:", rows = { { n, name, each, have }, ... } }
-- n = how many it takes (nil: not known, shown as ?), each = the price of one
-- (nil: no price), have = how many you hold (nil on someone else's list).
-- A row is red while you're short and green once you have enough.
function NS.TipTable(tooltip, t)
    local total, missing, widest = 0, false, 0
    for _, row in ipairs(t.rows) do
        row.cost = row.each and row.n and row.each * row.n or nil
        if row.cost then total = total + row.cost else missing = true end
        widest = math.max(widest, row.cost or 0)
    end
    widest = math.max(widest, total)
    local gold = math.floor(widest / 10000)
    local digits = gold > 0 and #tostring(gold) or 0

    MoneyHeader(tooltip, t.title, "cost", digits, 1, 0.82, 0)
    for _, row in ipairs(t.rows) do
        local lr, lg, lb = 0.9, 0.9, 0.9
        local left = "  " .. (row.n and tostring(row.n) or "?") .. " x " .. row.name
        if row.each then left = left .. " |cff999999(" .. Each(row.each) .. ")|r" end
        if row.have then
            if row.n then
                if row.have < row.n then lr, lg, lb = 1, 0.13, 0.13 else lr, lg, lb = 0.25, 1, 0.25 end
            end
            left = left .. " (have " .. row.have .. ")"
        end
        if row.cost then
            MoneyLine(tooltip, left, row.cost, digits, lr, lg, lb)
        else
            tooltip:AddDoubleLine(left, row.each and "?" or "no price", lr, lg, lb, 0.5, 0.5, 0.5)
        end
    end
    MoneyLine(tooltip, missing and "  Total (prices missing)" or "  Total", total, digits, 1, 0.82, 0)
    Rule(tooltip, LastLine(tooltip))
end
