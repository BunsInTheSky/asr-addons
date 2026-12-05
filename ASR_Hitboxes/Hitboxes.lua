-- ASR Hitboxes 1.2.2 (Azeroth Survivors Reborn 0.8.6)
--
-- Draws a thin ring at each nearby enemy's hitbox (its body_radius, the radius the server
-- measures a hit or a swing to), a ring at the hero's own body_radius, and rings for the
-- hero's reach: the melee reach, plus any spell ranges added with /hitbox range add <spell>.
-- A mob ring turns green while its edge is within the melee reach, the same test the server
-- makes:
--     distance(hero, enemy centre) - body_radius <= reach
--
-- Only hostile enemies get a mob ring (pets, ghouls, totems, shop companions and other
-- friendlies are hidden unless /hitbox friendly on). Run pickups (XP orbs, gold, magnets,
-- runes and caches) and environmental objects (Northrend bonfires, the unhittable Outland
-- Fel Reaver, hub wave-ring pillars, Cataclysm vortices) never get a ring, even with
-- /hitbox friendly on. Attackable portals and real enemies still do. A pickup or bonfire
-- that sits within melee reach used to turn green because the in-reach colour is the same
-- test the server uses for a swing; that is not a friendly colour path. The hero's own
-- body is a thick gold ring plus a centre dot, drawn on a high-strata layer so it sits
-- on top of the other rings.
--
-- Player range rings are static (no rotation, no orbiting markers). /hitbox spin on draws
-- four small markers on the 4-piece Elemental Imbue orbit (0.784 yd, 1 s) as an optional aid;
-- it is off by default. The orbs range ring itself is always a plain static 8 yd ring around
-- the current melee target.
--
-- Display only. It reads the client's own positions (AZS_WorldUnits, AZS_UnitWorldPosition) and
-- projects them (AZS_ProjectWorldPoint); it casts nothing, moves nothing, binds no keys and sends
-- nothing to the server or to other players.
--
-- Cost: the enemy list is rebuilt a few times a second (default 8/s, /hitbox rate); every frame
-- only the tracked rings (default 40, /hitbox max) are re-projected, with no tables or strings
-- made per frame, and a ring's size/point/colour is only set when it moved or changed.

local ADDON = "ASR_Hitboxes";
local PREFIX = "|cff40d0ffASR Hitboxes|r: ";
local MEDIA = "Interface\\AddOns\\ASR_Hitboxes\\Media\\";
-- The ring's centre line in each texture, as a share of the quad's half-width.
local FRAC_SMALL = 0.90625;   -- ring64
local FRAC_THICK = 0.875;     -- ring64thick (the hero's body)
local FRAC_LARGE = 0.98828125; -- ring512
local SV_VERSION = 13;        -- 1.2.1: migrate the old 0.5 yd self default to 1.5 yd
local MELEE_REACH = 10.0;     -- every melee strike's `range` in 0.8.5 (Rockbiter, Stormstrike, Lava Lash)
-- The game only sets body_radius on an enemy, an elite or a boss. Left out it is
-- half of `size`; size left out is 1.0 for a model of ordinary build. A hero has no size or
-- body_radius field in game 0.8.5; the mutator `scale` is a "hero size multiplier", so
-- the engine collision radius is 0.5 yd. The 0.8.5 pickup radius is 10 yd (the same number
-- as melee reach, already drawn as the thin blue ring) and must not be used as the body
-- ring: it would sit on top of the reach ring. The visible default is therefore 1.5 yd:
-- three times the engine collision, still one sixth of the 10 yd reach, around a character
-- plus weapons. /hitbox self <yd> still overrides; /hitbox self reset returns to 1.5.
local PLAYER_BODY_RADIUS = 0.5;   -- engine collision (size/2)
local DEFAULT_SELF_RADIUS = 1.5;  -- visible default for the gold body ring

-- cata shaman Elemental Imbue 4-pc orbit.
-- Only used when /hitbox spin is on; range rings themselves never rotate.
local ORBIT_RADIUS = 0.784;
local ORBIT_SECS = 1.0;
local SPIN_MARKERS = 4;
local MAX_HARD = 100;
local MAX_RANGES = 6;

local DEFAULTS = {
	enabled = true,   -- everything
	mobs = true,      -- enemy hitbox rings
	range = true,     -- the hero's reach rings (melee reach + extras)
	self = true,      -- the hero's own body_radius ring
	selfYd = nil,     -- nil: DEFAULT_SELF_RADIUS; else a /hitbox self <yd> override
	friendly = false, -- when true, also draw rings on pets / companions / totems
	spin = false,     -- optional orbiting markers on the set's 0.784 yd path; default off
	reach = nil,      -- nil: MELEE_REACH; else yards
	max = 40,         -- enemy rings at most (the nearest)
	rate = 8,         -- enemy list refreshes a second
	alpha = 0.85,
	extra = {},       -- spell keys for extra hero rings, in order
	world = false,    -- experimental: hero rings as ground rings via AZS_EditorRing
};

local db;
local math_sqrt, math_abs, math_cos, math_sin, math_pi, GetTime, tonumber = math.sqrt, math.abs, math.cos, math.sin, math.pi, GetTime, tonumber;

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg);
end

local function Reach()
	return (db and tonumber(db.reach)) or MELEE_REACH;
end

local function SelfRadius()
	return (db and tonumber(db.selfYd)) or DEFAULT_SELF_RADIUS;
end

-- ─── projection ────────────────────────────────────────────────────────────────────────────────
-- AZS_ProjectWorldPoint(x, y, z) -> sx, sy (UIParent units from its bottom-left), depth,
-- perYard (UIParent units a yard spans at that depth), onScreen. Older builds only have
-- AZS_WorldToScreen(x, y, z) -> sx, sy; then a yard's size comes from a second projection.

local function ProjectXY(x, y, z)
	local P = AZS_ProjectWorldPoint;
	if P then
		local sx, sy = P(x, y, z);
		return sx, sy;
	end
	local W = AZS_WorldToScreen;
	if W then
		return W(x, y, z);
	end
	return nil;
end

-- sx, sy, perYard, onScreen
local function ProjectFull(x, y, z)
	local P = AZS_ProjectWorldPoint;
	if P then
		local sx, sy, _, perYard, on = P(x, y, z);
		if not sx then
			return nil;
		end
		return sx, sy, perYard or 0, on;
	end
	local W = AZS_WorldToScreen;
	if W then
		local sx, sy = W(x, y, z);
		if not sx then
			return nil;
		end
		local ax, ay = W(x + 1, y, z);
		local bx, by = W(x, y + 1, z);
		if not (ax and bx) then
			return nil;
		end
		-- the horizontal semi-axis of a 1 yd ground circle
		local j11, j12 = ax - sx, bx - sx;
		return sx, sy, math_sqrt(j11 * j11 + j12 * j12), true;
	end
	return nil;
