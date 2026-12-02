-- Minimal World of Warcraft API stub, enough to boot an addon headless.
-- Not a game client: it exists to catch nil errors, bad API calls and logic bugs
-- in the code paths the harness exercises (events, slash commands, panel render).

local chat = {}
local frames = {}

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
GameTooltip = {
	SetOwner = function() end,
	AddLine = function() end,
	Show = function() end,
	Hide = function() end,
}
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
UIParent = {}

DEFAULT_CHAT_FRAME = {
	AddMessage = function(_, message)
		chat[#chat + 1] = tostring(message)
	end,
}

local function NewRegion(kind)
	local region = { kind = kind, shown = true, text = nil }
	function region:SetText(value) self.text = value end
	function region:GetText() return self.text end
	function region:SetPoint() end
	function region:ClearAllPoints() end
	function region:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
	function region:SetWidth() end
	function region:SetHeight() end
	function region:GetWidth() return 100 end
	function region:GetHeight() return 20 end
	function region:SetAllPoints() end
	function region:SetJustifyH() end
	function region:SetTextColor() end
	function region:SetHighlightTexture() end
	function region:SetTexture() end
	function region:SetTextHeight() end
	function region:SetFont() end
	function region:SetAlpha() end
	function region:SetScale() end
	function region:SetTexCoord() end
	function region:SetVertexColor() end
	function region:SetJustifyV() end
	function region:SetShadowOffset() end
	function region:Show() self.shown = true end
	function region:Hide() self.shown = false end
	function region:IsShown() return self.shown end
	return region
end

local function NewFrame(frameType, name, parent)
	local frame = NewRegion(frameType)
	frame.name = name
	frame.parent = parent
	frame.scripts = {}
	frame.events = {}

	function frame:SetSize(width, height) self.width, self.height = width, height end
	function frame:SetFrameStrata() end
	function frame:EnableMouse() end
	function frame:SetMovable() end
	function frame:SetClampedToScreen() end
	function frame:RegisterForDrag() end
	function frame:SetScript(key, fn) self.scripts[key] = fn end
	function frame:GetScript(key) return self.scripts[key] end
	function frame:StartMoving() end
	function frame:StopMovingOrSizing() end
	function frame:SetBackdrop() end
	function frame:SetBackdropColor() end
	function frame:SetBackdropBorderColor() end
	function frame:SetParent(parent) self.parent = parent end
	function frame:GetParent() return self.parent end
	function frame:RegisterForClicks() end
	function frame:EnableMouseWheel() end
	function frame:SetScrollChild(child) self.scrollChild = child end
	function frame:GetVerticalScroll() return self.vscroll or 0 end
	function frame:SetVerticalScroll(value) self.vscroll = value end
	function frame:GetVerticalScrollRange() return self.range or 600 end
	function frame:RegisterEvent(event) self.events[event] = true end
	function frame:SetFrameLevel(level) self.frameLevel = level end
	function frame:GetFrameLevel() return self.frameLevel or 1 end
	function frame:SetNormalTexture(value) self.normalTexture = value end
	function frame:SetPushedTexture(value) self.pushedTexture = value end
	function frame:CreateFontString(name)
		local region = NewRegion("FontString")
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

function CreateFrame(frameType, name, parent)
	return NewFrame(frameType, name, parent)
end

function Harness:GetChatText()
	return table.concat(chat, "\n")
end

function Harness:FireEvent(event, arg1)
	local fired = 0
	for _, frame in ipairs(frames) do
		local script = frame.scripts and frame.scripts["OnEvent"]
		if script then
			script(frame, event, arg1)
			fired = fired + 1
		end
	end
	return fired
end

function Harness:FireEventOn(name, event, arg1)
	local frame = _G[name]
	if not frame then
		return false
	end
	local script = frame.scripts["OnEvent"]
	if script then
		script(frame, event, arg1)
		return true
	end
	return false
end

function Harness:FireScript(name, scriptName, ...)
	local frame = _G[name]
	if not frame then
		return false
	end
	local script = frame.scripts[scriptName]
	if script then
		script(frame, ...)
		return true
	end
	return false
end

function Harness:ResetChat()
	for index = #chat, 1, -1 do
		chat[index] = nil
	end
end

-- API surface the addon may touch -------------------------------------------

function time(t) return os.time(t) end
function issecretvalue(value) return value == Harness.secretToken end
function UnitLevel()
	if Harness.returnSecret then
		return Harness.secretToken
	end
	return Harness.unitLevel
end
function GetAddOnMetadata(_, field)
	if field == "Version" then return Harness.addonVersion or "0.1.1" end
	return nil
end
function UnitName() return "Mavo Music" end

-- Bags and items: filled by the harness, read by the addon like the real API.
Harness.bags = {}
Harness.items = {}
Harness.posts = {}
Harness.postResult = true

local function MakeLink(itemID, name)
	return "|cff1eff00|Hitem:" .. tostring(itemID) .. ":0:0:0|h[" .. tostring(name) .. "]|h|r"
end

C_Container = {
	GetContainerNumSlots = function(bag)
		local slots = Harness.bags[bag]
		if not slots then return 0 end
		local count = 0
		for _ in pairs(slots) do count = count + 1 end
		return count
	end,
	GetContainerItemInfo = function(bag, slot)
		local entry = Harness.bags[bag] and Harness.bags[bag][slot]
		if not entry then return nil end
		local meta = Harness.items[entry.itemID] or {}
		return {
			iconTexture = 134939,
			stackCount = entry.count,
			quality = entry.quality or meta.quality or 1,
			itemLink = MakeLink(entry.itemID, meta.name or "item"),
			itemID = entry.itemID,
			isBound = entry.bound or false,
		}
	end,
	GetContainerItemLink = function(bag, slot)
		local entry = Harness.bags[bag] and Harness.bags[bag][slot]
		if not entry then return nil end
		return MakeLink(entry.itemID, (Harness.items[entry.itemID] or {}).name or "item")
	end,
}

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

AuctionHouseFrame = {
	ItemSellFrame = { CachePendingPost = function() end },
	CommoditiesSellFrame = { CachePendingPost = function() end },
}

function GetItemInfo(itemID)
	local meta = Harness.items[itemID]
	if not meta then return nil end
	return meta.name, MakeLink(itemID, meta.name), meta.quality or 1, 1, 1,
		"Trade Goods", "Reagent", meta.maxStack or 20, "", 134939, meta.sellPrice or 0
end
function GetInventoryItemLink(_, slot) return Harness.links[slot] end
function GetCursorPosition() return Harness.cursorX or 100, Harness.cursorY or 180 end

function GetBuildInfo() return "1.60.1", "16001", "Sep 1 2026", 16001 end
