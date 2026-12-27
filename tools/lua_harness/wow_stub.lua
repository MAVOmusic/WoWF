-- Minimal World of Warcraft API stub, enough to boot an addon headless.
-- Not a game client: it exists to catch nil errors, bad API calls and logic bugs
-- in the code paths the harness exercises (events, slash commands, panel render).

local chat = {}
local frames = {}
local unpack = table.unpack or unpack

Harness = {
	chat = chat,
	frames = frames,
	unitLevel = 23,
	links = {},
	maxRows = 0,
	secretToken = {},
	returnSecret = false,
}
Harness.__index = Harness

UISpecialFrames = {}
NUM_BAG_SLOTS = 4
REAGENT_BAG = -3
GameFontNormal = {}
GameFontHighlightSmall = {}
-- A tooltip that records the lines it is given and can fire OnTooltipSetItem,
-- so the Auctionator-style price lines are testable.
Harness.tooltipLines = {}
Harness.shiftDown = false

-- The tooltip keeps a width the way the client does: it is measured when the item is
-- drawn, and anything added later is drawn outside the border unless somebody grows it.
Harness.tooltipBaseWidth = 200

local function TooltipLine(text)
	local plain = tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	local line = { text = text }
	line.GetText = function(self) return self.text end
	line.GetStringWidth = function(self) return #plain * 7.5 end
	return line
end