end

local function HaveProjection()
	return (AZS_ProjectWorldPoint or AZS_WorldToScreen) and AZS_UnitWorldPosition and true or false;
end

-- ─── frames ────────────────────────────────────────────────────────────────────────────────────

local layer = CreateFrame("Frame", "ASR_HitboxesLayer", UIParent);
layer:SetAllPoints(UIParent);
layer:SetFrameStrata("BACKGROUND");
layer:SetFrameLevel(0);
layer:EnableMouse(false);

-- The hero's body ring and centre dot sit on a higher layer so they stay visible at the
-- character's feet, on top of the enemy and reach rings.
local selfLayer = CreateFrame("Frame", "ASR_HitboxesSelfLayer", UIParent);
selfLayer:SetAllPoints(UIParent);
selfLayer:SetFrameStrata("HIGH");
selfLayer:SetFrameLevel(100);
selfLayer:EnableMouse(false);

local function NewRing(large)
	local t = layer:CreateTexture(nil, "ARTWORK");
	t:SetTexture(MEDIA .. (large and "ring512" or "ring64"));
	t:SetBlendMode("BLEND");
	t:Hide();
	return t;
end

-- Enemy rings, a fixed pool grown on demand (never shrunk), and the state each one last showed.
local mobTex, mobX, mobY, mobW, mobH, mobC, mobShown = {}, {}, {}, {}, {}, {}, {};
-- The tracked enemies, rebuilt each refresh: guid, radius (yd), kind colour code.
local trGuid, trR, trKind, trD = {}, {}, {}, {};
local trCount = 0;
-- The nearest enemy whose edge is in melee reach, for the 4-piece orbs ring.
local targetX, targetY, targetZ;

local COLORS = {
	[1] = { 0.20, 1.00, 0.35 },  -- in melee reach
	[2] = { 0.92, 0.92, 0.92 },  -- normal
	[3] = { 1.00, 0.60, 0.15 },  -- elite
	[4] = { 1.00, 0.25, 0.25 },  -- boss / guardian
};
-- Gold: the hero's own body, distinct from the light-blue melee reach.
local SELF_COLOR = { 1.00, 0.82, 0.25 };
local SPIN_COLOR = { 1.00, 0.70, 0.20 };
local RANGE_COLORS = {
	{ 0.35, 0.85, 1.00 },  -- melee reach
	{ 1.00, 0.85, 0.30 },
	{ 0.75, 0.50, 1.00 },
	{ 0.40, 1.00, 0.80 },
	{ 1.00, 0.50, 0.70 },
	{ 0.70, 0.90, 0.40 },
	{ 1.00, 0.70, 0.45 },
};

local function HideMob(i)
	if mobShown[i] then
		mobTex[i]:Hide();
		mobShown[i] = false;
	end
end

local function HideAllMobs()
	for i = 1, #mobTex do
		HideMob(i);
	end
end

-- Hero rings: [i] = { tex, yd, base, key, area, center ("hero" | "target"), label, x, y, w, h, shown, world, frac }
local rings = {};

local function HideRing(r)
	if not r then
		return;
	end
	if r.shown then
		r.tex:Hide();
		r.shown = false;
	end
	if r.world and AZS_EditorRingClear then
		pcall(AZS_EditorRingClear, r.worldId);
		r.world = false;
	end
end

-- The hero's own body_radius: a thick gold ring plus a centre dot, on selfLayer.
local function NewSelfRing()
	local t = selfLayer:CreateTexture(nil, "ARTWORK");
	t:SetTexture(MEDIA .. "ring64thick");
	t:SetBlendMode("BLEND");
	t:Hide();
	return t;
end

local selfRing = {
	tex = NewSelfRing(),
	frac = FRAC_THICK,
	x = 0, y = 0, w = 0, h = 0, shown = false, world = false,
	worldId = "asr-hitbox-self",
	anchor = selfLayer,
	cr = SELF_COLOR[1], cg = SELF_COLOR[2], cb = SELF_COLOR[3],
};
selfRing.tex:SetVertexColor(SELF_COLOR[1], SELF_COLOR[2], SELF_COLOR[3], 0.95);

local selfDot = selfLayer:CreateTexture(nil, "OVERLAY");
selfDot:SetTexture(MEDIA .. "dot16");
selfDot:SetBlendMode("BLEND");
selfDot:SetVertexColor(SELF_COLOR[1], SELF_COLOR[2], SELF_COLOR[3], 0.95);
selfDot:Hide();
local selfDotX, selfDotY, selfDotW, selfDotShown = 0, 0, 0, false;

local function HideSelfDot()
	if selfDotShown then
		selfDot:Hide();
		selfDotShown = false;
	end
end

