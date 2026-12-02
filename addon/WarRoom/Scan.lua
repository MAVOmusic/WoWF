-- WarRoom / Scan.lua — our own auction house scanner.
--
-- No other addon needed. The client does the work:
--
--   C_AuctionHouse.SendBrowseQuery({searchString="", sorts={}, filters={}, itemClassFilters={}})
--   -> AUCTION_HOUSE_BROWSE_RESULTS_ADDED / _UPDATED fires per page
--   -> C_AuctionHouse.GetBrowseResults() returns that page
--   -> C_AuctionHouse.HasFullBrowseResults() / RequestMoreBrowseResults() pages through
--
-- Each result carries itemKey (-> itemID), minPrice (unit price on commodities) and
-- totalQuantity. We keep the lowest unit price and the quantity seen, per item, and
-- write it into the price book with source "scan".

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local GOLD, GREY, WHITE, RED, GREEN = "|cffffd200", "|cff808080", "|cffffffff", "|cffff4040", "|cff20ff20"

local function Num(value)
	if type(value) ~= "number" then return nil end
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

WR.scan = WR.scan or { running = false, prices = {}, pages = 0, results = 0 }

local function API()
	local api = _G.C_AuctionHouse
	if type(api) ~= "table" then return nil end
	return api
end

-- ------------------------------------------------------------------ reading results

