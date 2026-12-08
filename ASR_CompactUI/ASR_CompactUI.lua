-- ASR Compact UI 1.0.10 (checked against Azeroth Survivors Reborn 0.8.9, 0.8.10, 0.8.11 and 0.8.14)
--
-- One small movable block: buffs on top, your health and experience bars with the six main stats under
-- them, and kills / gold / event currency underneath. Two more independent blocks show your spells
-- (with cooldowns) and the jewelry you are wearing. It only READS the game's
-- own tables; it sends nothing, presses nothing and picks nothing.
--
-- Where each part comes from (all the game's own Lua, 0.8.9 / 0.8.10):
--   Buffs        AZS_PLAYER_BUFFS  { key, stacks, ends, duration, icon, name }, `ends` on the run clock
--                (AZS_GetRunTime); plus the stock UnitAura("player", i, "HELPFUL"), the same two sources
--                AzerothSurvivorsUI's player frame draws.
--   Health       AZS_RUN.hp / AZS_RUN.hpm (AZSRUN), AZS_RUN.sh the shield; UnitHealth("player") if absent.
--   Experience   AZS_RUN.lvl, AZS_RUN.xp, AZS_RUN.xpn (the same fields the character window uses).
--                UnitLevel / UnitXP / UnitXPMax if those fields are missing (what the game's exp orb reads).
--   Class icon   AZS_SetClassIcon(texture, token), SetPortraitTexture as a fallback.
--   Spells       AZS_SPELLS { key, spell, rank, cd, cdmax } counted from AZS_SPELLS_AT, as
--                AzerothSurvivorsUI's action bar does; icon by GetSpellInfo(spell). Drawn in their
--                own frame (ASR_CompactUISpellsFrame), not in the main block.
--   Six stats    AZS_RUNSTATS (AZSSTATS): dmg, crit, critd, luck, echo, area, in the character window's own
--                format (the character window's stat list: Pct(value, sign) = sign .. tostring(value) .. "%").
--   Kills        AZS_RUN.kills (AzerothSurvivorsUI's kills ring shows it the same way).
--                Kills / min uses the official Run Stats panel's own formulae (RunStats.lua):
--                the run average is kills / AZS_GetRunTime() * 60 (AZS_RUN.t if the clock is
--                missing), and the last 20 seconds is (kill-delta / time-delta) * 60 over a
--                { t, kills } sample ring, the same window and rounding (math.floor(x + 0.5))
--                as that panel. The panel's samples are local to it and not exposed, so this
--                add-on keeps its own ring the same way. The line shows the run average
--                (e.g. "155  ·  81/min"); the last-20s rate is on the tooltip. Toggle in
--                the main block's right-click menu (on by default).
--   Gold/cache   AZS_RUN.gold, AZS_RUN.cache (AzerothSurvivorsUI's gold row).
--   Gold earned  AZS_RUN.gt (the run's "Gold earned", the Run Stats window), AZS_RUN.ge as the other name for it.
--   Event coin   AZS_EVENT { key, n } (AZSEVENT: what you picked up THIS run) and
--                AZS_EventCurrency(key) -> name, icon, colour. In Winter Veil it is the Snowballs.
--   Rate         AZS_EVENT.n over AZS_GetRunTime() (the run's clock, which stops while paused).
--   Run on/off   AZS_GetPhase() (AzerothSurvivorsAPI), AZS_RUN.ph.
--   Hide default AZS_SetHudShown / AZS_IsHudShown (AzerothSurvivorsAPI), parts "tally" and "build"; and, for what
--                that API has no part for, the game's own frames made fully transparent (alpha 0; never Hide()
--                or re-parent, so nothing taints and casting / keybinds keep working): the player frame
--                AzerothSurvivorsUnitFramePlayer's .AdditionalPower / .Power (orb), .Health and its overlays (bar),
--                .Auras (buffs), AzerothSurvivorsActionBar1 and its buttons (the spell row, UpdateSurvivorsSpells),
--                AzerothSurvivorsSurvivorsResources (gold / cache / event row beside the minimap),
--                the game's own AZSSpellBar plus the base action buttons (ActionButton1-12 and the other
--                bottom bars), and AZSDashButton (Divine Steed / dash, Ability_Mount_RidingHorse):
--                the original is only made transparent (Shift and the keybind still work); a matching
--                icon is drawn on the right of this add-on's health bar. The buffs part also covers
--                AzerothSurvivorsBuffHeader, BuffFrame, TemporaryEnchantFrame, BuffButton1-32, and
--                the player frame's own aura buttons (children of .Auras), which 1.0.5 could miss if
--                a button did not inherit its parent's alpha.
--   Jewelry      AZS_GEAR from AZSGEAR, { slot, rarity, bonus, amount, icon, name, text }, the same table the
--                game's worn-jewelry row (AZSGearRow) draws. Icon path Interface\\Icons\\ + icon; the amulet's
--                rank is `amount`. Tooltip uses name, slot and text, as that row does.
--                Jewelry icons are borderless (cropped, no rim or backdrop); rarity stays in the tooltip.
--                Vertical layout is anchored at the top of the block so added pieces grow downward.
--                The official add-on API says AZSTIMERS / AZS_GetTimers are the talents' clocks only, not jewelry's,
--                and the game's jewelry row itself has no proc or cooldown overlay, so this block shows none.
--   Ban highlight  On a level-up spell card, if the spell's duration total is already at or above
--                its cooldown total, the card's Ban button (AZSCardNBanish) gets a pulsing gold
--                border. A softer green glow if taking this card would reach it. Totals come from
--                the card's `lines` ("u15:42:48", letter + bonus + before + after; u = duration,
--                c = cooldown, Cards.lua / AZS_GEN.cardLines). Gaps may be filled from a per-spell
--                cache, AZS_PLAYER_BUFFS.duration, or AZS_SPELLS.cdmax. Display only: no click,
--                no command, mouse-disabled overlay, HookScript for the tooltip only.

local ADDON = "ASR_CompactUI"
local VERSION = "1.0.10"
local FRAME_NAME = "ASR_CompactUIFrame"

local DEFAULTS = {
	point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 200,
	locked = true, shown = true, scale = 1,
	rateUnit = "min",
	killsRate = true,
	banHighlight = true,
}

-- The jewelry block is its own saved frame, independent of the main one.
-- Default: to the right of the main block, still in the area under the character.
local TRINKET_DEFAULTS = {
	point = "BOTTOM", relPoint = "BOTTOM", x = 280, y = 300,
	locked = true, shown = true, scale = 1,
	orientation = "horizontal",
}

-- The spell block is its own saved frame too.
-- Default: just above the main block, still under the character, horizontal.
local SPELL_DEFAULTS = {
	point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 390,
	locked = true, shown = true, scale = 1,
	orientation = "horizontal",
}

-- --- Layout (unscaled pixels) --------------------------------------------------------------------
local BUFF, BUFF_GAP, MAX_BUFFS = 26, 3, 12
local PORT = 40
local BAR_X, BAR_W, BAR_H, XP_H = 44, 222, 32, 8
local SHIELD_ALPHA = 0.4   -- see-through shield overlay over the health bar
local TOP_UNIT = 44
local UNIT_H = BAR_H + XP_H  -- health + experience, one shared border; the class icon is this tall
local STAT_COL_W = 74
local AB, AB_GAP, AB_PAD, MAX_SPELLS = 34, 3, 4, 8
local COUNT_Y = 122
local RIGHT_COL_X = 150
local DASH_GAP = 4
local FRAME_W = BAR_X + BAR_W + DASH_GAP + UNIT_H  -- class icon, bars, then the steed/dash icon
local FRAME_H = 164   -- last content row is earned / event+rate (rate shares that line)

local TJ_SIZE, TJ_GAP, TJ_PAD = 36, 6, 4

local ICON_COIN = "Interface\\MoneyFrame\\UI-GoldIcon"
local ICON_SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"

local db
local editing = false   -- /cuedit: every block unlocked with outlines, the edit panel open
local OpenMenu            -- filled in later; right-click opens that block's settings
local frame, driver
local buffIcons = {}
local ui = {}
local last = { buffs = 0, spells = 0 }

local function Chat(msg)
	local f = DEFAULT_CHAT_FRAME
	if f and f.AddMessage then
		f:AddMessage("|cffe5b226ASR Compact UI:|r " .. msg)
	end
end

local function Num(v)
	return tonumber(v) or 0
end

-- --- Number formats ------------------------------------------------------------------------------

-- 999 stays as it is, then 1k, 1.5k, 12.3k, 250k, 1.2m (the shape AzerothSurvivorsUI's resource row uses).
local function Short(n)
	n = math.floor(tonumber(n) or 0)
	local a = math.abs(n)
	local s
	if a < 1000 then
		return tostring(n)
	elseif a < 100000 then
		s = string.format("%.1f", math.floor(a / 100) / 10) .. "k"
	elseif a < 1000000 then
		s = math.floor(a / 1000) .. "k"
	elseif a < 100000000 then
		s = string.format("%.1f", math.floor(a / 100000) / 10) .. "m"
	else
		s = math.floor(a / 1000000) .. "m"
	end
	s = string.gsub(s, "%.0([kmb])$", "%1")
	return (n < 0 and "-" or "") .. s
end

-- The kills the way AzerothSurvivorsUI's ring button writes them.
local function Kills(k)
	k = Num(k)
	if k >= 1e4 then return string.format("%.0fk", k / 1e3) end
	if k >= 1e3 then return string.format("%.1fk", k / 1e3) end
	return tostring(k)
end

-- The character window's stat text (the character window's Pct): sign .. value .. "%".
local function Pct(v, sign)
	return (sign or "") .. tostring(Num(v)) .. "%"
end

local function TimeText(left)
	if left >= 3600 then return string.format("%dh", math.floor(left / 3600)) end
	if left >= 60 then return string.format("%dm", math.floor(left / 60)) end
	if left >= 10 then return string.format("%d", math.floor(left)) end
	return string.format("%.1f", left)
end

-- --- What the game is doing ----------------------------------------------------------------------

local function Phase()
	if type(_G.AZS_GetPhase) == "function" then
		return _G.AZS_GetPhase()
	end
	return _G.AZS_RUN and _G.AZS_RUN.ph or nil
end

local function RunTime()
	if type(_G.AZS_GetRunTime) == "function" then
		return _G.AZS_GetRunTime()
	end
	return nil
end

-- Kills / min, same formulae as the official Run Stats panel (RunStats.lua).
-- The panel's { t, kills } samples are local to that file and not exposed, so this
-- add-on keeps its own ring the same way: record { run clock, kills } and drop
-- points that fall behind the 20-second window. A new run (the clock going
-- backwards) starts the ring over.
local KPM_RECENT = 20
local kpmSamples = {}

local function ResetKpm()
	kpmSamples = {}
end

local function KpmClock()
	local t = RunTime()
	if t == nil then
		t = Num((_G.AZS_RUN or {}).t)
	end
	return Num(t)
end

local function SampleKpm()
	if not Phase() then
		ResetKpm()
		return
	end
	local t = KpmClock()
	local kills = Num((_G.AZS_RUN or {}).kills)
	local last = kpmSamples[table.getn(kpmSamples)]
	if last and t < last.t then
		ResetKpm()
		last = nil
	end
	if not last or t > last.t or kills ~= last.kills then
		table.insert(kpmSamples, { t = t, kills = kills })
	end
	while kpmSamples[2] and t - kpmSamples[2].t >= KPM_RECENT do
		table.remove(kpmSamples, 1)
	end
end

-- Run average and last-20s rate. nil when the official panel would still be 0
-- (the clock or the sample window is shorter than a second).
local function KpmRates()
	local t = KpmClock()
	local kills = Num((_G.AZS_RUN or {}).kills)
	local kpmRun = t >= 1 and (kills / t * 60) or nil
	local first, last = kpmSamples[1], kpmSamples[table.getn(kpmSamples)]
	local kpmNow = nil
	if first and last and last.t - first.t >= 1 then
		kpmNow = (last.kills - first.kills) / (last.t - first.t) * 60
	end
	return kpmRun, kpmNow
end

local function KpmRound(v)
	return math.floor(v + 0.5)
end

-- Each of these returns what the game says, or nil when the game has no such thing.
local function Health()
	local r = _G.AZS_RUN
	if r and r.hp ~= nil and Num(r.hpm) > 0 then
		return Num(r.hp), Num(r.hpm), Num(r.sh)
	end
	if UnitHealth and UnitHealthMax then
		local m = UnitHealthMax("player")
		if m and m > 0 then return UnitHealth("player"), m, 0 end
	end
	return nil
end

-- Level and experience: the character window's fields first, then what the exp orb itself reads.
local function Experience()
	local r = _G.AZS_RUN
	if r and r.xp ~= nil and Num(r.xpn) > 0 then
		return Num(r.lvl) > 0 and Num(r.lvl) or 1, Num(r.xp), Num(r.xpn)
	end
	if UnitXP and UnitXPMax then
		local max = UnitXPMax("player")
		if max and max > 0 then
			local lvl = (UnitLevel and UnitLevel("player")) or (r and Num(r.lvl)) or 1
			return Num(lvl) > 0 and Num(lvl) or 1, Num(UnitXP("player")), max
		end
	end
	if r and r.lvl ~= nil then
		return Num(r.lvl), 0, 0
	end
	return nil
end

-- Divine Steed / dash: the same table the game's AZSDashButton reads (Dash.lua).
-- k = "steed" uses Ability_Mount_RidingHorse (the brown riding-horse icon); otherwise the jump icon.
-- cd is the time left when the last AZSDASH line came, at GetTime() = at; remaining = cd - (now - at),
-- while a charge is missing (n < m). off=1 or not yet seen: no dash in this run.
local STEED_ICON = "Interface\\Icons\\Ability_Mount_RidingHorse"
local JUMP_ICON = "Interface\\Icons\\Ability_Rogue_Sprint"

local function DashState()
	local d = _G.AZS_DASH
	if type(d) ~= "table" then return nil end
	if not d.seen or Num(d.off) == 1 then return nil end
	return d
end

local function DashIcon(d)
	if d and tostring(d.k or "steed") == "steed" then return STEED_ICON end
	return JUMP_ICON
end

local function DashName(d)
	if type(_G.AZS_ShiftName) == "function" then
		local n = _G.AZS_ShiftName()
		if n and n ~= "" then return n end
	end
	if d and tostring(d.k or "steed") == "steed" then return "Divine Steed" end
	return "Dash"
end

local function DashRemaining(d)
	if not d then return 0 end
	if Num(d.n) >= Num(d.m) and Num(d.m) > 0 then return 0 end
	local left = Num(d.cd) - (((GetTime and GetTime()) or 0) - Num(d.at))
	if left < 0 then left = 0 end
	return left
end

local function DashTip()
	local d = DashState()
	if not d then return { "Dash", "Shift, or your bound key, still works." } end
	local lines = { DashName(d) }
	lines[table.getn(lines) + 1] = string.format("%d of %d charges · one back every %.1f sec", Num(d.n), Num(d.m) > 0 and Num(d.m) or 2, Num(d.rc) > 0 and Num(d.rc) or 6)
	local left = DashRemaining(d)
	if left > 0 then
		lines[table.getn(lines) + 1] = string.format("A charge comes back in %d sec.", math.ceil(left))
	end
	if tostring(d.k or "steed") == "steed" then
		lines[table.getn(lines) + 1] = "Mount up and ride much faster for a few seconds. Your spells keep casting."
	else
		lines[table.getn(lines) + 1] = "A quick jump the way you move."
	end
	lines[table.getn(lines) + 1] = "Shift, or your bound key, still works. This icon is only a display."
	return lines
end

-- The 3.3.5 UnitAura puts the spell rank second; the game's own code reads either order.
local function Aura(i)
	local name, a2, a3, a4, a5, a6, a7 = UnitAura("player", i, "HELPFUL")
	if not name then return nil end
	if type(a4) == "number" then
		return name, a3, a4, a6, a7
	end
	return name, a2, a3, a5, a6
end

local function CollectBuffs()
	local out = {}
	local g = _G.AZS_PLAYER_BUFFS
	local now = RunTime()
	if g and now then
		for _, b in ipairs(g) do
			local left = Num(b.ends) - now
			if left > 0 and b.icon and b.icon ~= "" and Num(b.stacks) > 0 then
				out[table.getn(out) + 1] = { icon = b.icon, count = Num(b.stacks), left = left, name = tostring(b.name or "") }
			end
		end
	end
	if UnitAura then
		local t = GetTime()
		for i = 1, 40 do
			local name, icon, count, duration, expiration = Aura(i)
			if not name then break end
			count = Num(count)
			duration = Num(duration)
			local left = (duration > 0 and expiration) and (expiration - t) or nil
			-- as the game's own player frame outside a fight: timed buffs and stacked ones
			if (duration > 0 and left and left > 0) or count > 1 then
				out[table.getn(out) + 1] = { icon = icon, count = count, left = left, name = name }
			end
		end
	end
	return out
end

local function CollectSpells()
	local out = {}
	local s = _G.AZS_SPELLS
	if not s then return out end
	local at = _G.AZS_SPELLS_AT or GetTime()
	local t = GetTime()
	for _, row in ipairs(s) do
		local icon, name
		local id = tonumber(row.spell)
		if id and GetSpellInfo then
			name, _, icon = GetSpellInfo(id)
		end
		local left = 0
		local cd, cdmax = Num(row.cd), Num(row.cdmax)
		if cd > 0 and cdmax > 0 then
			left = cd - (t - at)
			if left < 0 then left = 0 end
		end
		out[table.getn(out) + 1] = { icon = icon, rank = Num(row.rank), left = left, name = name, key = row.key }
		if table.getn(out) >= MAX_SPELLS then break end
	end
	return out
end

local function Stats()
	local s = _G.AZS_RUNSTATS
	if not s then return nil end
	return s
end

local function EventCoin()
	local ev = _G.AZS_EVENT
	if not (ev and ev.key and type(_G.AZS_EventCurrency) == "function") then return nil end
	local name, icon, rgb = _G.AZS_EventCurrency(ev.key)
	if not name then return nil end
	return name, icon, rgb or { 1, 1, 1 }, Num(ev.n)
end

-- Currency picked up this run, per minute or per second, over the run's own clock.
local function Rate(n, unit)
	local t = RunTime()
	if not t or t < 5 then return nil end
	local perSec = n / t
	if unit == "sec" then
		return string.format("%.2f /s", perSec)
	end
	return string.format("%.1f /min", perSec * 60)
end

-- --- Building ------------------------------------------------------------------------------------

local function Font(fs, size, flags)
	local file = "Fonts\\FRIZQT__.TTF"
	if GameFontNormal and GameFontNormal.GetFont then
		file = GameFontNormal:GetFont() or file
	end
	fs:SetFont(file, size, flags or "OUTLINE")
end

local function Text(parent, size, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	Font(fs, size)
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

local function Tex(parent, layer, w, h, path)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	if w then t:SetWidth(w) end
	if h then t:SetHeight(h) end
	if path then t:SetTexture(path) end
	return t
end

-- Drag outline (four 1px edges) and a dark panel, shown while a block is unlocked.
local function Edges(parent)
	local e = {}
	for i = 1, 4 do
		e[i] = Tex(parent, "BORDER", nil, nil, WHITE)
		e[i]:SetVertexColor(1, 0.82, 0, 0)
	end
	e[1]:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	e[1]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
	e[1]:SetHeight(1)
	e[2]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
	e[2]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
	e[2]:SetHeight(1)
	e[3]:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
	e[3]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
	e[3]:SetWidth(1)
	e[4]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
	e[4]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
	e[4]:SetWidth(1)
	return e
end

local function Mark(t, locked, label, lockCmd)
	t.panel:SetVertexColor(0, 0, 0, locked and 0 or (editing and 0.6 or 0.45))
	if t.edges then
		for i = 1, 4 do t.edges[i]:SetVertexColor(1, 0.82, 0, locked and 0 or 0.95) end
	end
	if locked then
		t.hint:SetText("")
	elseif editing then
		t.hint:SetText(label .. "  -  drag to move")
	else
		t.hint:SetText(label .. "  -  drag,  " .. lockCmd)
	end
end

-- `owner` is the block the hover area belongs to (the main frame unless told otherwise).
-- A left-drag moves ONLY that block; a right-click opens that block's settings, even while locked.
local function RouteClick(region, owner)
	region:EnableMouse(true)
	region:RegisterForDrag("LeftButton")
	region:SetScript("OnDragStart", function() local o = owner or frame; o:GetScript("OnDragStart")(o) end)
	region:SetScript("OnDragStop", function() local o = owner or frame; o:GetScript("OnDragStop")(o) end)
	region:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
			if OpenMenu then OpenMenu(owner or frame) end
		end
	end)
end

local function Tip(region, lines, owner)
	RouteClick(region, owner)
	region:SetScript("OnEnter", function(self)
		if GameTooltip and GameTooltip.SetOwner then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local l = lines(self)
			GameTooltip:SetText(l[1] or "", 1, 1, 1)
			for i = 2, table.getn(l) do
				GameTooltip:AddLine(l[i], 0.8, 0.8, 0.8, 1)
			end
			GameTooltip:Show()
		end
	end)
	region:SetScript("OnLeave", function()
		if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
	end)
end

local function IconButton(size, name)
	local f = CreateFrame("Frame", nil, frame)
	f:SetWidth(size)
	f:SetHeight(size)
	f.icon = Tex(f, "ARTWORK", size, size)
	f.icon:SetAllPoints(f)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.edge = Tex(f, "OVERLAY", size, size, WHITE)
	f.edge:SetAllPoints(f)
	f.edge:SetVertexColor(0, 0, 0, 0)
	return f
end

local STAT_DEFS = {
	{ key = "crit", label = "Crit", sign = "", col = "ffd24a" },
	{ key = "dmg", label = "Dmg", sign = "+", col = "ff7a4a" },
	{ key = "critd", label = "Crit Dmg", sign = "+", col = "ff9d4a" },
	{ key = "luck", label = "Luck", sign = "+", col = "6be36d" },
	{ key = "echo", label = "Echo", sign = "", col = "b48cff" },
	{ key = "area", label = "Area", sign = "+", col = "5fc8ff" },
}

local STAT_TIPS = {
	crit = "Critical strike: chance for a hit to strike critically.",
	dmg = "Damage: more damage for every spell.",
	critd = "Critical damage: how much more a critical strike deals.",
	luck = "Luck: better odds of rarer cards and jewelry.",
	echo = "Echo: chance for a spell to cast twice, at most 100%.",
	area = "Area of effect: larger areas for every spell that has one.",
}

local function Build()
	frame = CreateFrame("Frame", FRAME_NAME, UIParent)
	frame:SetWidth(FRAME_W)
	frame:SetHeight(FRAME_H)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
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
			local point, _, relPoint, x, y = self:GetPoint(1)
			if point then
				db.point, db.relPoint, db.x, db.y = point, relPoint or point, x or 0, y or 0
			end
		end
	end)
	frame:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and OpenMenu then OpenMenu(frame) end
	end)

	-- a faint panel, only there while unlocked so the block can be found and dragged
	ui.panel = Tex(frame, "BACKGROUND", nil, nil, WHITE)
	ui.panel:SetAllPoints(frame)
	ui.panel:SetVertexColor(0, 0, 0, 0)
	ui.edges = Edges(frame)
	ui.hint = Text(frame, 9, "RIGHT")
	ui.hint:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -2)
	ui.hint:SetTextColor(1, 0.82, 0)

	-- player block: class icon, health bar, name, numbers
	ui.port = Tex(frame, "ARTWORK", PORT, PORT)
	ui.port:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -TOP_UNIT)
	ui.portEdge = Tex(frame, "BORDER", PORT + 2, PORT + 2, WHITE)
	ui.portEdge:SetPoint("CENTER", ui.port, "CENTER", 0, 0)
	ui.portEdge:SetVertexColor(0, 0, 0, 0.9)

	-- One shared border around the health bar and the thin experience bar flush under it.
	ui.barBg = Tex(frame, "BACKGROUND", BAR_W + 2, UNIT_H + 2, WHITE)
	ui.barBg:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X - 1, -TOP_UNIT + 1)
	ui.barBg:SetVertexColor(0, 0, 0, 0.8)
	ui.bar = Tex(frame, "BORDER", BAR_W, BAR_H, BAR_TEX)
	ui.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X, -TOP_UNIT)
	-- Shield: a see-through light-blue fill laid over the whole health bar (not a thin strip
	-- above the XP bar), as wide as shield / max health of the bar, capped at the bar width.
	-- ARTWORK on `frame`, so it is above the health fill (BORDER) and under the text overlay
	-- frame (a child frame, frame level +8).
	ui.shield = Tex(frame, "ARTWORK", 1, BAR_H, WHITE)
	ui.shield:SetPoint("TOPLEFT", ui.bar, "TOPLEFT", 0, 0)
	ui.shield:SetVertexColor(0.75, 0.9, 1, SHIELD_ALPHA)
	ui.shield.layer = "ARTWORK"
	ui.shield:Hide()
	-- Fixed overlay over the whole bar background (health + XP). The fill textures shrink
	-- with the value; the name, health numbers and XP text live on this overlay, at a higher
	-- frame level, so they stay put no matter the fill.
	ui.barOverlay = CreateFrame("Frame", "ASR_CompactUIBarOverlay", frame)
	ui.barOverlay:SetWidth(BAR_W)
	ui.barOverlay:SetHeight(UNIT_H)
	ui.barOverlay:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X, -TOP_UNIT)
	local fl = frame.GetFrameLevel and frame:GetFrameLevel()
	if type(fl) ~= "number" then fl = 5 end
	ui.barOverlay:SetFrameLevel(fl + 8)
	RouteClick(ui.barOverlay, frame)
	ui.name = Text(ui.barOverlay, 13, "LEFT")
	ui.name:SetPoint("LEFT", ui.barOverlay, "TOPLEFT", 5, -BAR_H / 2)
	ui.hp = Text(ui.barOverlay, 13, "RIGHT")
	ui.hp:SetPoint("RIGHT", ui.barOverlay, "TOPRIGHT", -5, -BAR_H / 2)

	ui.xpBg = Tex(frame, "BACKGROUND", BAR_W, XP_H, WHITE)
	ui.xpBg:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X, -(TOP_UNIT + BAR_H))
	ui.xpBg:SetVertexColor(0.06, 0.12, 0.18, 1)
	ui.xp = Tex(frame, "BORDER", BAR_W, XP_H, BAR_TEX)
	ui.xp:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X, -(TOP_UNIT + BAR_H))
	ui.xp:SetVertexColor(0, 170 / 255, 1)
	ui.xpText = Text(ui.barOverlay, 9, "CENTER")
	ui.xpText:SetPoint("CENTER", ui.barOverlay, "BOTTOM", 0, XP_H / 2)
	ui.xpText:SetTextColor(0.85, 0.95, 1)
	ui.xpTip = CreateFrame("Frame", nil, frame)
	ui.xpTip:SetWidth(BAR_W)
	ui.xpTip:SetHeight(XP_H)
	ui.xpTip:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X, -(TOP_UNIT + BAR_H))
	Tip(ui.xpTip, function()
		local lvl, xp, xpn = Experience()
		if not lvl then return { "Experience" } end
		if xpn and xpn > 0 then
			return { "Experience to the next level.", string.format("Level %d    %d / %d", lvl, xp, xpn) }
		end
		return { "Level " .. tostring(lvl) }
	end)

	-- Divine Steed / dash, to the right of the health + XP bars, as tall as both bars together.
	-- Styled with a dark backdrop and a square rim. The original AZSDashButton is
	-- left where it is and only made transparent (the "dash" part), so Shift keeps working.
	ui.dash = CreateFrame("Frame", "ASR_CompactUIDash", frame)
	ui.dash:SetWidth(UNIT_H)
	ui.dash:SetHeight(UNIT_H)
	ui.dash:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X + BAR_W + DASH_GAP, -TOP_UNIT)
	ui.dash.bg = Tex(ui.dash, "BACKGROUND", UNIT_H, UNIT_H, WHITE)
	ui.dash.bg:SetAllPoints(ui.dash)
	ui.dash.bg:SetVertexColor(0, 0, 0, 0.85)
	ui.dash.icon = Tex(ui.dash, "ARTWORK", UNIT_H - 4, UNIT_H - 4)
	ui.dash.icon:SetPoint("CENTER", ui.dash, "CENTER", 0, 0)
	ui.dash.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ui.dash.edge = Tex(ui.dash, "OVERLAY", UNIT_H, UNIT_H, WHITE)
	ui.dash.edge:SetAllPoints(ui.dash)
	ui.dash.edge:SetVertexColor(0, 0, 0, 0)
	ui.dash.rim = {}
	for _, side in ipairs({ "t", "b", "l", "r" }) do
		local r = Tex(ui.dash, "OVERLAY", 2, 2, WHITE)
		ui.dash.rim[side] = r
	end
	ui.dash.rim.t:SetPoint("TOPLEFT", ui.dash, "TOPLEFT", 0, 0)
	ui.dash.rim.t:SetPoint("TOPRIGHT", ui.dash, "TOPRIGHT", 0, 0)
	ui.dash.rim.t:SetHeight(2)
	ui.dash.rim.b:SetPoint("BOTTOMLEFT", ui.dash, "BOTTOMLEFT", 0, 0)
	ui.dash.rim.b:SetPoint("BOTTOMRIGHT", ui.dash, "BOTTOMRIGHT", 0, 0)
	ui.dash.rim.b:SetHeight(2)
	ui.dash.rim.l:SetPoint("TOPLEFT", ui.dash, "TOPLEFT", 0, 0)
	ui.dash.rim.l:SetPoint("BOTTOMLEFT", ui.dash, "BOTTOMLEFT", 0, 0)
	ui.dash.rim.l:SetWidth(2)
	ui.dash.rim.r:SetPoint("TOPRIGHT", ui.dash, "TOPRIGHT", 0, 0)
	ui.dash.rim.r:SetPoint("BOTTOMRIGHT", ui.dash, "BOTTOMRIGHT", 0, 0)
	ui.dash.rim.r:SetWidth(2)
	ui.dash.cd = CreateFrame("Cooldown", "ASR_CompactUIDashCooldown", ui.dash, "CooldownFrameTemplate")
	ui.dash.cd:SetAllPoints(ui.dash.icon)
	local dfl = ui.dash.GetFrameLevel and ui.dash:GetFrameLevel()
	if type(dfl) == "number" then ui.dash.cd:SetFrameLevel(dfl + 2) end
	ui.dash.time = Text(ui.dash, 13, "CENTER")
	ui.dash.time:SetPoint("CENTER", ui.dash, "CENTER", 0, 0)
	ui.dash.time:SetTextColor(1, 1, 1)
	ui.dash.count = Text(ui.dash, 10, "RIGHT")
	ui.dash.count:SetPoint("BOTTOMRIGHT", ui.dash, "BOTTOMRIGHT", -1, 1)
	Tip(ui.dash, DashTip)
	ui.dash:Hide()

	-- the six stats, two rows of three under the health + experience block
	ui.stats = {}
	for i, def in ipairs(STAT_DEFS) do
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3)
		local holder = CreateFrame("Frame", nil, frame)
		holder:SetWidth(STAT_COL_W)
		holder:SetHeight(13)
		holder:SetPoint("TOPLEFT", frame, "TOPLEFT", BAR_X + col * STAT_COL_W, -(TOP_UNIT + UNIT_H + 4 + row * 13))
		holder.text = Text(holder, 9, "LEFT")
		holder.text:SetPoint("LEFT", holder, "LEFT", 1, 0)
		holder.def = def
		Tip(holder, function(self) return { self.def.label, STAT_TIPS[self.def.key], "Same number as the character window." } end)
		ui.stats[i] = holder
	end

	-- counters
	ui.skull = Tex(frame, "ARTWORK", 16, 16, ICON_SKULL)
	ui.skull:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -COUNT_Y)
	ui.kills = Text(frame, 13, "LEFT")
	ui.kills:SetPoint("LEFT", ui.skull, "RIGHT", 4, 0)
	ui.killsTip = CreateFrame("Frame", "ASR_CompactUIKillsTip", frame)
	ui.killsTip:SetWidth(RIGHT_COL_X - 6)
	ui.killsTip:SetHeight(16)
	ui.killsTip:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -COUNT_Y)
	Tip(ui.killsTip, function()
		local lines = { "Enemies slain this run", "Elites included." }
		if db and db.killsRate then
			local run, recent = KpmRates()
			if run then
				table.insert(lines, KpmRound(run) .. " / min this run (kills / run time, same as the Run Stats panel).")
			end
			if recent then
				table.insert(lines, KpmRound(recent) .. " / min over the last 20 seconds.")
			end
		end
		return lines
	end)

	ui.coin = Tex(frame, "ARTWORK", 14, 14, ICON_COIN)
	ui.coin:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_COL_X, -COUNT_Y - 1)
	ui.gold = Text(frame, 13, "LEFT")
	ui.gold:SetPoint("LEFT", ui.coin, "RIGHT", 4, 0)
	ui.goldTip = CreateFrame("Frame", nil, frame)
	ui.goldTip:SetWidth(120)
	ui.goldTip:SetHeight(16)
	ui.goldTip:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_COL_X, -COUNT_Y)
	Tip(ui.goldTip, function() return { "Gold / next cache price", "Brighter when you can afford the cache." } end)

	ui.coin2 = Tex(frame, "ARTWORK", 12, 12, ICON_COIN)
	ui.coin2:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -COUNT_Y - 22)
	ui.earned = Text(frame, 11, "LEFT")
	ui.earned:SetPoint("LEFT", ui.coin2, "RIGHT", 4, 0)
	ui.earnedTip = CreateFrame("Frame", nil, frame)
	ui.earnedTip:SetWidth(RIGHT_COL_X - 6)
	ui.earnedTip:SetHeight(14)
	ui.earnedTip:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -COUNT_Y - 21)
	Tip(ui.earnedTip, function() return { "Gold collected this run", "All the gold you picked up, spent or not." } end)

	ui.evIcon = Tex(frame, "ARTWORK", 14, 14, ICON_UNKNOWN)
	ui.evIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ui.evIcon:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_COL_X, -COUNT_Y - 21)
	ui.ev = Text(frame, 12, "LEFT")
	ui.ev:SetPoint("LEFT", ui.evIcon, "RIGHT", 4, 0)
	ui.evTip = CreateFrame("Frame", nil, frame)
	ui.evTip:SetWidth(120)
	ui.evTip:SetHeight(14)
	ui.evTip:SetPoint("TOPLEFT", frame, "TOPLEFT", RIGHT_COL_X, -COUNT_Y - 20)
	Tip(ui.evTip, function() return { (ui.evName or "Event currency") .. " collected this run" } end)

	ui.rate = Text(frame, 12, "LEFT")
	ui.rate:SetPoint("LEFT", ui.ev, "RIGHT", 0, 0)
	ui.rateTip = CreateFrame("Frame", nil, frame)
	ui.rateTip:SetWidth(100)
	ui.rateTip:SetHeight(14)
	ui.rateTip:SetPoint("LEFT", ui.rate, "LEFT", 0, 0)
	Tip(ui.rateTip, function() return { "Collection rate", "What you picked up this run, divided by the run's clock (paused time not counted). /cui rate sec or min switches the unit." } end)