-- Optional /hitbox spin markers (four dots on the set's 0.784 yd / 1 s orbit). Off by default.
local spinTex, spinX, spinY, spinW, spinShown = {}, {}, {}, {}, {};
for i = 1, SPIN_MARKERS do
	local t = layer:CreateTexture(nil, "OVERLAY");
	t:SetTexture(MEDIA .. "dot16");
	t:SetBlendMode("BLEND");
	t:SetVertexColor(SPIN_COLOR[1], SPIN_COLOR[2], SPIN_COLOR[3], 0.85);
	t:Hide();
	spinTex[i], spinX[i], spinY[i], spinW[i], spinShown[i] = t, 0, 0, 0, false;
end

local function HideSpin()
	for i = 1, SPIN_MARKERS do
		if spinShown[i] then
			spinTex[i]:Hide();
			spinShown[i] = false;
		end
	end
end

local function StyleSelf()
	local a = (db and db.alpha) or 0.95;
	if a < 0.7 then
		a = 0.7;
	end
	selfRing.tex:SetVertexColor(SELF_COLOR[1], SELF_COLOR[2], SELF_COLOR[3], a);
	selfDot:SetVertexColor(SELF_COLOR[1], SELF_COLOR[2], SELF_COLOR[3], a);
	for i = 1, SPIN_MARKERS do
		spinTex[i]:SetVertexColor(SPIN_COLOR[1], SPIN_COLOR[2], SPIN_COLOR[3], (db and db.alpha) or 0.85);
	end
end

local function HideAll()
	HideAllMobs();
	HideRing(selfRing);
	HideSelfDot();
	HideSpin();
	for i = 1, #rings do
		HideRing(rings[i]);
	end
end

-- ─── radii ─────────────────────────────────────────────────────────────────────────────────────

local function RadiusOf(entry, name, kind)
	local r = entry and ASR_HITBOX_RADII and ASR_HITBOX_RADII[entry];
	if not r and name and ASR_HITBOX_RADII_BY_NAME then
		r = ASR_HITBOX_RADII_BY_NAME[name];
	end
	if not r then
		local d = ASR_HITBOX_DEFAULT_RADIUS or {};
		r = (kind == 4 and d.boss) or (kind == 3 and d.elite) or d.enemy or 0.5;
	end
	return r;
end

-- A spell's live yards: the server's tooltip (AZSSPELLTIP, its numbers as cast now) when it names
-- a distance near the base, else base x (1 + area%) for an area-scaled one. Only at refresh time.
local tipCache = {};   -- [key] = { text, yards }
local function LiveYards(key, base, area)
	if not area then
		return base;
	end
	local tip = AZS_SPELLTIPS and AZS_SPELLTIPS[key];
	if type(tip) == "string" and tip ~= "" then
		local c = tipCache[key];
		if c and c.text == tip then
			if c.yards then
				return c.yards;
			end
		else
			local found;
			for n in string.gmatch(tip, "(%d+%.?%d*) ?yd") do
				n = tonumber(n);
				if n and n >= base * 0.95 and n <= base * 6 then
					found = n;
					break;
				end
			end
			if not found then
				for n in string.gmatch(tip, "(%d+%.?%d*) ?m[^%a]") do
					n = tonumber(n);
					if n and n >= base * 0.95 and n <= base * 6 then
						found = n;
						break;
					end
				end
			end
			tipCache[key] = { text = tip, yards = found };
			if found then
				return found;
			end
		end
	end
	local pct = tonumber(AZS_RUNSTATS and AZS_RUNSTATS.area) or 0;
	return base * (1 + pct / 100);
end

local function SpellKey(arg)
	if not arg or arg == "" then
		return nil;
	end
	local k = string.lower(arg);
	k = string.gsub(k, "^%s+", "");
	k = string.gsub(k, "%s+$", "");
	local spells = ASR_HITBOX_SPELLS or {};
	if spells[k] then
		return k;
	end
	local u = string.gsub(k, "[%s%-]+", "_");
	if spells[u] then
		return u;
	end
	-- aliases
	if k == "imbue" or k == "orb" or k == "4pc" or k == "4-pc" then return "orbs"; end
	if k == "8pc" or k == "8-pc" or k == "elemental storm" then return "storm"; end
	for key, def in pairs(spells) do
		if string.lower(def[3]) == k then
			return key;
		end
	end
	return nil;
end

local function BuildRings()
	for i = 1, #rings do
		HideRing(rings[i]);
	end
	local list = { { key = "melee", yd = Reach(), base = Reach(), area = false, center = "hero", label = "Melee reach" } };
	local spells = ASR_HITBOX_SPELLS or {};
	for _, key in ipairs(db.extra) do
		local def = spells[key];
		if def and #list < MAX_RANGES + 1 then
			table.insert(list, { key = key, base = def[1], yd = def[1], area = def[2], label = def[3],
				center = (def[5] == "target") and "target" or "hero" });
		end
	end
	for i, d in ipairs(list) do
		local r = rings[i];
		if not r then
			r = { tex = NewRing(true) };
			rings[i] = r;
		end
		r.key, r.base, r.yd, r.area, r.center, r.label = d.key, d.base, d.yd, d.area, d.center, d.label;
		r.x, r.y, r.w, r.h, r.shown, r.world = 0, 0, 0, 0, false, false;
		r.frac = FRAC_LARGE;
		r.worldId = "asr-hitbox-" .. i;
		local c = RANGE_COLORS[i] or RANGE_COLORS[2];
		r.cr, r.cg, r.cb = c[1], c[2], c[3];
		r.tex:SetVertexColor(c[1], c[2], c[3], db.alpha);
		r.active = true;
	end
	for i = #list + 1, #rings do
		rings[i].active = false;
	end
	StyleSelf();
end

-- ─── friendlies (pets, companions, totems, the hero) ───────────────────────────────────────────
-- AZS_WorldUnits is documented as { guid, x, y, z, height, alive, rank, entry, name, player };
-- some builds may also set pet / companion / friendly / hostile / reaction / owner / kind.
-- Live combat summons come from AZS_PETS / AZS_GetSummons (id = low 24 bits of the guid).
-- Shop companions are creature entry 9100 + place (Friends.lua). UnitGUID("pet") and party pets
-- are a further signal. A name in the friendly table is used only when the entry is not a
-- known zone creature (Sprite Darter is both a shop pet and Feralas entry 802).

local livePetId, livePetEntry, livePetGuid = {}, {}, {};
local ownedGuid = {};

local function Wipe(t)
	for k in pairs(t) do
		t[k] = nil;
	end
end

local function HexDigit(b)
	if b >= 48 and b <= 57 then
		return b - 48;
	end
	if b >= 65 and b <= 70 then
		return b - 55;
	end
	if b >= 97 and b <= 102 then
		return b - 87;
	end
	return nil;
end

-- Low 24 bits of a guid, no strings made.
local function LowOf(guid)
	if not guid then
		return nil;
	end
	if type(guid) == "number" then
		return guid;
	end
	if type(guid) ~= "string" then
		return tonumber(guid);
	end
	local n, v, seen = #guid, 0, 0;
	for i = n, 1, -1 do
		local d = HexDigit(string.byte(guid, i));
		if not d then
			break;
		end
		v = v + d * (16 ^ seen);
		seen = seen + 1;
		if seen == 6 then
			break;
		end
	end
	if seen == 0 then
		return tonumber(guid);
	end
	return v;
end

local function RememberGuid(guid)
	if not guid then
		return;
	end
	ownedGuid[guid] = true;
	local low = LowOf(guid);
	if low then
		livePetId[low] = true;
	end
end

local function RememberPet(id, entry, guid)
	id, entry = tonumber(id), tonumber(entry);
	if id then
		livePetId[id] = true;
	end
	if entry then
		livePetEntry[entry] = true;
	end
	if guid then
		RememberGuid(guid);
	end
end

local function RefreshOwned()
	Wipe(livePetId);
	Wipe(livePetEntry);
	Wipe(livePetGuid);
	Wipe(ownedGuid);
	if UnitGUID then
		RememberGuid(UnitGUID("player"));
		RememberGuid(UnitGUID("pet"));
		local nraid = (GetNumRaidMembers and GetNumRaidMembers()) or 0;
		local nparty = (GetNumPartyMembers and GetNumPartyMembers()) or 0;
		if nraid > 0 then
			for i = 1, nraid do
				RememberGuid(UnitGUID("raid" .. i));
				RememberGuid(UnitGUID("raidpet" .. i));
			end
		elseif nparty > 0 then
			for i = 1, nparty do
				RememberGuid(UnitGUID("party" .. i));
				RememberGuid(UnitGUID("partypet" .. i));
			end
		end
	end
	local function ingest(list)
		if type(list) ~= "table" then
			return;
		end
		for i = 1, #list do
			local p = list[i];
			if type(p) == "table" then
				RememberPet(p.id, p.entry, p.guid);
			end
		end
	end
	ingest(AZS_PETS);
	if AZS_GetSummons then
		local ok, list = pcall(AZS_GetSummons);
		if ok then
			ingest(list);
		end
	end
end

local FRIENDLY_KIND = {
	pet = true, companion = true, minion = true, totem = true, guardian_pet = true,
	summon = true, summoner = true, vanity = true, shoppet = true, shop_pet = true,
};

local function EntryIsCompanion(entry)
	if not entry then
		return false;
	end
	if ASR_HITBOX_COMPANION_ENTRIES and ASR_HITBOX_COMPANION_ENTRIES[entry] then
		return true;
	end
	local band = ASR_HITBOX_COMPANION_BAND;
	if band and entry >= band[1] and entry <= band[2] then
		return true;
	end
	return false;
end

-- true = hide from the mob list (a friend, a pet, or the hero).
local function IsFriendly(u, hx, hy)
	if not u then
		return true;
	end
	if u.player then
		return true;
	end
	if u.guid and ownedGuid[u.guid] then
		return true;
	end
	-- Undocumented fields, if a future client sets them.
	if u.pet or u.companion or u.minion or u.totem or u.friendly == true then
		return true;
	end
	if u.hostile == false then
		return true;
	end
	local reaction = tonumber(u.reaction);
	if reaction and reaction >= 4 then
		return true;
	end
	if u.kind and FRIENDLY_KIND[string.lower(tostring(u.kind))] then
		return true;
	end
	if u.owner or u.summoner or u.ownerGuid or u.owner_guid or u.ownerGUID then
		return true;
	end
	local entry = tonumber(u.entry) or tonumber(u.id);
	if not entry and u.guid and AZS_UnitWorldPosition then
		local _, _, _, _, _, _, _, e = AZS_UnitWorldPosition(u.guid);
		entry = tonumber(e);
	end
	if entry and (EntryIsCompanion(entry) or livePetEntry[entry]) then
		return true;
	end
	-- set-bonus markers (990000-990999) are not enemies
	if entry and entry >= 990000 and entry <= 990999 then
		return true;
	end
	local low = LowOf(u.guid);
	if low and livePetId[low] then
		return true;
	end
	-- Name fallback. If this name is also a zone enemy, only hide when the entry is
	-- not a known zone creature (or, with no entry, when the unit is close to the hero).
	local name = u.name;
	if name and ASR_HITBOX_FRIENDLY_NAMES then
		local collide = ASR_HITBOX_FRIENDLY_NAMES[name];
		if collide ~= nil then
			if entry and ASR_HITBOX_RADII and ASR_HITBOX_RADII[entry] then
				return false;
			end
			if collide and not entry and hx and hy and u.x and u.y then
				local dx, dy = u.x - hx, u.y - hy;
				if (dx * dx + dy * dy) > (15 * 15) then
					return false;
				end
			end
			return true;
		end
	end
	return false;
end

-- Run pickups (XP orbs, gold, caches, ...). Always hidden, even with /hitbox friendly on.
-- Matched by the official display name in every locale (ASR_HITBOX_PICKUP_NAMES).
-- Game 0.8.5 and the published API do not give these objects a creature entry or GUID range.
local function IsPickup(u)
	local name = u and u.name;
	if name and ASR_HITBOX_PICKUP_NAMES and ASR_HITBOX_PICKUP_NAMES[name] then
		return true;
	end
	return false;
end

-- Small manual overrides: true = always hide, false = never hide (wins over the name and entry tables).
-- Edit here rather than Hazards.lua.
local HAZARD_OVERRIDE_ENTRIES = {
};
local HAZARD_OVERRIDE_NAMES = {
};
local HAZARD_KIND = {
	hazard = true, object = true, fire = true, environment = true,
	ground = true, vortex = true, doodad = true, effect = true, bonfire = true,
};

-- Environmental / non-attackable / ground-effect units (bonfires, roaming Fel Reaver, vortices).
-- Documented AZS_WorldUnits fields have no attackable flag; names and vortex entries come from
-- game 0.8.6 (ASR_HITBOX_HAZARD_*). Undocumented flags are honoured if a future client sets them.
local function IsHazard(u)
	if not u then
		return false;
	end
	local entry = tonumber(u.entry) or tonumber(u.id);
	if entry and HAZARD_OVERRIDE_ENTRIES[entry] ~= nil then
		return HAZARD_OVERRIDE_ENTRIES[entry];
	end
	local name = u.name;
	if name and HAZARD_OVERRIDE_NAMES[name] ~= nil then
		return HAZARD_OVERRIDE_NAMES[name];
	end
	if u.attackable == false or u.canAttack == false or u.notAttackable == true or u.civilian == true then
		return true;
	end
	if u.kind then
		local k = string.lower(tostring(u.kind));
		if HAZARD_KIND[k] then
			return true;
		end
	end
	if u.type then
		local typ = string.lower(tostring(u.type));
		if typ == "object" or typ == "hazard" or typ == "fire" or typ == "environment" then
			return true;
		end
	end
	if entry and ASR_HITBOX_HAZARD_ENTRIES and ASR_HITBOX_HAZARD_ENTRIES[entry] then
		return true;
	end
	if name and ASR_HITBOX_HAZARD_NAMES and ASR_HITBOX_HAZARD_NAMES[name] ~= nil then
		-- collide: also a zone enemy name (e.g. Russian Sand Devil shares "Песчаный вихрь")
		if ASR_HITBOX_HAZARD_NAMES[name] then
			if entry and ASR_HITBOX_HAZARD_ENTRIES and ASR_HITBOX_HAZARD_ENTRIES[entry] then
				return true;
			end
			if entry then
				return false;
			end
		end
		return true;
	end
	return false;
end

local function KindOf(u)
	local rank = tonumber(u.rank) or 0;
	if rank >= 3 then return 4; end
	if rank >= 1 then return 3; end
	return 2;
end

local function RefreshUnits(hx, hy)
	trCount = 0;
	RefreshOwned();
	local units = AZS_WorldUnits and AZS_WorldUnits(0);
	if type(units) ~= "table" then
		return;
	end
	local max = db.max;
	local showFriendly = db and db.friendly;
	for i = 1, #units do
		local u = units[i];
		if u and u.alive ~= false and u.guid and u.x and u.y and not u.player and not IsPickup(u) and not IsHazard(u) and (showFriendly or not IsFriendly(u, hx, hy)) then
			local dx, dy = u.x - hx, u.y - hy;
			local d = dx * dx + dy * dy;
			if trCount < max or d < trD[trCount] then
				-- insert sorted by distance, dropping the farthest when full
				local j = (trCount < max) and (trCount + 1) or trCount;
				while j > 1 and trD[j - 1] > d do
					trD[j], trGuid[j], trR[j], trKind[j] = trD[j - 1], trGuid[j - 1], trR[j - 1], trKind[j - 1];
					j = j - 1;
				end
				-- trR holds the unit table until the radius pass below
				trD[j], trGuid[j], trR[j], trKind[j] = d, u.guid, u, KindOf(u);
				if trCount < max then
					trCount = trCount + 1;
				end
			end
		end
	end
	-- radii for the chosen only: the creature entry from the list, else the client's place call
	local bossIds;
	for _, b in ipairs(AZS_UNITS or {}) do
		if tonumber(b.id) then
			bossIds = bossIds or {};
			bossIds[tonumber(b.id)] = true;
		end
	end
	for i = 1, trCount do
		local u = trR[i];
		local entry = tonumber(u.entry);
		if not entry and AZS_UnitWorldPosition then
			local _, _, _, _, _, _, _, e = AZS_UnitWorldPosition(u.guid);
			entry = tonumber(e);
		end
		if bossIds and bossIds[tonumber(string.sub(u.guid, -6), 16) or -1] then
			trKind[i] = 4;
		end
		trR[i] = RadiusOf(entry, u.name, trKind[i]);
	end
	for i = trCount + 1, #mobTex do
		HideMob(i);
	end
end

local function RefreshRings()
	for i = 1, #rings do
		local r = rings[i];
		if r.active then
			if r.key == "melee" then
				r.yd = Reach();
			else
				r.yd = LiveYards(r.key, r.base, r.area);
			end
		end
	end
end

-- ─── every frame ───────────────────────────────────────────────────────────────────────────────

local lastRefresh = -1e9;
local squash = 0.7;     -- a ground circle's screen height / width, from the hero's melee ring
local drawing = false;
local worldFailed = false;

-- A ground ring of `yd` round (x, y, z) as one textured ellipse: the four points at +-x, +-y are
-- projected, the ellipse's box taken from them (exact at those four points; the near half is a
-- little larger than the far half under perspective, which an ellipse cannot show).
local function PlaceRing(r, x, y, z, yd)
	local cx, cy = ProjectXY(x, y, z);
	local ax, ay = ProjectXY(x + yd, y, z);
	local bx, by = ProjectXY(x - yd, y, z);
	local px, py = ProjectXY(x, y + yd, z);
	local qx, qy = ProjectXY(x, y - yd, z);
	if not (cx and ax and bx and px and qx) then
		HideRing(r);
		return nil;
	end
	-- piecewise-affine ellipse through the four points; its box from 8 directions
	local e1x, e1y, e2x, e2y = ax - cx, ay - cy, cx - bx, cy - by;   -- +x, -x (as +x vectors)
	local f1x, f1y, f2x, f2y = px - cx, py - cy, cx - qx, cy - qy;   -- +y, -y
	local minx, maxx, miny, maxy = ax, ax, ay, ay;
	local s = 0.70710678;
	-- the 4 cardinal points
	if bx < minx then minx = bx end; if bx > maxx then maxx = bx end; if by < miny then miny = by end; if by > maxy then maxy = by end;
	if px < minx then minx = px end; if px > maxx then maxx = px end; if py < miny then miny = py end; if py > maxy then maxy = py end;
	if qx < minx then minx = qx end; if qx > maxx then maxx = qx end; if qy < miny then miny = qy end; if qy > maxy then maxy = qy end;
	-- the 4 diagonals
	local dx, dy = cx + (e1x + f1x) * s, cy + (e1y + f1y) * s;
	if dx < minx then minx = dx end; if dx > maxx then maxx = dx end; if dy < miny then miny = dy end; if dy > maxy then maxy = dy end;
	dx, dy = cx + (e1x - f2x) * s, cy + (e1y - f2y) * s;
	if dx < minx then minx = dx end; if dx > maxx then maxx = dx end; if dy < miny then miny = dy end; if dy > maxy then maxy = dy end;
	dx, dy = cx + (-e2x + f1x) * s, cy + (-e2y + f1y) * s;
	if dx < minx then minx = dx end; if dx > maxx then maxx = dx end; if dy < miny then miny = dy end; if dy > maxy then maxy = dy end;
	dx, dy = cx + (-e2x - f2x) * s, cy + (-e2y - f2y) * s;
	if dx < minx then minx = dx end; if dx > maxx then maxx = dx end; if dy < miny then miny = dy end; if dy > maxy then maxy = dy end;
	local frac = r.frac or FRAC_LARGE;
	local w, h = (maxx - minx) / frac, (maxy - miny) / frac;
	local mx, my = (minx + maxx) * 0.5, (miny + maxy) * 0.5;
	local t = r.tex;
	if math_abs(w - r.w) > 0.5 or math_abs(h - r.h) > 0.5 then
		t:SetWidth(w);
		t:SetHeight(h);
		r.w, r.h = w, h;
	end
	if math_abs(mx - r.x) > 0.5 or math_abs(my - r.y) > 0.5 or not r.shown then
		t:ClearAllPoints();
		t:SetPoint("CENTER", r.anchor or layer, "BOTTOMLEFT", mx, my);
		r.x, r.y = mx, my;
	end
	if not r.shown then
		t:Show();
		r.shown = true;
	end
	if maxx - minx > 0 then
		return (maxy - miny) / (maxx - minx);
	end
	return nil;
