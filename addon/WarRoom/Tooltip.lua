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

-- How old the price is, in the player's terms. A stale price shown as fresh is worse
-- than no price at all.
local function Clock(seconds)
	seconds = tonumber(seconds) or 0
	if seconds < 60 then return "now" end
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then return minutes .. "m ago" end
	local hours = math.floor(minutes / 60)
	if hours < 48 then return hours .. "h ago" end
	return math.floor(hours / 24) .. "d ago"
end

-- ------------------------------------------------------------------ our own ruler
-- The client fixes a tooltip's width when Blizzard draws the item and never grows it: a
-- line added afterwards is written outside the border. Asking the client to re-lay out the
-- box (`GameTooltip_CalculatePadding`, hide/show) works on some builds and not on this
-- one, which is why "Shift does not fit" kept coming back. So nothing we add is allowed to
-- be wider than the box already is: our lines are measured with a font string of our own
-- and wrapped to that width, and the box never has to change.
local ruler
local rulerSize = 12
local function Ruler()
	if ruler then return ruler end
	local created
	local ok = pcall(function()
		created = UIParent:CreateFontString("WarRoomTooltipRuler", "BACKGROUND", "GameFontHighlight")
	end)
	if not ok or not created or not created.SetText then return nil end
	pcall(function()
		-- the tooltip's own font, so a width measured here is the width drawn there
		local source = _G.GameTooltipTextLeft1
		if source and source.GetFont and created.SetFont then
			local font, size, flags = source:GetFont()
			if font then
				created:SetFont(font, size, flags)
				rulerSize = tonumber(size) or rulerSize
			end
		end
		-- shown but invisible and out of the way: a hidden string measures as zero on
		-- clients that only lay out what is on screen (which is why wrapping never ran)
		if created.SetAlpha then created:SetAlpha(0) end
		pcall(function()
			created:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -400, 400)
		end)
		created:Show()
	end)
	ruler = created
	WR.tooltipRulerSized = true
	return ruler
end
WR.TooltipRuler = function() return Ruler() end

-- Roughly how wide a string is, when the client will not measure it for us. Friz Quadrata
-- averages about half the font size per character; erring wide is the safe direction,
-- because a line too narrow is wrapped one word earlier than it had to be.
local function EstimateWidth(text)
	local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return #plain * rulerSize * 0.5
end

-- Width of a piece of text, colour codes ignored, in the tooltip's own font. Falls back to
-- an estimate rather than to nil: "cannot measure" must never mean "do not wrap".
function WR:MeasureText(text)
	local r = Ruler()
	if r then
		local ok = pcall(function() r:SetText(tostring(text or "")) end)
		if ok then
			local okWidth, width = pcall(function() return r:GetStringWidth() end)
			pcall(function() r:SetText("") end)
			if okWidth and type(width) == "number" and width > 0 then return width end
		end
	end
	return EstimateWidth(text)
end

-- How much room there is inside the box the client drew. If the frame will not say, the
-- widest line the client has *drawn* is the honest answer; failing that, a default.
function WR:TooltipWidth(tooltip)
	tooltip = tooltip or _G.GameTooltip
	local width = 0
	if tooltip and tooltip.GetWidth then
		local ok, value = pcall(tooltip.GetWidth, tooltip)
		if ok then width = tonumber(value) or 0 end
	end
	if width <= 0 and tooltip and tooltip.GetName then
		local okName, name = pcall(tooltip.GetName, tooltip)
		if okName and type(name) == "string" then
			for index = 1, 20 do
				local region = _G[name .. "TextLeft" .. index]
				if region and region.GetStringWidth then
					local ok, lineWidth = pcall(region.GetStringWidth, region)
					if ok and type(lineWidth) == "number" and lineWidth > width then
						width = lineWidth
					end
				end
			end
			if width > 0 then width = width + 28 end
		end
	end
	if width <= 0 then width = 200 end
	WR.tooltipBoxWidth = width
	return math.max(60, width - 28) -- the border, the insets and a little air
end