end

-- --- Refresh -------------------------------------------------------------------------------------

local function ClassToken()
	if UnitClass then
		local _, token = UnitClass("player")
		return token
	end
end

local function PaintClassIcon()
	local token = ClassToken()
	if token and type(_G.AZS_SetClassIcon) == "function" then
		ui.port:SetTexCoord(0, 1, 0, 1)
		_G.AZS_SetClassIcon(ui.port, token)
	elseif SetPortraitTexture then
		SetPortraitTexture(ui.port, "player")
	end
	ui.token = token
end

local function ClassColor()
	local token = ui.token
	local c = token and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[token]
	if c then return c.r, c.g, c.b end
	return 0.9, 0.75, 0.15
end

local function PaintBuffs()
	local list = CollectBuffs()
	local n = math.min(table.getn(list), MAX_BUFFS)
	for i = 1, math.max(n, table.getn(buffIcons)) do
		local b = list[i]
		local f = buffIcons[i]
		if b and i <= MAX_BUFFS then
			if not f then
				f = IconButton(BUFF)
				f:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * (BUFF + BUFF_GAP), 0)
				f.count = Text(f, 11, "RIGHT")
				f.count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 1)
				f.time = Text(f, 10, "CENTER")
				f.time:SetPoint("TOP", f, "TOP", 0, -2)
				buffIcons[i] = f
				Tip(f, function(self) return { self.buffName or "" } end)
			end
			f.buffName = b.name
			f.icon:SetTexture(b.icon or ICON_UNKNOWN)
			f.count:SetText(b.count > 1 and tostring(b.count) or "")
			f.count:SetTextColor(1, 1, 1)
			if b.left then
				f.time:SetText(TimeText(b.left))
				f.time:SetTextColor(b.left < 5 and 1 or 0.9, b.left < 5 and 0.4 or 0.9, b.left < 5 and 0.4 or 0.9)
			else
				f.time:SetText("")
			end
			f:Show()
		elseif f then
			f:Hide()
		end
	end
	last.buffs = n