end

local function PlaceWorldRing(r, x, y, yd)
	if worldFailed or not AZS_EditorRing then
		return false;
	end
	local ok = pcall(AZS_EditorRing, r.worldId, x, y, yd, r.cr, r.cg, r.cb, db.alpha);
	if not ok then
		worldFailed = true;
		Print("AZS_EditorRing is not usable outside the map editor in this build; back to screen rings.");
		return false;
	end
	r.world = true;
	if r.shown then
		r.tex:Hide();
		r.shown = false;
	end
	return true;
end

local function OnFrame()
	if not (db and db.enabled) then
		if drawing then HideAll(); drawing = false; end
		return;
	end
	local run = AZS_RUN;
	if not (run and run.ph == "playing") or not HaveProjection() then
		if drawing then HideAll(); drawing = false; end
		return;
	end
	local hx, hy, hz = AZS_UnitWorldPosition("player");
	hx, hy, hz = tonumber(hx), tonumber(hy), tonumber(hz);
	if not (hx and hy) then
		if drawing then HideAll(); drawing = false; end
		return;
	end
	hz = hz or 0;
	drawing = true;
	local now = GetTime();
	if now - lastRefresh >= 1 / db.rate then
		lastRefresh = now;
		if db.mobs then
			RefreshUnits(hx, hy);
		else
			trCount = 0;
			HideAllMobs();
		end
		RefreshRings();
	end

	local reach = Reach();
	local alpha = db.alpha;
	targetX = nil;

	-- enemies
	if db.mobs then
		local nearestEdge;
		for i = 1, trCount do
			local x, y, z, _, alive = AZS_UnitWorldPosition(trGuid[i]);
			if x and alive ~= false then
				local r = trR[i];
				local sx, sy, perYard, on = ProjectFull(x, y, z or hz);
				if sx and on and perYard and perYard > 0 then
					local t = mobTex[i];
					if not t then
						t = NewRing(false);
						mobTex[i] = t;
						mobX[i], mobY[i], mobW[i], mobH[i], mobC[i], mobShown[i] = 0, 0, 0, 0, 0, false;
					end
					local w = 2 * r * perYard / FRAC_SMALL;
					local h = w * squash;
					if math_abs(w - mobW[i]) > 0.5 or math_abs(h - mobH[i]) > 0.5 then
						t:SetWidth(w);
						t:SetHeight(h);
						mobW[i], mobH[i] = w, h;
					end
					if math_abs(sx - mobX[i]) > 0.5 or math_abs(sy - mobY[i]) > 0.5 or not mobShown[i] then
						t:ClearAllPoints();
						t:SetPoint("CENTER", layer, "BOTTOMLEFT", sx, sy);
						mobX[i], mobY[i] = sx, sy;
					end
					local dx, dy = x - hx, y - hy;
					local edge = math_sqrt(dx * dx + dy * dy) - r;
					local c = (edge <= reach) and 1 or trKind[i];
					if edge <= reach and (not nearestEdge or edge < nearestEdge) then
						nearestEdge, targetX, targetY, targetZ = edge, x, y, z or hz;
					end
					if c ~= mobC[i] then
						local col = COLORS[c];
						t:SetVertexColor(col[1], col[2], col[3], alpha);
						mobC[i] = c;
					end
					if not mobShown[i] then
						t:Show();
						mobShown[i] = true;
					end
				else
					HideMob(i);
				end
			else
				HideMob(i);
			end
		end
	end

	-- the hero's own body_radius, always in screen space (so a failed world ring cannot hide it)
	if db.self then
		local body = SelfRadius();
		PlaceRing(selfRing, hx, hy, hz, body);
		local sx, sy, perYard, on = ProjectFull(hx, hy, hz);
		if sx and on then
			local w = 8;
			if perYard and perYard > 0 then
				w = 0.22 * perYard * 2;
				if w < 10 then
					w = 10;
				elseif w > 28 then
					w = 28;
				end
			end
			if math_abs(w - selfDotW) > 0.5 then
				selfDot:SetWidth(w);
				selfDot:SetHeight(w);
				selfDotW = w;
			end
			if math_abs(sx - selfDotX) > 0.5 or math_abs(sy - selfDotY) > 0.5 or not selfDotShown then
				selfDot:ClearAllPoints();
				selfDot:SetPoint("CENTER", selfLayer, "BOTTOMLEFT", sx, sy);
				selfDotX, selfDotY = sx, sy;
			end
			if not selfDotShown then
				selfDot:Show();
				selfDotShown = true;
			end
		else
			HideSelfDot();
		end
	else
		HideRing(selfRing);
		HideSelfDot();
	end

	-- the hero's reach rings (the melee ring also measures the camera's tilt for the mob rings)
	for i = 1, #rings do
		local r = rings[i];
		if r.active and (db.range or (i == 1 and db.mobs)) then
			local x, y, z = hx, hy, hz;
			if r.center == "target" then
				x, y, z = targetX, targetY, targetZ;
			end
			if x and db.range then
				if db.world and PlaceWorldRing(r, x, y, r.yd) then
					-- the ground ring is drawn by the client; still measure the tilt
					if i == 1 then
						local q = PlaceRing(r, x, y, z, r.yd);
						if q then squash = q; end
						if r.shown then r.tex:Hide(); r.shown = false; end
					end
				else
					local q = PlaceRing(r, x, y, z, r.yd);
					if i == 1 and q then
						squash = q;
					end
				end
			elseif x and i == 1 then
				-- rings off but mobs on: measure the tilt without drawing
				local q = PlaceRing(r, x, y, z, r.yd);
				if q then squash = q; end
				if r.shown then r.tex:Hide(); r.shown = false; end
			else
				HideRing(r);
			end
		elseif r.shown or r.world then
			HideRing(r);
		end
	end

	-- optional orbiting markers (off by default): four dots on the 4-pc set orbit, not on the rings
	if db.spin then
		local ang0 = (now / ORBIT_SECS) * (2 * math_pi);
		for i = 1, SPIN_MARKERS do
			local a = ang0 + (i - 1) * (2 * math_pi / SPIN_MARKERS);
			local sx, sy, perYard, on = ProjectFull(hx + ORBIT_RADIUS * math_cos(a), hy + ORBIT_RADIUS * math_sin(a), hz);
			local t = spinTex[i];
			if sx and on and perYard and perYard > 0 then
				local w = 0.28 * perYard * 2;
				if w < 6 then
					w = 6;
				end
				if math_abs(w - spinW[i]) > 0.5 then
					t:SetWidth(w);
					t:SetHeight(w);
					spinW[i] = w;
				end
				if math_abs(sx - spinX[i]) > 0.5 or math_abs(sy - spinY[i]) > 0.5 or not spinShown[i] then
					t:ClearAllPoints();
					t:SetPoint("CENTER", layer, "BOTTOMLEFT", sx, sy);
					spinX[i], spinY[i] = sx, sy;
				end
				if not spinShown[i] then
					t:Show();
					spinShown[i] = true;
				end
			elseif spinShown[i] then
				t:Hide();
				spinShown[i] = false;
			end
		end
	else
		HideSpin();
	end