-- Two shapes exist in the wild: GetBrowseResults() (a table) and the indexed
-- GetNumBrowseResults()/GetBrowseResultInfo(i) pair. Try the cheap one first.
local function ReadResults()
	local api = API()
	if not api then return {}, nil end

	local ok, results = pcall(function()
		if api.GetBrowseResults then
			return api.GetBrowseResults()
		end
	end)
	if ok and type(results) == "table" and #results > 0 then
		return results, "GetBrowseResults"
	end

	local collected = {}
	local okCount, count = pcall(function()
		if api.GetNumBrowseResults then return api.GetNumBrowseResults() end
	end)
	if okCount and Num(count) and api.GetBrowseResultInfo then
		for index = 1, count do
			local okInfo, info = pcall(api.GetBrowseResultInfo, index)
			if okInfo and type(info) == "table" then
				collected[#collected + 1] = info
			end
		end
	end
	return collected, "GetBrowseResultInfo"
end

local function ItemIDFromKey(itemKey)
	if not itemKey then return nil end
	local api = API()
	if api and api.GetItemKeyInfo then
		local ok, info = pcall(api.GetItemKeyInfo, itemKey)
		if ok and type(info) == "table" then
			local itemID = Num(info.itemID)
			if itemID then return itemID end
		end
	end
	-- ItemKeyMixin exposes itemID directly on some builds.
	local direct = Num(itemKey.itemID)
	if direct then return direct end
	return nil
end

local function UnitPrice(info, quantity)
	local price = Num(info.minPrice)
	if not price then
		local buyout = Num(info.buyoutAmount) or Num(info.minBid)
		if buyout and quantity and quantity > 0 then
			price = buyout / quantity
		end
	end
	if not price or price <= 0 then return nil end
	return math.floor(price + 0.5)
end

-- ------------------------------------------------------------------ scan loop

function WR:ScanRunning()
	return self.scan and self.scan.running or false
end

function WR:CollectScanResults(results)
	local scan = self.scan
	local counted = 0
	for _, info in ipairs(results or {}) do
		local quantity = Num(info.totalQuantity) or Num(info.quantity) or 0
		if quantity > 0 then
			local itemID = ItemIDFromKey(info.itemKey)
			local price = itemID and UnitPrice(info, quantity) or nil
			if itemID and price then
				local entry = scan.prices[itemID]
				if not entry then
					scan.prices[itemID] = { min = price, qty = quantity, listings = 1 }
				else
					if price < entry.min then entry.min = price end
					entry.qty = entry.qty + quantity
					entry.listings = entry.listings + 1
				end
				counted = counted + 1
			end
		end
	end
	scan.results = (scan.results or 0) + counted
	return counted
end

function WR:ScanProgress()
	local scan = self.scan
	if not scan.running then return end
	if scan.results and scan.results > 0 and scan.results % 500 < 20 then
		self:Print(string.format("scanning… %d listings, %d items, %d pages",
			scan.results, self:CountKeys(scan.prices), scan.pages or 0))
	end
end

function WR:RequestMorePages()
	local api = API()
	if not api then return false, "no auction API" end
	if api.HasFullBrowseResults then
		local ok, full = pcall(api.HasFullBrowseResults)
		if ok and full then
			return false, "full"
		end
	end
	if not api.RequestMoreBrowseResults then
		return false, "no RequestMoreBrowseResults"
	end
	local ok, err = pcall(api.RequestMoreBrowseResults)
	if not ok then return false, tostring(err) end
	self.scan.pages = (self.scan.pages or 0) + 1
	return true, "more"
end

function WR:FinishScan(reason)
	local scan = self.scan
	if not scan.running then return 0 end
	scan.running = false

	local count, cheapest, dearest = 0, nil, nil
	for itemID, entry in pairs(scan.prices) do
		if self:SetPrice(itemID, entry.min, "scan") then
			local stored = self:PriceEntry(itemID)
			if stored then
				stored.qty = entry.qty
				stored.listings = entry.listings
				stored.scannedAt = time and time() or 0
			end
			count = count + 1
			if not cheapest or entry.min < cheapest then cheapest = entry.min end
			if not dearest or entry.min > dearest then dearest = entry.min end
		end
	end

	local db = self:DB()
	db.lastScan = {
		at = time and time() or 0,
		items = count,
		listings = scan.results or 0,
		pages = scan.pages or 0,
		reason = reason or "done",
	}

	self:Print(string.format("|cff20ff20scan finished|r — %d items priced from %d listings (%d pages)",
		count, scan.results or 0, scan.pages or 0))
	if count > 0 then
		self:Config(string.format("cheapest %s · dearest %s · price book %d items",
			self:Money(cheapest), self:Money(dearest), self:PriceCount()))
	end
	if reason and reason ~= "done" and reason ~= "full" then
		self:Config(GREY .. "stopped: " .. tostring(reason) .. "|r")
	end

	scan.prices = {}
	scan.results = 0
	scan.pages = 0
	if self.GetTab and self:GetTab() == "ah" and self.Refresh then
		self:Refresh()
	end
	return count
end

function WR:CountKeys(tbl)
	local n = 0
	for _ in pairs(tbl or {}) do n = n + 1 end
	return n
end

function WR:StartScan()
	local api = API()
	if not api then
		self:Print("no auction house API on this client")
		return false
	end
	if not api.SendBrowseQuery then
		self:Print("SendBrowseQuery missing — cannot scan here")
		return false
	end
	if self.scan.running then
		self:Print("a scan is already running")
		return false
	end
	if _G.AuctionHouseFrame and _G.AuctionHouseFrame.IsShown and not _G.AuctionHouseFrame:IsShown() then
		self:Print("open the auction house first — the client only answers while it is open")
		return false
	end

	self.scan = { running = true, prices = {}, pages = 0, results = 0, started = time and time() or 0 }
	local ok, err = pcall(api.SendBrowseQuery,
		{ searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
	if not ok then
		self.scan.running = false
		self:Print("the client refused the browse query: " .. tostring(err))
		return false
	end
	self:Print("scanning the auction house… this pages in the background, no need to wait")
	return true
end

function WR:ScanStatus()
	local db = self:DB()
	local scan = self.scan
	if scan.running then
		return string.format("%s · %d items · %d listings · %d pages",
			GOLD .. "scanning|r", self:CountKeys(scan.prices), scan.results or 0, scan.pages or 0)
	end
	local last = db.lastScan
	if type(last) == "table" and last.at and last.at > 0 then
		local age = (time and time() or 0) - last.at
		return string.format("%d items · %d listings · %d min ago",
			last.items or 0, last.listings or 0, math.floor(age / 60))
	end
	return "never scanned"
end

-- ------------------------------------------------------------------ events

local events = CreateFrame("Frame", "WarRoomScanEvents")
local EVENTS = {
	"AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
	"AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
	"AUCTION_HOUSE_CLOSED",
	"AUCTION_HOUSE_SHOW",
}

for _, event in ipairs(EVENTS) do
	pcall(function() events:RegisterEvent(event) end)
end

local function OnAuctionEvent(event)
	if event == "AUCTION_HOUSE_SHOW" then
		if WR.AttachAuctionHouseButton then WR:AttachAuctionHouseButton() end
		if WR.MatchAuctionWidth then WR:MatchAuctionWidth() end
		return
	end
	if event == "AUCTION_HOUSE_CLOSED" then
		if WR:ScanRunning() then
			WR:FinishScan("auction house closed")
		end
		return
	end
	if not WR:ScanRunning() then return end
	local results = ReadResults()
	if #results > 0 then
		WR:CollectScanResults(results)
	end
	WR:ScanProgress()
	local more = WR:RequestMorePages()
	if not more then
		WR:FinishScan()
	end
end

events:SetScript("OnEvent", function(_, event)
	pcall(OnAuctionEvent, event)
end)

-- ------------------------------------------------------------------ AH button

-- Find the auction house's own tab strip (Auctions / Bids / …) so our button can
-- sit NEXT to those tabs instead of on top of them.
local function AhTabAnchor(ah)
	local candidates = {}
	local function consider(child)
		if type(child) ~= "table" or child == ah then return end
		local name
		local okName, value = pcall(function() return child:GetName() end)
		if okName then name = value end
		if type(name) ~= "string" or not string.find(name, "Tab") then return end
		if child.IsShown then
			local okShown, shown = pcall(function() return child:IsShown() end)
			if okShown and shown == false then return end
		end
		local right = 0
		local okRight, value2 = pcall(function() return child:GetRight() end)
		if okRight and type(value2) == "number" then right = value2 end
		candidates[#candidates + 1] = { frame = child, right = right }
	end

	local okChildren, children = pcall(function() return { ah:GetChildren() } end)
	if okChildren and type(children) == "table" then
		for _, child in ipairs(children) do consider(child) end
	end
	for _, name in ipairs({
		"AuctionFrameTab1", "AuctionFrameTab2", "AuctionFrameTab3",
		"AuctionHouseFrameTab1", "AuctionHouseFrameTab2", "AuctionsTab", "BidsTab",
	}) do
		consider(_G[name])
	end

	table.sort(candidates, function(a, b) return a.right > b.right end)
	return candidates[1] and candidates[1].frame or nil
end

-- A "War Room" tab on the auction house window, so the panel is one click away
-- from the window you are already looking at.
function WR:AttachAuctionHouseButton()
	WR.ahAnchor = WR.ahAnchor or "not placed"
	if _G.WarRoomAHButton then
		_G.WarRoomAHButton:Show()
		return _G.WarRoomAHButton
	end
	local ah = _G.AuctionHouseFrame
	if not ah then return nil end

	local button
	local ok = pcall(function()
		button = CreateFrame("Button", "WarRoomAHButton", ah)
		button:SetSize(96, 22)
		button:SetFrameStrata("HIGH")
		local label = button:CreateFontString("WarRoomAHButtonLabel", "OVERLAY",
			"GameFontHighlightSmall")
		if label and label.SetFontObject and _G.GameFontHighlightSmall then
			pcall(function() label:SetFontObject(_G.GameFontHighlightSmall) end)
		end
		label:SetAllPoints(button)
		label:SetJustifyH("CENTER")
		label:SetText(GOLD .. "War Room|r")
		if label.SetTextHeight then label:SetTextHeight(12) end
		button.label = label
		button:SetNormalTexture("Interface\\Buttons\\UI-Panel-Button-Up")
		button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
		-- First choice: a real tab in the auction window's own tab strip, to the
		-- right of the last one (the player circled our button overlapping it).
		local tab = AhTabAnchor(ah)
		local placedOnTab = false
		if tab then
			placedOnTab = pcall(function()
				-- Same style as the auction window's own tabs: same textures, same
				-- font, same height — and wide enough that the label actually fits.
				local height = 26
				local okH, tabHeight = pcall(function() return tab:GetHeight() end)
				if okH and type(tabHeight) == "number" and tabHeight >= 18 then height = tabHeight end

				local copiedNormal = false
				local function CopyTexture(getter, setter)
					if not (tab[getter] and button[setter]) then return false end
					local okTexture, texture = pcall(function() return tab[getter](tab) end)
					if not okTexture or not texture then return false end
					local okFile, file = pcall(function() return texture:GetTexture() end)
					if not okFile or not file then return false end
					pcall(function() button[setter](button, file) end)
					return true
				end
				copiedNormal = CopyTexture("GetNormalTexture", "SetNormalTexture")
				CopyTexture("GetPushedTexture", "SetPushedTexture")
				CopyTexture("GetHighlightTexture", "SetHighlightTexture")

				-- our own fallback art is a 256x64 sheet: without the texcoords the
				-- drawn face sits above the label ("text falling out of the tab").
				if not copiedNormal then
					local function FixCoords(getter)
						if not button[getter] then return end
						local okTexture, texture = pcall(function() return button[getter](button) end)
						if okTexture and texture and texture.SetTexCoord then
							pcall(function() texture:SetTexCoord(0, 0.625, 0, 0.6875) end)
						end
					end
					FixCoords("GetNormalTexture")
					FixCoords("GetPushedTexture")
					FixCoords("GetHighlightTexture")
				end

				-- the neighbour's label font, then measure OUR label in it
				if tab.GetFontString then
					local okFontString, fontString = pcall(function() return tab:GetFontString() end)
					if okFontString and fontString and fontString.GetFont then
						local okFont, font, size, flags = pcall(function() return fontString:GetFont() end)
						if okFont and font then
							pcall(function() label:SetFont(font, size, flags) end)
							if label.SetTextHeight and type(size) == "number" then
								label:SetTextHeight(size)
							end
						end
					end
				end

				local labelWidth = 76
				if label.GetStringWidth then
					local okMeasure, measured = pcall(function() return label:GetStringWidth() end)
					if okMeasure and type(measured) == "number" and measured > 0 then
						labelWidth = measured
					end
				end
				local width = labelWidth + 26
				local okW, tabWidth = pcall(function() return tab:GetWidth() end)
				if okW and type(tabWidth) == "number" and tabWidth > width then width = tabWidth end

				button:SetSize(width, height)
				button:SetPoint("LEFT", tab, "RIGHT", 2, 0)
				if label.SetPoint then
					label:ClearAllPoints()
					label:SetPoint("CENTER", button, "CENTER", 0, -1)
					if label.SetWidth then label:SetWidth(width - 8) end
					if label.SetJustifyH then label:SetJustifyH("CENTER") end
					if label.SetWordWrap then label:SetWordWrap(false) end
				end
			end)
			if placedOnTab then
				local okName, tabName = pcall(function() return tab:GetName() end)
				WR.ahAnchor = "next to " .. tostring(okName and tabName or "the auction tabs")
			end
		end

		local function OnScreen()
			if not (button.GetLeft and button.GetBottom) then return true end
			local okPos, left, bottom = pcall(function() return button:GetLeft(), button:GetBottom() end)
			if not okPos or type(left) ~= "number" or type(bottom) ~= "number" then return true end
			local scene = _G.UIParent
			if not (scene and scene.GetWidth and scene.GetHeight) then return true end
			local okW, width = pcall(function() return scene:GetWidth() end)
			local okH, height = pcall(function() return scene:GetHeight() end)
			if not (okW and okH and type(width) == "number" and type(height) == "number") then
				return true
			end
			return left >= 0 and bottom >= 0 and left <= width and bottom <= height
		end

		-- No tab strip found: the auction frame is resized on this client, so never
		-- trust a fixed coordinate: sit just BELOW the window when there is room,
		-- otherwise fall back to inside its bottom edge, then its top edge.
		if not placedOnTab then
			local anchors = {}
			local ahBottom
			if ah.GetBottom then
				local okBottom, value = pcall(function() return ah:GetBottom() end)
				if okBottom and type(value) == "number" then ahBottom = value end
			end
			if not ahBottom or ahBottom > 48 then
				anchors[#anchors + 1] = function()
					button:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 8, -6)
				end
			end
			anchors[#anchors + 1] = function() button:SetPoint("BOTTOMLEFT", ah, "BOTTOMLEFT", 8, 6) end
			anchors[#anchors + 1] = function() button:SetPoint("BOTTOMLEFT", ah, "BOTTOMLEFT", 8, 34) end
			anchors[#anchors + 1] = function() button:SetPoint("TOPLEFT", ah, "TOPLEFT", 8, -30) end

			WR.ahAnchor = "under the auction window (no tab strip found)"
			for _, anchor in ipairs(anchors) do
				local okAnchor = pcall(anchor)
				if okAnchor and OnScreen() then break end
			end
		end
		button:SetScript("OnClick", function() WR:ShowTab("ah") end)
		button:SetScript("OnEnter", function()
			if _G.GameTooltip and GameTooltip.SetOwner then
				GameTooltip:SetOwner(button, "ANCHOR_TOP")
				GameTooltip:AddLine("War Room", 1, 0.82, 0)
				GameTooltip:AddLine("Sell sheet, scan and post", 1, 1, 1)
				GameTooltip:Show()
			end
		end)
		button:SetScript("OnLeave", function()
			if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
	end)
	if not ok then return nil end
	return button
end