end

local function PaintPlayer()
	local hp, hpm, sh = Health()
	local r, g, b = ClassColor()
	ui.name:SetText(UnitName and UnitName("player") or "")
	if hp then
		local frac = hpm > 0 and math.max(0, math.min(1, hp / hpm)) or 0
		ui.bar:SetWidth(math.max(1, BAR_W * frac))
		ui.bar:SetTexCoord(0, math.max(frac, 0.001), 0, 1)
		ui.bar:SetVertexColor(r, g, b)
		local text = string.format("%d | %d%%", math.floor(hp + 0.5), math.floor(frac * 100 + 0.5))
		if sh and sh > 0 then
			text = text .. string.format("  +%s", Short(sh))
			ui.shield:SetWidth(math.max(1, BAR_W * math.min(1, sh / hpm)))
			ui.shield:Show()
		else
			ui.shield:Hide()
		end
		ui.hp:SetText(text)
	else
		ui.bar:SetWidth(1)
		ui.shield:Hide()
		ui.hp:SetText("")
	end
	ui.name:SetTextColor(1, 1, 1)
	ui.hp:SetTextColor(1, 1, 1)

	local lvl, xp, xpn = Experience()
	if lvl and xpn and xpn > 0 then
		local frac = math.max(0, math.min(1, xp / xpn))
		ui.xp:SetWidth(math.max(1, BAR_W * frac))
		ui.xp:SetTexCoord(0, math.max(frac, 0.001), 0, 1)
		ui.xp:Show()
		ui.xpText:SetText(string.format("Lv %d  %d%%", lvl, math.floor(frac * 100 + 0.5)))
	elseif lvl then
		ui.xp:SetWidth(1)
		ui.xp:Hide()
		ui.xpText:SetText("Lv " .. tostring(lvl))
	else
		ui.xp:SetWidth(1)
		ui.xp:Hide()
		ui.xpText:SetText("")
	end
end

local function PaintDash()
	if not ui.dash then return end
	local d = DashState()
	if not d then
		ui.dash:Hide()
		return
	end
	ui.dash:Show()
	ui.dash.icon:SetTexture(DashIcon(d))
	local riding = Num(d.rd) > 0
	local left = DashRemaining(d)
	local empty = Num(d.n) <= 0
	local waiting = left > 0
	if ui.dash.icon.SetDesaturated then
		ui.dash.icon:SetDesaturated(waiting or empty)
	end
	local shade = empty and 0.35 or (waiting and 0.55 or 1)
	ui.dash.icon:SetVertexColor(shade, shade, shade)
	local rr, rg, rb = 0.15, 0.15, 0.15
	if riding then rr, rg, rb = 1, 0.82, 0.3
	elseif Num(d.lg) == 1 then rr, rg, rb = 1, 0.5, 0 end
	for _, side in ipairs({ "t", "b", "l", "r" }) do
		ui.dash.rim[side]:SetVertexColor(rr, rg, rb, 1)
	end
	if waiting then
		ui.dash.time:SetText(string.format("%d", math.ceil(left)))
		if type(_G.CooldownFrame_Set) == "function" then
			_G.CooldownFrame_Set(ui.dash.cd, Num(d.at), Num(d.cd), 1)
		elseif ui.dash.cd.SetCooldown then
			ui.dash.cd:SetCooldown(Num(d.at), Num(d.cd))
		end
		if ui.dash.cd.Show then ui.dash.cd:Show() end
	else
		ui.dash.time:SetText("")
		if type(_G.CooldownFrame_Set) == "function" then
			_G.CooldownFrame_Set(ui.dash.cd, 0, 0, 0)
		elseif ui.dash.cd.SetCooldown then
			ui.dash.cd:SetCooldown(0, 0)
		end
		if ui.dash.cd.Hide then ui.dash.cd:Hide() end
	end
	local m = Num(d.m)
	if m > 0 then
		ui.dash.count:SetText(tostring(Num(d.n)))
	else
		ui.dash.count:SetText("")
	end
end

local function PaintStats()
	local s = Stats()
	for i, def in ipairs(STAT_DEFS) do
		local v = s and Pct(s[def.key], def.sign) or "-"
		ui.stats[i].text:SetText("|cff9a9a9a" .. def.label .. "|r |cff" .. def.col .. v .. "|r")
	end
end

