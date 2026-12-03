-- WarRoom / Tooltip.lua — Auctionator-style prices on item tooltips.
--
-- Hover any item (bag, bank, auction, chat link) and the tooltip gets two extra
-- lines, the way Auctionator does it:
--
--   Vendor      1s 25c
--   Auction     3s 99c
--
-- Hold Shift and the same lines show what the whole stack in your bags is worth:
--
--   Vendor x5   6s 25c
--   Auction x5  17s 25c
--
-- Auction prices come from our own price book (the scan), never from another addon.
-- Every client call is pcall-wrapped; a tooltip must never throw.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local GOLD = "|cffffd200"
local GREY = "|cffb8b8b8"
local WHITE = "|cffffffff"
local GREEN = "|cff20ff20"

local function ItemIDFromLink(link)
	if type(link) ~= "string" then return nil end
	return tonumber(string.match(link, "item:(%d+)"))
end

-- Total of that item across every bag. The cached scan is reused when it already
-- knows the item; otherwise one scan (~120 slots) runs once, so a hover can never
-- show yesterday's stack count.
local function CountIn(items, itemID)
	for _, entry in ipairs(items or {}) do
		if entry.itemID == itemID then return tonumber(entry.count) or 0 end
	end
	return nil
end

function WR:BagCount(itemID)
	local cached = CountIn(self.lastBagScan and self.lastBagScan.items, itemID)
	if cached then return cached end
	local ok = pcall(function() self:ScanBags() end)
	if not ok then return cached or 0 end
	local fresh = CountIn(self.lastBagScan and self.lastBagScan.items, itemID)
	return fresh or cached or 0
end

local function AddPriceLine(tooltip, label, value, color)
	value = tostring(value)
	if tooltip.AddDoubleLine then
		local ok = pcall(function() tooltip:AddDoubleLine(label, value, 1, 1, 1, color[1], color[2], color[3]) end)
		if ok then return end
	end
	pcall(function() tooltip:AddLine(label .. "  " .. value, color[1], color[2], color[3]) end)
end

-- The two lines Auctionator is known for. Safe to call on any tooltip.
function WR:EnhanceTooltip(tooltip, link)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip then return end
	if not link and tooltip.GetItem then
		local ok, _, itemLink = pcall(function() return tooltip:GetItem() end)
		if ok then link = itemLink end
	end
	local itemID = ItemIDFromLink(link)
	if not itemID then return end

	local meta = self.ItemInfo and self:ItemInfo(itemID) or nil
	local vendor = meta and meta.sellPrice or 0
	local market = self.MarketValue and self:MarketValue(itemID) or nil
	if (not vendor or vendor <= 0) and not market then return end

	local count = 0
	if IsShiftKeyDown and IsShiftKeyDown() then
		count = self:BagCount(itemID)
	end

	if vendor and vendor > 0 then
		if count > 1 then
			AddPriceLine(tooltip, GOLD .. "Vendor x" .. count .. "|r",
				self:PriceText(vendor * count), { 1, 1, 1 })
			AddPriceLine(tooltip, GREY .. "Vendor each|r", self:PriceText(vendor), { 0.72, 0.72, 0.72 })
		else
			AddPriceLine(tooltip, GOLD .. "Vendor|r", self:PriceText(vendor), { 1, 1, 1 })
		end
	end

	if market then
		if count > 1 then
			AddPriceLine(tooltip, GOLD .. "Auction x" .. count .. "|r",
				self:PriceText(market * count), { 0.4, 1, 0.4 })
			AddPriceLine(tooltip, GREY .. "Auction each|r", self:PriceText(market), { 0.72, 0.72, 0.72 })
		else
			AddPriceLine(tooltip, GOLD .. "Auction|r", self:PriceText(market), { 0.4, 1, 0.4 })
		end
	elseif self.PriceCount and self:PriceCount() > 0 then
		AddPriceLine(tooltip, GREY .. "Auction|r", GREY .. "not in the price book|r",
			{ 0.72, 0.72, 0.72 })
	end

	if count > 1 and market then
		pcall(function()
			tooltip:AddLine(GREY .. "shift: whole stack of " .. count .. " in your bags|r", 1, 1, 1)
		end)
	end
end

-- Hook the tooltip once. HookScript is the safe path; if the client has no
-- HookScript we wrap the Set*Item methods instead (and restore nothing: it is
-- our own wrapper and it only appends lines).
function WR:AttachTooltip()
	if self.tooltipHooked then return true end
	local tooltip = _G.GameTooltip
	if not tooltip then return false end

	local hooked = pcall(function()
		tooltip:HookScript("OnTooltipSetItem", function(self) WR:EnhanceTooltip(self) end)
	end)
	if not hooked then
		for _, name in ipairs({ "SetBagItem", "SetInventoryItem", "SetHyperlink", "SetAuctionItem",
			"SetMerchantItem", "SetTradeSkillItem" }) do
			local original = tooltip[name]
			if type(original) == "function" and not tooltip[name .. "WarRoom"] then
				tooltip[name .. "WarRoom"] = true
				tooltip[name] = function(self, ...)
					original(self, ...)
					pcall(function() WR:EnhanceTooltip(self) end)
				end
			end
		end
		hooked = true
	end
	self.tooltipHooked = hooked and true or false
	return self.tooltipHooked
end

WR:AttachTooltip()