end

-- ─── hooking the frame ─────────────────────────────────────────────────────────────────────────
-- Best: AZS_RegisterWorldAnchorFrameHandler (AzerothSurvivorsAPI), which runs right after the
-- camera moved, so rings do not trail. Else chain the client's AZS_OnWorldProjected hook. Last
-- resort: OnUpdate (rings may lag the camera by a frame).

local hooked;
local function Hook()
	if hooked then
		return;
	end
	if AZS_RegisterWorldAnchorFrameHandler then
		local ok = AZS_RegisterWorldAnchorFrameHandler(OnFrame);
		if ok then
			hooked = "AZS_RegisterWorldAnchorFrameHandler";
			return;
		end
	end
	if AZS_WorldToScreen or AZS_ProjectWorldPoint then
		local before = AZS_OnWorldProjected;
		AZS_OnWorldProjected = function()
			if before then
				before();
			end
			OnFrame();
		end;
		hooked = "AZS_OnWorldProjected";
		return;
	end
	layer:SetScript("OnUpdate", OnFrame);
	hooked = "OnUpdate";
end

-- ─── slash ─────────────────────────────────────────────────────────────────────────────────────

local function OnOff(v)
	return v and "|cff40ff40on|r" or "|cffff4040off|r";
end

local function Status()
	Print(string.format("%s. Mob rings %s (nearest %d, %d/s). Range rings %s. Your hitbox %s (%.2f yd%s). Friendlies %s. Spin %s. Melee reach %.1f yd%s.",
		OnOff(db.enabled), OnOff(db.mobs), db.max, db.rate, OnOff(db.range), OnOff(db.self), SelfRadius(),
		db.selfYd and " custom" or "", OnOff(db.friendly), OnOff(db.spin), Reach(), db.reach and " (custom)" or ""));
	local spells = ASR_HITBOX_SPELLS or {};
	if #db.extra > 0 then
		local parts = {};
		for _, k in ipairs(db.extra) do
			local yd;
			for i = 1, #rings do
				if rings[i].active and rings[i].key == k then yd = rings[i].yd; end
			end
			table.insert(parts, string.format("%s %.1f yd", spells[k] and spells[k][3] or k, yd or (spells[k] and spells[k][1]) or 0));
		end
		Print("Extra rings: " .. table.concat(parts, ", "));
	end
	local api = {};
	table.insert(api, AZS_WorldUnits and "AZS_WorldUnits" or "|cffff4040no AZS_WorldUnits|r");
	table.insert(api, AZS_UnitWorldPosition and "AZS_UnitWorldPosition" or "|cffff4040no AZS_UnitWorldPosition|r");
	table.insert(api, AZS_ProjectWorldPoint and "AZS_ProjectWorldPoint" or (AZS_WorldToScreen and "AZS_WorldToScreen" or "|cffff4040no projection|r"));
	Print("API: " .. table.concat(api, ", ") .. "; frame hook: " .. tostring(hooked) .. (db.world and (worldFailed and "; world rings failed" or "; world rings (experimental)") or ""));