local function PaintCounters()
	local r = _G.AZS_RUN or {}
	SampleKpm()
	local text = Kills(r.kills)
	if db and db.killsRate then
		local run = KpmRates()
		if run then
			text = text .. "  ·  " .. KpmRound(run) .. "/min"
		end
	end
	ui.kills:SetText(text)
	ui.kills:SetTextColor(1, 0.35, 0.3)

	local gold, price = Num(r.gold), Num(r.cache)
	ui.gold:SetText(Short(gold) .. " / " .. Short(price))
	if gold >= price then
		ui.gold:SetTextColor(1, 0.82, 0.2)
		ui.coin:SetVertexColor(1, 1, 1)
	else
		ui.gold:SetTextColor(0.6, 0.6, 0.6)
		ui.coin:SetVertexColor(0.55, 0.55, 0.55)
	end

	local earned = r.gt
	if earned == nil then earned = r.ge end
	ui.earned:SetText(Short(earned) .. " |cff808080earned|r")
	ui.earned:SetTextColor(1, 0.82, 0.2)

	local name, icon, rgb, n = EventCoin()
	if name then
		ui.evName = name
		ui.evIcon:SetTexture(icon)
		ui.evIcon:Show()
		ui.ev:SetText(Short(n))
		ui.ev:SetTextColor(rgb[1], rgb[2], rgb[3])
		ui.evTip:Show()
		local rate = Rate(n, db.rateUnit)
		ui.rate:SetText(rate and ("  ·  " .. rate) or "  ·  -")
		ui.rate:SetTextColor(rgb[1], rgb[2], rgb[3])
		ui.rate:Show()
		ui.rateTip:Show()
	else
		ui.evName = nil
		ui.evIcon:Hide()
		ui.ev:SetText("")
		ui.evTip:Hide()
		ui.rate:SetText("")
		ui.rate:Hide()
		ui.rateTip:Hide()
	end
end

local function Refresh()
	if not frame then return end
	PaintPlayer()
	PaintDash()
	PaintBuffs()
	PaintStats()
	PaintCounters()
	Mark(ui, db.locked, "main block", "/cui lock")
end

local function Place()
	frame:ClearAllPoints()
	frame:SetPoint(db.point, UIParent, db.relPoint, db.x, db.y)
	frame:SetScale(db.scale)
end

-- --- Putting away the game's own pieces this add-on replaces --------------------------------------
-- Two ways, both fully reversible and saved per part in ASR_CompactUIDB.hide:
--  * the game's own switch, AZS_SetHudShown (AzerothSurvivorsAPI Hud.lua), for "build" (AZSSpellBar and the
--    worn-jewelry row AZSGearRow) and "tally" (the run bar's zone / level / kills / gold line, only used
--    when AzerothSurvivorsUI is not loaded). We remember in ASR_CompactUIDB.hudHid which ones WE put away,
--    and only give back those.
--  * for the rest there is no switch, so the frames are made fully transparent with SetAlpha(0):
--      orb      AzerothSurvivorsUnitFramePlayer.AdditionalPower (the level orb) and .Power (the crystal)
--               (Player.lua: self.AdditionalPower = mana, self.Power = power)
--      bar      .Health with .Health.Backdrop, .Castbar, .Overlay, .ThreatIndicator, and the bars the game
--               stretches over the health bar (shield, bell band: children anchored to .Health)
--      buffs    .Auras (Player.lua: self.Auras = auras)
--      actions  AzerothSurvivorsActionBar1, the bar UpdateSurvivorsSpells (ActionBars.lua) fills; a
--               SecureHandlerStateTemplate frame (Bar.lua), so it is ONLY made transparent: never
--               Hide()-en, re-parented, moved or have its mouse switched, in or out of a fight. Its
--               buttons keep working, so keybinds and casting are untouched.
--      gold     AzerothSurvivorsSurvivorsResources (SurvivorsResources.lua): gold, cache and the event
--               currency (snowballs) row beside the minimap.
--    Alpha is not a protected operation, so it is safe in combat. A game re-show cannot bring a part back
--    (alpha is independent of Show / Hide); if the game sets a part's alpha again we put it back to 0 at
--    once (a hook on SetAlpha for the plain frames) and on a 0.2 s check (for the secure bar). Giving a
--    part back restores the alpha it had. Mouse on the buff icons is switched off while they are put away
--    (outside combat only), so invisible icons show no tooltips.
local PARTS = { "orb", "bar", "actions", "buffs", "gold", "spells", "dash", "build", "tally" }
local API_PART = { build = true, tally = true }
local PART_ALIAS = {
	orb = "orb", level = "orb", exp = "orb", xp = "orb",
	bar = "bar", health = "bar", hp = "bar",
	actions = "actions", action = "actions", actionbar = "actions",
	buffs = "buffs", buff = "buffs", auras = "buffs",
	gold = "gold", resources = "gold", snowballs = "gold",
	spells = "spells", spell = "spells", spellbar = "spells", stock = "spells",
	dash = "dash", steed = "dash", horse = "dash",
	build = "build", gear = "build",
	tally = "tally",
}
local PART_TEXT = {
	orb = "level orb (experience orb)",
	bar = "health / experience bar",
	actions = "spell action bar (keybinds still work)",
	buffs = "buff row",
	gold = "gold / cache / snowball row by the minimap",
	spells = "game's spell bar (AZSSpellBar) and the base action buttons (bottom left)",
	dash = "Divine Steed / dash button (AZSDashButton; Shift still works)",
	build = "game's spell bar and jewelry row (AZSSpellBar / AZSGearRow)",
	tally = "game's run line: zone, level, kills, gold",
}

local function HaveHudApi()
	return type(_G.AZS_SetHudShown) == "function" and type(_G.AZS_IsHudShown) == "function"
end

local touched = {}   -- part -> { [region] = true }: what we made transparent
for _, part in ipairs(PARTS) do touched[part] = {} end
local origAlpha = setmetatable({}, { __mode = "k" })
local want = setmetatable({}, { __mode = "k" })     -- region -> true while we keep it transparent
local hooked = setmetatable({}, { __mode = "k" })
local origMouse = {}                                 -- buff icon -> its mouse setting
local inGuard = false
local lastErr

local function OnAlpha(self, a)
	if inGuard or not want[self] then return end
	if type(a) == "number" and a > 0.001 then
		origAlpha[self] = a           -- what the game wanted, for giving the part back
		inGuard = true
		self:SetAlpha(0)
		inGuard = false
	end
end

local function Conceal(part, r)
	if type(r) ~= "table" or type(r.SetAlpha) ~= "function" or type(r.GetAlpha) ~= "function" then return end
	touched[part][r] = true
	want[r] = true
	-- the secure bar is only polled: nothing of ours is written onto it
	if not hooked[r] and type(_G.hooksecurefunc) == "function" then
		hooked[r] = true
		pcall(_G.hooksecurefunc, r, "SetAlpha", OnAlpha)
	end
	local a = r:GetAlpha()
	if type(a) ~= "number" then a = 1 end
	if a > 0.001 then
		origAlpha[r] = a
		r:SetAlpha(0)
	end
end

local function Reveal(part)
	for r in pairs(touched[part]) do
		want[r] = nil
		local a = origAlpha[r]
		origAlpha[r] = nil
		r:SetAlpha(a or 1)
	end
	touched[part] = {}
	if part == "buffs" and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
		for icon, was in pairs(origMouse) do
			if icon.EnableMouse then icon:EnableMouse(was) end
			origMouse[icon] = nil
		end
	end
end

local function GamePlayerFrame()
	return _G.AzerothSurvivorsUnitFramePlayer
end

local function AnchoredTo(child, target)
	if not child.GetPoint then return false end
	local _, rel = child:GetPoint(1)
	return rel == target
end


-- The original ability bar's cooldown swipe is a Cooldown frame (a model on 3.3.5). A model does
-- not inherit its parent's alpha, so making AzerothSurvivorsActionBar1 and its buttons transparent
-- leaves the swipe drawn: translucent rounded squares at the bottom left, where that bar sits
-- (BOTTOMLEFT). AzerothSurvivorsUI skins the swipe with the circular mask
-- "actionbutton-mask-circular" and, on every SetCooldown, sets the cooldown's own alpha to 0.75,
-- which is the yellow/olive see-through look. Charge cooldowns (LAB10ChargeCooldownN) are the same
-- kind of frame. Alpha 0 on those children, plus the SetAlpha hook in Conceal, keeps them
-- transparent when the game puts 0.75 back. Never Hide() the secure buttons. Our own dash
-- cooldown (ASR_CompactUIDashCooldown) is not a child of those buttons, so it is left alone.
-- OverlayFrame is the unnamed child that holds the gold spell-activation glow and the icon border;
-- it is a normal frame and usually follows the button's alpha, but it is included so a glow that
-- does not cannot stay visible.
local function AddButtonCooldownOverlays(add, button, name)
	if type(name) == "string" and name ~= "" then
		add(_G[name .. "Cooldown"])
	end
	if type(button) ~= "table" then return end
	add(button.cooldown)
	add(button.Cooldown)
	add(button.chargeCooldown)
	add(button.OverlayFrame)
	if type(button.GetChildren) == "function" then
		for _, c in ipairs({ button:GetChildren() }) do
			add(c)
		end
	end
	for i = 1, 40 do
		local c = _G["LAB10ChargeCooldown" .. i]
		if c and type(c.GetParent) == "function" and c:GetParent() == button then
			add(c)
		end
	end
end

-- the regions that make up one part (looked up on every check: the game builds them late)
local RESOLVE = {
	orb = function(add)
		local p = GamePlayerFrame()
		if p then add(p.AdditionalPower); add(p.Power) end
	end,
	bar = function(add)
		local p = GamePlayerFrame()
		if not p then return end
		local h = p.Health
		add(h)
		if h then add(h.Backdrop) end
		add(p.Castbar); add(p.Overlay); add(p.ThreatIndicator)
		if h and p.GetChildren then
			for _, c in ipairs({ p:GetChildren() }) do
				if c ~= h and c ~= p.AdditionalPower and c ~= p.Power and c ~= p.Auras and AnchoredTo(c, h) then add(c) end
			end
		end
	end,
	buffs = function(add)
		-- 1.0.5 only made the container transparent; on this client an aura button can still
		-- draw if it does not inherit that alpha, and the interface pack also has a separate
		-- buff header. Cover the container, each of its buttons, and the stock / header frames.
		local p = GamePlayerFrame()
		if p and p.Auras then
			add(p.Auras)
			if p.Auras.GetChildren then
				for _, c in ipairs({ p.Auras:GetChildren() }) do add(c) end
			end
			local prefix = (p.Auras.GetDebugName and p.Auras:GetDebugName()) or (p.Auras.GetName and p.Auras:GetName())
			if prefix and prefix ~= "" then
				for i = 1, 32 do add(_G[prefix .. "Button" .. i]) end
			end
		end
		for _, name in ipairs({
			"AzerothSurvivorsBuffHeaderFrame", "AzerothSurvivorsBuffHeader",
			"AzerothSurvivorsBuffHeaderProxyButton", "AzerothSurvivorsBuffHeaderConsolidation",
			"BuffFrame", "TemporaryEnchantFrame", "ConsolidatedBuffs",
			"TempEnchant1", "TempEnchant2", "TempEnchant3",
		}) do
			add(_G[name])
		end
		for i = 1, 32 do
			add(_G["BuffButton" .. i])
			add(_G["BuffFrameButton" .. i])
		end
	end,
	actions = function(add)
		add(_G.AzerothSurvivorsActionBar1)
		for i = 1, 12 do
			local b = _G["AzerothSurvivorsActionBar1Button" .. i]
			add(b)
			AddButtonCooldownOverlays(add, b, "AzerothSurvivorsActionBar1Button" .. i)
		end
	end,
	gold = function(add) add(_G.AzerothSurvivorsSurvivorsResources) end,
	-- The game's own spell bar (Spells.lua: AZSSpellBar) and the stock action buttons
	-- (ActionButton1-12 on the bottom bar, plus the other bottom bars). AZSSpellBar's
	-- default place is the bottom of the screen; the stock buttons sit at the bottom left.
	-- Settings.lua can SetAlpha(1) on AZSSpellBar whenever settings apply, so we hook SetAlpha
	-- rather than only Hide() it through the game's HUD switch (the "build" part).
	spells = function(add)
		add(_G.AZSSpellBar)
		for _, name in ipairs({ "BonusActionBarFrame", "MultiBarBottomLeft", "MultiBarBottomRight", "ShapeshiftBarFrame", "StanceBarFrame" }) do
			add(_G[name])
		end
		for i = 1, 12 do
			local ab = _G["ActionButton" .. i]
			add(ab)
			AddButtonCooldownOverlays(add, ab, "ActionButton" .. i)
			add(_G["BonusActionButton" .. i])
			add(_G["MultiBarBottomLeftButton" .. i])
			add(_G["MultiBarBottomRightButton" .. i])
		end
		for i = 1, 10 do
			add(_G["ShapeshiftButton" .. i])
			add(_G["StanceButton" .. i])
		end
	end,
	-- The game's Divine Steed / dash button (Dash.lua: AZSDashButton). Not a secure
	-- action button: Shift is watched separately, and the click calls AZS_Dash().
	-- Alpha only, never Hide() or re-parent, so the keybind and Shift keep working.
	dash = function(add) add(_G.AZSDashButton) end,
}

local function Count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function HideBuffMouse(auras)
	if _G.InCombatLockdown and _G.InCombatLockdown() then return end
	if not auras.GetChildren then return end
	for _, c in ipairs({ auras:GetChildren() }) do
		if c.EnableMouse and origMouse[c] == nil then
			origMouse[c] = (c.IsMouseEnabled and c:IsMouseEnabled()) and true or false
			c:EnableMouse(false)
		end
	end
end

-- the game's own switch for "build" and "tally"
local function ApplyApiParts()
	if not HaveHudApi() then return end
	for part in pairs(API_PART) do
		local shown = _G.AZS_IsHudShown(part)
		if db.hide[part] then
			-- shown == false and ours: already done. shown == false and not ours: somebody else put it
			-- away, so leave it alone and never give it back.
			if shown ~= false then
				_G.AZS_SetHudShown(part, false)
				db.hudHid[part] = true
			end
		elseif db.hudHid[part] then
			_G.AZS_SetHudShown(part, true)
			db.hudHid[part] = nil
		end
	end
