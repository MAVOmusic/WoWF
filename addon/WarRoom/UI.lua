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
local ROW_HEIGHT = 30

local GOLD = "|cffffd200"
local WHITE = "|cffffffff"
local GREY = "|cff808080"
local GREEN = "|cff20ff20"
local RED = "|cffff4040"

local TABS = {
	{ key = "level", label = "Level" },
	{ key = "next", label = "Next" },
	{ key = "gear", label = "Gear" },
	{ key = "profs", label = "Profs" },
	{ key = "money", label = "Money" },
	{ key = "ah", label = "Auction" },
}

local frame, rows, tabs, statusText, headerText, hintText, selected

-- A FontString created without a template has NO font on the Midnight client and
-- SetText() then raises "Font not set". Always give the template, then force a
-- font object as a second attempt, then SetFont as a third. All guarded.
local FONT_TEMPLATE = "GameFontNormalSmall"

local function FontString(parent, name, template, size)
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
			created:SetFont(_G.STANDARD_TEXT_FONT, size or 12, "")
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

		for index, tab in ipairs(tabs) do
			local active = tab.key == tabKey
			tab.button:SetText((active and GOLD or GREY) .. tab.label .. "|r")
		end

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

local function MakeButton(name, parent, width, height, label)
	local button = CreateFrame("Button", name, parent)
	button:SetSize(width, height)
	button.label = FontString(button, tostring(name) .. "Label", "GameFontHighlightSmall", 11)
	button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
	button.label:SetText(label or "")
	button.SetText = function(self, text) self.label:SetText(text) end
	button:SetNormalTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Panel-Button-Highlight")
	if button.label.SetTextHeight then button.label:SetTextHeight(11) end
	return button
end

function WR:Build(force)
	if frame and not force then return frame end
	if force then
		frame, rows, tabs, statusText, headerText, hintText = nil, nil, nil, nil, nil, nil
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
		local saved = WR:DB().position
		if type(saved) == "table" and saved.x and saved.y then
			pcall(function()
				frame:ClearAllPoints()
				frame:SetPoint(saved.point or "TOPLEFT", UIParent, saved.relPoint or saved.point or "TOPLEFT",
					saved.x, saved.y)
			end)
		end
		if frame.SetBackdrop then
			frame:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
		if frame.SetBackdropColor then frame:SetBackdropColor(0, 0, 0, 0.92) end
		frame:Hide()
	end

	local function header()
		headerText = FontString(frame, "WarRoomHeader", "GameFontNormal", 14)
		headerText:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -16)
		local name = Data and Data.character and Data.character.name or "?"
		local level = Data and Data.character and Data.character.level or "?"
		local spec = Data and Data.character and Data.character.spec or "?"
		headerText:SetText(GOLD .. "WAR ROOM|r  " .. GREY .. tostring(name) .. " · " ..
			tostring(level) .. " " .. tostring(spec) .. "|r")
		if headerText.SetTextHeight then headerText:SetTextHeight(14) end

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
		local tabX = 20
		for index, tab in ipairs(TABS) do
			local button = MakeButton("WarRoomTab" .. index, frame, 70, 20, tab.label)
			button:SetPoint("TOPLEFT", frame, "TOPLEFT", tabX, -40)
			button:SetScript("OnClick", function() WR:SetTab(tab.key) end)
			tab.button = button
			tabs[index] = tab
			tabX = tabX + 72
		end
	end

	local function scrollRegion()
		local scroll = CreateFrame("ScrollFrame", "WarRoomScroll", frame)
		scroll:SetSize(WIDTH - 40, HEIGHT - 150)
		scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -70)
		local content = CreateFrame("Frame", "WarRoomContent", scroll)
		content:SetSize(WIDTH - 56, ROWS * ROW_HEIGHT)
		scroll:SetScrollChild(content)
		scroll:EnableMouseWheel(true)
		scroll:SetScript("OnMouseWheel", function(self, delta)
			local current = self:GetVerticalScroll() or 0
			local nextValue = current - (delta * ROW_HEIGHT * 2)
			if nextValue < 0 then nextValue = 0 end
			local maxScroll = (ROWS * ROW_HEIGHT) - (HEIGHT - 150)
			if maxScroll < 0 then maxScroll = 0 end
			if nextValue > maxScroll then nextValue = maxScroll end
			self:SetVerticalScroll(nextValue)
		end)

		rows = {}
		for index = 1, ROWS do
			local row = CreateFrame("Button", "WarRoomRow" .. index, content)
			row:SetSize(WIDTH - 56, ROW_HEIGHT)
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * ROW_HEIGHT))
			row.title = FontString(row, "WarRoomRow" .. index .. "Title", "GameFontHighlightSmall", 11)
			row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 2, 0)
			row.title:SetWidth(WIDTH - 80)
			row.title:SetJustifyH("LEFT")
			if row.title.SetTextHeight then row.title:SetTextHeight(11) end
			row.detail = FontString(row, "WarRoomRow" .. index .. "Detail", "GameFontHighlightSmall", 10)
			row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -13)
			row.detail:SetWidth(WIDTH - 96)
			row.detail:SetJustifyH("LEFT")
			if row.detail.SetTextHeight then row.detail:SetTextHeight(10) end
			row:SetScript("OnClick", function(self, button) WR:RowClicked(self, button) end)
			rows[index] = row
		end
	end

	local function actionBar()
		local LABELS = { "Done", "Skip", "Next", "Reset", "Help" }
		for index = 1, 5 do
			local button = MakeButton("WarRoomBar" .. index, frame, 70, 22, LABELS[index])
			button:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20 + ((index - 1) * 76), 34)
			button:SetScript("OnClick", function() WR:BarAction(index) end)
		end
		hintText = FontString(frame, "WarRoomHint", "GameFontDisableSmall", 10)
		hintText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 20)
		statusText = FontString(frame, "WarRoomStatus", "GameFontHighlightSmall", 10)
		statusText:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 20)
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