-- Add a line made of coloured pieces, wrapping it so no part is wider than the box.
-- Each piece is { colour = "|cffffd200", text = "Auction" }; the colour survives the wrap
-- (it is written again at the start of each new drawn line), and the width is measured on
-- the plain words, so colour codes never count against the room.
function WR:AddWrappedLine(tooltip, pieces)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip or not tooltip.AddLine then return 0 end
	local room = self:TooltipWidth(tooltip)
	local line, plain, colour = "", "", ""
	local added = 0

	local function flush()
		if line ~= "" then
			pcall(function() tooltip:AddLine(line .. "|r", 1, 1, 1) end)
			added = added + 1
		end
		line, plain, colour = "", "", ""
	end

	for _, piece in ipairs(pieces) do
		local pieceColour = tostring(piece.colour or "")
		for word in string.gmatch(tostring(piece.text or ""), "%S+") do
			local candidate = (plain == "") and word or (plain .. " " .. word)
			local width = self.MeasureText and self:MeasureText(candidate) or nil
			if plain ~= "" and width and width > room then
				flush()
				candidate = word
			end
			if colour ~= pieceColour then
				line = line .. pieceColour
				colour = pieceColour
			end
			if plain ~= "" then line = line .. " " end
			line = line .. word
			plain = candidate
		end
	end
	flush()
	WR.tooltipWrappedLines = added
	return added
end