end

local function CheckFrames()
	for _, part in ipairs(PARTS) do
		if not API_PART[part] then
			if db.hide[part] then
				RESOLVE[part](function(r) if r then Conceal(part, r) end end)
				if part == "buffs" then
					local p = GamePlayerFrame()
					if p and p.Auras then HideBuffMouse(p.Auras) end
				end
			elseif next(touched[part]) or (part == "buffs" and next(origMouse)) then
				Reveal(part)
			end
		end
	end
end

local function ApplyOldUi()
	if not db then return end
	ApplyApiParts()
	local ok, err = pcall(CheckFrames)
	lastErr = (not ok) and tostring(err) or nil
end

local function PartFound(part)
	if API_PART[part] then return HaveHudApi() end
	local n = 0
	RESOLVE[part](function(r) if r then n = n + 1 end end)
	return n > 0, n
end

local function PartLine(part)
	local state = db.hide[part] and "put away" or "shown"
	local found, n = PartFound(part)
	local extra
	if API_PART[part] then
		extra = found and ("game switch: " .. tostring(_G.AZS_IsHudShown(part))) or "game switch NOT FOUND"
	else
		extra = found and (n .. " frame(s) found, " .. Count(touched[part]) .. " transparent") or "frame not found (not built yet, or not in this version)"
	end
	return string.format("  %-8s %-9s %s  [%s]", part, state, PART_TEXT[part], extra)
end


-- --- Jewelry / trinkets (its own frame) ----------------------------------------------------------

local tframe, tIcons, tui = nil, {}, {}
local SLOT_LABEL = { ring = "Ring", trinket = "Trinket", amulet = "Amulet" }
local RARITY_RGB = {
	[0] = { 1, 1, 1 },
	[1] = { 30 / 255, 1, 0 },
	[2] = { 0, 112 / 255, 221 / 255 },
	[3] = { 163 / 255, 53 / 255, 238 / 255 },
	[4] = { 1, 128 / 255, 0 },
}

local function Copy(src)
	local t = {}
	for k, v in pairs(src) do t[k] = v end
	return t
end

local function EnsureTrinkets()
	if type(db.trinkets) ~= "table" then db.trinkets = {} end
	for k, v in pairs(TRINKET_DEFAULTS) do
		if db.trinkets[k] == nil then db.trinkets[k] = v end
	end
	if db.trinkets.orientation ~= "vertical" then db.trinkets.orientation = "horizontal" end
	if type(db.trinkets.scale) ~= "number" or db.trinkets.scale < 0.5 or db.trinkets.scale > 2 then
		db.trinkets.scale = 1
	end
end

local function GearList()
	local g = _G.AZS_GEAR
	if type(g) ~= "table" then return {} end
	return g
end

local function GearIcon(g)
	local icon = g and g.icon
	if not icon or icon == "" then return ICON_UNKNOWN end
	if string.find(icon, "\\", 1, true) then return icon end
	return "Interface\\Icons\\" .. icon
end

local function RarityRgb(rarity)
	local n = tonumber(rarity)
	local gen = _G.AZS_GEN
	local rgb = gen and gen.rarityRgb and n and gen.rarityRgb[n]
	if rgb then return rgb[1], rgb[2], rgb[3] end
	local f = n and RARITY_RGB[n]
	if f then return f[1], f[2], f[3] end
	return 0.75, 0.75, 0.75
end

local function RarityHex(rarity)
	local n = tonumber(rarity)
	local gen = _G.AZS_GEN
	local c = gen and gen.rarityColor and n and gen.rarityColor[n]
	if c then return c end
	return "ffffffff"
end

local function PlaceTrinkets()
	if not tframe then return end
	local t = db.trinkets
	tframe:ClearAllPoints()
	tframe:SetPoint(t.point, UIParent, t.relPoint, t.x, t.y)
	tframe:SetScale(t.scale)
end

-- Vertical jewelry keeps its top edge fixed so extra icons grow downward
-- instead of lifting the first icon (a BOTTOM anchor would grow the block up).
local function JewelryTopPoint(point)
	if not point then return "TOP" end
	if string.find(point, "TOP", 1, true) then return point end
	if point == "BOTTOMLEFT" or point == "LEFT" then return "TOPLEFT" end
	if point == "BOTTOMRIGHT" or point == "RIGHT" then return "TOPRIGHT" end
	return "TOP"
end

local function EnsureJewelryTopAnchor()
	if not tframe or not db or not db.trinkets then return end
	if db.trinkets.orientation == "horizontal" then return end
	local point, rel, relPoint, x, y = tframe:GetPoint(1)
	if not point then
		point, rel, relPoint, x, y = db.trinkets.point, UIParent, db.trinkets.relPoint, db.trinkets.x, db.trinkets.y
	end
	if not point or string.find(point, "TOP", 1, true) then return end
	local h = 0
	if tframe.GetHeight then h = Num(tframe:GetHeight()) end
	if point == "CENTER" or point == "LEFT" or point == "RIGHT" then
		y = Num(y) + h / 2
	else
		y = Num(y) + h
	end
	local newPoint = JewelryTopPoint(point)
	rel = rel or UIParent
	relPoint = relPoint or point
	tframe:ClearAllPoints()
	tframe:SetPoint(newPoint, rel, relPoint, Num(x), y)
	db.trinkets.point, db.trinkets.relPoint, db.trinkets.x, db.trinkets.y = newPoint, relPoint, Num(x), y
end

local function SaveTrinkets()
	local point, _, relPoint, x, y = tframe:GetPoint(1)
	if point then
		db.trinkets.point, db.trinkets.relPoint, db.trinkets.x, db.trinkets.y = point, relPoint or point, x or 0, y or 0
	end
end

local function TrinketTip(self)
	local g = self.gear
	if not g then
		return { "No jewelry worn", "This block is the worn rings, trinkets and amulet." }
	end
	local lines = { string.format("|c%s%s|r", RarityHex(g.rarity), tostring(g.name or g.bonus or "Jewelry")) }
	local kind = SLOT_LABEL[g.slot] or tostring(g.slot or "")
	if g.slot == "amulet" then
		kind = kind .. "  ·  rank " .. tostring(g.amount or 1)
	end
	if kind ~= "" then lines[table.getn(lines) + 1] = kind end
	local text = string.gsub(g.text or "", " · ", "\n")
	if text ~= "" then lines[table.getn(lines) + 1] = text end
	return lines
end

local function BuildTrinkets()
	tframe = CreateFrame("Frame", "ASR_CompactUITrinketsFrame", UIParent)
	tframe:SetWidth(TJ_PAD * 2 + TJ_SIZE)
	tframe:SetHeight(TJ_PAD * 2 + TJ_SIZE)
	tframe:SetFrameStrata("MEDIUM")
	tframe:SetClampedToScreen(true)
	tframe:SetMovable(true)
	tframe:EnableMouse(true)
	tframe:RegisterForDrag("LeftButton")
	tframe:SetScript("OnDragStart", function(self)
		if not db.trinkets.locked then
			self.moving = true
			self:StartMoving()
		end
	end)
	tframe:SetScript("OnDragStop", function(self)
		if self.moving then
			self.moving = nil
			self:StopMovingOrSizing()
			SaveTrinkets()
		end
	end)
	tframe:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and OpenMenu then OpenMenu(tframe) end
	end)

	tui.panel = Tex(tframe, "BACKGROUND", nil, nil, WHITE)
	tui.panel:SetAllPoints(tframe)
	tui.panel:SetVertexColor(0, 0, 0, 0)
	tui.edges = Edges(tframe)
	tui.hint = Text(tframe, 9, "LEFT")
	tui.hint:SetPoint("BOTTOMLEFT", tframe, "TOPLEFT", 0, 2)
	tui.hint:SetTextColor(1, 0.82, 0)
	tIcons = {}
end

local function MakeTrinketIcon(i)
	local f = CreateFrame("Frame", nil, tframe)
	f:SetWidth(TJ_SIZE)
	f:SetHeight(TJ_SIZE)
	-- Borderless: cropped icon only, no backdrop or rarity rim (rarity is in the tooltip).
	f.icon = Tex(f, "ARTWORK", TJ_SIZE, TJ_SIZE)
	f.icon:SetAllPoints(f)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.rank = Text(f, 11, "RIGHT")
	f.rank:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	Tip(f, TrinketTip, tframe)
	return f
end

local function RefreshTrinkets()
	if not tframe then return end
	local gear = GearList()
	local n = table.getn(gear)
	local horiz = db.trinkets.orientation ~= "vertical"
	if not horiz then
		EnsureJewelryTopAnchor()
	end
	local slots = math.max(n, 1)
	if horiz then
		tframe:SetWidth(TJ_PAD * 2 + slots * TJ_SIZE + (slots - 1) * TJ_GAP)
		tframe:SetHeight(TJ_PAD * 2 + TJ_SIZE)
	else
		tframe:SetWidth(TJ_PAD * 2 + TJ_SIZE)
		tframe:SetHeight(TJ_PAD * 2 + slots * TJ_SIZE + (slots - 1) * TJ_GAP)
	end
	for i = 1, math.max(slots, table.getn(tIcons)) do
		local f = tIcons[i]
		if i <= slots then
			if not f then
				f = MakeTrinketIcon(i)
				tIcons[i] = f
			end
			f:ClearAllPoints()
			if horiz then
				f:SetPoint("TOPLEFT", tframe, "TOPLEFT", TJ_PAD + (i - 1) * (TJ_SIZE + TJ_GAP), -TJ_PAD)
			else
				f:SetPoint("TOPLEFT", tframe, "TOPLEFT", TJ_PAD, -(TJ_PAD + (i - 1) * (TJ_SIZE + TJ_GAP)))
			end
			local g = gear[i]
			f.gear = g
			if g then
				f.icon:SetTexture(GearIcon(g))
				f.icon:SetVertexColor(1, 1, 1)
				f.rank:SetText(g.slot == "amulet" and tostring(g.amount or "") or "")
				f:Show()
			else
				f.icon:SetTexture(ICON_UNKNOWN)
				f.icon:SetVertexColor(0.35, 0.35, 0.35)
				f.rank:SetText("")
				f:Show()
			end
		elseif f then
			f.gear = nil
			f:Hide()
		end
	end
	Mark(tui, db.trinkets.locked, "jewelry", "/cui trinkets lock")
end

local function TrinketsVisible()
	if editing then return true end
	if not db.trinkets.shown then return false end
	if Phase() then
		return table.getn(GearList()) > 0 or not db.trinkets.locked
	end
	return not db.trinkets.locked
end


-- --- Spells (its own frame) ----------------------------------------------------------------------

local sframe, sIcons, sui = nil, {}, {}

local function EnsureSpells()
	if type(db.spells) ~= "table" then db.spells = {} end
	for k, v in pairs(SPELL_DEFAULTS) do
		if db.spells[k] == nil then db.spells[k] = v end
	end
	if db.spells.orientation ~= "vertical" then db.spells.orientation = "horizontal" end
	if type(db.spells.scale) ~= "number" or db.spells.scale < 0.5 or db.spells.scale > 2 then
		db.spells.scale = 1
	end
end

local function PlaceSpells()
	if not sframe then return end
	local t = db.spells
	sframe:ClearAllPoints()
	sframe:SetPoint(t.point, UIParent, t.relPoint, t.x, t.y)
	sframe:SetScale(t.scale)
end

local function SaveSpells()
	local point, _, relPoint, x, y = sframe:GetPoint(1)
	if point then
		db.spells.point, db.spells.relPoint, db.spells.x, db.spells.y = point, relPoint or point, x or 0, y or 0
	end
end

local function SpellTip(self)
	local s = self.spell
	if not s then
		return { "No spells known", "This block is the spells you have learned this run." }
	end
	local lines = { tostring(s.name or "Spell") }
	if s.rank and s.rank > 0 then
		lines[table.getn(lines) + 1] = "Rank " .. tostring(s.rank)
	end
	local tips = _G.AZS_SPELLTIPS
	local text = tips and s.key and tips[s.key]
	if text and text ~= "" then
		lines[table.getn(lines) + 1] = text
	end
	return lines
end

local function BuildSpells()
	sframe = CreateFrame("Frame", "ASR_CompactUISpellsFrame", UIParent)
	sframe:SetWidth(AB_PAD * 2 + AB)
	sframe:SetHeight(AB_PAD * 2 + AB)
	sframe:SetFrameStrata("MEDIUM")
	sframe:SetClampedToScreen(true)
	sframe:SetMovable(true)
	sframe:EnableMouse(true)
	sframe:RegisterForDrag("LeftButton")
	sframe:SetScript("OnDragStart", function(self)
		if not db.spells.locked then
			self.moving = true
			self:StartMoving()
		end
	end)
	sframe:SetScript("OnDragStop", function(self)
		if self.moving then
			self.moving = nil
			self:StopMovingOrSizing()
			SaveSpells()
		end
	end)
	sframe:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and OpenMenu then OpenMenu(sframe) end
	end)

	sui.panel = Tex(sframe, "BACKGROUND", nil, nil, WHITE)
	sui.panel:SetAllPoints(sframe)
	sui.panel:SetVertexColor(0, 0, 0, 0)
	sui.edges = Edges(sframe)
	sui.hint = Text(sframe, 9, "LEFT")
	sui.hint:SetPoint("BOTTOMLEFT", sframe, "TOPLEFT", 0, 2)
	sui.hint:SetTextColor(1, 0.82, 0)
	sIcons = {}
end

local function MakeSpellIcon(i)
	local f = CreateFrame("Frame", nil, sframe)
	f:SetWidth(AB)
	f:SetHeight(AB)
	f.icon = Tex(f, "ARTWORK", AB, AB)
	f.icon:SetAllPoints(f)
	f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.cd = Text(f, 13, "CENTER")
	f.cd:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.rank = Text(f, 10, "RIGHT")
	f.rank:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
	Tip(f, SpellTip, sframe)
	return f