end

local function Help()
	Print("/hitbox - toggle on/off;  /hitbox on | off;  /hitbox status");
	Print("/hitbox mobs - toggle enemy rings;  /hitbox max <1-100> - nearest N enemies");
	Print("/hitbox self [on|off] - your own body_radius ring (default on, thick gold + centre dot)");
	Print("/hitbox self <yd> | reset - override your body radius (default 1.5 yd; engine collision is 0.5)");
	Print("/hitbox friendly [on|off] - also draw rings on pets / ghouls / shop pets / totems (default off)");
	Print("/hitbox spin [on|off] - optional orbiting markers on the 4-pc imbue path (default off; rings stay still)");
	Print("/hitbox range - toggle your reach rings;  /hitbox range add <spell>;  /hitbox range remove <spell>;  /hitbox range list;  /hitbox range clear");
	Print("   e.g. /hitbox range add frost shock, fire nova, magma totem, orbs (4-pc, 8 yd round your target, a plain static ring), storm (8-pc, 15 yd)");
	Print("/hitbox reach <yd> | reset - melee reach (default 10 yd, every melee strike's range in 0.8.5)");
	Print("/hitbox rate <2-20> - enemy list refreshes a second;  /hitbox alpha <0.1-1>;  /hitbox world on|off (experimental ground rings)");