-- ONE logical line, however many drawn lines it needs. `AddDoubleLine`'s right-hand column
-- is clipped on vanilla clients, and a price outside the box is a price nobody can read.
local function PriceLine(tooltip, label, value, color, suffix)
	local pieces = {
		{ colour = GOLD, text = label },
		{ colour = color, text = tostring(value) },
	}
	if suffix and suffix ~= "" then
		pieces[#pieces + 1] = { colour = GREY, text = suffix }
	end
	if WR.AddWrappedLine then WR:AddWrappedLine(tooltip, pieces) end
end

-- ---------------------------------------------------------------- fitting the box
-- A vanilla tooltip measures its own width once, when Blizzard draws it. Lines we add
-- afterwards are drawn outside the border: the price falls off the box. So after every
-- line we add, measure the longest line and grow the tooltip to hold it. The width is
-- put back before the next item is drawn, so the box is only as wide as it needs to be.
-- Only the lines the tooltip actually has. The client keeps the text regions around
-- after a tooltip is done with them, so walking to a fixed 40 measured whatever long
-- item had been hovered last — that is how a fish tooltip ended up as wide as the screen.
local MAX_TOOLTIP_WIDTH = 460

local function LineWidth(tooltip, name)
	local widest = 0
	local lines = 40
	if tooltip.NumLines then
		local ok, count = pcall(tooltip.NumLines, tooltip)
		if ok and type(count) == "number" and count > 0 then lines = count end
	end
	for index = 1, lines do
		local left = _G[name .. "TextLeft" .. index]
		local right = _G[name .. "TextRight" .. index]
		local lines = { left, right }
		for _, line in ipairs(lines) do
			if line and line.GetText and line.GetStringWidth then
				local ok, text = pcall(line.GetText, line)
				if ok and type(text) == "string" and text ~= "" then
					local okWidth, width = pcall(line.GetStringWidth, line)
					if okWidth and type(width) == "number" and width > widest then widest = width end
				end
			end
		end
	end
	return widest
end

function WR:FitTooltip(tooltip)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip or not tooltip.GetName or not tooltip.SetWidth then return false end
	local okName, name = pcall(tooltip.GetName, tooltip)
	if not okName or type(name) ~= "string" or name == "" then return false end
	local widest = LineWidth(tooltip, name)
	if widest <= 0 then return false end

	local okWidth, current = pcall(tooltip.GetWidth, tooltip)
	current = (okWidth and type(current) == "number") and current or 0
	if current <= 0 then return false end

	local base = tooltip.warRoomBaseWidth
	if not base then
		base = current
		tooltip.warRoomBaseWidth = base
	end
	local needed = math.floor(widest + 34) -- the border insets and a little air
	-- a tooltip wider than this is a wall of text, not a tooltip: let the client wrap
	if needed > MAX_TOOLTIP_WIDTH then needed = MAX_TOOLTIP_WIDTH end
	local want = needed > base and needed or base
	if want ~= current then
		pcall(tooltip.SetWidth, tooltip, want)
		-- the box around the text is laid out by the client, not by the frame's width:
		-- ask it to redo that, or the text will sit outside the border until the next hover
		WR:RelayoutTooltip(tooltip)
	end
	tooltip.warRoomWidened = want > base
	return true
end

-- Make the client draw the tooltip's box around the lines it now has. `Show()` on a
-- shown frame does nothing on this client, so the tooltip is hidden and shown again —
-- one frame of flicker, against a price the player cannot read.
function WR:RelayoutTooltip(tooltip)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip then return false end
	local relayout = _G.GameTooltip_CalculatePadding
	if type(relayout) == "function" and pcall(relayout, tooltip) then return true end
	if tooltip.Hide and tooltip.Show and tooltip.IsShown and tooltip:IsShown() then
		pcall(tooltip.Hide, tooltip)
		pcall(tooltip.Show, tooltip)
		return true
	end
	return false
end

-- What /wr diag says about the tooltip: whether text can be measured at all, how wide the
-- box is, and how many drawn lines our wrapping produced last time. "Shift does not fit" is
-- answerable in one line with these three numbers.
function WR:TooltipStatus()
	local measured = self.MeasureText and self:MeasureText("Auction 1g 50s") or 0
	local box = self.tooltipBoxWidth or (self.TooltipWidth and self:TooltipWidth()) or 0
	local wrapped = self.tooltipWrappedLines or 0
	return string.format("ruler %.0fpx · box %.0fpx · wrapped %d lines", measured, box, wrapped)
end

-- Back to the width the client gave it, before the next item goes on the tooltip.
function WR:UnfitTooltip(tooltip)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip or not tooltip.SetWidth then return end
	local base = tooltip.warRoomBaseWidth
	if base and tooltip.warRoomWidened then
		pcall(tooltip.SetWidth, tooltip, base)
	end
	-- measure the client's own width again next time: it may have changed the box itself
	tooltip.warRoomBaseWidth, tooltip.warRoomWidened = nil, nil
end

local WHITE_TEXT = "|cffffffff"
local GREEN_TEXT = "|cff40ff40"
local GREY_TEXT = "|cff9d9d9d"

-- The two lines Auctionator is known for, plus what the scan knows about the stack:
-- how many are listed and how old the number is.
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
	local entry = self.PriceEntry and self:PriceEntry(itemID) or nil
	local market = entry and entry.value or nil
	if (not vendor or vendor <= 0) and not market then return end

	local count = 0
	if IsShiftKeyDown and IsShiftKeyDown() then
		count = self:BagCount(itemID)
	end

	-- what the scan knows beyond the price
	local suffix = ""
	if entry and market then
		local parts = {}
		local qty = tonumber(entry.qty) or tonumber(entry.listings)
		if qty and qty > 0 then parts[#parts + 1] = qty .. " on the AH" end
		if entry.seen and _G.time then
			parts[#parts + 1] = Clock(time() - entry.seen)
		end
		suffix = table.concat(parts, " · ")
	end

	if vendor and vendor > 0 then
		if count > 1 then
			PriceLine(tooltip, "Vendor x" .. count, self:PriceText(vendor * count), WHITE_TEXT)
			PriceLine(tooltip, "Vendor each", self:PriceText(vendor), GREY_TEXT)
		else
			PriceLine(tooltip, "Vendor", self:PriceText(vendor), WHITE_TEXT)
		end
	end

	if market then
		if count > 1 then
			PriceLine(tooltip, "Auction x" .. count, self:PriceText(market * count), GREEN_TEXT, suffix)
			PriceLine(tooltip, "Auction each", self:PriceText(market), GREY_TEXT)
		else
			PriceLine(tooltip, "Auction", self:PriceText(market), GREEN_TEXT, suffix)
		end
	else
		-- say so, never leave an empty column: an empty "Auction" line reads as a bug
		PriceLine(tooltip, "Auction", "no price yet", GREY_TEXT,
			"/wr scan · /wr ah import")
	end

	if count > 1 and market then
		if self.AddWrappedLine then
			self:AddWrappedLine(tooltip, { { colour = GREY,
				text = "whole stack: " .. count .. " in your bags" } })
		else
			pcall(function()
				tooltip:AddLine(GREY .. "whole stack: " .. count .. " in your bags|r", 1, 1, 1)
			end)
		end
	end

	-- the box grows to hold what we just wrote, instead of the price hanging outside it
	if self.FitTooltip then pcall(function() self:FitTooltip(tooltip) end) end
end

-- Every setter the client uses to put an item on a tooltip. We wrap them (not to
-- change them, but to remember what is on show) so a Shift press can redraw the SAME
-- tooltip. Without this, Shift only counted if it was held *before* the item was
-- hovered — the player had to hover another item and come back.
local SETTERS = { "SetBagItem", "SetInventoryItem", "SetHyperlink", "SetAuctionItem",
	"SetMerchantItem", "SetTradeSkillItem", "SetLootItem", "SetQuestItem", "SetQuestLogItem",
	"SetCraftItem", "SetCraftSpell", "SetItemRef" }

local unpack = unpack or table.unpack

-- Redraw whatever the tooltip is showing: the setter clears the old lines, the client
-- adds its own again, and our hook appends prices for the shift state we are in now.
function WR:RefreshTooltip(tooltip)
	tooltip = tooltip or _G.GameTooltip
	if not tooltip then return false end
	if tooltip.IsShown and not tooltip:IsShown() then return false end
	local source = tooltip.warRoomSource
	if type(source) ~= "table" or type(source.args) ~= "table" then return false end
	if self.refreshingTooltip then return false end
	local setter = tooltip[source.name]
	if type(setter) ~= "function" then return false end
	self.refreshingTooltip = true
	local ok = pcall(function() setter(tooltip, unpack(source.args)) end)
	self.refreshingTooltip = false
	return ok
end

-- Hook the tooltip once. HookScript is the safe path; if the client has no HookScript
-- we wrap the Set*Item methods instead (and restore nothing: it is our own wrapper and
-- it only appends lines).
function WR:AttachTooltip()
	if self.tooltipHooked then return true end
	local tooltip = _G.GameTooltip
	if not tooltip then return false end

	local hooked = pcall(function()
		tooltip:HookScript("OnTooltipSetItem", function(self) WR:EnhanceTooltip(self) end)
	end)

	for _, name in ipairs(SETTERS) do
		local original = tooltip[name]
		if type(original) == "function" and not tooltip[name .. "WarRoomWrapped"] then
			tooltip[name .. "WarRoomWrapped"] = true
			tooltip[name] = function(self, ...)
				local args = { ... }
				self.warRoomSource = { name = name, args = args }
				if WR.UnfitTooltip then pcall(function() WR:UnfitTooltip(self) end) end
				local results = { original(self, ...) }
				if not hooked then
					pcall(function() WR:EnhanceTooltip(self) end)
				end
				return unpack(results)
			end
		end
	end

	self.tooltipHooked = hooked and true or false
	self.tooltipSettersWrapped = true
	return true
end

-- Shift can be pressed while the tooltip is already open: watch the key and redraw.
function WR:WatchShift()
	if self.shiftWatched then return true end
	local watcher = CreateFrame("Frame", "WarRoomTooltipWatch", UIParent)
	if not watcher then return false end
	local last = (IsShiftKeyDown and IsShiftKeyDown()) and true or false
	watcher:SetScript("OnUpdate", function()
		local shift = (IsShiftKeyDown and IsShiftKeyDown()) and true or false
		if shift == last then return end
		last = shift
		pcall(function() WR:RefreshTooltip() end)
	end)
	self.shiftWatched = true
	self.shiftWatcher = watcher
	return true
end

WR:AttachTooltip()
WR:WatchShift()