end

local function RefreshSpells()
	if not sframe then return end
	local list = CollectSpells()
	local n = table.getn(list)
	local horiz = db.spells.orientation ~= "vertical"
	local slots = math.max(n, 1)
	if horiz then
		sframe:SetWidth(AB_PAD * 2 + slots * AB + (slots - 1) * AB_GAP)
		sframe:SetHeight(AB_PAD * 2 + AB)
	else
		sframe:SetWidth(AB_PAD * 2 + AB)
		sframe:SetHeight(AB_PAD * 2 + slots * AB + (slots - 1) * AB_GAP)
	end
	for i = 1, math.max(slots, table.getn(sIcons)) do
		local f = sIcons[i]
		if i <= slots then
			if not f then
				f = MakeSpellIcon(i)
				sIcons[i] = f
			end
			f:ClearAllPoints()
			if horiz then
				f:SetPoint("TOPLEFT", sframe, "TOPLEFT", AB_PAD + (i - 1) * (AB + AB_GAP), -AB_PAD)
			else
				f:SetPoint("TOPLEFT", sframe, "TOPLEFT", AB_PAD, -(AB_PAD + (i - 1) * (AB + AB_GAP)))
			end
			local s = list[i]
			f.spell = s
			if s then
				f.icon:SetTexture(s.icon or ICON_UNKNOWN)
				local waiting = s.left > 0
				local v = waiting and 0.4 or 1
				f.icon:SetVertexColor(v, v, v)
				f.cd:SetText(waiting and TimeText(s.left) or "")
				f.rank:SetText(s.rank > 0 and tostring(s.rank) or "")
				f:Show()
			else
				f.icon:SetTexture(ICON_UNKNOWN)
				f.icon:SetVertexColor(0.35, 0.35, 0.35)
				f.cd:SetText("")
				f.rank:SetText("")
				f:Show()
			end
		elseif f then
			f.spell = nil
			f:Hide()
		end
	end
	Mark(sui, db.spells.locked, "spells", "/cui spells lock")
	last.spells = n
end

local function SpellsVisible()
	if editing then return true end
	if not db.spells.shown then return false end
	if Phase() then
		return table.getn(CollectSpells()) > 0 or not db.spells.locked
	end
	return not db.spells.locked
end

-- --- Showing -------------------------------------------------------------------------------------

local function Visible()
	if editing then return true end
	if not db.shown then return false end
	if Phase() then return true end
	return not db.locked   -- out of a run it only shows while unlocked, so it can be placed
end

-- --- Ban highlight: duration >= cooldown on a level-up spell card --------------------------------
-- The tray is AZSCardsFrame, each card AZSCard1-4, each Ban button AZSCardNBanish (Cards.lua).
-- A spell card's `lines` are "u15:42:48" (letter, bonus, total before, total after). Letters from
-- AZS_GEN.cardLines: u = duration, c = cooldown. The official card hides the totals; we read them.
-- We never click Ban, never send a command, and never replace the tray's scripts (HookScript only
-- for the tooltip). Overlays have mouse disabled so the button and its keybind stay as they are.
local BAN_HL_N = 4
local banHl = { cache = {}, hooked = {}, glow = {}, tip = {}, kind = {} }

local function BanHlReset()
	banHl.cache = {}
end

local function BanHlParse(lines)
	local u, c
	if not lines or lines == "" then return nil, nil end
	for letter, bonus, before, after in string.gmatch(tostring(lines), "(%a)(%d+):(%d+):(%d+)") do
		local row = { bonus = Num(bonus), before = Num(before), after = Num(after) }
		if letter == "u" then
			u = row
		elseif letter == "c" then
			c = row
		end
	end
	return u, c
end

local function BanHlBuffDuration(key)
	local buffs = _G.AZS_PLAYER_BUFFS
	if type(buffs) ~= "table" or not key then return nil end
	for i = 1, table.getn(buffs) do
		local b = buffs[i]
		if b and b.key == key and Num(b.duration) > 0 then
			return Num(b.duration)
		end
	end
	return nil
end

local function BanHlSpellCdMax(key)
	local spells = _G.AZS_SPELLS
	if type(spells) ~= "table" or not key then return nil end
	for i = 1, table.getn(spells) do
		local s = spells[i]
		if s and s.key == key and Num(s.cdmax) > 0 then
			return Num(s.cdmax)
		end
	end
	return nil
end

local function BanHlSecs(v)
	if not v then return "?" end
	if math.abs(v - math.floor(v + 0.5)) < 0.05 then
		return tostring(math.floor(v + 0.5)) .. "s"
	end
	return string.format("%.1fs", v)
end

-- Current and after-this-card duration and cooldown for one offered spell card, or nils
-- where no real total exists. Cache remembers the last current totals seen for that key
-- so a damage card can still highlight if an earlier duration or cooldown card told them.
local function BanHlValues(card)
	if not card or not card.key then return nil end
	local u, c = BanHlParse(card.lines)
	local cache = banHl.cache[card.key] or {}
	local curDur, afterDur, curCd, afterCd
	if u then
		curDur, afterDur = u.before, u.after
	else
		curDur = cache.dur or BanHlBuffDuration(card.key)
		afterDur = curDur
	end
	if c then
		curCd, afterCd = c.before, c.after
	else
		curCd = cache.cd or BanHlSpellCdMax(card.key)
		afterCd = curCd
	end
	if curDur then cache.dur = curDur end
	if curCd then cache.cd = curCd end
	if cache.dur or cache.cd then banHl.cache[card.key] = cache end
	return curDur, curCd, afterDur, afterCd
end

local function BanHlKind(card)
	local curDur, curCd, afterDur, afterCd = BanHlValues(card)
	if curDur and curCd and curCd > 0 and curDur >= curCd then
		return "strong", curDur, curCd, afterDur, afterCd
	end
	if afterDur and afterCd and afterCd > 0 and afterDur >= afterCd then
		return "soft", curDur, curCd, afterDur, afterCd
	end
	return nil, curDur, curCd, afterDur, afterCd
end

local function BanHlTip(kind, curDur, curCd, afterDur, afterCd)
	if kind == "strong" then
		return "Duration " .. BanHlSecs(curDur) .. " ≥ cooldown " .. BanHlSecs(curCd) .. ", safe to ban"
	end
	if kind == "soft" then
		return "Taking this would make duration " .. BanHlSecs(afterDur) .. " ≥ cooldown " .. BanHlSecs(afterCd)
	end
	return nil
end

local function BanHlMake(i, ban)
	local glow = CreateFrame("Frame", "ASR_CompactUIBanHL" .. i, ban)
	glow:SetAllPoints(ban)
	if glow.SetFrameLevel and ban.GetFrameLevel then
		glow:SetFrameLevel(ban:GetFrameLevel() + 1)
	end
	if glow.EnableMouse then glow:EnableMouse(false) end
	glow.edges = {}
	local function Edge(w, h, p1, rp1, p2, rp2)
		local t = Tex(glow, "OVERLAY", w, h, WHITE)
		t:SetPoint(p1, glow, rp1, 0, 0)
		if p2 then t:SetPoint(p2, glow, rp2, 0, 0) end
		glow.edges[table.getn(glow.edges) + 1] = t
		return t
	end
	Edge(nil, 3, "TOPLEFT", "TOPLEFT", "TOPRIGHT", "TOPRIGHT")
	Edge(nil, 3, "BOTTOMLEFT", "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT")
	Edge(3, nil, "TOPLEFT", "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT")
	Edge(3, nil, "TOPRIGHT", "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT")
	glow:SetScript("OnUpdate", function(self, elapsed)
		self.t = (self.t or 0) + (elapsed or 0)
		local kind = banHl.kind[i]
		local pulse, r, g, b
		if kind == "strong" then
			pulse = 0.55 + 0.45 * (0.5 + 0.5 * math.sin(self.t * 5))
			r, g, b = 1, 0.85, 0.15
		else
			pulse = 0.30 + 0.25 * (0.5 + 0.5 * math.sin(self.t * 3))
			r, g, b = 0.45, 0.95, 0.35
		end
		for n = 1, table.getn(self.edges) do
			self.edges[n]:SetVertexColor(r, g, b, pulse)
		end
	end)
	glow:Hide()
	banHl.glow[i] = glow
	if ban.HookScript then
		ban:HookScript("OnEnter", function(self)
			-- official SetTrayButtonOff stores a reason string in .off; ignore those
			if type(self.off) == "string" then return end
			local text = banHl.tip[i] or (banHl.glow[i] and banHl.glow[i].tipText)
			if not text or not GameTooltip or not GameTooltip.SetText then return end
			if GameTooltip.SetOwner then GameTooltip:SetOwner(self, "ANCHOR_TOP") end
			GameTooltip:SetText(text, 1, 0.9, 0.3)
			if GameTooltip.Show then GameTooltip:Show() end
		end)
		ban:HookScript("OnLeave", function()
			-- the tray hides the tooltip itself when it had a reason; if we opened one, close it
			if not ban.off and GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
		end)
	end
	banHl.hooked[i] = true
	return glow
end

local function BanHlHide(i)
	banHl.kind[i] = nil
	banHl.tip[i] = nil
	local glow = banHl.glow[i]
	if glow then glow:Hide() end
end

local function RefreshBanHl()
	if not db or not db.banHighlight then
		for i = 1, BAN_HL_N do BanHlHide(i) end
		return
	end
	if not Phase() then
		BanHlReset()
	end
	local offer = _G.AZS_CARDS
	local cards = offer and offer.cards
	local spellHand = offer and offer.kind ~= "jewel"
	local canBan = spellHand and Num(offer.bn) > 0
	for i = 1, BAN_HL_N do
		local ban = _G["AZSCard" .. i .. "Banish"]
		local card = cards and cards[i]
		local kind, curDur, curCd, afterDur, afterCd
		if canBan and ban and (not ban.IsShown or ban:IsShown()) and card and not card.mode then
			kind, curDur, curCd, afterDur, afterCd = BanHlKind(card)
		end
		if not kind then
			BanHlHide(i)
		else
			if not banHl.hooked[i] and ban then
				BanHlMake(i, ban)
			elseif banHl.glow[i] and banHl.glow[i].GetParent and banHl.glow[i]:GetParent() ~= ban then
				-- the tray rebuilt the button; start a fresh overlay
				banHl.hooked[i] = nil
				BanHlMake(i, ban)
			end
			local glow = banHl.glow[i]
			if glow then
				banHl.kind[i] = kind
				banHl.tip[i] = BanHlTip(kind, curDur, curCd, afterDur, afterCd)
				glow.tipText = banHl.tip[i]
				if glow.SetParent then glow:SetParent(ban) end
				if glow.SetAllPoints then glow:SetAllPoints(ban) end
				glow:Show()
			end
		end
	end
end

local function WatchBanHl()
	if banHl.watching then return end
	banHl.watching = true
	if type(_G.AZS) == "table" and type(_G.AZS.On) == "function" then
		_G.AZS.On("AZSCARDS", function()
			RefreshBanHl()
		end)
		_G.AZS.On("AZSEND", function()
			BanHlReset()
			RefreshBanHl()
		end)
	end
	local tray = _G.AZSCardsFrame
	if tray and tray.HookScript then
		tray:HookScript("OnShow", function() RefreshBanHl() end)
		tray:HookScript("OnHide", function()
			for i = 1, BAN_HL_N do BanHlHide(i) end
		end)
	end
end

local acc, oldAcc = 0, 0
local function OnUpdate(_, elapsed)
	acc = acc + (elapsed or 0)
	if acc < 0.1 then return end
	oldAcc = oldAcc + acc
	acc = 0
	if oldAcc >= 0.2 then
		oldAcc = 0
		ApplyOldUi()
	end
	SampleKpm()
	WatchBanHl()
	RefreshBanHl()
	if Visible() then
		if not frame:IsShown() then frame:Show() end
		Refresh()
	elseif frame:IsShown() then
		frame:Hide()
	end
	if tframe then
		if TrinketsVisible() then
			if not tframe:IsShown() then tframe:Show() end
			RefreshTrinkets()
		elseif tframe:IsShown() then
			tframe:Hide()
		end
	end
	if sframe then
		if SpellsVisible() then
			if not sframe:IsShown() then sframe:Show() end
			RefreshSpells()
		elseif sframe:IsShown() then
			sframe:Hide()
		end
	end
end

-- --- Edit mode: /cuedit ------------------------------------------------------------------------
-- Unlocks the three blocks, outlines and labels them, and opens a small panel with a "Lock" box:
-- ticking it locks all three and closes edit mode. The panel is its own frame on UIParent.
local eframe, echeck, SyncEdit

local function AllLocked()
	return db.locked and db.trinkets.locked and db.spells.locked
end

local function SetAllLocked(v)
	db.locked, db.trinkets.locked, db.spells.locked = v, v, v
end

