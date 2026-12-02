-- WarRoom / UI.lua — the panel: tab strip, row list, action bar.
-- Everything here is created with plain API calls and pcall-guarded on refresh,
-- so one bad string can never leave a blank frame on screen.

local ADDON, WR = ...
if type(WR) ~= "table" then
	WR = _G.WarRoom
end
_G.WarRoom = WR

local Data = _G.WarRoomData

local WIDTH, HEIGHT = 470, 610
local ROWS = 16
local ROW_HEIGHT = 32
-- Side tab strip: icon buttons down the right edge with the tab's name floating
-- next to the icon (the character-pane pattern the player asked for).
local TAB_SIZE = 34
local TAB_STEP = 40
local TAB_X = -14
local TAB_TOP = -72
local LIST_WIDTH = WIDTH - 40 - 56

local GOLD = "|cffffd200"
local WHITE = "|cffffffff"
local GREY = "|cffb8b8b8"
local GREEN = "|cff20ff20"
local RED = "|cffff4040"

local TABS = {
	{ key = "level", label = "Level", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	{ key = "next", label = "Next", icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike" },
	{ key = "gear", label = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate01" },
	{ key = "profs", label = "Profs", icon = "Interface\\Icons\\Trade_BlackSmithing" },
	{ key = "money", label = "Money", icon = "Interface\\Icons\\INV_Misc_Coin_01" },
	{ key = "ah", label = "Auction", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
}

local frame, rows, tabs, statusText, headerText, hintText, tabNameText, selected

-- A FontString created without a template has NO font on the Midnight client and
-- SetText() then raises "Font not set". Always give the template, then force a
-- font object as a second attempt, then SetFont as a third. All guarded.
local FONT_TEMPLATE = "GameFontNormalSmall"

local function FontString(parent, name, template, size, flags)
	template = template or FONT_TEMPLATE
	local created
	local ok = pcall(function()
		created = parent:CreateFontString(name, "OVERLAY", template)
	end)
	if not ok or not created then
		created = parent:CreateFontString(name, "OVERLAY")
	end
	pcall(function()
		local fontObject = _G[template]
		if created.SetFontObject and type(fontObject) == "table" then
			created:SetFontObject(fontObject)
		end
	end)
	pcall(function()
		if created.SetFont and _G.STANDARD_TEXT_FONT then
			created:SetFont(_G.STANDARD_TEXT_FONT, size or 12, flags or "OUTLINE")
		end
	end)
	return created
end

local function Cut(text, limit)
	text = tostring(text or "")
	if #text <= limit then
		return text
	end
	return text:sub(1, limit - 3) .. "..."
end

local function Tick(flag)
	return flag and GREEN .. "[x]|r " or GREY .. "[ ]|r "
end

-- ------------------------------------------------------------------ row model

-- Every row is { title, detail, key, kind }. Rows with a key are milestones and
-- can be ticked; the rest are information.
local function MilestoneRow(milestone)
	local done = WR:IsDone(milestone.key)
	local skipped = WR:IsSkipped(milestone.key)
	local badge = string.format("%sL%02d|r ", GOLD, milestone.level or 0)
	local title = Tick(done) .. badge .. (done and GREY or WHITE) .. tostring(milestone.title) .. "|r"
	if skipped then
		title = title .. GREY .. "  (skipped)|r"
	end
	return {
		title = title,
		detail = (done and GREY or WHITE) .. Cut(milestone.action, 96) .. "|r",
		key = milestone.key,
		kind = "milestone",
		milestone = milestone,
	}
end

local function InfoRow(title, detail)
	return { title = title, detail = GREY .. Cut(detail, 96) .. "|r", kind = "info" }
end

local function LevelRows()
	local list, level = {}, WR:Level() or 0
	table.insert(list, InfoRow(GOLD .. "Fastest route to 40|r",
		"tick what you have done; the Next tab keeps the order"))

	for _, milestone in ipairs(WR:Milestones()) do
		if (milestone.level or 0) >= level - 1 and (milestone.level or 0) <= 40 then
			table.insert(list, MilestoneRow(milestone))
		end
	end

	for _, tip in ipairs(Data and Data.tips or {}) do
		table.insert(list, InfoRow(GOLD .. "tip|r", tip))
	end
	return list
end

local function NextRows()
	local list = {}
	local nextMilestone = WR:NextMilestone()
	if not nextMilestone then
		table.insert(list, InfoRow(GREEN .. "Everything is done or skipped|r",
			"/wr reset starts the list over"))
		return list
	end

	table.insert(list, InfoRow(GOLD .. "Do this next|r", "one thing at a time beats a plan you never finish"))
	table.insert(list, {
		title = string.format("%sL%02d|r %s%s|r", GOLD, nextMilestone.level or 0,
			WHITE, tostring(nextMilestone.title)),
		detail = GREEN .. Cut(nextMilestone.action, 96) .. "|r",
		key = nextMilestone.key,
		kind = "milestone",
		milestone = nextMilestone,
	})
	table.insert(list, InfoRow(GREY .. "where|r", tostring(nextMilestone.where)))
	table.insert(list, InfoRow(GREY .. "why|r", tostring(nextMilestone.why)))

	local shown = 0
	for _, milestone in ipairs(WR:Milestones()) do
		if milestone.key ~= nextMilestone.key and WR:IsOpen(milestone.key) then
			if shown == 0 then
				table.insert(list, InfoRow(GOLD .. "Then, in order|r", "priority order, not level order"))
			end
			shown = shown + 1
			if shown > 8 then break end
			table.insert(list, MilestoneRow(milestone))
		end
	end
	return list
end

local function GearRows()
	local list = {}
	if not Data or not Data.equipment then
		return { InfoRow(RED .. "No equipment in this build|r", "re-run scripts/build_warroom.py") }
	end
	table.insert(list, InfoRow(GOLD .. "What you are wearing|r",
		"from the armory snapshot " .. tostring(Data.generatedAt)))

	local empty = {}
	for _, slot in ipairs(Data.equipment) do
		if slot.empty then
			table.insert(empty, slot.label)
			table.insert(list, InfoRow(GOLD .. tostring(slot.label) .. "|r " .. RED .. "EMPTY|r",
				"an empty slot is free stats - fill it before you buy anything expensive"))
		else
			local suffix = slot.reqLevel and (" · req " .. tostring(slot.reqLevel)) or ""
			table.insert(list, InfoRow(GOLD .. tostring(slot.label) .. "|r " .. WHITE ..
				tostring(slot.item) .. "|r", "armor " .. tostring(slot.armor or "?") .. suffix))
		end
	end
	if Data.specNote then
		table.insert(list, InfoRow(GOLD .. "Spec note|r", Data.specNote))
	end
	return list
end

local function ProfRows()
	local list = {}
	table.insert(list, InfoRow(GOLD .. "Professions|r",
		"a capped skill earns nothing - train it before farming more"))
	for _, p in ipairs(Data and Data.professions or {}) do
		local capped = p.capped
		local detail = capped and (RED .. "CAPPED — train first|r")
			or (GREEN .. "has room|r")
		table.insert(list, {
			title = WHITE .. tostring(p.name) .. "|r  " .. GREY ..
				tostring(p.current) .. "/" .. tostring(p.cap) .. "|r",
			detail = detail .. "  " .. GREY .. Cut(tostring(p.next or ""), 70) .. "|r",
			kind = "info",
		})
	end
	for _, zone in ipairs(Data and Data.zones or {}) do
		if zone.mining and (tonumber(zone.min) or 0) <= (WR:Level() or 27) + 3 then
			table.insert(list, InfoRow(GOLD .. "Ore in " .. tostring(zone.name) .. "|r " ..
				GREY .. string.format("%s-%s", tostring(zone.min), tostring(zone.max)) .. "|r",
				tostring(zone.mining)))
		end
	end
	return list
end

local function MoneyRows()
	local list = {}
	table.insert(list, InfoRow(GOLD .. "Trunk routes (band 130+ water)|r",
		"pools roll the zone's band, so pools drop trunks"))
	for _, route in ipairs(Data and Data.moneyRoutes or {}) do
		local detail
		if route.boxes then
			detail = GREEN .. tostring(route.boxes) .. "|r" ..
				(route.value and (" · " .. tostring(route.value) .. "/hr") or "")
		else
			detail = GREY .. "untested — read the Fishing Book here|r"
		end
		table.insert(list, {
			title = WHITE .. tostring(route.zone) .. "|r " .. GREY .. string.format("needs %s · mobs %s",
				tostring(route.skill), tostring(route.mobs)) .. "|r",
			detail = detail,
			kind = "info",
		})
	end
	for _, loot in ipairs(Data and Data.trunkLoot or {}) do
		table.insert(list, InfoRow(GOLD .. "In trunks|r " .. WHITE .. tostring(loot.item) .. "|r",
			string.format("vendor %s, auction %s — post it, do not vendor it",
				WR:Money(loot.vendor), WR:Money(loot.auction))))
	end
	return list
end

local function AuctionRows()
	if WR.AuctionRows then
		local ok, list = pcall(WR.AuctionRows, WR)
		if ok and type(list) == "table" then
			return list
		end
		return { InfoRow(RED .. "The auction tab failed to build|r", tostring(list)) }
	end
	return { InfoRow(RED .. "Auction module missing|r", "Auction.lua did not load") }
end

local BUILDERS = {
	level = LevelRows, next = NextRows, gear = GearRows, profs = ProfRows, money = MoneyRows,
	ah = AuctionRows,
}

local function RowsForTab(key)
	local builder = BUILDERS[key] or NextRows
	local ok, list = pcall(builder)
	if not ok then
		return { InfoRow(RED .. "This tab failed to build|r", tostring(list)) }
	end
	return list
end

-- ------------------------------------------------------------------ rendering

function WR:SavePanelPosition()
	if not frame or not frame.GetPoint then return end
	local ok, point, _, relPoint, x, y = pcall(function()
		return frame:GetPoint(1)
	end)
	if ok and point and x and y then
		self:DB().position = { point = point, relPoint = relPoint or point, x = x, y = y }
	end
end

function WR:ResetPanelPosition()
	self:DB().position = nil
	if frame then
		pcall(function()
			frame:ClearAllPoints()
			frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end)
	end
	self:Print("panel position reset")
end

function WR:Refresh()
	-- A half-built panel (one stage failed) must never throw here: rebuild instead.
	if not frame or not tabs or not rows then
		self:Build(true)
		if not frame or not tabs then return end
	end
	local ok, err = pcall(function()
		local tabKey = self:DB().tab or "level"
		local list = RowsForTab(tabKey)
		if type(list) ~= "table" then list = {} end

		self:StyleTabs(tabKey)

		for index = 1, ROWS do
			local row = rows[index]
			local entry = list[index]
			if entry then
				row.entry = entry
				row.title:SetText(entry.title or "")
				row.detail:SetText(entry.detail or "")
				row:Show()
				row.title:Show()
				row.detail:Show()
			else
				row.entry = nil
				row:Hide()
				row.title:Hide()
				row.detail:Hide()
			end
		end

		-- the bar is context aware: milestones on the plan tabs, auction on the ah tab
		local ah = tabKey == "ah"
		local labels = ah and { "Post", "Scan", "Import", "Probe", "List" }
			or { "Done", "Skip", "Next", "Reset", "Help" }
		for index, label in ipairs(labels) do
			local button = _G["WarRoomBar" .. index]
			if button and button.SetText then
				button:SetText((ah and WHITE or "") .. label .. "|r")
			end
		end

		local done, total = self:Progress()
		if statusText then
			statusText:SetText(string.format("%s%d/%d done|r · %s%s|r",
				GOLD, done, total, GREY, Data and Data.generatedAt or "?"))
		end
		if hintText then
			hintText:SetText(GREY .. "click = done · right-click = skip|r")
		end
	end)
	if not ok then
		WR:Print("|cffff4040render failed:|r " .. tostring(err))
	end
end

-- The panel frame, or nil when it has not been built (or failed to build).
function WR:Panel()
	return frame
end

function WR:SetTab(key)
	self:DB().tab = key
	self:Refresh()
end

function WR:RowClicked(row, button)
	if not row or not row.entry then return end
	local entry = row.entry
	if entry.key then
		if button == "RightButton" then
			self:MarkSkipped(entry.key)
			self:Print("skipped: " .. tostring(entry.milestone and entry.milestone.title))
		else
			local nowDone = self:MarkDone(entry.key)
			self:Print((nowDone and "done: " or "reopened: ") ..
				tostring(entry.milestone and entry.milestone.title))
		end
		self:Refresh()
		return
	end
	if entry.kind == "auction" and entry.itemID then
		self.selected = entry.itemID
		if self.PreparePost then
			self:PreparePost(entry.itemID)
		end
		return
	end
	self:Print(entry.title)
	self:Config(entry.detail)
end

function WR:ActionDone()
	local next = self:NextMilestone()
	if not next then
		self:Print("nothing open to mark")
		return
	end
	self:MarkDone(next.key)
	self:Print("done: " .. tostring(next.title))
	self:Refresh()
end

function WR:ActionSkip()
	local next = self:NextMilestone()
	if not next then
		self:Print("nothing open to skip")
		return
	end
	self:MarkSkipped(next.key)
	self:Print("skipped: " .. tostring(next.title))
	self:Refresh()
end

function WR:ActionReset()
	self:Reset()
	self:Print("milestones reset")
	self:Refresh()
end

function WR:BarAction(index)
	if self:GetTab() == "ah" then
		if index == 1 then
			if self.selected then
				self:PostItem(self.selected, false)
			else
				self:Print("click an item row first")
			end
		elseif index == 2 then
			if self:ScanRunning() then
				self:Print("scan already running — /wr ah scanstop to stop")
			else
				self:StartScan()
			end
		elseif index == 3 then
			self:ImportPrices()
		elseif index == 4 then
			self:AhProbe()
		else
			self:ChatAuction()
		end
		self:Refresh()
		return
	end
	if index == 1 then
		self:ActionDone()
	elseif index == 2 then
		self:ActionSkip()
	elseif index == 3 then
		self:ChatNext()
	elseif index == 4 then
		self:ActionReset()
	else
		self:Help()
	end
end

-- ------------------------------------------------------------------ build

local function MakeButton(name, parent, width, height, label, size)
	size = size or 12
	local button = CreateFrame("Button", name, parent)
	button:SetSize(width, height)
	button.label = FontString(button, tostring(name) .. "Label", "GameFontNormalSmall", size)
	button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
	if button.label.SetWidth then button.label:SetWidth(width - 4) end
	if button.label.SetWordWrap then button.label:SetWordWrap(false) end
	button.label:SetText(label or "")
	button.SetText = function(self, text) self.label:SetText(text) end
	button:SetNormalTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
	if button.label.SetTextHeight then button.label:SetTextHeight(size) end
	return button
end

-- The side strip keeps the active tab's name on screen; hovering any icon shows
-- that tab's name in the same spot (the character pane's floating label).
local function ShowTabName(tab)
	if not tabNameText then return end
	pcall(function()
		tabNameText:SetText(GOLD .. tostring(tab and tab.label or "") .. "|r")
		tabNameText:ClearAllPoints()
		if tab and tab.button then
			-- outside the panel, like the character pane's tab labels
			tabNameText:SetPoint("LEFT", tab.button, "RIGHT", 6, 0)
		else
			tabNameText:SetPoint("RIGHT", frame, "RIGHT", -56, -40)
		end
	end)
end

-- Selected icon is full brightness with a gold edge, the rest are dimmed.
function WR:StyleTabs(key)
	local chosen
	for _, tab in ipairs(tabs or {}) do
		if tab.button then
			local active = tab.key == key
			if active then chosen = tab end
			local icon = tab.button.icon
			if icon and icon.SetVertexColor then
				local shade = active and 1 or 0.4
				icon:SetVertexColor(shade, shade, shade)
			end
			local border = tab.button.border
			if border then
				if active then border:Show() else border:Hide() end
			end
		end
	end
	ShowTabName(chosen)
end

-- Where the panel sits: the saved drag position, else the middle of the screen.
function WR:ApplyPanelPosition()
	if not frame then return end
	local saved = self:DB().position
	pcall(function()
		frame:ClearAllPoints()
		if type(saved) == "table" and saved.x and saved.y then
			frame:SetPoint(saved.point or "TOPLEFT", UIParent, saved.relPoint or saved.point or "TOPLEFT",
				saved.x, saved.y)
		else
			frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end
	end)
end

function WR:Build(force)
	-- ONE panel, always. Re-creating the frame on every open is what stacked a new
	-- copy on screen each time the auction button was clicked, none of them closable.
	if frame then
		-- Reuse, never recreate: the panel is a singleton.
		self.buildStage = "reuse"
		self.buildError = nil
		if force then
			self:ApplyPanelPosition()
			self:Refresh()
		end
		return frame
	end

	-- Each stage runs on its own: if the client rejects one call, the error names the
	-- stage and the panel is torn down instead of being left half-alive.
	local function stage(name, fn)
		local ok, err = pcall(fn)
		if not ok then
			WR.buildError = name .. ": " .. tostring(err)
			WR.buildStage = name
			return false
		end
		WR.buildStage = name
		WR.buildError = nil
		return true
	end

	local function shell()
		local template = BackdropTemplateMixin and "BackdropTemplate" or nil
		frame = CreateFrame("Frame", "WarRoomFrame", UIParent, template)
		frame:SetSize(WIDTH, HEIGHT)
		frame:SetPoint("CENTER")
		frame:SetFrameStrata("FULLSCREEN_DIALOG")
		frame:EnableMouse(true)
		frame:SetMovable(true)
		frame:SetClampedToScreen(true)
		frame:RegisterForDrag("LeftButton")
		frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
		frame:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			WR:SavePanelPosition()
		end)
		-- restore where the player left it
		WR:ApplyPanelPosition()
		if frame.SetBackdrop then
			frame:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		-- A near-solid panel: the old 0.92 over a busy world was unreadable.
		if frame.SetBackdropColor then frame:SetBackdropColor(0.02, 0.02, 0.03, 1) end
		if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(0.6, 0.5, 0.2, 1) end
		frame:Hide()
	end

	local function header()
		headerText = FontString(frame, "WarRoomHeader", "GameFontNormal", 16)
		headerText:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -14)
		local name = Data and Data.character and Data.character.name or "?"
		local level = Data and Data.character and Data.character.level or "?"
		local spec = Data and Data.character and Data.character.spec or "?"
		headerText:SetText(GOLD .. "WAR ROOM|r  " .. GREY .. tostring(name) .. " · " ..
			tostring(level) .. " " .. tostring(spec) .. "|r")
		if headerText.SetTextHeight then headerText:SetTextHeight(16) end

		-- floating name for the side tabs, re-anchored to whichever icon is active
		tabNameText = FontString(frame, "WarRoomTabName", "GameFontNormal", 13)
		if tabNameText.SetJustifyH then tabNameText:SetJustifyH("LEFT") end
		if tabNameText.SetShadowOffset then tabNameText:SetShadowOffset(1, -1) end
		if tabNameText.SetShadowColor then tabNameText:SetShadowColor(0, 0, 0, 1) end
		tabNameText:SetPoint("LEFT", frame, "RIGHT", 6, 0)
		tabNameText:SetText("")

		local close = CreateFrame("Button", "WarRoomClose", frame)
		close:SetSize(22, 22)
		close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
		close:SetScript("OnClick", function() if frame then frame:Hide() end end)
		local label = FontString(close, "WarRoomCloseLabel", "GameFontHighlightLarge", 14)
		label:SetPoint("CENTER", close, "CENTER", 0, 0)
		label:SetText(RED .. "x|r")
		close.label = label
	end

	local function tabStrip()
		tabs = {}
		for index, tab in ipairs(TABS) do
			local button = CreateFrame("Button", "WarRoomTab" .. index, frame)
			button:SetSize(TAB_SIZE, TAB_SIZE)
			button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", TAB_X, TAB_TOP - ((index - 1) * TAB_STEP))
			button:SetFrameLevel((frame:GetFrameLevel() or 1) + 2)
			local icon = button:CreateTexture("WarRoomTab" .. index .. "Icon", "ARTWORK")
			icon:SetTexture(tab.icon)
			icon:SetAllPoints(button)
			if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
			button.icon = icon
			local border = button:CreateTexture("WarRoomTab" .. index .. "Border", "OVERLAY")
			border:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
			border:SetAllPoints(button)
			if border.SetBlendMode then border:SetBlendMode("ADD") end
			border:Hide()
			button.border = border
			if button.SetHighlightTexture then
				button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
			end
			button:SetScript("OnEnter", function()
				ShowTabName(tab)
				if _G.GameTooltip and GameTooltip.SetOwner then
					GameTooltip:SetOwner(button, "ANCHOR_LEFT")
					GameTooltip:AddLine(tab.label, 1, 0.82, 0)
					GameTooltip:Show()
				end
			end)
			button:SetScript("OnLeave", function()
				WR:StyleTabs(WR:DB().tab or "level")
				if _G.GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
			end)
			button:SetScript("OnClick", function() WR:SetTab(tab.key) end)
			tab.button = button
			tabs[index] = tab
		end
	end

	local function scrollRegion()
		local scroll = CreateFrame("ScrollFrame", "WarRoomScroll", frame)
		scroll:SetSize(LIST_WIDTH + 12, HEIGHT - 152)
		scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -66)
		local content = CreateFrame("Frame", "WarRoomContent", scroll)
		content:SetSize(LIST_WIDTH, ROWS * ROW_HEIGHT)
		scroll:SetScrollChild(content)
		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(self, delta)
			local current = self:GetVerticalScroll() or 0
			local nextValue = current - (delta * ROW_HEIGHT * 2)
			if nextValue < 0 then nextValue = 0 end
			local maxScroll = (ROWS * ROW_HEIGHT) - (HEIGHT - 152)
			if maxScroll < 0 then maxScroll = 0 end
			if nextValue > maxScroll then nextValue = maxScroll end
			self:SetVerticalScroll(nextValue)
		end)

		rows = {}
		for index = 1, ROWS do
			local row = CreateFrame("Button", "WarRoomRow" .. index, content)
			row:SetSize(LIST_WIDTH, ROW_HEIGHT)
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * ROW_HEIGHT))
			-- alternating dark bands: text on bare world was unreadable
			local bg = row:CreateTexture("WarRoomRow" .. index .. "Bg", "BACKGROUND")
			bg:SetTexture("Interface\\Tooltips\\UI-Tooltip-Background")
			if bg.SetVertexColor then
				bg:SetVertexColor(0, 0, 0, (index % 2 == 0) and 0.55 or 0.3)
			end
			bg:SetAllPoints(row)
			row.bg = bg
			row.title = FontString(row, "WarRoomRow" .. index .. "Title", "GameFontHighlightSmall", 12)
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -1)
			row.title:SetWidth(LIST_WIDTH - 8)
			row.title:SetJustifyH("LEFT")
			if row.title.SetWordWrap then row.title:SetWordWrap(false) end
			if row.title.SetTextHeight then row.title:SetTextHeight(12) end
			row.detail = FontString(row, "WarRoomRow" .. index .. "Detail", "GameFontHighlightSmall", 11, "OUTLINE")
			row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 16, -15)
			row.detail:SetWidth(LIST_WIDTH - 24)
			row.detail:SetJustifyH("LEFT")
			if row.detail.SetWordWrap then row.detail:SetWordWrap(false) end
			if row.detail.SetTextHeight then row.detail:SetTextHeight(11) end
			row:SetScript("OnClick", function(self, button) WR:RowClicked(self, button) end)
			rows[index] = row
		end
	end

	local function actionBar()
		local LABELS = { "Done", "Skip", "Next", "Reset", "Help" }
		for index = 1, 5 do
			local button = MakeButton("WarRoomBar" .. index, frame, 82, 24, LABELS[index], 12)
			button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20 + ((index - 1) * 86), 34)
			button:SetScript("OnClick", function() WR:BarAction(index) end)
		end
		hintText = FontString(frame, "WarRoomHint", "GameFontHighlightSmall", 11)
		hintText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 16)
		statusText = FontString(frame, "WarRoomStatus", "GameFontHighlightSmall", 11)
		statusText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 16)
	end

	local function finish()
		if type(UISpecialFrames) == "table" then
			UISpecialFrames[#UISpecialFrames + 1] = "WarRoomFrame"
		end
	end

	local stages = {
		{ "shell", shell }, { "header", header }, { "tabs", tabStrip },
		{ "rows", scrollRegion }, { "actionbar", actionBar }, { "finish", finish },
	}
	for _, entry in ipairs(stages) do
		if not stage(entry[1], entry[2]) then
			local message = WR.buildError
			if frame then frame:Hide() end
			frame, rows, tabs = nil, nil, nil
			WR:Print("|cffff4040panel could not be built|r — " .. tostring(message))
			WR:Config("this is a client API difference, not your data: paste /wr diag")
			return nil
		end
	end

	WR:Refresh()
	return frame
end

function WR:Toggle()
	if not frame or not tabs then
		self:Build(true)
	end
	if not frame then return end
	if frame:IsShown() then
		frame:Hide()
	else
		self:Refresh()
		frame:Show()
	end
end

function WR:Show()
	self:Build(true)
	if not frame then return end
	self:Refresh()
	frame:Show()
end