GameTooltip = {
	lines = {},
	width = 200,
	GetName = function(self) return "GameTooltip" end,
	GetWidth = function(self) return self.width end,
	SetWidth = function(self, value) self.width = value end,
	SetOwner = function(self)
		self.lines = {}
		self.width = Harness.tooltipBaseWidth
		Harness.tooltipLines = self.lines
	end,
	NumLines = function(self) return #self.lines end,
	ClearLines = function(self)
		self.lines = {}
		Harness.tooltipLines = self.lines
	end,
	AddLine = function(self, text)
		local line = TooltipLine(text)
		table.insert(self.lines, line)
		_G["GameTooltipTextLeft" .. #self.lines] = line
		Harness.tooltipLines = self.lines
	end,
	AddDoubleLine = function(self, left, right)
		Harness.doubleLines = (Harness.doubleLines or 0) + 1
		local line = { text = tostring(left) .. "|" .. tostring(right), left = left, right = right }
		table.insert(self.lines, line)
		Harness.tooltipLines = self.lines
	end,
	Show = function(self)
		self.shown = true
		Harness.tooltipShows = (Harness.tooltipShows or 0) + 1
	end,
	Hide = function(self)
		self.shown = false
		Harness.tooltipHides = (Harness.tooltipHides or 0) + 1
	end,
	IsShown = function(self) return self.shown and true or false end,
	GetItem = function(self) return self.itemName, self.itemLink end,
	SetHyperlink = function(self, link)
		self.lines = {}
		Harness.tooltipLines = self.lines
		self.itemLink = link
		self.itemName = link
		-- the client writes the item's name as the first line
		local name = type(link) == "string" and string.match(link, "%[(.-)%]") or nil
		if name then self:AddLine(name) end
		if self.scripts and self.scripts["OnTooltipSetItem"] then
			self.scripts["OnTooltipSetItem"](self)
		end
	end,
	SetBagItem = function(self, bag, slot)
		self.lines = {}
		Harness.tooltipLines = self.lines
		local entry = Harness.bags[bag] and Harness.bags[bag][slot]
		if not entry then return end
		self.itemLink = Harness.MakeLink(entry.itemID,
			(Harness.items[entry.itemID] or {}).name or "item")
		self.itemName = self.itemLink
		if self.scripts and self.scripts["OnTooltipSetItem"] then
			self.scripts["OnTooltipSetItem"](self)
		end
	end,
	HookScript = function(self, name, fn)
		self.scripts = self.scripts or {}
		self.scripts[name] = fn
	end,
	SetScript = function(self, name, fn)
		self.scripts = self.scripts or {}
		self.scripts[name] = fn
	end,
	GetScript = function(self, name) return self.scripts and self.scripts[name] end,
}

function IsShiftKeyDown() return Harness.shiftDown and true or false end
Minimap = {
	GetFrameLevel = function() return 1 end,
	GetWidth = function() return 140 end,
	GetHeight = function() return 140 end,
	GetCenter = function() return 100, 100 end,
	GetEffectiveScale = function() return 1 end,
}
SlashCmdList = {}
UIPanelCloseButton = true
BackdropTemplateMixin = true
UIParent = {
	width = 1024, height = 768, children = {},
	GetWidth = function() return 1024 end,
	GetHeight = function() return 768 end,
	GetEffectiveScale = function() return 1 end,
	GetChildren = function(self) return self.children end,
}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
GameFontHighlightSmall = {}
GameFontNormalSmall = {}
GameFontDisableSmall = {}
GameFontHighlightLarge = {}
GameFontNormal = {}

DEFAULT_CHAT_FRAME = {
	AddMessage = function(_, message)
		chat[#chat + 1] = tostring(message)
	end,
}

-- The production chat bridge uses hooksecurefunc; emulate its post-hook behavior for
-- the plain-Lua harness so Auctionator completion lines can exercise the import path.
function hooksecurefunc(target, method, callback)
	assert(type(target) == "table" and type(target[method]) == "function")
	local original = target[method]
	target[method] = function(...)
		local result = original(...)
		callback(...)
		return result
	end
end

-- Screen rectangle of a region: parent assumed to start at 0,0 (good enough for
-- "does this button land inside the window" checks).
function Rect(region)
	local width = region:GetWidth()
	local height = region:GetHeight()
	local relTo = region.relTo
	local rx, ry, rw, rh = 0, 0, 1024, 768

	if relTo and relTo ~= region and relTo.GetWidth then
		local okW, value = pcall(function() return relTo:GetWidth() end)
		if okW and type(value) == "number" then rw = value end
		local okH, value2 = pcall(function() return relTo:GetHeight() end)
		if okH and type(value2) == "number" then rh = value2 end
		if relTo.GetLeft then
			local okL, left = pcall(function() return relTo:GetLeft() end)
			if okL and type(left) == "number" then rx = left end
			local okB, bottom = pcall(function() return relTo:GetBottom() end)
			if okB and type(bottom) == "number" then ry = bottom end
		end
	end

	local point = region.point or "CENTER"
	local x, y = region.x or 0, region.y or 0
	local left, bottom

	if point == "LEFT" then
		left = rx + rw + x
	elseif point == "RIGHT" then
		left = rx + x - width
	elseif point:find("LEFT") then
		left = rx + x
	elseif point:find("RIGHT") then
		left = rx + rw + x - width
	else
		left = rx + (rw / 2) + x - (width / 2)
	end

	if point == "TOP" then
		bottom = ry + rh + y - height
	elseif point == "BOTTOM" then
		bottom = ry + y
	elseif point:find("BOTTOM") then
		bottom = ry + y
	elseif point:find("TOP") then
		bottom = ry + rh + y - height
	else
		bottom = ry + (rh / 2) + y - (height / 2)
	end

	return left, bottom, left + width, bottom + height
end

-- A texture handle remembers texcoords, like a real texture object.
local function TextureHandle(owner, field, coordsField)
	return {
		GetTexture = function() return owner[field] end,
		SetTexCoord = function(_, left, right, top, bottom)
			owner[coordsField] = { left, right, top, bottom }
		end,
		SetAllPoints = function(_, target) owner[field .. "AllPoints"] = target end,
		GetTexCoord = function() return owner[coordsField] end,
	}
end

-- UIParent, as in the game, can create the regions an addon keeps for measuring text.
-- (Defined here so NewRegion is in scope; the call happens after the stub is loaded.)
local MakeRegion
function UIParent.CreateFontString(_, name, layer, template)
	local region = MakeRegion("FontString", template or "GameFontHighlight")
	if name then _G[name] = region end
	return region
end

local function NewRegion(kind, template)
	-- A FontString without a template has no font on this client, and SetText on it
	-- raises "Font not set". Modelled here so the harness catches that bug.
	local region = { kind = kind, shown = true, text = nil,
		font = (kind ~= "FontString") or (template ~= nil) }
	function region:SetText(value)
		if self.kind == "FontString" and not self.font then
			error("attempt to set a font on a FontString with no font (Font not set)", 2)
		end
		self.text = value
	end
	function region:GetText() return self.text end
	function region:GetStringWidth()
		local plain = tostring(self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		return #plain * 7.5
	end
	function region:GetFont() return self.fontFile, self.fontSize, self.fontFlags end
	function region:SetPoint(point, relTo, relPoint, x, y)
		-- a frame can be marked broken to model the client refusing to re-anchor an
		-- existing frame ("SetPoint would result in anchor family connection")
		if rawget(self, "broken") then
			error("Action[SetPoint] failed because[SetPoint would result in anchor family " ..
				"connection]: attempted from: " .. tostring(rawget(self, "name")) .. ":SetPoint.", 2)
		end
		self.point = point or "CENTER"
		self.relTo = relTo
		self.relPoint = relPoint or "CENTER"
		self.x, self.y = x or 0, y or 0
	end
	function region:ClearAllPoints()
		self.point, self.relTo, self.relPoint, self.x, self.y = nil, nil, nil, 0, 0
	end
	function region:GetPoint()
		return self.point or "CENTER", self.relTo or _G.UIParent, self.relPoint or "CENTER",
			self.x or 0, self.y or 0
	end
	-- Screen-space rectangle, approximated from the anchor and the parent's size.
	function region:GetLeft()
		local left = Rect(self)
		return left
	end
	function region:GetBottom()
		local _, bottom = Rect(self)
		return bottom
	end
	function region:GetRight()
		local _, _, right = Rect(self)
		return right
	end
	function region:GetTop()
		local _, _, _, top = Rect(self)
		return top
	end
	function region:SetWidth(value) self.width = value end
	function region:SetHeight(value) self.height = value end
	function region:SetSize(width, height) self.width, self.height = width, height end
	function region:GetWidth() return self.width or 100 end
	function region:GetHeight() return self.height or 20 end
	function region:SetAllPoints() end
	function region:SetJustifyH(value) self.justifyH = value end
	function region:SetWordWrap(value) self.wordWrap = value end
	function region:SetTextColor() end
	function region:SetHighlightTexture(value)
		self.highlightTexture = value
		self.highlightRegion = TextureHandle(self, "highlightTexture", "highlightCoords")
	end
	function region:SetTexture(value) self.texture = value end
	function region:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
	function region:SetTextHeight() end
	function region:SetFontObject(object) if object ~= nil then self.font = true end end
	function region:SetFont(font, size, flags)
		self.font = true
		self.fontFile, self.fontSize, self.fontFlags = font, size, flags
	end
	function region:SetAlpha() end
	function region:SetScale(value) self.scale = value end
	function region:GetScale() return self.scale or 1 end
	function region:SetTexCoord() end
	function region:SetVertexColor(r, g, b, a) self.vertexColor = { r, g, b, a } end
	function region:SetJustifyV() end
	function region:SetShadowOffset() end
	function region:Show() self.shown = true end
	function region:Hide() self.shown = false end
	function region:IsShown() return self.shown end
	return region
end


MakeRegion = NewRegion
local function NewFrame(frameType, name, parent)
	local frame = NewRegion(frameType)
	frame.name = name
	frame.parent = parent
	frame.children = {}
	if parent and parent.children then
		parent.children[#parent.children + 1] = frame
	end
	frame.scripts = {}
	frame.events = {}

	function frame:SetSize(width, height) self.width, self.height = width, height end
	function frame:SetFrameStrata(strata) self.strata = strata end
	function frame:GetFrameStrata() return self.strata or "MEDIUM" end
	function frame:EnableMouse(value) self.mouseEnabled = value ~= false end
	function frame:IsMouseEnabled() return self.mouseEnabled ~= false end
	function frame:SetMovable()
		self.movable = true
	end
	function frame:SetResizable()
		self.resizable = true
	end
	function frame:StartSizing() end
	function frame:SetMinResize(width, height) self.minResize = { width, height } end
	function frame:SetMaxResize(width, height) self.maxResize = { width, height } end
	function frame:SetWidth(value) self.width = value end
	function frame:SetHeight(value) self.height = value end
	function frame:SetClampedToScreen() end
	function frame:RegisterForDrag() end
	function frame:SetAlpha(value) self.alpha = value end
	function frame:GetAlpha() if self.alpha == nil then return 1 end return self.alpha end
	function frame:SetScript(key, fn)
		self.scripts[key] = fn
		-- `SecureActionButtonTemplate` runs its action from its *own* OnClick script: replacing
		-- that script is exactly how an armed secure action becomes inert
		if key == "OnClick" and self.secure then self.templateOnClick = false end
	end
	function frame:GetScript(key) return self.scripts[key] end
	function frame:StartMoving() end
	function frame:StopMovingOrSizing() end
	function frame:SetBackdrop(value) self.backdrop = value end
	function frame:SetBackdropColor(r, g, b, a) self.backdropColor = { r, g, b, a } end
	function frame:SetBackdropBorderColor() end
	function frame:SetParent(parent) self.parent = parent end
	function frame:GetParent() return self.parent end
	function frame:GetChildren() return self.children end
	function frame:GetName() return self.name end
	function frame:RegisterForClicks(...)
		self.registeredClicks = { ... }
	end
	-- A plain button can be pressed by name (`/click`), which is how an armed macro reports
	-- itself. The secure template replaces this with its own Click below.
	function frame:Click(mouseButton)
		mouseButton = mouseButton or "LeftButton"
		local script = self.scripts and self.scripts["OnClick"]
		if script then script(self, mouseButton) end
		for _, fn in ipairs((self.hooks and self.hooks["OnClick"]) or {}) do
			fn(self, mouseButton)
		end
	end
	function frame:EnableMouseWheel() end
	function frame:SetScrollChild(child) self.scrollChild = child end
	function frame:GetVerticalScroll() return self.vscroll or 0 end
	function frame:SetVerticalScroll(value) self.vscroll = value end
	function frame:GetVerticalScrollRange() return self.range or 600 end
	function frame:SetMinMaxValues(low, high) self.minValue, self.maxValue = low, high end
	function frame:GetMinMaxValues() return self.minValue or 0, self.maxValue or 0 end
	function frame:SetValueStep(step) self.valueStep = step end
	function frame:SetValue(value) self.value = value end
	function frame:GetValue() return self.value or 0 end
	function frame:RegisterEvent(event) self.events[event] = true end
	function frame:HookScript(name, fn)
		self.hooks = self.hooks or {}
		self.hooks[name] = self.hooks[name] or {}
		table.insert(self.hooks[name], fn)
	end
	function frame:GetID() return self.id or 0 end
	function frame:SetID(value) self.id = value end
	function frame:IsShown() return self.shown and true or false end
	local baseShow, baseHide = frame.Show, frame.Hide
	function frame:Show()
		baseShow(self)
		for _, fn in ipairs((self.hooks and self.hooks["OnShow"]) or {}) do fn(self) end
	end
	function frame:Hide()
		baseHide(self)
		for _, fn in ipairs((self.hooks and self.hooks["OnHide"]) or {}) do fn(self) end
	end
	function frame:UnregisterEvent(event) self.events[event] = nil end
	function frame:SetAutoFocus(value) self.autoFocus = value end
	function frame:SetNumeric(value) self.numeric = value end
	function frame:SetTextInsets() end
	function frame:SetMaxLetters() end
	function frame:SetFocus() self.focused = true end
	function frame:ClearFocus() self.focused = false end
	function frame:HighlightText() end
	function frame:GetText() return self.text end
	function frame:SetText(value) self.text = value end
	function frame:SetFrameLevel(level) self.frameLevel = level end
	function frame:GetFrameLevel() return self.frameLevel or 1 end
	function frame:SetNormalTexture(value)
		self.normalTexture = value
		self.normalRegion = TextureHandle(self, "normalTexture", "normalCoords")
	end
	function frame:SetPushedTexture(value)
		self.pushedTexture = value
		self.pushedRegion = TextureHandle(self, "pushedTexture", "pushedCoords")
	end
	function frame:GetNormalTexture() return self.normalTexture and self.normalRegion end
	function frame:GetPushedTexture() return self.pushedTexture and self.pushedRegion end
	function frame:GetHighlightTexture() return self.highlightTexture and self.highlightRegion end
	function frame:GetFontString() return self.fontString end
	function frame:SetFontText(font, size, flags) self.font, self.fontSize = font, size end
	function frame:CreateFontString(name, layer, template)
		local region = NewRegion("FontString", template)
		if name then _G[name] = region end
		return region
	end
	function frame:CreateTexture(name)
		local region = NewRegion("Texture")
		if name then _G[name] = region end
		return region
	end
	function frame:CreateFrame(ftype) return NewFrame(ftype) end

	frames[#frames + 1] = frame
	if name then
		_G[name] = frame
	end
	return frame
end

-- SecureActionButtonTemplate: a button the client executes for us. "type = item"
-- consumes the item named in the attribute, which is how an addon uses a potion on a
-- client where UseContainerItem is protected.
Harness.secureUsed = {}
Harness.secureTemplateAvailable = true
Harness.overrideBindings = {}
function SetOverrideBinding(owner, priority, key, action)
	Harness.overrideBindings[key] = { owner = owner, priority = priority, action = action }
	return true
end
function ClearOverrideBindings(owner)
	for key, binding in pairs(Harness.overrideBindings) do
		if binding.owner == owner then Harness.overrideBindings[key] = nil end
	end
end
function GetWeaponEnchantInfo()
	local left = (Harness.mainHandEnchantSeconds or 0) -
		((Harness.time or 0) - (Harness.mainHandEnchantStart or Harness.time or 0))
	return Harness.mainHandEnchant and true or false,
		Harness.mainHandEnchant and math.max(0, left) * 1000 or 0,
		Harness.mainHandEnchant and 1 or 0
end
function UnitAura(unit, index, filter)
	local aura = Harness.auras and Harness.auras[index]
	if not aura then return nil end
	return aura.name, aura.icon, aura.count or 0, nil, aura.duration,
		aura.expirationTime, "player", false, false, false, aura.spellID
end
-- The live client's secure template executes the per-button attribute for the button that
-- was clicked: `type2`/`macrotext2` on a right click. 0.5.26 armed only `type` and the probe
-- proved the macro never ran. Set this false to model a client that uses the plain name.
Harness.secureType2Works = true
-- Retail's SecureActionButton_OnClick picks the mouse edge with ActionButtonUseKeyDown
-- unless the button has its own useOnKeyDown attribute. It defaults on, which is why a
-- button registered only for RightButtonUp is clicked but never runs its action.
Harness.actionBarUseKeyDown = true
function CreateFrame(frameType, name, parent, template)
	if template == "SecureActionButtonTemplate" then
		if not Harness.secureTemplateAvailable then
			error("SecureActionButtonTemplate is not available on this client", 2)
		end
		local frame = NewFrame("Button", name, parent)
		frame.secure = true
		frame.attributes = {}
		-- the template's own OnClick, which is what executes the attributes
		frame.templateOnClick = true
		function frame:SetAttribute(key, value) self.attributes[key] = value end
		function frame:GetAttribute(key) return self.attributes[key] end
		-- The client runs the macro the button is armed with and then our OnClick fires.
		-- Nothing here calls the addon's use code: a secure click is the *client* acting.
		function frame:Click(mouseButton)
			mouseButton = mouseButton or "LeftButton"
			Harness.secureClicks = (Harness.secureClicks or 0) + 1
			-- RegisterForClicks decides whether the click reaches OnClick at all: a secure
			-- button registered for the right button only never runs its action for a left
			-- click, which is what leaves the left button free for pick-up.
			local registered = self.registeredClicks
			if type(registered) == "table" and #registered > 0 then
				local hit = false
				for _, name in ipairs(registered) do
					if name == mouseButton or name == (mouseButton .. "Up") or
						name == "AnyUp" or name == "AnyDown" then hit = true end
				end
				if not hit then return end
			end
			-- no template script, no secure action: this is what 0.5.16–0.5.23 did by setting
			-- their own OnClick handler over the template's
			if self.templateOnClick == false then
				local blocked = self.scripts and self.scripts["OnClick"]
				if blocked then blocked(self, mouseButton) end
				for _, fn in ipairs((self.hooks and self.hooks["OnClick"]) or {}) do
					fn(self, mouseButton)
				end
				return
			end
			-- The live client executes the per-button attribute (`type2` on the right button).
			-- Set Harness.secureType2Works false for a client that uses the plain name.
			local suffix = (mouseButton == "RightButton") and "2" or "1"
			local kind, text
			if Harness.secureType2Works then
				kind = self.attributes["type" .. suffix] or self.attributes.type
				text = self.attributes["macrotext" .. suffix] or self.attributes.macrotext
			else
				kind = self.attributes.type
				text = self.attributes.macrotext
			end
			-- A `:Click()` is a whole press-and-release. The secure action only runs on
			-- the edge its useOnKeyDown selects: down when the cvar is on and the down
			-- edge is registered, up when the button opted into up-edge activation.
			local useOnKeyDown = self.attributes.useOnKeyDown
			if useOnKeyDown == nil then useOnKeyDown = Harness.actionBarUseKeyDown end
			local downName = mouseButton .. "Down"
			local upName = mouseButton .. "Up"
			local hasDown, hasUp = false, false
			if type(registered) == "table" then
				for _, name in ipairs(registered) do
					if name == downName or name == "AnyDown" then hasDown = true end
					if name == upName or name == "AnyUp" then hasUp = true end
				end
			else
				hasUp = true -- Button default
			end
			local actionEdge = (useOnKeyDown and hasDown) or ((not useOnKeyDown) and hasUp)
			if not actionEdge then
				kind, text = nil, nil
			end
			if kind == "item" and not Harness.ignoreSecureItem then
				-- "type = item" with the plain bag/slot attributes: the client uses that copy
				local bag = self.attributes["bag" .. suffix] or self.attributes.bag
				local slot = self.attributes["slot" .. suffix] or self.attributes.slot
				if bag and slot then
					table.insert(Harness.secureUsed, { item = self.attributes.item, bag = bag, slot = slot })
					local items = Harness.bags[bag]
					local item = items and items[slot]
					if item then
						local left = (tonumber(item.count) or 1) - 1
						if left <= 0 then items[slot] = nil else item.count = left end
					end
				end
				local script = self.scripts and self.scripts["OnClick"]
				if script then script(self, mouseButton) end
				for _, fn in ipairs((self.hooks and self.hooks["OnClick"]) or {}) do fn(self, mouseButton) end
				return
			end
			if kind == "macro" and text and not Harness.ignoreSecureMacro then
				-- a macro is a list of lines: `/click <button>` runs that button's OnClick, which
				-- is how an addon can tell whether the client actually ran the macro it armed;
				-- `/use <link>` / `/use item:<id>` / `/use <bag> <slot>` consume the item.
				local done = false
				for line in string.gmatch(text, "[^\n]+") do
					local target, clickButton = string.match(line, "^/click%s+(%S+)%s*(%S*)$")
					if target then
						local clicked = _G[target]
						Harness.macroClicks = (Harness.macroClicks or 0) + 1
						if clicked and clicked.Click then clicked:Click(clickButton ~= "" and clickButton or "LeftButton") end
					else
						local name = string.match(line, "^/use%s+(.+)$")
						if name and not done then
							local bagText, slotText = string.match(name, "^(%d+)%s+(%d+)$")
							local wanted = string.match(name, "%[(.-)%]") or name
							for bag, items in pairs(Harness.bags) do
								for slot, item in pairs(items) do
									if type(slot) == "number" and type(item) == "table" and not done then
										local link = GetContainerItemLink(bag, slot)
										local shown = type(link) == "string" and string.match(link, "%[(.-)%]")
										local isSeat = bagText and tonumber(bagText) == bag and
											tonumber(slotText) == slot
										if isSeat or shown == wanted or
											name == ("item:" .. tostring(item.itemID)) then
											if not Harness.secureUseDoesNothing then
												table.insert(Harness.secureUsed,
													{ item = name, bag = bag, slot = slot })
												local count = (tonumber(item.count) or 1) - 1
												if count <= 0 then items[slot] = nil else item.count = count end
												done = true
											end
										end
									end
								end
						end
					end
			end
			end
			end
			local script = self.scripts and self.scripts["OnClick"]
			if script then script(self, mouseButton) end
			for _, fn in ipairs((self.hooks and self.hooks["OnClick"]) or {}) do
				fn(self, mouseButton)
			end
		end
		return frame
	end
	local frame = NewFrame(frameType, name, parent)
	-- the template a frame was created from, which is how a test tells a plain button from one
	-- that carries the client's own bag-slot behaviour
	frame.template = template
	if template == "ContainerFrameItemButtonTemplate" then
		frame.templateOnClick = true
		frame:SetScript("OnClick", function(self, mouseButton)
			local previous = _G.this
			_G.this = self
			ContainerFrameItemButton_OnClick(mouseButton)
			_G.this = previous
		end)
	end
	return frame
end

Harness.inCombat = false
function InCombatLockdown() return Harness.inCombat and true or false end

-- Fire ADDON_ACTION_BLOCKED the way the client does: (addon, action)
function Harness:FireBlocked(action, addon)
	self:FireEvent("ADDON_ACTION_BLOCKED", addon or "MavoAddondon", action)
end

-- The gossip window a banker puts up, and the one option that matters.
Harness.gossipOptions = {}
Harness.gossipPicked = nil
Harness.gossipModern = false
function GetNumGossipOptions()
	if Harness.gossipModern then return 0 end
	return #Harness.gossipOptions
end
function SelectGossipOption(index)
	if Harness.gossipModern then error("classic gossip API used on a modern client") end
	Harness.gossipPicked = index
end
C_GossipInfo = nil
function Harness.SetModernGossip(on)
	Harness.gossipModern = on and true or false
	if not Harness.gossipModern then
		C_GossipInfo = nil
		return
	end
	C_GossipInfo = {
		GetOptions = function()
			local options = {}
			for index, text in ipairs(Harness.gossipOptions) do
				options[#options + 1] = { name = text, icon = 1, gossipOptionID = index }
			end
			return options
		end,
		SelectOption = function(index) Harness.gossipPicked = index end,
	}
end
for index = 1, 8 do
	local button = CreateFrame("Button", "GossipTitleButton" .. index, UIParent)
	button.gossipIndex = index
	button.GetText = function(self)
		if Harness.gossipModern then return nil end
		return Harness.gossipOptions[self.gossipIndex]
	end
end

function Harness:GetChatText()
	return table.concat(chat, "\n")
end

function Harness.sameObject(a, b) return rawequal(a, b) end

function Harness.countNamed(name)
	local total = 0
	for _, frame in ipairs(frames) do
		if frame.name == name then total = total + 1 end
	end
	return total
end

function Harness:FireEvent(event, ...)
	local fired = 0
	local args = { ... }
	for _, frame in ipairs(frames) do
		local script = frame.scripts and frame.scripts["OnEvent"]
		if script then
			script(frame, event, unpack(args))
			fired = fired + 1
		end
	end
	return fired
end

function Harness:FireEventOn(name, event, ...)
	local frame = _G[name]
	if not frame then return false end
	local script = frame.scripts["OnEvent"]
	if script then
		script(frame, event, ...)
		return true
	end
	return false
end

function Harness:FireHook(name, hookName, ...)
	local frame = _G[name]
	if not frame or not frame.hooks or not frame.hooks[hookName] then return false end
	for _, fn in ipairs(frame.hooks[hookName]) do
		fn(frame, ...)
	end
	return true
end

function Harness:FireScript(name, scriptName, ...)
	local frame = _G[name]
	if not frame then
		return false
	end
	local ran = false
	local script = frame.scripts and frame.scripts[scriptName]
	if script then
		script(frame, ...)
		ran = true
	end
	-- hooks run after the script, as they do in the game (a secure template's OnClick is
	-- the script; ours has to be a hook or it would replace it)
	for _, fn in ipairs((frame.hooks and frame.hooks[scriptName]) or {}) do
		fn(frame, ...)
		ran = true
	end
	return ran
end

function Harness:ResetChat()
	for index = #chat, 1, -1 do
		chat[index] = nil
	end
end

-- API surface the addon may touch -------------------------------------------

function time(t) return os.time(t) end
function issecretvalue(value) return value == Harness.secretToken end
function UnitLevel(unit)
	if unit == "target" then return Harness.targetLevel end
	if Harness.returnSecret then
		return Harness.secretToken
	end
	return Harness.unitLevel
end
function GetAddOnMetadata(_, field)
	if field == "Version" then return Harness.addonVersion or "0.1.1" end
	return nil
end
Harness.targetName, Harness.targetGUID, Harness.targetLevel, Harness.targetHealth, Harness.targetDead = nil, nil, nil, 100, false
function UnitName(unit)
	if unit == "target" then return Harness.targetName end
	return "Mavo Music"
end
function UnitGUID(unit)
	if unit == "target" then return Harness.targetGUID end
	return unit == "player" and "Player-0001" or nil
end
function UnitHealth(unit)
	if unit == "target" then return Harness.targetHealth end
	return 100
end
function UnitIsDeadOrGhost(unit)
	return unit == "target" and Harness.targetDead or false
end
Harness.zoneName, Harness.subzoneName = "Westfall", "Jangolode Mine"
function GetZoneText() return Harness.zoneName end
function GetSubZoneText() return Harness.subzoneName end
Harness.unitClass = "Warrior"
Harness.unitClassToken = "WARRIOR"
function UnitClass() return Harness.unitClass, Harness.unitClassToken end

-- Bags and items: filled by the harness, read by the addon like the real API.
Harness.bags = {}
Harness.items = {}
Harness.posts = {}
Harness.postResult = true

Harness.linkNames = {}

local function MakeLink(itemID, name)
	local shown = Harness.linkNames[itemID] or name
	return "|cff1eff00|Hitem:" .. tostring(itemID) .. ":0:0:0|h[" .. tostring(shown) .. "]|h|r"
end

Harness.MakeLink = MakeLink

-- Container shapes. The retail client wraps everything in C_Container and calls the
-- link `hyperlink`; the classic client only has the global functions and returns the
-- link from GetContainerItemLink. Both are modelled so a shim that only reads one of
-- them fails the harness instead of failing in game.
Harness.containerApi = "modern"

local function BagEntry(bag, slot)
	return Harness.bags[bag] and Harness.bags[bag][slot] or nil
end

local ModernContainer = {
	GetContainerNumSlots = function(bag)
		-- a client may claim the maximum it supports instead of what the player owns
		if Harness.cSlotClaims and Harness.cSlotClaims[bag] then return Harness.cSlotClaims[bag] end
		if Harness.slotClaims and Harness.slotClaims[bag] then return Harness.slotClaims[bag] end
		local slots = Harness.bags[bag]
		if not slots then return 0 end
		local count = 0
		for _ in pairs(slots) do count = count + 1 end
		return count
	end,
	GetContainerItemInfo = function(bag, slot)
		local entry = BagEntry(bag, slot)
		if not entry then return nil end
		local meta = Harness.items[entry.itemID] or {}
		return {
			iconFileID = 134939,
			stackCount = entry.count,
			isLocked = false,
			quality = entry.quality or meta.quality or 1,
			isReadable = false,
			hasLoot = false,
			hyperlink = MakeLink(entry.itemID, meta.name or "item"),
			isFiltered = false,
			hasNoValue = false,
			itemID = entry.itemID,
			isBound = entry.bound or false,
		}
	end,
	-- What the player can actually put in there. A client that reports the *maximum* from
	-- GetContainerNumSlots still tells the truth here; tests set Harness.freeSlots to model
	-- a bank that claims 90 slots while the player owns 58.
	GetContainerNumFreeSlots = function(bag)
		-- a client that answers nothing at all for free slots
		if Harness.noFreeSlots then return nil end
		local override = Harness.freeSlots[bag]
		if override then return override.free or 0, 0 end
		local slots = Harness.bags[bag]
		local used = 0
		for _ in pairs(slots or {}) do used = used + 1 end
		return math.max(0, used - used), 0
	end,
	GetContainerItemLink = function(bag, slot)
		local entry = BagEntry(bag, slot)
		if not entry then return nil end
		return MakeLink(entry.itemID, (Harness.items[entry.itemID] or {}).name or "item")
	end,
	PickupContainerItem = function(bag, slot) Harness.containerPickup(bag, slot) end,
	-- The player's client is Mainline-derived: the short shapes are a silent no-op there, and
	-- only the five-argument call Blizzard's own handler makes does anything. `Harness.useShapes`
	-- records every call so a test can see which shape was accepted.
	UseContainerItem = function(...)
		local bag, slot = ...
		local count = select("#", ...)
		Harness.useShapes = Harness.useShapes or {}
		table.insert(Harness.useShapes, { count = count, bankType = select(4, ...) })
		if Harness.useNeedsFullArgs and count < 5 then return end
		Harness.containerUse(bag, slot)
	end,
}

C_Container = ModernContainer

function GetContainerNumSlots(bag)
	if Harness.globalSlotClaims and Harness.globalSlotClaims[bag] then
		return Harness.globalSlotClaims[bag]
	end
	if Harness.containerApi == "modern" then return 0 end
	return ModernContainer.GetContainerNumSlots(bag)
end

-- Free slots, in both shapes: the classic global and the C_Container one.
function GetContainerNumFreeSlots(bag)
	return ModernContainer.GetContainerNumFreeSlots(bag)
end

function GetContainerItemLink(bag, slot)
	return ModernContainer.GetContainerItemLink(bag, slot)
end

-- 1.12 shape: icon, count, locked, quality, readable, lootable (no link, no itemID).
function GetContainerItemInfo(bag, slot)
	if Harness.containerApi == "modern" then return nil end
	local entry = BagEntry(bag, slot)
	if not entry then return nil end
	local meta = Harness.items[entry.itemID] or {}
	return 134939, entry.count, false, entry.quality or meta.quality or 1, false, false
end

-- Bag moving/using, money, and the Blizzard windows the bag frame has to replace.
Harness.picked = {}
Harness.used = {}
-- How many bank bag slots the player has bought, when the client will say (nil = it will not)
Harness.bankBagSlotsBought = nil
function GetBankBagSlotCount() return Harness.bankBagSlotsBought end

Harness.freeSlots = {}
Harness.slotClaims = {}
Harness.money = 12345

function ClassicPickup(bag, slot) Harness.containerPickup(bag, slot) end
function ClassicUse(bag, slot) Harness.containerUse(bag, slot) end
PickupContainerItem, UseContainerItem = ClassicPickup, ClassicUse

-- The two functions above are the classic shape. A modern client has no such globals at
-- all: the actions live in C_Container (or nowhere), which is what the player's client
-- does — "this client has no PickupContainerItem" while the bags read perfectly.
function Harness.containerPickup(bag, slot)
	table.insert(Harness.picked, { bag = bag, slot = slot })
end

-- A use that the client actually performs changes the bag. Tests set `Harness.useEffect`
-- to model that (a potion stack going down); left nil, the call records the attempt and
-- nothing happens — which is exactly the "blocked, silently ignored" case.
Harness.targetEnchanting = false
C_Spell = {
	TargetSpellIsEnchanting = function() return Harness.targetEnchanting and true or false end,
}
function Harness.containerUse(bag, slot)
	table.insert(Harness.used, { bag = bag, slot = slot })
	if Harness.useEffect then Harness.useEffect(bag, slot) end
end

-- Simulate the client's native bank-button right-click. The harness only enables this
-- behavior in transfer-specific tests; a destination total must rise and the source fall
-- before WarRoom is allowed to report a verified transfer.
Harness.bankTransferWorks = false
Harness.bankTransferBlocked = false
Harness.transferSlots = { [0] = 8, [-1] = 48 }
Harness.transferMaxStack = 20
function Harness.bankTransfer(bag, slot)
	if Harness.bankTransferBlocked then return false end
	local source = Harness.bags[bag] and Harness.bags[bag][slot]
	if not source then return false end
	local personal = NUM_BAG_SLOTS or 4
	local destinationBag = (tonumber(bag) and (tonumber(bag) < 0 or tonumber(bag) > personal)) and 0 or -1
	local destination = Harness.bags[destinationBag] or {}
	Harness.bags[destinationBag] = destination
	local maximum = tonumber(Harness.transferMaxStack) or 20
	for targetSlot, target in pairs(destination) do
		if target.itemID == source.itemID and (tonumber(target.count) or 1) < maximum then
			local moved = math.min(tonumber(source.count) or 1, maximum - (tonumber(target.count) or 1))
			target.count = (tonumber(target.count) or 1) + moved
			local left = (tonumber(source.count) or 1) - moved
			if left <= 0 then Harness.bags[bag][slot] = nil else source.count = left end
			return true
		end
	end
	local limit = tonumber(Harness.transferSlots[destinationBag]) or 0
	for targetSlot = 1, limit do
		if destination[targetSlot] == nil then
			destination[targetSlot] = { itemID = source.itemID, count = source.count, quality = source.quality }
			Harness.bags[bag][slot] = nil
			return true
		end
	end
	return false
end

-- Vanilla's other way in: use the first matching item by name.
Harness.usedByName = 0
function UseItemByName(name)
	Harness.usedByName = (Harness.usedByName or 0) + 1
	Harness.lastUsedName = name
	if Harness.useEffectByName then Harness.useEffectByName(name) end
end

-- Blizzard's own bag-slot click handler, the one Bagnon calls. It reads the bag from the
-- parent frame's ID and the slot from the button's ID, and uses whatever is there.
Harness.blizzardClicks = {}
-- the handler exists on every client with a bag window; whether a click on it *does*
-- anything is what the tests switch per client
Harness.blizzardUseWorks = false
function ContainerFrameItemButton_OnClick(mouseButton)
	local button = _G["this"]
	if not button then return end
	-- On the player's client this handler asks the auction house first — and that frame exists
	-- there without a `SetPostItem`, so the call dies with the game's own file and line before it
	-- ever reaches the use path. `Harness.auctionBranchBroken` models that client; a handler that
	-- mutes the branch (by answering `IsShown` false for the length of the call) survives it.
	if Harness.auctionBranchBroken and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
		if type(AuctionHouseFrame.SetPostItem) ~= "function" then
			error("Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1554: " ..
				"attempt to call a nil value", 0)
		end
		AuctionHouseFrame:SetPostItem()
		return
	end
	-- the newer clients ask the button itself; the older ones walk up to the parent
	local bag, slot
	if Harness.handlerUsesButtonMethods and type(button.GetBagID) == "function" then
		bag, slot = button:GetBagID(), button:GetSlotID()
	else
		bag, slot = button:GetParent():GetID(), button:GetID()
	end
	-- and the use call reads the bank type straight off the bank window, which a client with a
	-- custom bank window cannot answer: that is a nil call, not a missing filter
	if Harness.handlerNeedsBankType then
		local bankType = BankFrame:GetActiveBankType()
		table.insert(Harness.blizzardClicks, { bag = bag, slot = slot, mouse = mouseButton,
			bankType = bankType })
	else
		table.insert(Harness.blizzardClicks, { bag = bag, slot = slot, mouse = mouseButton })
	end
	if Harness.handlerNeedsTemplate and button.template ~= "ContainerFrameItemButtonTemplate" then
		return
	end
	if mouseButton ~= "RightButton" then return end
	if BankFrame and BankFrame.IsShown and BankFrame:IsShown() then
		if Harness.bankTransferWorks then Harness.bankTransfer(bag, slot) end
		return
	end
	if not Harness.blizzardUseWorks then return end
	-- On the way to the use call the real handler leans on a few modern globals. A client that
	-- lacks them dies on a nil call *before* the item is used; `Harness.handlerNeedsDeps` models
	-- that client, and a caller that supplies the missing ones survives it.
	if Harness.handlerNeedsDeps then
		BankUtil_IsAccountBankDepositRefundable(nil)
		C_ItemSocketInfo.IsArtifactRelicItem(1)
		ItemButtonUtil.MarkItemSelectionFromBag()
		C_Spell.TargetSpellIsEnchanting()
	end
	Harness.containerUse(bag, slot)
end

function GetMoney() return Harness.money end

-- Bank bags live in the inventory slots after the personal bags. Bagnon's rule for "does the
-- player own a bag in that bank slot" is exactly this pair of calls: the client's own
-- container→inventory mapping, then the equipped-bag texture. `Harness.bankBagTextures`
-- says which of them really have a bag in them; an empty table models a client whose bank
-- containers answer while nothing is equipped there.
function ContainerIDToInventoryID(bag)
	local personal = NUM_BAG_SLOTS or 4
	local index = tonumber(bag) and (tonumber(bag) - personal) or nil
	if not index or index < 1 or index > 7 then return nil end
	return 38 + index
end

-- A bag that is really equipped also has an item link: the link is the evidence this client
-- needs, because its texture API answers for bank slots that hold nothing.
Harness.bankBagLinks = {}
for slot = 39, 45 do
	Harness.bankBagLinks[slot] = "|cff1eff00|Hitem:4496|h[Bag]|h|r"
end

Harness.bankBagTextures = { [39] = "Interface\\Icons\\INV_Misc_Bag_08",
	[40] = "Interface\\Icons\\INV_Misc_Bag_08", [41] = "Interface\\Icons\\INV_Misc_Bag_08",
	[42] = "Interface\\Icons\\INV_Misc_Bag_08", [43] = "Interface\\Icons\\INV_Misc_Bag_08",
	[44] = "Interface\\Icons\\INV_Misc_Bag_08", [45] = "Interface\\Icons\\INV_Misc_Bag_08" }

local BaseGetInventoryItemTexture = GetInventoryItemTexture
function GetInventoryItemTexture(unit, slot)
	if slot and slot >= 39 and slot <= 45 then
		if Harness.bankBagTextures == nil then
			return BaseGetInventoryItemTexture(unit, slot)
		end
		return Harness.bankBagTextures[slot] or nil
	end
	return BaseGetInventoryItemTexture(unit, slot)
end

function GetItemIcon() return nil end

UISpecialFrames = {}

-- The client's bag key functions, replaced by the addon under test.
Harness.blizzardBagCalls = 0
Harness.blizzardBagCloseCalls = 0
-- The client's bag functions call each other through globals, exactly like the live
-- FrameXML: CloseAllBags calls CloseBackpack and CloseBag. That is why WarRoom must put
-- the saved originals back while it calls them; otherwise the client's close path calls
-- WarRoom's wrappers.
function ToggleBackpack()
	Harness.blizzardBagCalls = Harness.blizzardBagCalls + 1
	if ContainerFrame1 and ContainerFrame1:IsShown() then CloseBackpack() else OpenBackpack() end
end
function OpenBackpack()
	Harness.blizzardBagCalls = Harness.blizzardBagCalls + 1
	if ContainerFrame1 then ContainerFrame1:Show() end
end
function CloseBackpack()
	Harness.blizzardBagCloseCalls = Harness.blizzardBagCloseCalls + 1
	if ContainerFrame1 then ContainerFrame1:Hide() end
	if ContainerFrameCombinedBags then ContainerFrameCombinedBags:Hide() end
end
function OpenAllBags()
	Harness.blizzardBagCalls = Harness.blizzardBagCalls + 1
	if ContainerFrame1 then ContainerFrame1:Show() end
	if ContainerFrameCombinedBags then ContainerFrameCombinedBags:Show() end
end
function CloseAllBags()
	Harness.blizzardBagCloseCalls = Harness.blizzardBagCloseCalls + 1
	CloseBackpack()
	for index = 0, 13 do CloseBag(index) end
	if ContainerFrameCombinedBags then ContainerFrameCombinedBags:Hide() end
end
function ToggleBag()
	Harness.blizzardBagCalls = Harness.blizzardBagCalls + 1
	if ContainerFrame1 and ContainerFrame1:IsShown() then CloseBackpack() else OpenBackpack() end
end
function OpenBag()
	Harness.blizzardBagCalls = Harness.blizzardBagCalls + 1
	if ContainerFrame1 then ContainerFrame1:Show() end
end
function CloseBag()
	Harness.blizzardBagCloseCalls = Harness.blizzardBagCloseCalls + 1
	if ContainerFrame1 then ContainerFrame1:Hide() end
end

-- The client's bank frame starts hidden, as it does in game: the bank is open exactly
-- when this frame is shown, and WarRoom takes its word for it.
BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
BankFrame:SetFrameStrata("DIALOG")
BankFrame:SetFrameLevel(5)
BankFrame:Hide()

-- A tainted bank is a bank whose Purchase button is protected. Count every Hide/Show the
-- addon makes on the client's bank frame so the harness can prove there are none; the test
-- itself calls these to play the client, and resets the counters afterwards.
Harness.bankFrameHideCalls = 0
Harness.bankFrameShowCalls = 0
local bankFrameHide, bankFrameShow = BankFrame.Hide, BankFrame.Show
function BankFrame:Hide(...)
	Harness.bankFrameHideCalls = Harness.bankFrameHideCalls + 1
	return bankFrameHide(self, ...)
end
function BankFrame:Show(...)
	Harness.bankFrameShowCalls = Harness.bankFrameShowCalls + 1
	return bankFrameShow(self, ...)
end

CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
CharacterFrame:Hide()
Harness.characterPanelOpenCalls = 0
function ShowUIPanel(panel)
	Harness.characterPanelOpenCalls = Harness.characterPanelOpenCalls + 1
	panel:Show()
end
function ToggleCharacter()
	if CharacterFrame:IsShown() then CharacterFrame:Hide() else ShowUIPanel(CharacterFrame) end
end

NUM_BAG_SLOTS = 4

-- The client's bag windows start closed, as they do in game: a test that wants one open
-- shows it, and WarRoom's job is to hide it again.
for index = 1, 13 do
	local container = CreateFrame("Frame", "ContainerFrame" .. index, UIParent)
	container:Hide()
end

-- Take the use API away for a while, the way a client that offers none would: the functions are
-- kept and handed back, because the shim tables are shared and a test that nils them for good
-- would leave every later test without a container API.
Harness.savedUseApi = nil
function Harness.removeUseApi(remove)
	if remove then
		if not Harness.savedUseApi then
			Harness.savedUseApi = { namespace = ModernContainer.UseContainerItem,
				global = _G.UseContainerItem, byname = _G.UseItemByName }
		end
		ModernContainer.UseContainerItem = nil
		_G.UseContainerItem = nil
		_G.UseItemByName = nil
	elseif Harness.savedUseApi then
		ModernContainer.UseContainerItem = Harness.savedUseApi.namespace
		_G.UseContainerItem = Harness.savedUseApi.global
		_G.UseItemByName = Harness.savedUseApi.byname
		Harness.savedUseApi = nil
	end
	Harness.setContainerApi(Harness.containerApi or "modern")
end

-- C_Bank.PurchaseBankTab is restricted on the live client. It is modelled so the tests
-- can prove WarRoom never calls it; the only supported route is the player's own click on
-- the client's Purchase button and confirmation.
Harness.bankPurchaseCalls = 0
C_Bank = {
	PurchaseBankTab = function()
		Harness.bankPurchaseCalls = Harness.bankPurchaseCalls + 1
		error("C_Bank.PurchaseBankTab is protected")
	end,
	CanPurchaseBankTab = function() return true end,
}

-- The client's own item button for a bag slot: `ContainerFrame1Item1` is the backpack's first
-- slot, `ContainerFrame2Item1` bag 1's, and so on. Pressing it is what a bag addon does on a
-- client that refuses the use API — the client runs its own button, in its own state.
Harness.clientButtonClicks = {}
function Harness.addClientButton(bag, slot, works)
	local frameName = "ContainerFrame" .. tostring(bag + 1)
	local parent = _G[frameName] or CreateFrame("Frame", frameName, UIParent)
	local button = CreateFrame("Button", frameName .. "Item" .. tostring(slot), parent)
	button:SetID(slot)
	function button:Click(mouseButton)
		Harness.clientButtonClicks = Harness.clientButtonClicks or {}
		table.insert(Harness.clientButtonClicks,
			{ bag = bag, slot = slot, mouse = mouseButton or "LeftButton" })
		if works then Harness.containerUse(bag, slot) end
	end
	return button
end

function Harness.setContainerApi(mode)
	Harness.containerApi = mode
	if mode == "modern" then
		_G.C_Container = ModernContainer
		-- the client does not expose these globals at all
		_G.PickupContainerItem = nil
		_G.UseContainerItem = nil
	else
		_G.C_Container = nil
		_G.PickupContainerItem = ClassicPickup
		_G.UseContainerItem = ClassicUse
	end
end

-- The player's client is the modern shape: start there, so every bag test exercises the
-- tolerant shim instead of a global that does not exist in game.
Harness.setContainerApi("modern")

-- Modern auction house surface, shaped like the retail client.
ItemLocation = {
	CreateFromBagAndSlot = function(_, bagID, slotID)
		if not (Harness.bags[bagID] and Harness.bags[bagID][slotID]) then return nil end
		return { bagID = bagID, slotID = slotID }
	end,
}

C_AuctionHouse = {
	PostItem = function(location, duration, quantity, bid, buyout)
		Harness.posts[#Harness.posts + 1] = {
			kind = "item", bagID = location.bagID, slotID = location.slotID,
			duration = duration, quantity = quantity, bid = bid, buyout = buyout,
		}
		return Harness.postResult
	end,
	PostCommodity = function(location, duration, quantity, buyout)
		Harness.posts[#Harness.posts + 1] = {
			kind = "commodity", bagID = location.bagID, slotID = location.slotID,
			duration = duration, quantity = quantity, buyout = buyout,
		}
		return Harness.postResult
	end,
	GetItemCommodityStatus = function() return Harness.commodityStatus or 1 end,
	SendSearchQuery = function() return true end,
	SendBrowseQuery = function(query)
		Harness.browseQueries = (Harness.browseQueries or 0) + 1
		Harness.lastBrowseQuery = query
		return true
	end,
	GetBrowseResults = function() return Harness.browseResults or {} end,
	GetNumBrowseResults = function() return #(Harness.browseResults or {}) end,
	GetBrowseResultInfo = function(index) return (Harness.browseResults or {})[index] end,
	HasFullBrowseResults = function() return Harness.browseFull == true end,
	RequestMoreBrowseResults = function()
		Harness.moreRequests = (Harness.moreRequests or 0) + 1
		return true
	end,
	GetItemKeyInfo = function(itemKey)
		if type(itemKey) ~= "table" then return nil end
		return { itemID = itemKey.itemID, isCommodity = itemKey.isCommodity }
	end,
	PlaceBid = function() return true end,
	StartCommoditiesPurchase = function() return true end,
}

Enum = {
	AuctionHouseCommodityStatus = { Item = 1, Commodity = 2 },
}

AuctionHouseFrame = NewFrame("Frame", "AuctionHouseFrame", UIParent)
AuctionHouseFrame:SetSize(700, 480)
AuctionHouseFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
AuctionHouseFrame.ItemSellFrame = { CachePendingPost = function() end }
-- The client's own tab strip: our War Room tab must sit to the right of the last one.
local ahTab1 = CreateFrame("Button", "AuctionHouseFrameTab1", AuctionHouseFrame)
ahTab1:SetSize(90, 26)
ahTab1:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "BOTTOMLEFT", 8, 0)
ahTab1:SetNormalTexture("Interface\\PaperDollFrame\\UI-Character-Tab-Highlight")
ahTab1:SetPushedTexture("Interface\\PaperDollFrame\\UI-Character-Tab-Highlight")
ahTab1:SetHighlightTexture("Interface\\Buttons\\UI-Button-Outline")
local tab1Font = ahTab1:CreateFontString("AuctionHouseFrameTab1Text", "OVERLAY", "GameFontNormalSmall")
tab1Font:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
ahTab1.fontString = tab1Font
local ahTab2 = CreateFrame("Button", "AuctionHouseFrameTab2", AuctionHouseFrame)
ahTab2:SetSize(60, 26)
ahTab2:SetPoint("LEFT", ahTab1, "RIGHT", 2, 0)
ahTab2:SetNormalTexture("Interface\\PaperDollFrame\\UI-Character-Tab-Highlight")
ahTab2:SetHighlightTexture("Interface\\Buttons\\UI-Button-Outline")
local tab2Font = ahTab2:CreateFontString("AuctionHouseFrameTab2Text", "OVERLAY", "GameFontNormalSmall")
tab2Font:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
ahTab2.fontString = tab2Font
AuctionHouseFrame.Tab1, AuctionHouseFrame.Tab2 = ahTab1, ahTab2
AuctionHouseFrame.CommoditiesSellFrame = { CachePendingPost = function() end }

function GetItemInfo(itemID)
	local meta = Harness.items[itemID]
	if not meta then return nil end
	return meta.name, MakeLink(itemID, meta.name), meta.quality or 1,
		meta.iLevel or 1, meta.reqLevel or 1,
		meta.class or "Trade Goods", meta.subclass or "Reagent",
		meta.maxStack or 20, meta.equipLoc or "", 134939, meta.sellPrice or 0
end
function GetInventoryItemLink(_, slot)
	if slot and slot >= 39 and slot <= 45 and Harness.bankBagLinks ~= nil then
		return Harness.bankBagLinks[slot]
	end
	return Harness.links[slot]
end
Harness.reloads = 0

function ReloadUI() Harness.reloads = (Harness.reloads or 0) + 1 end
function GetTime() return Harness.time or 0 end
function GetCursorPosition() return Harness.cursorX or 100, Harness.cursorY or 180 end

function GetBuildInfo() return "1.60.1", "16001", "Sep 1 2026", 16001 end