local function BuildEdit()
	eframe = CreateFrame("Frame", "ASR_CompactUIEditFrame", UIParent)
	eframe:SetWidth(250)
	eframe:SetHeight(104)
	eframe:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
	eframe:SetFrameStrata("DIALOG")
	eframe:SetClampedToScreen(true)
	eframe:SetMovable(true)
	eframe:EnableMouse(true)
	eframe:RegisterForDrag("LeftButton")
	eframe:SetScript("OnDragStart", function(self) self:StartMoving() end)
	eframe:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	eframe.bg = Tex(eframe, "BACKGROUND", nil, nil, WHITE)
	eframe.bg:SetAllPoints(eframe)
	eframe.bg:SetVertexColor(0, 0, 0, 0.85)
	eframe.edges = Edges(eframe)
	for i = 1, 4 do eframe.edges[i]:SetVertexColor(1, 0.82, 0, 0.9) end
	eframe.title = Text(eframe, 12, "LEFT")
	eframe.title:SetPoint("TOPLEFT", eframe, "TOPLEFT", 10, -8)
	eframe.title:SetTextColor(1, 0.82, 0)
	eframe.title:SetText("ASR Compact UI - edit")
	eframe.info = Text(eframe, 10, "LEFT")
	eframe.info:SetPoint("TOPLEFT", eframe, "TOPLEFT", 10, -28)
	eframe.info:SetWidth(230)
	eframe.info:SetTextColor(0.85, 0.85, 0.85)
	eframe.info:SetText("Drag any outlined block by itself.\nTick Lock when they are placed.")
	echeck = CreateFrame("CheckButton", "ASR_CompactUIEditLock", eframe, "UICheckButtonTemplate")
	echeck:SetWidth(26)
	echeck:SetHeight(26)
	echeck:SetPoint("BOTTOMLEFT", eframe, "BOTTOMLEFT", 8, 8)
	echeck.label = Text(eframe, 12, "LEFT")
	echeck.label:SetPoint("LEFT", echeck, "RIGHT", 2, 0)
	echeck.label:SetText("Lock")
	echeck:SetChecked(false)
	echeck:SetScript("OnClick", function(self)
		if self:GetChecked() then
			SetAllLocked(true)
			SyncEdit()
			Chat("All blocks locked. /cuedit to move them again.")
		else
			SetAllLocked(false)
			SyncEdit()
		end
	end)
	local close = CreateFrame("Button", "ASR_CompactUIEditClose", eframe, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", eframe, "TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() eframe:Hide() end)
	-- closing the panel (the X, Esc, /cuedit) ends edit mode; the lock state stays as it is
	eframe:SetScript("OnHide", function()
		if editing then
			editing = false
			SyncEdit()
		end
	end)
	eframe:Hide()
	if type(_G.UISpecialFrames) == "table" then table.insert(_G.UISpecialFrames, "ASR_CompactUIEditFrame") end
end

local function RefreshBlocks()
	if not frame then return end
	if Visible() then frame:Show() else frame:Hide() end
	Refresh()
	if tframe then
		if TrinketsVisible() then tframe:Show() else tframe:Hide() end
		RefreshTrinkets()
	end
	if sframe then
		if SpellsVisible() then sframe:Show() else sframe:Hide() end
		RefreshSpells()
	end
end

-- keep edit mode, the panel's box and the blocks in step after any change
SyncEdit = function()
	if editing and AllLocked() then
		-- locked by /cui lock (or the box): edit mode is over
		editing = false
		if eframe and eframe:IsShown() then eframe:Hide() end
	end
	if echeck then echeck:SetChecked(AllLocked() and true or false) end
	RefreshBlocks()
end

local function StartEdit()
	if not eframe then BuildEdit() end
	editing = true
	SetAllLocked(false)
	echeck:SetChecked(false)
	eframe:Show()
	SyncEdit()
end

local function StopEdit()
	if not editing then return end
	editing = false
	if eframe then eframe:Hide() end
	SyncEdit()
end


-- --- Per-block settings (right-click) ------------------------------------------------------------
-- A custom frame, not UIDropDownMenu (which can taint the action bar). Plain buttons and
-- checkboxes only, so the old action bar's keybinds and casting stay untouched.
-- Right-click works while a block is locked; only left-drag is blocked then.
local menu, menuCatcher, menuKind
local menuFilling

local function CloseMenu()
	if menu then menu:Hide() end
	if menuCatcher then menuCatcher:Hide() end
	menuKind = nil
end

local function BlockKind(owner)
	if owner == tframe then return "trinkets" end
	if owner == sframe then return "spells" end
	return "main"
end

local function KindTitle(kind)
	if kind == "trinkets" then return "Jewelry" end
	if kind == "spells" then return "Spells" end
	return "Main block"
end

local function KindDB(kind)
	if kind == "trinkets" then return db.trinkets, TRINKET_DEFAULTS end
	if kind == "spells" then return db.spells, SPELL_DEFAULTS end
	return db, DEFAULTS
end

local function PlaceKind(kind)
	if kind == "trinkets" then PlaceTrinkets()
	elseif kind == "spells" then PlaceSpells()
	else Place() end
end

local function Check(parent, name, label)
	local b = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	b:SetWidth(26)
	b:SetHeight(26)
	b.label = Text(parent, 11, "LEFT")
	b.label:SetPoint("LEFT", b, "RIGHT", 2, 0)
	b.label:SetTextColor(1, 1, 1)
	b.label:SetText(label or "")
	return b
end

local function TextBtn(parent, name, label, w)
	local b = CreateFrame("Button", name, parent)
	b:SetWidth(w or 80)
	b:SetHeight(20)
	b.bg = Tex(b, "BACKGROUND", nil, nil, WHITE)
	b.bg:SetAllPoints(b)
	b.bg:SetVertexColor(0.2, 0.2, 0.2, 0.95)
	b.text = Text(b, 11, "CENTER")
	b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.text:SetText(label)
	function b:SetLit(on)
		if on then
			self.bg:SetVertexColor(0.45, 0.32, 0.05, 1)
			self.text:SetTextColor(1, 0.82, 0)
		else
			self.bg:SetVertexColor(0.2, 0.2, 0.2, 0.95)
			self.text:SetTextColor(0.9, 0.9, 0.9)
		end
	end
	b:SetLit(false)
	return b
end

local function FillMenu()
	if not menu or not menuKind then return end
	menuFilling = true
	local d = KindDB(menuKind)
	menu.title:SetText(KindTitle(menuKind) .. "  -  settings")
	menu.lock:SetChecked(d.locked and true or false)
	menu.show:SetChecked(d.shown and true or false)
	local scale = tonumber(d.scale) or 1
	menu.slider:SetValue(scale)
	menu.scaleValue:SetText(string.format("%.2f", scale))
	local extra = (menuKind == "spells" or menuKind == "trinkets")
	if extra then
		menu.horiz:Show(); menu.vert:Show()
		menu.horiz:SetLit(d.orientation ~= "vertical")
		menu.vert:SetLit(d.orientation == "vertical")
	else
		menu.horiz:Hide(); menu.vert:Hide()
	end
	if menuKind == "main" then
		menu.rateMin:Show(); menu.rateSec:Show()
		menu.rateMin:SetLit(db.rateUnit ~= "sec")
		menu.rateSec:SetLit(db.rateUnit == "sec")
		menu.kpm:Show()
		menu.kpm:SetChecked(db.killsRate and true or false)
		menu.banhl:Show()
		menu.banhl:SetChecked(db.banHighlight and true or false)
		menu.hideLabel:Show()
		for _, part in ipairs(PARTS) do
			menu.hides[part]:Show()
			menu.hides[part]:SetChecked(db.hide[part] and true or false)
		end
		menu:SetHeight(392)
	else
		menu.rateMin:Hide(); menu.rateSec:Hide()
		menu.kpm:Hide()
		menu.banhl:Hide()
		menu.hideLabel:Hide()
		for _, part in ipairs(PARTS) do menu.hides[part]:Hide() end
		menu:SetHeight(168)
	end
	menuFilling = nil
end

local function BuildMenu()
	menuCatcher = CreateFrame("Button", "ASR_CompactUIMenuCatcher", UIParent)
	menuCatcher:SetAllPoints(UIParent)
	menuCatcher:SetFrameStrata("DIALOG")
	menuCatcher:SetFrameLevel(1)
	menuCatcher:EnableMouse(true)
	menuCatcher:SetScript("OnMouseDown", function() CloseMenu() end)
	menuCatcher:Hide()

	menu = CreateFrame("Frame", "ASR_CompactUIMenu", UIParent)
	menu:SetWidth(260)
	menu:SetHeight(168)
	menu:SetFrameStrata("DIALOG")
	menu:SetFrameLevel(20)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:SetMovable(true)
	menu:RegisterForDrag("LeftButton")
	menu:SetScript("OnDragStart", function(self) self:StartMoving() end)
	menu:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	menu.bg = Tex(menu, "BACKGROUND", nil, nil, WHITE)
	menu.bg:SetAllPoints(menu)
	menu.bg:SetVertexColor(0, 0, 0, 0.92)
	menu.edges = Edges(menu)
	for i = 1, 4 do menu.edges[i]:SetVertexColor(1, 0.82, 0, 0.9) end
	menu.title = Text(menu, 12, "LEFT")
	menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
	menu.title:SetTextColor(1, 0.82, 0)
	local close = CreateFrame("Button", "ASR_CompactUIMenuClose", menu, "UIPanelCloseButton")
	close:SetWidth(22)
	close:SetHeight(22)
	close:SetPoint("TOPRIGHT", menu, "TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() CloseMenu() end)
	menu:SetScript("OnHide", function()
		if menuCatcher then menuCatcher:Hide() end
		menuKind = nil
	end)

	menu.lock = Check(menu, "ASR_CompactUIMenuLock", "Lock")
	menu.lock:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -28)
	menu.lock:SetScript("OnClick", function(self)
		if menuFilling or not menuKind then return end
		KindDB(menuKind).locked = self:GetChecked() and true or false
		SyncEdit()
		FillMenu()
	end)

	menu.show = Check(menu, "ASR_CompactUIMenuShow", "Show")
	menu.show:SetPoint("TOPLEFT", menu, "TOPLEFT", 130, -28)
	menu.show:SetScript("OnClick", function(self)
		if menuFilling or not menuKind then return end
		KindDB(menuKind).shown = self:GetChecked() and true or false
		RefreshBlocks()
	end)

	menu.scaleLabel = Text(menu, 11, "LEFT")
	menu.scaleLabel:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -58)
	menu.scaleLabel:SetText("Scale")
	menu.scaleValue = Text(menu, 11, "RIGHT")
	menu.scaleValue:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -12, -58)
	local slider = CreateFrame("Slider", "ASR_CompactUIMenuScale", menu)
	slider:SetWidth(200)
	slider:SetHeight(16)
	slider:SetPoint("TOPLEFT", menu, "TOPLEFT", 30, -76)
	if slider.SetOrientation then slider:SetOrientation("HORIZONTAL") end
	if slider.SetMinMaxValues then slider:SetMinMaxValues(0.5, 2) end
	if slider.SetValueStep then slider:SetValueStep(0.05) end
	slider.bg = Tex(slider, "BACKGROUND", nil, nil, WHITE)
	slider.bg:SetAllPoints(slider)
	slider.bg:SetVertexColor(0.25, 0.25, 0.25, 1)
	if slider.SetThumbTexture then slider:SetThumbTexture(WHITE) end
	slider:SetScript("OnValueChanged", function(self, value)
		if menuFilling or not menuKind then return end
		value = tonumber(value) or 1
		value = math.floor(value * 20 + 0.5) / 20
		if value < 0.5 then value = 0.5 elseif value > 2 then value = 2 end
		KindDB(menuKind).scale = value
		PlaceKind(menuKind)
		menu.scaleValue:SetText(string.format("%.2f", value))
	end)
	menu.slider = slider

	local reset = TextBtn(menu, "ASR_CompactUIMenuReset", "Reset position", 140)
	reset:SetPoint("TOPLEFT", menu, "TOPLEFT", 60, -98)
	reset:SetScript("OnClick", function()
		if not menuKind then return end
		local d, defaults = KindDB(menuKind)
		d.point, d.relPoint, d.x, d.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
		PlaceKind(menuKind)
		Chat(KindTitle(menuKind) .. " is back at its default place.")
	end)

	menu.horiz = TextBtn(menu, "ASR_CompactUIMenuHoriz", "Horizontal", 110)
	menu.horiz:SetPoint("TOPLEFT", menu, "TOPLEFT", 16, -124)
	menu.vert = TextBtn(menu, "ASR_CompactUIMenuVert", "Vertical", 110)
	menu.vert:SetPoint("TOPLEFT", menu, "TOPLEFT", 134, -124)
	menu.horiz:SetScript("OnClick", function()
		if not menuKind then return end
		KindDB(menuKind).orientation = "horizontal"
		RefreshBlocks()
		FillMenu()
	end)
	menu.vert:SetScript("OnClick", function()
		if not menuKind then return end
		KindDB(menuKind).orientation = "vertical"
		RefreshBlocks()
		FillMenu()
	end)

	menu.rateMin = TextBtn(menu, "ASR_CompactUIMenuRateMin", "Rate: /min", 110)
	menu.rateMin:SetPoint("TOPLEFT", menu, "TOPLEFT", 16, -124)
	menu.rateSec = TextBtn(menu, "ASR_CompactUIMenuRateSec", "Rate: /sec", 110)
	menu.rateSec:SetPoint("TOPLEFT", menu, "TOPLEFT", 134, -124)
	menu.rateMin:SetScript("OnClick", function()
		db.rateUnit = "min"
		RefreshBlocks()
		FillMenu()
	end)
	menu.rateSec:SetScript("OnClick", function()
		db.rateUnit = "sec"
		RefreshBlocks()
		FillMenu()
	end)

	menu.kpm = Check(menu, "ASR_CompactUIMenuKpm", "Kills / min")
	menu.kpm:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -146)
	menu.kpm:SetScript("OnClick", function(self)
		if menuFilling then return end
		db.killsRate = self:GetChecked() and true or false
		RefreshBlocks()
	end)

	menu.banhl = Check(menu, "ASR_CompactUIMenuBanHl", "Highlight Ban (duration ≥ cooldown)")
	menu.banhl:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -168)
	menu.banhl:SetScript("OnClick", function(self)
		if menuFilling then return end
		db.banHighlight = self:GetChecked() and true or false
		RefreshBanHl()
	end)

	menu.hideLabel = Text(menu, 11, "LEFT")
	menu.hideLabel:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -192)
	menu.hideLabel:SetTextColor(1, 0.82, 0)
	menu.hideLabel:SetText("Hide the game's old pieces")
	menu.hides = {}
	for i, part in ipairs(PARTS) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local b = Check(menu, "ASR_CompactUIMenuHide_" .. part, part)
		b:SetPoint("TOPLEFT", menu, "TOPLEFT", 8 + col * 128, -210 - row * 22)
		b.part = part
		b:SetScript("OnClick", function(self)
			if menuFilling then return end
			db.hide[self.part] = self:GetChecked() and true or false
			ApplyOldUi()
		end)
		menu.hides[part] = b
	end

	if type(_G.UISpecialFrames) == "table" then
		table.insert(_G.UISpecialFrames, "ASR_CompactUIMenu")
	end
	menu:Hide()
