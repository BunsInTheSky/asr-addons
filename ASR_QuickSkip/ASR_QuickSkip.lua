-- ASR Quick Skip 1.0.3 (checked against Azeroth Survivors Reborn 0.8.11; 1.0.1 was 0.8.9 / 0.8.10)
--
-- A compact movable box with four buttons (about half the 1.0.2 width and height):
--   [Skip Lvl]  [Skip Jewel]     skip the open hand for its gold (same path as the game's X key)
--   [Auto Jewel] [Store Lvl]    the game's two Interface-menu switches, one click each
-- Semi-transparent by default (45%). /qskip alpha 0-100, and small - / + on the title row while
-- unlocked. Mouseover brings the box to full opacity so it stays readable.
--
-- What it does NOT do: it never picks a card, rerolls, banishes or moves you. A Skip is sent only when
-- YOU click the button. It calls AZS_SendCommand("skip"), the same command the official Skip button
-- and the X key use (Cards.lua Skip() -> Send("skip") -> AZS.SendCommand). The official Skip button
-- is only a fallback if that function is missing. A skip counts as yours only within 3 s of a real
-- click; this add-on never clicks on its own.
--
-- Game things it reads / calls (all from the game's own Lua, 0.8.11):
--   AZSCardsFrame  (the level-up / jewelry cards frame, IsShown)
--   AZS_CARDS      (.kind "spell" = level-up, "jewel" = jewelry, .sk = skip gold)
--   AZS_SendCommand("skip")  the official skip path (same as X / BindHandClick -> Skip())
--   AZSCardsSkip   (the game's Skip button; :Click() only if AZS_SendCommand is missing)
--   AZS_SetOnTopOfScreens    keeps this box clickable over the cards
--   AZS_IsStoringLevels / AZS_SetStoringLevels / AZS_GetStoredLevels
--   AZS_Setting / AZS_SetSetting / AZS_ApplyUpgradeSettings ("autoSkipJewels")

local ADDON = "ASR_QuickSkip"
local VERSION = "1.0.3"
local FRAME_NAME = "ASR_QuickSkipFrame"

local DEFAULTS = {
	point = "LEFT", relPoint = "LEFT", x = 30, y = 0,
	locked = false, shown = true, scale = 1,
	alpha = 45, -- percent, 0-100; 45 is semi-transparent
}

local BTN_W, BTN_H, GAP, PAD, TITLE_H = 92, 22, 2, 3, 13
local FRAME_W = PAD * 2 + BTN_W * 2 + GAP
local FRAME_H = TITLE_H + PAD + BTN_H * 2 + GAP + PAD

local GOLD = { 229 / 255, 178 / 255, 38 / 255 }
local GREEN = { 0.3, 0.9, 0.3 }
local GREY = { 0.5, 0.5, 0.5 }
local WHITE = { 1, 1, 1 }
local BORDER = { 192 / 255, 192 / 255, 192 / 255 }

local BACKDROP = {
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 8, tile = true, tileSize = 8,
	insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local db
local frame, lockButton, titleText
local skipLevel, skipJewel, autoJewel, storeLevels
local lockUntil = 0
local route = "not used yet"
local hoverCount = 0
local alphaDown, alphaUp, alphaLabel

local function Chat(msg)
	local f = DEFAULT_CHAT_FRAME
	if f and f.AddMessage then
		f:AddMessage("|cffe5b226ASR Quick Skip:|r " .. msg)
	end
end

-- --- What the game is showing --------------------------------------------------------------------

-- "spell" for a level-up hand, "jewel" for a jewelry hand, nil when no hand is open.
local function OpenKind()
	local cards = _G.AZSCardsFrame
	if not (cards and cards.IsShown and cards:IsShown()) then
		return nil
	end
	local c = _G.AZS_CARDS
	local kind = c and c.kind
	if kind == "spell" or kind == "jewel" then
		return kind
	end
	return nil
end

local function SkipGold()
	local c = _G.AZS_CARDS
	return tonumber(c and c.sk) or 0
end

local function HaveStoreApi()
	return type(_G.AZS_IsStoringLevels) == "function" and type(_G.AZS_SetStoringLevels) == "function"
end

local function HaveAutoApi()
	return type(_G.AZS_Setting) == "function" and type(_G.AZS_SetSetting) == "function"
end

local function AutoJewelOn()
	if not HaveAutoApi() then return nil end
	return _G.AZS_Setting("autoSkipJewels") == true
end

local function StoreOn()
	if not HaveStoreApi() then return nil end
	return _G.AZS_IsStoringLevels() == true
end

-- --- Opacity -------------------------------------------------------------------------------------

local function ClampAlpha(n)
	n = tonumber(n)
	if not n then return nil end
	n = math.floor(n + 0.5)
	if n < 0 then n = 0 end
	if n > 100 then n = 100 end
	return n
end

local function StoredAlpha()
	local n = ClampAlpha(db and db.alpha)
	if not n then n = DEFAULTS.alpha end
	return n
end

local function ApplyOpacity()
	if not frame or not frame.SetAlpha then return end
	local a = StoredAlpha() / 100
	local over
	if frame.IsMouseOver then
		over = frame:IsMouseOver() and true or false
	else
		over = hoverCount > 0
	end
	if over then a = 1 end
	frame:SetAlpha(a)
end

local function HoverEnter()
	hoverCount = hoverCount + 1
	ApplyOpacity()
end

local function HoverLeave()
	hoverCount = hoverCount - 1
	if hoverCount < 0 then hoverCount = 0 end
	ApplyOpacity()
end

local function SetAlphaPercent(n)
	n = ClampAlpha(n)
	if not n then return false end
	db.alpha = n
	ApplyOpacity()
	return true
end

local function NudgeAlpha(delta)
	SetAlphaPercent(StoredAlpha() + delta)
end

-- --- Widgets -------------------------------------------------------------------------------------

local function Paint(b)
	local border, text, bg
	if b.disabled then
		border, text, bg = { 0.3, 0.3, 0.3 }, GREY, { 0.03, 0.03, 0.03 }
	elseif b.state == "on" then
		border, text, bg = GREEN, WHITE, { 0.02, 0.10, 0.02 }
	elseif b.state == "ready" then
		border, text, bg = GOLD, WHITE, { 0.14, 0.10, 0.0 }
	else
		border, text, bg = BORDER, WHITE, { 0.03, 0.03, 0.03 }
	end
	if b.hover and not b.disabled then
		border = WHITE
	end
	b:SetBackdropColor(bg[1], bg[2], bg[3], 0.95)
	b:SetBackdropBorderColor(border[1], border[2], border[3], 1)
	b.line1:SetTextColor(text[1], text[2], text[3])
	local c2 = b.disabled and GREY or (b.state == "on" and GREEN) or (b.state == "ready" and GOLD) or { 0.75, 0.75, 0.75 }
	b.line2:SetTextColor(c2[1], c2[2], c2[3])
end

local function MakeButton(name, parent, x, y, onClick, tip)
	local b = CreateFrame("Button", name, parent)
	b:SetWidth(BTN_W)
	b:SetHeight(BTN_H)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetBackdrop(BACKDROP)
	b.line1 = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.line1:SetPoint("CENTER", b, "CENTER", 0, 4)
	b.line2 = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.line2:SetPoint("CENTER", b, "CENTER", 0, -5)
	if b.line1.SetFont then b.line1:SetFont("Fonts\\FRIZQT__.TTF", 9) end
	if b.line2.SetFont then b.line2:SetFont("Fonts\\FRIZQT__.TTF", 8) end
	b:RegisterForClicks("LeftButtonUp")
	b:SetScript("OnClick", function(self)
		if not self.disabled then
			onClick(self)
		end
	end)
	b:SetScript("OnEnter", function(self)
		self.hover = true
		HoverEnter()
		Paint(self)
		if GameTooltip and GameTooltip.SetOwner then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local t, d = tip(self)
			GameTooltip:SetText(t, 1, 1, 1)
			if d and d ~= "" then
				GameTooltip:AddLine(d, 0.8, 0.8, 0.8, 1)
			end
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function(self)
		self.hover = nil
		HoverLeave()
		Paint(self)
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
	return b
end

-- --- Actions -------------------------------------------------------------------------------------

local function PressSkip(kind)
	local now = GetTime()
	if now < lockUntil then return end
	if OpenKind() ~= kind then return end
	-- Official Cards.lua: X and the Skip button both call Skip(), which sends
	-- AZS.SendCommand("skip") once (local Send = AZS.SendCommand = AZS_SendCommand).
	-- It does not also click the button, so this path cannot double-skip.
	-- On 0.8.11 the official button has no OnClick (BindHandClick uses OnMouseDown /
	-- OnMouseUp), so :Click() would silently do nothing.
	if type(_G.AZS_SendCommand) == "function" then
		lockUntil = now + 1.0
		route = "AZS_SendCommand(\"skip\")"
		_G.AZS_SendCommand("skip")
	else
		local gameButton = _G.AZSCardsSkip
		if gameButton and gameButton.Click and gameButton:IsShown() then
			lockUntil = now + 0.6
			route = "game's Skip button (AZSCardsSkip) (AZS_SendCommand was not found)"
			gameButton:Click()
		end
	end
end

local function ToggleAuto()
	if not HaveAutoApi() then return end
	local on = not AutoJewelOn()
	_G.AZS_SetSetting("autoSkipJewels", on)
	if type(_G.AZS_ApplyUpgradeSettings) == "function" then
		_G.AZS_ApplyUpgradeSettings()
	end
end

local function ToggleStore()
	if not HaveStoreApi() then return end
	_G.AZS_SetStoringLevels(not StoreOn())
end

-- --- Refresh -------------------------------------------------------------------------------------

local function Refresh()
	if not frame then return end
	local kind = OpenKind()

	local lvlOpen = kind == "spell"
	skipLevel.disabled = not lvlOpen
	skipLevel.state = lvlOpen and "ready" or nil
	skipLevel.line1:SetText("Skip Lvl")
	skipLevel.line2:SetText(lvlOpen and string.format("+%d gold", SkipGold()) or "none")
	Paint(skipLevel)

	local jwlOpen = kind == "jewel"
	skipJewel.disabled = not jwlOpen
	skipJewel.state = jwlOpen and "ready" or nil
	skipJewel.line1:SetText("Skip Jewel")
	skipJewel.line2:SetText(jwlOpen and string.format("+%d gold", SkipGold()) or "none")
	Paint(skipJewel)

	local auto = AutoJewelOn()
	autoJewel.disabled = auto == nil
	autoJewel.state = auto and "on" or nil
	autoJewel.line1:SetText("Auto Jewel")
	autoJewel.line2:SetText(auto == nil and "n/a" or (auto and "ON" or "OFF"))
	Paint(autoJewel)

	local store = StoreOn()
	storeLevels.disabled = store == nil
	storeLevels.state = store and "on" or nil
	storeLevels.line1:SetText("Store Lvl")
	local stored = (type(_G.AZS_GetStoredLevels) == "function") and _G.AZS_GetStoredLevels() or 0
	if store == nil then
		storeLevels.line2:SetText("n/a")
	elseif store then
		storeLevels.line2:SetText(stored > 0 and string.format("ON %d", stored) or "ON")
	else
		storeLevels.line2:SetText("OFF")
	end
	Paint(storeLevels)

	titleText:SetText(db.locked and "Quick Skip (locked)" or "Quick Skip")
	lockButton.label:SetText(db.locked and "Unlock" or "Lock")
	if alphaLabel then
		alphaLabel:SetText(tostring(StoredAlpha()) .. "%")
	end
	local showAlpha = not db.locked
	if alphaDown then if showAlpha then alphaDown:Show() else alphaDown:Hide() end end
	if alphaUp then if showAlpha then alphaUp:Show() else alphaUp:Hide() end end
	if alphaLabel then if showAlpha then alphaLabel:Show() else alphaLabel:Hide() end end
	ApplyOpacity()
end

-- --- Placement -----------------------------------------------------------------------------------

local function Place()
	frame:ClearAllPoints()
	frame:SetPoint(db.point, UIParent, db.relPoint, db.x, db.y)
	frame:SetScale(db.scale)
end

local function SavePlace()
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if point then
		db.point, db.relPoint, db.x, db.y = point, relPoint or point, x or 0, y or 0
	end
end

local function Build()
	frame = CreateFrame("Frame", FRAME_NAME, UIParent)
	frame:SetWidth(FRAME_W)
	frame:SetHeight(FRAME_H)
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetBackdrop(BACKDROP)
	frame:SetBackdropColor(0.02, 0.02, 0.02, 1)
	frame:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
	frame:SetScript("OnEnter", HoverEnter)
	frame:SetScript("OnLeave", HoverLeave)
	frame:SetScript("OnDragStart", function(self)
		if not db.locked then
			self.moving = true
			self:StartMoving()
		end
	end)
	frame:SetScript("OnDragStop", function(self)
		if self.moving then
			self.moving = nil
			self:StopMovingOrSizing()
			SavePlace()
		end
	end)

	titleText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	titleText:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + 1, -3)
	if titleText.SetFont then titleText:SetFont("Fonts\\FRIZQT__.TTF", 8) end

	lockButton = CreateFrame("Button", FRAME_NAME .. "Lock", frame)
	lockButton:SetWidth(40)
	lockButton:SetHeight(12)
	lockButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -2)
	lockButton:SetBackdrop(BACKDROP)
	lockButton:SetBackdropColor(0.03, 0.03, 0.03, 0.95)
	lockButton:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
	lockButton.label = lockButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	lockButton.label:SetPoint("CENTER", lockButton, "CENTER", 0, 0)
	lockButton:RegisterForClicks("LeftButtonUp")
	lockButton:SetScript("OnClick", function()
		db.locked = not db.locked
		Refresh()
	end)
	lockButton:SetScript("OnLeave", function()
		HoverLeave()
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
	lockButton:SetScript("OnEnter", function(self)
		HoverEnter()
		if GameTooltip and GameTooltip.SetOwner then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(db.locked and "Unlock" or "Lock", 1, 1, 1)
			GameTooltip:AddLine(db.locked and "Lets you drag the box again." or "Stops the box from being dragged by accident.", 0.8, 0.8, 0.8, 1)
			GameTooltip:Show()
		end
	end)

	local function TinyButton(name, label, xFromRight)
		local b = CreateFrame("Button", name, frame)
		b:SetWidth(12)
		b:SetHeight(12)
		b:SetPoint("TOPRIGHT", lockButton, "TOPLEFT", -xFromRight, 0)
		b:SetBackdrop(BACKDROP)
		b:SetBackdropColor(0.03, 0.03, 0.03, 1)
		b:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], 1)
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.label:SetText(label)
		if b.label.SetFont then b.label:SetFont("Fonts\\FRIZQT__.TTF", 9) end
		b:RegisterForClicks("LeftButtonUp")
		b:SetScript("OnEnter", HoverEnter)
		b:SetScript("OnLeave", HoverLeave)
		return b
	end

	-- Opacity stepper, shown only while the box is unlocked.
	alphaUp = TinyButton(FRAME_NAME .. "AlphaUp", "+", 2)
	alphaLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	alphaLabel:SetPoint("RIGHT", alphaUp, "LEFT", -2, 0)
	if alphaLabel.SetFont then alphaLabel:SetFont("Fonts\\FRIZQT__.TTF", 8) end
	alphaDown = TinyButton(FRAME_NAME .. "AlphaDown", "-", 2)
	alphaDown:ClearAllPoints()
	alphaDown:SetPoint("RIGHT", alphaLabel, "LEFT", -2, 0)
	alphaDown:SetScript("OnClick", function()
		NudgeAlpha(-10)
		Refresh()
	end)
	alphaUp:SetScript("OnClick", function()
		NudgeAlpha(10)
		Refresh()
	end)

	local top = -(TITLE_H + 1)
	local col2 = PAD + BTN_W + GAP
	skipLevel = MakeButton(FRAME_NAME .. "SkipLevel", frame, PAD, top, function() PressSkip("spell") end, function(self)
		if self.disabled then
			return "Skip Level-Up", "Lights up when a level-up hand is open. Takes the game's skip gold instead of picking a card."
		end
		return "Skip Level-Up", "Skips this level-up hand and takes the skip gold. Same as the game's Skip button (X)."
	end)
	skipJewel = MakeButton(FRAME_NAME .. "SkipJewel", frame, col2, top, function() PressSkip("jewel") end, function(self)
		if self.disabled then
			return "Skip Jewelry Upgrade", "Lights up when a jewelry offer (cache, guardian, cursed chest or treasure) is open. Takes the skip gold instead of picking a card."
		end
		return "Skip Jewelry Upgrade", "Skips this jewelry offer and takes the skip gold. Same as the game's Skip button (X)."
	end)
	local row2 = top - BTN_H - GAP
	autoJewel = MakeButton(FRAME_NAME .. "AutoJewel", frame, PAD, row2, ToggleAuto, function(self)
		if self.disabled then
			return "Auto-Skip Jewelry Upgrades", "The game's setting was not found, so this switch is off."
		end
		return "Auto-Skip Jewelry Upgrades", "The same switch as in the game's Interface menu. When ON, each jewelry offer is skipped for its gold without opening the cards. Unlike level-ups, skipped offers are not stored: there is no count and no key to open them later. Switch it OFF to see the cards."
	end)
	storeLevels = MakeButton(FRAME_NAME .. "StoreLevels", frame, col2, row2, ToggleStore, function(self)
		if self.disabled then
			return "Store Level-Ups", "The game's setting was not found, so this switch is off."
		end
		return "Store Level-Ups", "The same switch as in the game's Interface menu. When ON, level-ups no longer stop the fight; they are stored and the Open Level-Ups key (T) opens them."
	end)

	local acc = 0
	frame:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + elapsed
		if acc >= 0.1 then
			acc = 0
			Refresh()
		end
	end)

	Place()
	if type(_G.AZS_SetOnTopOfScreens) == "function" then
		pcall(_G.AZS_SetOnTopOfScreens, frame, true)
	end
	if db.shown then frame:Show() else frame:Hide() end
	Refresh()
end

-- --- Slash command -------------------------------------------------------------------------------

local function Status()
	Chat(string.format("v%s. Box %s, %s, scale %.2f, opacity %d%% (mouseover is fully opaque).", VERSION, db.shown and "shown" or "hidden", db.locked and "locked" or "unlocked", db.scale, StoredAlpha()))
	Chat(string.format("Game hooks: cards frame %s, Skip button %s, Auto-Skip setting %s, Store Level-Ups setting %s.",
		_G.AZSCardsFrame and "found" or "MISSING",
		_G.AZSCardsSkip and "found" or "MISSING",
		HaveAutoApi() and "found" or "MISSING",
		HaveStoreApi() and "found" or "MISSING"))
	local kind = OpenKind()
	Chat("Open now: " .. (kind == "spell" and "a level-up hand" or kind == "jewel" and "a jewelry offer" or "nothing") .. ". Last skip went through: " .. route .. ".")
end

SLASH_ASRQUICKSKIP1 = "/qskip"
SLASH_ASRQUICKSKIP2 = "/quickskip"
SlashCmdList["ASRQUICKSKIP"] = function(msg)
	if not db or not frame then return end
	local cmd, arg = string.match(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")
	if cmd == "" or cmd == "toggle" then
		db.shown = not db.shown
	elseif cmd == "show" then
		db.shown = true
	elseif cmd == "hide" then
		db.shown = false
	elseif cmd == "lock" then
		db.locked = true
	elseif cmd == "unlock" then
		db.locked = false
	elseif cmd == "reset" then
		for k, v in pairs(DEFAULTS) do db[k] = v end
		Place()
		Chat("Position, scale, lock and visibility are back to their defaults.")
	elseif cmd == "scale" then
		local s = tonumber(arg)
		if not s or s < 0.5 or s > 2 then
			Chat("Usage: /qskip scale 0.5 to 2 (now " .. string.format("%.2f", db.scale) .. ").")
			return
		end
		db.scale = s
		Place()
		SavePlace()
	elseif cmd == "alpha" then
		if arg == "" then
			Chat("Opacity is " .. tostring(StoredAlpha()) .. "%. Usage: /qskip alpha 0 to 100.")
			return
		end
		if not SetAlphaPercent(arg) then
			Chat("Usage: /qskip alpha 0 to 100 (now " .. tostring(StoredAlpha()) .. ").")
			return
		end
		Chat("Opacity " .. tostring(StoredAlpha()) .. "%. Mouseover is fully opaque.")
		Refresh()
		return
	elseif cmd == "status" then
		Status()
		return
	else
		Chat("/qskip  toggle the box  |  show  |  hide  |  lock  |  unlock  |  scale <0.5-2>  |  alpha <0-100>  |  reset  |  status")
		return
	end
	if db.shown then frame:Show() else frame:Hide() end
	Refresh()
end

-- --- Load ----------------------------------------------------------------------------------------

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	ASR_QuickSkipDB = ASR_QuickSkipDB or {}
	db = ASR_QuickSkipDB
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	if type(db.scale) ~= "number" or db.scale < 0.5 or db.scale > 2 then db.scale = 1 end
	local a = ClampAlpha(db.alpha)
	db.alpha = a or DEFAULTS.alpha
	Build()
end)