end

local function Trim(s)
	return (string.gsub(s or "", "^%s*(.-)%s*$", "%1"));
end

SLASH_ASRHITBOX1 = "/hitbox";
SLASH_ASRHITBOX2 = "/hitboxes";
SlashCmdList["ASRHITBOX"] = function(msg)
	msg = Trim(msg);
	local cmd, rest = string.match(msg, "^(%S+)%s*(.*)$");
	cmd = cmd and string.lower(cmd) or "";
	rest = Trim(rest);
	if cmd == "" then
		db.enabled = not db.enabled;
		Print(OnOff(db.enabled));
	elseif cmd == "on" or cmd == "off" then
		db.enabled = (cmd == "on");
		Print(OnOff(db.enabled));
	elseif cmd == "status" then
		Status();
	elseif cmd == "help" or cmd == "?" then
		Help();
	elseif cmd == "self" or cmd == "body" then
		local sub = string.lower(rest);
		if sub == "on" or sub == "off" then
			db.self = (sub == "on");
		elseif sub == "reset" or sub == "default" then
			db.selfYd = nil;
			db.self = true;
		elseif tonumber(rest) then
			db.selfYd = math.max(0.15, math.min(8, tonumber(rest)));
			db.self = true;
		elseif sub == "" then
			db.self = not db.self;
		end
		if not db.self then
			HideRing(selfRing);
			HideSelfDot();
		end
		Print(string.format("Your hitbox %s (%.2f yd body radius%s)", OnOff(db.self), SelfRadius(), db.selfYd and " custom; /hitbox self reset for 1.5" or ""));
	elseif cmd == "friendly" or cmd == "friends" or cmd == "pets" then
		local sub = string.lower(rest);
		if sub == "on" or sub == "off" then
			db.friendly = (sub == "on");
		elseif sub == "" then
			db.friendly = not db.friendly;
		end
		lastRefresh = -1e9;
		Print("Friendly / pet rings " .. OnOff(db.friendly) .. " (off hides pets, ghouls, totems and shop companions)");
	elseif cmd == "spin" or cmd == "orbit" then
		local sub = string.lower(rest);
		if sub == "on" or sub == "off" then
			db.spin = (sub == "on");
		elseif sub == "" then
			db.spin = not db.spin;
		end
		if not db.spin then
			HideSpin();
		end
		Print("Orbiting markers " .. OnOff(db.spin) .. " (4-pc imbue path, 0.784 yd / 1 s; rings themselves stay still)");
	elseif cmd == "mobs" or cmd == "enemies" then
		db.mobs = not db.mobs;
		if not db.mobs then HideAllMobs(); trCount = 0; end
		Print("Mob rings " .. OnOff(db.mobs));
	elseif cmd == "max" then
		local n = tonumber(rest);
		if n then
			db.max = math.max(1, math.min(MAX_HARD, math.floor(n)));
			lastRefresh = -1e9;
		end
		Print("Enemy rings: nearest " .. db.max);
	elseif cmd == "rate" then
		local n = tonumber(rest);
		if n then db.rate = math.max(2, math.min(20, n)); end
		Print("Enemy list refresh: " .. db.rate .. "/s");
	elseif cmd == "alpha" then
		local n = tonumber(rest);
		if n then
			db.alpha = math.max(0.1, math.min(1, n));
			for i = 1, #mobC do mobC[i] = 0; end
			BuildRings();
		end
		Print("Alpha " .. db.alpha);
	elseif cmd == "reach" then
		if rest == "reset" or rest == "default" then
			db.reach = nil;
		elseif tonumber(rest) then
			db.reach = math.max(1, math.min(60, tonumber(rest)));
		end
		BuildRings();
		Print(string.format("Melee reach %.1f yd%s", Reach(), db.reach and " (custom; /hitbox reach reset for 10)" or ""));
	elseif cmd == "world" then
		db.world = (string.lower(rest) == "on") or (rest == "" and not db.world);
		worldFailed = false;
		BuildRings();
		Print("World ground rings (experimental, AZS_EditorRing) " .. OnOff(db.world));
	elseif cmd == "range" or cmd == "ranges" then
		local sub, arg = string.match(rest, "^(%S+)%s*(.*)$");
		sub = sub and string.lower(sub) or "";
		if sub == "" then
			db.range = not db.range;
			Print("Range rings " .. OnOff(db.range));
		elseif sub == "on" or sub == "off" then
			db.range = (sub == "on");
			Print("Range rings " .. OnOff(db.range));
		elseif sub == "add" then
			local key = SpellKey(arg);
			if not key then
				Print("No spell \"" .. arg .. "\". Try a key or English name, e.g. frost_shock, Fire Nova, orbs, storm.");
				return;
			end
			for _, k in ipairs(db.extra) do
				if k == key then Print(key .. " is already shown."); return; end
			end
			if #db.extra >= MAX_RANGES then
				Print("At most " .. MAX_RANGES .. " extra rings.");
				return;
			end
			table.insert(db.extra, key);
			db.range = true;
			BuildRings();
			local def = ASR_HITBOX_SPELLS[key];
			Print(string.format("Added %s: %.1f yd base%s.", def[3], def[1], def[2] and ", scaled by your area bonus" or ""));
		elseif sub == "remove" or sub == "del" or sub == "rm" then
			local key = SpellKey(arg) or string.lower(arg);
			for i, k in ipairs(db.extra) do
				if k == key then
					table.remove(db.extra, i);
					BuildRings();
					Print("Removed " .. key);
					return;
				end
			end
			Print(key .. " is not shown.");
		elseif sub == "clear" then
			db.extra = {};
			BuildRings();
			Print("Extra rings cleared (melee reach stays).");
		elseif sub == "list" then
			local cls = string.lower(select(2, UnitClass("player")) or "");
			local parts = {};
			for key, def in pairs(ASR_HITBOX_SPELLS or {}) do
				if def[4] == cls or (cls == "" and def[4] == "shaman") then
					table.insert(parts, key .. " " .. def[1] .. (def[2] and "*" or ""));
				end
			end
			table.sort(parts);
			Print("Spells (yd, * = area-scaled): " .. table.concat(parts, ", "));
		else
			Help();
		end
	else
		Help();
	end