end

OpenMenu = function(owner)
	if not db or not frame then return end
	if not menu then BuildMenu() end
	local kind = BlockKind(owner)
	if menu:IsShown() and menuKind == kind then
		CloseMenu()
		return
	end
	menuKind = kind
	FillMenu()
	menu:ClearAllPoints()
	local x, y = 0, 0
	if GetCursorPosition then x, y = GetCursorPosition() end
	local scale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
	if type(scale) ~= "number" or scale <= 0 then scale = 1 end
	menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x / scale) + 8, (y / scale) - 8)
	menuCatcher:Show()
	menu:Show()
end


-- --- Slash ---------------------------------------------------------------------------------------

local function Have(name)
	return _G[name] ~= nil
end

local function Status()
	Chat(string.format("v%s  shown=%s  locked=%s  scale=%.2f  rate=%s  edit mode=%s",
		VERSION, tostring(db.shown), tostring(db.locked), db.scale, db.rateUnit == "sec" and "per second" or "per minute",
		tostring(editing)))
	Chat("the game's own pieces (/cui default ...):")
	for _, part in ipairs(PARTS) do Chat(PartLine(part)) end
	if lastErr then Chat("hide check error: " .. lastErr) end
	Chat("game run: " .. tostring(Phase() or "not in a run") .. "  (visible " .. tostring(frame:IsShown()) .. ")")
	local names = { "AZS_RUN", "AZS_RUNSTATS", "AZS_SPELLS", "AZS_PLAYER_BUFFS", "AZS_EVENT", "AZS_EventCurrency", "AZS_GetRunTime",
		"AZS_GetPhase", "AZS_SetHudShown", "AZS_SetClassIcon" }
	local missing = {}
	for _, n in ipairs(names) do
		if not Have(n) then missing[table.getn(missing) + 1] = n end
	end
	Chat(table.getn(missing) == 0 and "game parts: all found" or ("game parts MISSING: " .. table.concat(missing, ", ")))
	local name = EventCoin()
	Chat("event currency: " .. (name or "none in this run"))
	Chat("snowball leaderboard: the game gives add-ons no leaderboard data in a run, so none is shown.")
	local t = db.trinkets
	Chat(string.format("jewelry: shown=%s  locked=%s  scale=%.2f  %s  %d worn  (visible %s)",
		tostring(t.shown), tostring(t.locked), t.scale, t.orientation, table.getn(GearList()),
		tostring(tframe and tframe:IsShown())))
	Chat(Have("AZS_GEAR") and "jewelry table: AZS_GEAR found" or "jewelry table: AZS_GEAR MISSING")
	Chat("jewelry procs / cooldowns: the game gives add-ons none (its jewelry row has no overlay, and AZS_GetTimers is the talents' clocks only).")
	local sp = db.spells
	Chat(string.format("spells: shown=%s  locked=%s  scale=%.2f  %s  %d known  (visible %s)",
		tostring(sp.shown), tostring(sp.locked), sp.scale, sp.orientation, table.getn(CollectSpells()),
		tostring(sframe and sframe:IsShown())))
	Chat(Have("AZS_SPELLS") and "spell table: AZS_SPELLS found" or "spell table: AZS_SPELLS MISSING")
end

local function Slash(msg)
	if not db or not frame then return end
	local cmd, arg = string.match(msg or "", "^%s*(%S*)%s*(.-)%s*$")
	cmd = string.lower(cmd or "")
	arg = string.lower(arg or "")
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
		db.trinkets = Copy(TRINKET_DEFAULTS)
		db.spells = Copy(SPELL_DEFAULTS)
		if editing then SetAllLocked(false) end
		Place()
		PlaceTrinkets()
		PlaceSpells()
		Chat("All three blocks are back under the character, locked, scale 1. (/cui default is not touched by reset.)")
	elseif cmd == "scale" then
		local s = tonumber(arg)
		if not s or s < 0.5 or s > 2 then
			Chat("Usage: /cui scale 0.5 to 2 (now " .. string.format("%.2f", db.scale) .. ").")
			return
		end
		db.scale = s
		Place()
	elseif cmd == "rate" then
		if arg == "sec" or arg == "s" then
			db.rateUnit = "sec"
		elseif arg == "min" or arg == "m" or arg == "" and db.rateUnit == "sec" then
			db.rateUnit = "min"
		elseif arg == "" then
			db.rateUnit = "sec"
		else
			Chat("Usage: /cui rate sec | min  (now per " .. (db.rateUnit == "sec" and "second" or "minute") .. ").")
			return
		end
		Chat("Collection rate is shown per " .. (db.rateUnit == "sec" and "second" or "minute") .. ".")
	elseif cmd == "banhl" or cmd == "banhighlight" then
		if arg == "on" or arg == "1" then
			db.banHighlight = true
		elseif arg == "off" or arg == "0" then
			db.banHighlight = false
		elseif arg == "" then
			db.banHighlight = not db.banHighlight
		else
			Chat("Usage: /cui banhl on | off  (now " .. (db.banHighlight and "on" or "off") .. ").")
			return
		end
		RefreshBanHl()
		Chat("Ban highlight is " .. (db.banHighlight and "on" or "off") .. ".")
	elseif cmd == "default" then
		local first, second = string.match(arg, "^(%S*)%s*(.-)%s*$")
		local part = PART_ALIAS[first or ""]
		if first == "hide" or first == "show" then
			for _, pt in ipairs(PARTS) do db.hide[pt] = (first == "hide") end
			ApplyOldUi()
			Chat(first == "hide" and "All the game's old pieces this add-on replaces are put away. /cui default show brings them back." or "All the game's old pieces are back.")
		elseif part and (second == "hide" or second == "show") then
			db.hide[part] = (second == "hide")
			ApplyOldUi()
			Chat(part .. " (" .. PART_TEXT[part] .. "): " .. (db.hide[part] and "put away." or "back."))
		elseif part and second == "" then
			db.hide[part] = not db.hide[part]
			ApplyOldUi()
			Chat(part .. " (" .. PART_TEXT[part] .. "): " .. (db.hide[part] and "put away." or "back."))
		elseif first == "" or first == "status" or first == "list" then
			Chat("The game's own pieces this add-on replaces (/cui default hide|show, or /cui default <part> hide|show):")
			for _, pt in ipairs(PARTS) do Chat(PartLine(pt)) end
			if lastErr then Chat("hide check error: " .. lastErr) end
		else
			Chat("Usage: /cui default hide | show   or   /cui default orb|bar|actions|buffs|gold|spells|dash|build|tally hide|show   (no argument lists them).")
		end
		return
	elseif cmd == "edit" then
		if arg == "off" or arg == "done" or arg == "close" then StopEdit() else StartEdit() end
		return
	elseif cmd == "trinkets" or cmd == "trinket" or cmd == "jewelry" or cmd == "jewels" then
		local sub, rest = string.match(arg, "^(%S*)%s*(.-)%s*$")
		sub = string.lower(sub or "")
		rest = string.lower(rest or "")
		if sub == "" or sub == "toggle" then
			db.trinkets.shown = not db.trinkets.shown
		elseif sub == "show" then
			db.trinkets.shown = true
		elseif sub == "hide" then
			db.trinkets.shown = false
		elseif sub == "lock" then
			db.trinkets.locked = true
		elseif sub == "unlock" then
			db.trinkets.locked = false
		elseif sub == "horizontal" or sub == "h" or sub == "horiz" then
			db.trinkets.orientation = "horizontal"
		elseif sub == "vertical" or sub == "v" or sub == "vert" then
			db.trinkets.orientation = "vertical"
		elseif sub == "reset" then
			db.trinkets = Copy(TRINKET_DEFAULTS)
			PlaceTrinkets()
			Chat("The jewelry block is back to the right of the main block, horizontal, locked, scale 1.")
		elseif sub == "scale" then
			local s = tonumber(rest)
			if not s or s < 0.5 or s > 2 then
				Chat("Usage: /cui trinkets scale 0.5 to 2 (now " .. string.format("%.2f", db.trinkets.scale) .. ").")
				return
			end
			db.trinkets.scale = s
			PlaceTrinkets()
		else
			Chat("/cui trinkets  show | hide | lock | unlock | horizontal | vertical | scale <0.5-2> | reset")
			return
		end
	elseif cmd == "spells" or cmd == "spell" or cmd == "abilities" or cmd == "ability" then
		local sub, rest = string.match(arg, "^(%S*)%s*(.-)%s*$")
		sub = string.lower(sub or "")
		rest = string.lower(rest or "")
		if sub == "" or sub == "toggle" then
			db.spells.shown = not db.spells.shown
		elseif sub == "show" then
			db.spells.shown = true
		elseif sub == "hide" then
			db.spells.shown = false
		elseif sub == "lock" then
			db.spells.locked = true
		elseif sub == "unlock" then
			db.spells.locked = false
		elseif sub == "horizontal" or sub == "h" or sub == "horiz" then
			db.spells.orientation = "horizontal"
		elseif sub == "vertical" or sub == "v" or sub == "vert" then
			db.spells.orientation = "vertical"
		elseif sub == "reset" then
			db.spells = Copy(SPELL_DEFAULTS)
			PlaceSpells()
			Chat("The spell block is back just above the main block, horizontal, locked, scale 1.")
		elseif sub == "scale" then
			local s = tonumber(rest)
			if not s or s < 0.5 or s > 2 then
				Chat("Usage: /cui spells scale 0.5 to 2 (now " .. string.format("%.2f", db.spells.scale) .. ").")
				return
			end
			db.spells.scale = s
			PlaceSpells()
		else
			Chat("/cui spells  show | hide | lock | unlock | horizontal | vertical | scale <0.5-2> | reset")
			return
		end
	elseif cmd == "status" then
		Status()
		return
	else
		Chat("/cui  toggle  |  show  |  hide  |  lock  |  unlock  |  scale <0.5-2>  |  rate sec|min  |  banhl on|off  |  default ...  |  edit  |  trinkets ...  |  spells ...  |  reset  |  status")
		Chat("Right-click a block for its settings. Short lock toggles: /cuijl (jewelry), /cuisl (spells).")
		return
	end
	SyncEdit()
end

SLASH_ASRCOMPACTUI1 = "/cui"
SLASH_ASRCOMPACTUI2 = "/compactui"
SlashCmdList["ASRCOMPACTUI"] = Slash
SLASH_ASRCOMPACTUIEDIT1 = "/cuedit"
SlashCmdList["ASRCOMPACTUIEDIT"] = function(msg)
	if not db or not frame then return end
	msg = string.lower(msg or "")
	if string.find(msg, "off", 1, true) or string.find(msg, "done", 1, true) or string.find(msg, "close", 1, true) then
		StopEdit()
	elseif editing and msg == "" then
		StopEdit()   -- /cuedit again closes it
	else
		StartEdit()
	end
end

-- Short lock toggles for the jewelry and spell blocks (/cui trinkets lock and /cui spells lock still work).
-- WoW slash commands are already case-insensitive; these are listed as /cuijl and /cuisl.
local function ToggleBlockLock(which)
	if not db then return end
	if which == "trinkets" then
		EnsureTrinkets()
		db.trinkets.locked = not db.trinkets.locked
		SyncEdit()
		Chat("jewelry " .. (db.trinkets.locked and "locked" or "unlocked"))
	else
		EnsureSpells()
		db.spells.locked = not db.spells.locked
		SyncEdit()
		Chat("spells " .. (db.spells.locked and "locked" or "unlocked"))
	end
end
SLASH_ASRCOMPACTUIJL1 = "/cuijl"
SlashCmdList["ASRCOMPACTUIJL"] = function() ToggleBlockLock("trinkets") end
SLASH_ASRCOMPACTUISL1 = "/cuisl"
SlashCmdList["ASRCOMPACTUISL"] = function() ToggleBlockLock("spells") end

-- --- Load ----------------------------------------------------------------------------------------

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:RegisterEvent("UNIT_PORTRAIT_UPDATE")
loader:RegisterEvent("PLAYER_REGEN_ENABLED")
loader:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" then
		if name ~= ADDON then return end
		self:UnregisterEvent("ADDON_LOADED")
		ASR_CompactUIDB = ASR_CompactUIDB or {}
		db = ASR_CompactUIDB
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then db[k] = v end
		end
		if type(db.scale) ~= "number" or db.scale < 0.5 or db.scale > 2 then db.scale = 1 end
		if db.rateUnit ~= "sec" then db.rateUnit = "min" end
		-- old-UI parts: a fresh install (or an update from before 1.0.4) puts away every part we replace
		if type(db.hide) ~= "table" then db.hide = {} end
		for _, part in ipairs(PARTS) do
			if db.hide[part] == nil then db.hide[part] = true end
		end
		if type(db.hudHid) ~= "table" then db.hudHid = {} end
		if db.weHid then db.hudHid.build, db.hudHid.tally = true, true end   -- 1.0.3 settings
		db.hideDefault, db.weHid = nil, nil
		EnsureTrinkets()
		EnsureSpells()
		Build()
		BuildTrinkets()
		BuildSpells()
		Place()
		PlaceTrinkets()
		PlaceSpells()
		PaintClassIcon()
		driver = CreateFrame("Frame")
		driver:SetScript("OnUpdate", OnUpdate)
		frame:Hide()
		tframe:Hide()
		sframe:Hide()
	elseif db and frame then
		if event == "PLAYER_ENTERING_WORLD" then
			PaintClassIcon()
			ApplyOldUi()
		elseif event == "PLAYER_REGEN_ENABLED" then
			ApplyOldUi()   -- what could not be changed in the fight (the buff icons' mouse)
		elseif event == "UNIT_PORTRAIT_UPDATE" and name == "player" then
			PaintClassIcon()
		end
	end
end)