end;

-- ─── load ──────────────────────────────────────────────────────────────────────────────────────

local events = CreateFrame("Frame");
events:RegisterEvent("ADDON_LOADED");
events:RegisterEvent("PLAYER_LOGIN");
events:RegisterEvent("PLAYER_ENTERING_WORLD");
events:RegisterEvent("PLAYER_LEAVING_WORLD");
events:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" and name == ADDON then
		ASR_HitboxesDB = ASR_HitboxesDB or {};
		db = ASR_HitboxesDB;
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil and k ~= "reach" and k ~= "selfYd" then
				if type(v) == "table" then
					db[k] = {};
				else
					db[k] = v;
				end
			end
		end
		-- sv < 12 (1.0 / 1.1): force the body ring on once, then honour /hitbox self off.
		-- sv < 13 (1.2.0 and earlier): a nil or 0.5 selfYd was the old 0.5 yd default;
		-- clear it so the new 1.5 yd default applies. A custom size other than 0.5 is kept.
		if not db.sv or db.sv < 12 then
			db.self = true;
		end
		if not db.sv or db.sv < 13 then
			local y = tonumber(db.selfYd);
			if not y or math_abs(y - PLAYER_BODY_RADIUS) < 1e-6 then
				db.selfYd = nil;
			end
			db.sv = SV_VERSION;
		end
		BuildRings();
	elseif event == "PLAYER_LOGIN" then
		Hook();
	elseif event == "PLAYER_ENTERING_WORLD" then
		Hook();
		lastRefresh = -1e9;
	elseif event == "PLAYER_LEAVING_WORLD" then
		trCount = 0;
		HideAll();
		drawing = false;
	end
end);
