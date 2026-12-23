-- Warcraft III - UI: Raid Frames
-- Party and raid members as Warcraft III "selected units": a framed class icon
-- with a health bar and a mana bar under it. One row per raid group.
-- Plain 1.12 Lua and API. Uses ClassicAPI's range functions when present.

local ART  = "Interface\\AddOns\\WIIIUI_RaidFrames\\art\\"
local WC3  = "Interface\\AddOns\\WIIIUI\\art\\"
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"

local TRUESHOT = "ability_trueshot"
local FEIGN    = "ability_rogue_feigndeath"

-- Card sizes. Compact drops the names (hover for those) and shrinks everything.
-- Super compact also drops the mana bar. "border" is what each size starts with;
-- /wc3rf border changes it for the current size.
local NORMAL = { key = "normal", gutter = 12, pad = 6, w = 48, h = 50, icon = 28, badge = 13, status = 9,
	health = 5, healthY = -31, power = 2, powerY = -37, names = true, margin = 8 }
local COMPACT = { key = "compact", gutter = 12, pad = 6, w = 28, h = 31, icon = 21, badge = 10, status = 7,
	health = 4, healthY = -23, power = 1, powerY = -28 }
local SUPER = { key = "super", gutter = 13, pad = 5, w = 20, h = 22, icon = 16, badge = 9, status = 8,
	health = 3, healthY = -17, letters = true, border = "vines" }
-- Pets next to their owner: smaller, with the bars lined up. "drop" is how far down
-- they start, "near" how much closer to their owner they sit.
NORMAL.pet = { drop = 8, near = 4, w = 24, h = 42, icon = 20, badge = 9, status = 7, health = 5, healthY = -23, power = 2, powerY = -29 }
COMPACT.pet = { drop = 5, near = 3, w = 19, h = 26, icon = 16, badge = 8, status = 6, health = 4, healthY = -18, power = 1, powerY = -23 }
SUPER.pet = { drop = 4, near = 2, w = 15, h = 18, icon = 12, badge = 7, status = 7, health = 3, healthY = -13, letters = true }
local size = NORMAL
local db

-- What Advanced.lua needs from this file.
local Share = {}
WIIIUI_RaidFramesShare = Share

-- Advanced mode's changes: db.adv[size][element][property]. Only what was changed is
-- there. Where the panels sit is the same for every size, so that's under "all".
local NOTHING = {}
local revision = 0

local function Tuned(key)
	local changes = db.adv[size.key]
	return changes and changes[key] or db.adv.all and db.adv.all[key] or NOTHING
end

local function Tune(key, property, normal)
	local value = Tuned(key)[property]
	if value == nil then return normal end
	return value
end

local function PanelWidth(s) return s.gutter + 5 * s.w + s.pad end

-- "theme" (WIIIUI's beam and trim), "frame" (the beam on all four sides), "vines" (the race's thin border) or "none",
-- remembered for each size.
local function Border()
	return db.border[size.key] or size.border or "theme"
end

-- A size without the parts that are switched off, and without the space they took.
local function Trimmed(base)
	local s = {}
	for key, value in pairs(base) do s[key] = value end
	s.nameY, s.nameSize = -40, 8
	if s.power and not db.mana then
		s.h, s.nameY = s.h - s.power - 1, s.nameY + s.power + 1
		s.power = nil
	end
	if s.names and not db.names then
		s.names, s.h = nil, s.h - 9
	end
	return s
end

local function Scaled(base, by)
	local s = {}
	for key, value in pairs(base) do
		s[key] = type(value) == "number" and value * by or value
	end
	return s
end

local function PickSize()
	local base = (db.compact == "super" and SUPER) or (db.compact and COMPACT) or NORMAL
	size = Trimmed(base)
	-- Pets have a scale of their own: "pet" sits next to its owner, "petcard" is a full card.
	local card, perLine = Scaled(size, 1), 5
	if card.names then
		card.nameLines = 1
		if db.petscale < 0.7 then
			-- Names would be too small to read.
			card.names, card.h = nil, card.h - 9
		elseif db.petnames == "inline" then
			-- Room for both names on one line; the bars stay as they were.
			card.w, card.margin, perLine = card.w + 32, card.margin + 32, 3
		elseif db.petnames == "under" then
			card.nameLines, card.h = 2, card.h + 9
		elseif db.petnames == "short" then
			card.w, card.margin, perLine = card.w + 12, card.margin + 12, 4
		elseif db.petnames == "small" then
			card.noteSize, card.h = 6, card.h + 7
		end
	end
	size.petcard = Scaled(card, db.petscale)
	size.petcard.nameLines, size.petcard.perLine = card.nameLines, perLine
	size.pet = Scaled(Trimmed(base.pet), db.petscale)
	size.pet.near = base.pet.near
	size.pet.drop = math.max(0, size.icon - size.pet.icon)
	size.petcard.forPet, size.pet.forPet = true, true
	revision = revision + 1
	if not Tune("numbers", "show", db.numbers) then
		size.gutter = size.pad
	elseif db.pets == "group" and db.petlabel == "text" then
		-- Room for the word before the first pet.
		size.gutter = math.max(size.gutter, 22 - (size.petcard.w - size.petcard.icon) / 2)
	end
end
local TICK, FULL_REFRESH = 0.25, 2

local CLASS_COORDS = {
	WARRIOR = {0, 0.25, 0, 0.25},     MAGE    = {0.25, 0.5, 0, 0.25},
	ROGUE   = {0.5, 0.75, 0, 0.25},   DRUID   = {0.75, 1, 0, 0.25},
	HUNTER  = {0, 0.25, 0.25, 0.5},   SHAMAN  = {0.25, 0.5, 0.25, 0.5},
	PRIEST  = {0.5, 0.75, 0.25, 0.5}, WARLOCK = {0.75, 1, 0.25, 0.5},
	PALADIN = {0, 0.25, 0.5, 0.75},
}

-- From the client's own pet family list, which has no icons for demons.
local PET_ICONS = {
	["Wolf"] = "Ability_Hunter_Pet_Wolf", ["Cat"] = "Ability_Hunter_Pet_Cat", ["Spider"] = "Ability_Hunter_Pet_Spider",
	["Bear"] = "Ability_Hunter_Pet_Bear", ["Boar"] = "Ability_Hunter_Pet_Boar", ["Crocolisk"] = "Ability_Hunter_Pet_Crocolisk",
	["Carrion Bird"] = "Ability_Hunter_Pet_Vulture", ["Crab"] = "Ability_Hunter_Pet_Crab", ["Gorilla"] = "Ability_Hunter_Pet_Gorilla",
	["Raptor"] = "Ability_Hunter_Pet_Raptor", ["Tallstrider"] = "Ability_Hunter_Pet_TallStrider", ["Scorpid"] = "Ability_Hunter_Pet_Scorpid",
	["Turtle"] = "Ability_Hunter_Pet_Turtle", ["Bat"] = "Ability_Hunter_Pet_Bat", ["Hyena"] = "Ability_Hunter_Pet_Hyena",
	["Owl"] = "Ability_Hunter_Pet_Owl", ["Wind Serpent"] = "Ability_Hunter_Pet_WindSerpent", ["Dragonhawk"] = "Ability_Hunter_Pet_DragonHawk",
	["Ravager"] = "Ability_Hunter_Pet_Ravager", ["Warp Stalker"] = "Ability_Hunter_Pet_WarpStalker", ["Serpent"] = "Ability_Hunter_Pet_Serpent1",
	["Fox"] = "ability_hunter_aspectofthefox", ["Plagued"] = "ability_creature_disease_04", ["Horse"] = "ability_mount_ridinghorse",
	["Moth"] = "Ability_Hunter_Pet_Bat",
	["Imp"] = "Spell_Shadow_SummonImp", ["Voidwalker"] = "Spell_Shadow_SummonVoidWalker", ["Succubus"] = "Spell_Shadow_SummonSuccubus",
	["Incubus"] = "Spell_Shadow_SummonSuccubus", ["Felhunter"] = "Spell_Shadow_SummonFelHunter", ["Felguard"] = "Spell_Shadow_SummonFelGuard",
}

-- Trueshot Aura only gives attack power, so these never need it.
local NO_TRUESHOT = { MAGE = true, WARLOCK = true, PRIEST = true }

-- The part of each WIIIUI texture that holds art, in pixels:
-- file width, file height, left, right, top, bottom. "drop" is how far the beam hangs
-- into the panel; "shift" moves the undead skull clear of the group number.
local THEMES = {
	nightelf = { beam = {512, 128, 0, 512, 50, 128}, side = {64, 512, 27, 64, 22, 512}, sideW = 14, drop = 13 },
	human    = { beam = {512, 64, 61, 512, 15, 56},  side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 3 },
	orc      = { beam = {512, 64, 0, 512, 17, 64},   side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 3 },
	undead   = { beam = {512, 64, 0, 295, 1, 64},    side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 13, shift = -12 },
	-- Player-made themes. Their art is in this addon's own folder, see art\CREDITS.md.
	highelf = { own = true, beam = {512, 64, 75, 511, 15, 64}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	bloodelf = { own = true, beam = {512, 64, 75, 511, 15, 64}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	tauren = { own = true, beam = {512, 64, 65, 512, 3, 64}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	gnome = { own = true, beam = {512, 64, 65, 512, 15, 62}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	goblin = { own = true, beam = {512, 64, 9, 512, 23, 64}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	nerubian = { own = true, beam = {512, 64, 66, 512, 12, 57}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	queensland = { own = true, beam = {512, 64, 59, 512, 0, 58}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
	void = { own = true, beam = {512, 64, 48, 512, 13, 59}, side = {32, 512, 0, 32, 0, 512}, sideW = 8, drop = 3 },
}

-- "cards" and "petCards" hold every card made so far; "live" is the ones on screen.
-- For the four-sided border: the part of the beam that repeats along an edge (left, right,
-- top, bottom), its size per pixel, and how far it hangs into the panel. "long" is used for
-- the top and bottom if that's different, and "corner" goes on the top left corner.
local RAILS = {
	nightelf = { side = {50, 465, 50, 113}, long = {0, 512, 50, 128}, scale = 0.5, drop = 3, longDrop = 11 },
	human    = { side = {61, 512, 15, 56}, scale = 0.55, drop = 3 },
	orc      = { side = {10, 512, 17, 64}, scale = 0.5, drop = 3 },
	undead   = { side = {50, 284, 1, 43}, scale = 0.6, drop = 3, corner = {0, 48, 1, 56} },
	highelf = { side = {75, 511, 15, 64}, scale = 0.5, drop = 3 },
	bloodelf = { side = {75, 511, 15, 64}, scale = 0.5, drop = 3 },
	tauren = { side = {66, 511, 3, 54}, scale = 0.5, drop = 3 },
	gnome = { side = {65, 512, 15, 62}, scale = 0.5, drop = 3 },
	goblin = { side = {20, 512, 23, 64}, scale = 0.5, drop = 3 },
	nerubian = { side = {66, 512, 12, 57}, scale = 0.5, drop = 3 },
	queensland = { side = {66, 508, 0, 58}, scale = 0.5, drop = 3 },
	void = { side = {60, 512, 13, 59}, scale = 0.5, drop = 3 },
}

local cards, petCards, live, unitCard, nameCard = {}, {}, {}, {}, {}
local shown = 0
local active, testing = false, false
local isHunter, trueshotSlot, feignSlot
local currentWidth, currentHeight, currentLook, petWidth, petHeight, petLook
local spellsDirty, rosterDirty = true, true
local root, beam, handle, dropdown, petRoot
local Spacing
local ToggleOptions
local sides, thin, petThin, rails, petRails = {}, {}, {}, {}, {}

-- The game can use an addon's textures and fonts even while that addon is disabled,
-- so WIIIUI only has to be installed.
local installed

local function HasArt()
	if installed == nil then
		installed = false
		for i = 1, GetNumAddOns() do
			if GetAddOnInfo(i) == "WIIIUI" then installed = true end
		end
	end
	return installed
end

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff7fd44cWC3 Raid Frames:|r " .. msg)
end

------------------------------------------------------------------------
-- Unit information (or made-up members while previewing)
------------------------------------------------------------------------

local function HasBuff(unit, icon)
	for i = 1, 32 do
		local texture = UnitBuff(unit, i)
		if not texture then return false end
		if string.find(string.lower(texture), icon, 1, true) then return true end
	end
	return false
end

-- true / false. Falls back to the 28 yard follow distance without ClassicAPI.
local function InRange(unit)
	if UnitIsUnit(unit, "player") then return true end
	if UnitInRange then
		local near, checked = UnitInRange(unit)
		if checked then return near and true or false end
	end
	if not UnitIsVisible(unit) then return false end
	return CheckInteractDistance(unit, 4) and true or false
end

local function ReadUnit(card)
	if card.fake then return card.fake end
	local u, s = card.unit, card.state
	-- Pets can't be offline, and the client may say they aren't connected.
	s.online = card.pet or UnitIsConnected(u)
	s.hp, s.hpMax = UnitHealth(u), UnitHealthMax(u)
	s.mp, s.mpMax, s.power = UnitMana(u), UnitManaMax(u), UnitPowerType(u)
	s.feign, s.dead = false, false
	if UnitIsDeadOrGhost(u) then
		-- A feigning hunter looks dead to the client but keeps their buffs.
		if card.class == "HUNTER" and not card.pet and HasBuff(u, FEIGN) then
			s.feign = true
		else
			s.dead = true
		end
	end
	s.mark = GetRaidTargetIndex(u)
	return s
end

------------------------------------------------------------------------
-- Portraits
------------------------------------------------------------------------

-- Points the 3D model at its unit. ClassicAPI's zoom keeps the face in view by
-- itself; plain 1.12 has to pick the face camera again once the model has loaded.
local function LoadModel(card)
	card.modelDue = nil
	local model = card.model
	if not model then
		model = CreateFrame("PlayerModel", nil, card)
		model:SetFrameLevel(card:GetFrameLevel() + card.modelRise)
		model:SetPoint("TOPLEFT", card.icon, "TOPLEFT", 0, 0)
		model:SetPoint("BOTTOMRIGHT", card.icon, "BOTTOMRIGHT", 0, 0)
		if model.SetKeepModelOnHide then model:SetKeepModelOnHide(true) end
		card.model = model
	end
	model:Show()
	model:SetUnit(card.fake and (card.pet and "pet" or "player") or card.unit)
	if model.SetPortraitZoom then
		model:SetPortraitZoom(1)
	else
		model:SetCamera(0)
		card.cameraDue = 4
	end
end

-- The family isn't known while the pet is too far away, so this can change later.
local function PetIcon(card)
	local family = card.fake and card.fake.family
	if not card.fake then family = UnitCreatureFamily(card.unit) end
	return "Interface\\Icons\\" .. (PET_ICONS[family or ""]
		or (card.class == "WARLOCK" and "Spell_Shadow_AntiShadow" or "Ability_Hunter_BeastCall"))
end

-- Shows part of a texture, turned clockwise by quarter turns: the part's left, right, top, bottom.
local function Turned(texture, turn, left, right, top, bottom)
	if turn == 0 then
		texture:SetTexCoord(left, right, top, bottom)
		return
	end
	-- Which corner of the picture is drawn in each corner of the texture.
	local ulX, ulY, llX, llY, urX, urY, lrX, lrY = left, top, left, bottom, right, top, right, bottom
	for i = 1, turn do
		ulX, ulY, llX, llY, urX, urY, lrX, lrY = llX, llY, lrX, lrY, ulX, ulY, urX, urY
	end
	texture:SetTexCoord(ulX, ulY, llX, llY, urX, urY, lrX, lrY)
end

-- Any angle, clockwise in degrees. ClassicAPI can turn text and pictures itself.
local function Spin(region, angle)
	if region.SetRotation and (angle or region.spun) then
		region.spun = angle
		region:SetRotation(-math.rad(angle or 0))
	end
end

-- Without ClassicAPI, a picture can only be turned to the nearest quarter.
local function Quarters(region, angle)
	if not angle or region.SetRotation then return 0 end
	return math.mod(math.floor(angle / 90 + 0.5) + 400, 4)
end

-- Part of a texture, zoomed in on its middle.
local function Picture(texture, left, right, top, bottom, zoom, angle)
	local x, y = (left + right) / 2, (top + bottom) / 2
	local w, h = (right - left) / 2 / zoom, (bottom - top) / 2 / zoom
	Turned(texture, Quarters(texture, angle), x - w, x + w, y - h, y + h)
end

-- Shows the class icon, 2D face or 3D model. Does nothing if it's already right,
-- unless fresh is set (the player's looks changed).
local function UpdatePortrait(card, fresh)
	local kind, unit, parts = db.portrait, card.unit, card.parts
	if card.fake then
		unit = card.pet and "pet" or "player"
		if card.pet and not UnitExists("pet") then kind = "icon" end
	elseif kind ~= "icon" and not ((card.pet or UnitIsConnected(unit)) and UnitIsVisible(unit)) then
		-- Too far away: the client has no model to show.
		kind = "icon"
	end
	if kind == "3d" and card.away then kind = "2d" end
	if not parts.portrait.show then kind = "icon" end

	local petIcon = card.pet and kind == "icon" and PetIcon(card)
	local face = kind .. unit .. (card.name or "") .. (card.class or "") .. (petIcon or "") .. parts.look
	if face == card.face and not (fresh and kind ~= "icon") then return end
	card.face = face

	Spin(card.icon, parts.portrait.angle)
	local icon, color, zoom = card.icon, RAID_CLASS_COLORS[card.class or ""], parts.portrait.zoom or 1
	if kind ~= "3d" then
		card.modelDue = nil
		if card.model then card.model:Hide() end
	end
	if kind == "3d" then
		local c = color or { r = 0.5, g = 0.5, b = 0.5 }
		icon:SetTexture(c.r * 0.25, c.g * 0.25, c.b * 0.25, 1)
		card.modelDue = true
	elseif kind == "2d" then
		SetPortraitTexture(icon, unit)
		-- The client's portraits are round; this is the square inside.
		Picture(icon, 0.15, 0.85, 0.15, 0.85, zoom, parts.portrait.angle)
	elseif petIcon then
		icon:SetTexture(petIcon)
		Picture(icon, 0.08, 0.92, 0.08, 0.92, zoom, parts.portrait.angle)
	else
		local coords = CLASS_COORDS[card.class or ""]
		if coords then
			icon:SetTexture(CLASS_ICONS)
			-- Trim each cell's own border.
			Picture(icon, coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02, zoom, parts.portrait.angle)
		else
			icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			Picture(icon, 0.08, 0.92, 0.08, 0.92, zoom, parts.portrait.angle)
		end
	end

	-- A face doesn't tell you the class, so portraits get a class-coloured frame.
	-- Pets get their owner's colour.
	local art, tint = parts.frame.art, parts.frame.color
	if tint then
		card.frame:SetTexture(ART .. (art or "ring"))
		card.r, card.g, card.b = tint[1], tint[2], tint[3]
	elseif (art or (db.portrait ~= "icon" or card.pet) and "ring") == "ring" and color then
		card.frame:SetTexture(ART .. "ring")
		card.r, card.g, card.b = color.r, color.g, color.b
	else
		card.frame:SetTexture(ART .. "frame")
		card.r, card.g, card.b = 1, 1, 1
	end
	card.frame:SetVertexColor(card.r, card.g, card.b, parts.frame.alpha)
end

------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------

local function HealthColor(p)
	if p > 0.5 then return (1 - p) * 2, 0.85, 0.1 end
	return 0.95, p * 1.7, 0.1
end

local function UpdateCard(card)
	local s = ReadUnit(card)
	local maxHp = (s.hpMax and s.hpMax > 0) and s.hpMax or 1
	local pct = (s.hp or 0) / maxHp
	if pct > 1 then pct = 1 end

	local parts = card.parts
	local label, words, faint = nil, nil, parts.portrait.alpha
	if not s.online then label, words = "Off", parts.status.offText
	elseif s.dead then label, words = "Dead", parts.status.deadText
	elseif s.feign then label, words = "Feign", parts.status.feignText end
	card.away = (not s.online or s.dead) and true or false

	if card.away then
		card.health:SetValue(0)
		card.power:SetValue(0)
		card.icon:SetVertexColor(0.35, 0.35, 0.35, faint)
	else
		card.health:SetValue(pct)
		local color = db.health == "class" and RAID_CLASS_COLORS[card.class or ""]
		local tint = parts.health.color
		if tint then
			card.health:SetStatusBarColor(tint[1], tint[2], tint[3])
		elseif color then
			card.health:SetStatusBarColor(color.r, color.g, color.b)
		else
			card.health:SetStatusBarColor(HealthColor(pct))
		end
		local maxMp = s.mpMax or 0
		card.power:SetValue(maxMp > 0 and (s.mp or 0) / maxMp or 0)
		tint = parts.power.color
		if tint then card.power:SetStatusBarColor(tint[1], tint[2], tint[3])
		elseif s.power == 1 then card.power:SetStatusBarColor(0.85, 0.1, 0.1)
		elseif s.power == 2 then card.power:SetStatusBarColor(1, 0.5, 0.25)
		elseif s.power == 3 then card.power:SetStatusBarColor(0.95, 0.85, 0.15)
		else card.power:SetStatusBarColor(0.15, 0.35, 1) end
		card.icon:SetVertexColor(1, 1, 1, faint)
	end
	-- Only the first letter fits on super compact icons.
	if label and card.layout.letters then label = string.sub(label, 1, 1) end
	card.status:SetText(words or label or "")

	if s.mark and parts.mark.show then
		SetRaidTargetIconTexture(card.mark, s.mark)
		local turn = Quarters(card.mark, parts.mark.angle)
		if turn > 0 then
			-- The marks are four to a row in one texture.
			local across, down = math.mod(s.mark - 1, 4) / 4, math.floor((s.mark - 1) / 4) / 4
			Turned(card.mark, turn, across, across + 0.25, down, down + 0.25)
		end
		card.mark:Show()
	else
		card.mark:Hide()
	end
	UpdatePortrait(card)
end

local function UpdateDebuff(card)
	local texture, count
	if card.fake then texture = card.fake.debuff else texture, count = UnitDebuff(card.unit, 1) end
	if texture and card.parts.debuff.show and not card.away then
		card.debuff:SetTexture(texture)
		card.debuff:Show()
		card.count:SetText((count and count > 1) and count or "")
	else
		card.debuff:Hide()
		card.count:SetText("")
	end
end

local function UpdateTarget()
	for i = 1, shown do
		local card = live[i]
		local on
		if card.fake then on = card.fake.target
		else on = UnitExists("target") and UnitIsUnit("target", card.unit) end
		if on and card.parts.select.show then card.select:Show() else card.select:Hide() end
	end
end

local function OpenMenu(card)
	-- The game has no menu for other people's pets.
	if card.fake or (card.pet and not UnitIsUnit(card.unit, "pet")) then return end
	dropdown.card = card
	HideDropDownMenu(1)
	ToggleDropDownMenu(1, nil, dropdown, "cursor")
end

local function InitMenu()
	local card = dropdown and dropdown.card
	if not card or not card.unit then return end
	local unit = card.unit
	if card.pet then
		UnitPopup_ShowMenu(dropdown, "PET", "pet")
		return
	end
	if UnitIsUnit(unit, "player") then
		UnitPopup_ShowMenu(dropdown, "SELF", "player")
		return
	end
	-- Members of your own group get the fuller party menu (whisper, follow, trade...).
	for i = 1, 4 do
		if UnitExists("party" .. i) and UnitIsUnit("party" .. i, unit) then
			UnitPopup_ShowMenu(dropdown, "PARTY", "party" .. i)
			return
		end
	end
	UnitPopup_ShowMenu(dropdown, "RAID", unit, card.name, card.raidIndex)
end

local function Card_OnClick()
	local unit = this.unit
	if this.fake or not unit then return end
	if arg1 == "RightButton" then
		if SpellIsTargeting() then SpellStopTargeting() else OpenMenu(this) end
	elseif SpellIsTargeting() then
		SpellTargetUnit(unit)
	elseif CursorHasItem() then
		if UnitIsUnit(unit, "player") then AutoEquipCursorItem() else DropItemOnUnit(unit) end
	elseif IsAltKeyDown() then
		AssistUnit(unit)
	else
		TargetUnit(unit)
	end
end

local ShowName

local function Card_OnEnter()
	this.hovered = true
	ShowName(this)
	if this.fake or not this.unit then return end
	if SetMouseoverUnit then SetMouseoverUnit(this.unit) end
	if not db.tooltips then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, this)
	GameTooltip:SetUnit(this.unit)
	GameTooltip:Show()
end

local function Card_OnLeave()
	this.hovered = nil
	ShowName(this)
	if SetMouseoverUnit then SetMouseoverUnit() end
	GameTooltip:Hide()
end

local FONTS = { game = STANDARD_TEXT_FONT, arial = "Fonts\\ARIALN.TTF", morpheus = "Fonts\\MORPHEUS.TTF", skurri = "Fonts\\skurri.ttf" }

local function Font(fs, size, face, outline)
	local path = FONTS[face or ""] or HasArt() and (WC3 .. "other\\fonts\\blq55.TTF") or STANDARD_TEXT_FONT
	outline = outline or "OUTLINE"
	if outline == "NONE" then outline = "" end
	if not fs:SetFont(path, size, outline) then fs:SetFont(STANDARD_TEXT_FONT, size, outline) end
end

local BAR_ART = {
	wc3 = ART .. "bar",
	game = "Interface\\TargetingFrame\\UI-StatusBar",
	skill = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar",
	flat = "Interface\\ChatFrame\\ChatFrameBackground",
}

local function MakeBar(card)
	local bar = CreateFrame("StatusBar", nil, card)
	bar:SetStatusBarTexture(BAR_ART.wc3)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	bar.art, bar.turn = "wc3", "HORIZONTAL"
	bar.back = bar:CreateTexture(nil, "BACKGROUND")
	return bar
end

-- A card is made of these parts. Each has a size, a point on something else it's attached
-- to ("to": another part or the card), and a parent it takes its scale and opacity from.
local PARTS = { "frame", "portrait", "health", "power", "name", "note", "status", "mark", "debuff", "count", "hint", "select" }
-- What each is called on the card itself, if that's different.
local REGIONS = { portrait = "icon", name = "label" }

local function Part(card, key)
	if key == "card" then return card end
	return card[REGIONS[key] or key]
end

local Resolve, SizeCard, Loops

do

-- The parts as they are without advanced mode. w is the card's width.
local function NormalParts(s, w)
	local bar = math.max(1, w - (s.margin or 4))
	-- Always leave enough of the picture to recognise on the smallest icons.
	local picture = math.max(s.icon * 0.4, s.icon - 2 * db.inset)
	return {
		frame = { w = s.icon, h = s.icon, point = "TOP", to = "card", rel = "TOP", x = 0, y = -1 },
		portrait = { w = picture, h = picture, point = "CENTER", to = "frame", rel = "CENTER", x = 0, y = 0 },
		health = { w = bar, h = s.health, point = "TOP", to = "card", rel = "TOP", x = 0, y = s.healthY },
		power = { w = bar, h = s.power or 1, point = "TOP", to = "card", rel = "TOP", x = 0,
			y = s.powerY or s.healthY - s.health - 2, show = s.power ~= nil },
		name = { w = w, font = s.nameSize, lines = s.nameLines or 1, point = "TOP", to = "card", rel = "TOP", x = 0,
			y = s.names and s.nameY or -s.h, show = s.names and true or false },
		note = { w = w, font = s.noteSize or 6, lines = 1, point = "TOP", to = "name", rel = "BOTTOM", x = 0, y = 1,
			parent = "name", alpha = 0.8, show = s.names and s.noteSize and true or false },
		status = { font = s.status, point = "CENTER", to = "portrait", rel = "CENTER", x = 0, y = 0 },
		mark = { w = s.badge, h = s.badge, point = "TOPRIGHT", to = "card", rel = "TOPRIGHT", x = -2, y = -1, show = db.marks },
		debuff = { w = s.badge - 1, h = s.badge - 1, point = "TOPRIGHT", to = "card", rel = "TOPRIGHT", x = -2,
			y = -s.icon + s.badge - 1, show = db.debuffs },
		count = { font = 8, point = "BOTTOMRIGHT", to = "debuff", rel = "BOTTOMRIGHT", x = 2, y = -1, parent = "debuff" },
		hint = { w = s.badge + 1, h = s.badge + 1, point = "TOPLEFT", to = "card", rel = "TOPLEFT", x = 1, y = -1 },
		select = { w = w - 2, h = s.h - 1, point = "TOPLEFT", to = "card", rel = "TOPLEFT", x = 1, y = 0, alpha = 0.45 },
	}
end

-- Whether following "to" or "parent" from a part never gets back to the card.
function Loops(parts, key, link)
	local at = key
	for i = 1, table.getn(PARTS) + 1 do
		at = parts[at] and parts[at][link] or "card"
		if at == "card" then return false end
	end
	return true
end

-- A card's parts with advanced mode's changes, worked out once for each size. Pets'
-- changes are for 100% pet scale, so the pet scale still works on top of them.
function Resolve(s)
	if s.done then return s.done end
	local scope, k = s.forPet and "pet." or "member.", s.forPet and db.petscale or 1
	local own = Tuned(scope .. "card")
	local scale = own.scale or 1
	local w, h = own.w and own.w * k or s.w, own.h and own.h * k or s.h
	local parts = NormalParts(s, w)
	parts.select.h = h - 1
	local done = { normal = NormalParts(s, w) }
	done.normal.select.h = h - 1
	for i = 1, table.getn(PARTS) do
		local key = PARTS[i]
		local part, changes = parts[key], Tuned(scope .. key)
		if part.show == nil then part.show = true end
		done.normal[key].show = part.show
		-- Its usual offsets mean nothing at another attach point.
		if changes.point or changes.to or changes.rel then part.x, part.y = 0, 0 end
		for property, value in pairs(changes) do
			if property == "w" or property == "h" or property == "x" or property == "y" or property == "font" then value = value * k end
			part[property] = value
		end
		done[key] = part
	end
	for i = 1, table.getn(PARTS) do
		local key = PARTS[i]
		if Loops(done, key, "to") then done[key].to = "card" end
		if Loops(done, key, "parent") then done[key].parent = "card" end
	end
	-- Scale, opacity and hiding pass from parents to their children.
	local ready = {}
	local function Inherit(key)
		if key == "card" then return scale, own.alpha or 1, true end
		local part = done[key]
		if not ready[key] then
			ready[key] = true
			local by, alpha, show = Inherit(part.parent or "card")
			local mine = by * (part.scale or 1)
			part.x, part.y = part.x * by, part.y * by
			if part.w then part.w = math.max(0.5, part.w * mine) end
			if part.h then part.h = math.max(0.5, part.h * mine) end
			if part.font then part.font = math.max(1, part.font * mine) end
			part.total, part.alpha, part.show = mine, alpha * (part.alpha or 1), show and part.show
		end
		return part.total, part.alpha, part.show
	end
	for i = 1, table.getn(PARTS) do Inherit(PARTS[i]) end
	done.card = { w = w * scale, h = h * scale }
	-- Changes to these mean drawing the portrait again.
	local tint = done.frame.color or NOTHING
	done.look = (done.portrait.show and "" or "hidden") .. (done.portrait.zoom or "") .. "@" .. (done.portrait.angle or "") .. (done.frame.art or "")
		.. (tint[1] or "") .. "," .. (tint[2] or "") .. "," .. (tint[3] or "")
	s.done = done
	return done
end

local function SetBar(bar, part)
	local art, turn, edge, color = part.art or "wc3", (part.fill == "up" or part.fill == "down") and "VERTICAL" or "HORIZONTAL", part.edge or 1, part.edgeColor or NOTHING
	if bar.art ~= art then
		bar.art = art
		bar:SetStatusBarTexture(BAR_ART[art])
	end
	if bar.turn ~= turn then
		bar.turn = turn
		bar:SetOrientation(turn)
	end
	-- Only ClassicAPI can fill from the other end.
	if bar.SetReverseFill then bar:SetReverseFill(part.fill == "left" or part.fill == "down") end
	bar.back:SetTexture(color[1] or 0, color[2] or 0, color[3] or 0, 1)
	bar.back:ClearAllPoints()
	bar.back:SetPoint("TOPLEFT", bar, "TOPLEFT", -edge, edge)
	bar.back:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", edge, -edge)
	bar:SetAlpha(part.alpha)
end

local function SetHome(region, frame, layer)
	region:SetParent(frame)
	region:SetDrawLayer(layer)
end

-- What's drawn over what. "back" is behind the portrait, "front" is above everything.
local function SetLayers(card, parts)
	local level = card:GetFrameLevel()
	local layered = false
	for i = 1, table.getn(PARTS) do
		if parts[PARTS[i]].layer then layered = true end
	end
	if not layered and not card.layered then return end
	card.layered = layered
	-- Bars are frames, so a bar behind the portrait needs everything else lifted over it.
	local lift = (parts.health.layer == "back" or parts.power.layer == "back") and 2 or 0
	if not card.front then
		card.front, card.middle = CreateFrame("Frame", nil, card), CreateFrame("Frame", nil, card)
		card.front:SetAllPoints(card)
		card.middle:SetAllPoints(card)
	end
	card.front:SetFrameLevel(level + 4 + lift)
	card.middle:SetFrameLevel(level + lift)
	card.over:SetFrameLevel(level + 2 + lift)
	card.modelRise = 1 + lift
	SetHome(card.back, lift > 0 and card.middle or card, "BORDER")
	for i = 1, table.getn(PARTS) do
		local key = PARTS[i]
		local region, layer = Part(card, key), parts[key].layer
		if key == "health" or key == "power" then
			region:SetFrameLevel(layer == "back" and level + 1 or level + 1 + lift + (layer == "front" and 3 or 0))
		elseif layer == "front" then
			SetHome(region, card.front, "OVERLAY")
			if key == "portrait" then card.modelRise = 5 + lift end
		elseif layer == "back" then
			SetHome(region, card, "BACKGROUND")
		elseif key == "portrait" then
			SetHome(region, lift > 0 and card.middle or card, "ARTWORK")
		elseif key == "frame" then
			SetHome(region, card.over, "ARTWORK")
		elseif key == "select" then
			SetHome(region, card, "BACKGROUND")
		elseif key == "name" or key == "note" then
			SetHome(region, lift > 0 and card.middle or card, "OVERLAY")
		else
			SetHome(region, card.over, "OVERLAY")
		end
	end
	if card.model then card.model:SetFrameLevel(level + card.modelRise) end
end

local STATIC = { frame = true, portrait = true, health = true, power = true, name = true, note = true, status = true, count = true }

function SizeCard(card, size)
	if card.layout == size then return end
	local parts = Resolve(size)
	card.layout, card.parts = size, parts
	card:SetWidth(parts.card.w)
	card:SetHeight(parts.card.h)
	SetLayers(card, parts)
	-- Let go of everything first, so two parts can swap which one follows the other.
	for i = 1, table.getn(PARTS) do Part(card, PARTS[i]):ClearAllPoints() end
	for i = 1, table.getn(PARTS) do
		local key = PARTS[i]
		local region, part = Part(card, key), parts[key]
		region:SetPoint(part.point, Part(card, part.to), part.rel, part.x, part.y)
		if part.font then
			Font(region, part.font, part.face, part.outline)
			if part.lines then
				region:SetWidth(part.w)
				region:SetHeight((part.font + 1) * part.lines)
				region:SetJustifyH(part.justify or "CENTER")
			end
		else
			region:SetWidth(part.w)
			region:SetHeight(part.h)
		end
		if STATIC[key] then
			if part.show then region:Show() else region:Hide() end
		end
	end
	for i = 1, table.getn(PARTS) do
		local region, angle = Part(card, PARTS[i]), parts[PARTS[i]].angle
		if region ~= card.icon then Spin(region, angle) end
	end
	Turned(card.frame, Quarters(card.frame, parts.frame.angle), 0, 1, 0, 1)
	Turned(card.debuff, Quarters(card.debuff, parts.debuff.angle), 0.08, 0.92, 0.08, 0.92)
	Turned(card.hint, Quarters(card.hint, parts.hint.angle), 0.08, 0.92, 0.08, 0.92)
	SetBar(card.health, parts.health)
	SetBar(card.power, parts.power)
	card.mark:SetAlpha(parts.mark.alpha)
	card.debuff:SetAlpha(parts.debuff.alpha)
	card.hint:SetAlpha(parts.hint.alpha)
	local c = parts.select.color or NOTHING
	card.select:SetTexture(c[1] or 0.2, c[2] or 1, c[3] or 0.2, parts.select.alpha)
	c = parts.status.color or NOTHING
	card.status:SetTextColor(c[1] or 1, c[2] or 0.35, c[3] or 0.25, parts.status.alpha)
	c = parts.count.color or NOTHING
	card.count:SetTextColor(c[1] or 1, c[2] or 1, c[3] or 1, parts.count.alpha)
	c = parts.note.color or NOTHING
	card.note:SetTextColor(c[1] or 0.75, c[2] or 0.75, c[3] or 0.75, parts.note.alpha)

	-- Fills the gap when the picture is inset from its frame.
	card.back:SetWidth(math.max(0.5, parts.frame.w - 3))
	card.back:SetHeight(math.max(0.5, parts.frame.h - 3))
	card.back:SetVertexColor(1, 1, 1, parts.frame.alpha)
	if parts.frame.show and parts.frame.fill ~= false then card.back:Show() else card.back:Hide() end
	if card.model then
		if card.model.RefreshCamera then card.model:RefreshCamera() else card.cameraDue = 4 end
	end
end

end -- of sizing cards

-- The first letters of a name, without cutting an accented letter in half.
local function Shorten(name, letters)
	local last = 0
	for i = 1, letters do
		last = last + 1
		while (string.byte(name, last + 1) or 0) >= 128 and string.byte(name, last + 1) < 192 do last = last + 1 end
	end
	return string.sub(name, 1, last)
end

-- Pets can show their owner's name too.
local function NameText(card)
	local name, owner, letters = card.name or "", card.owner, card.parts.name.letters or 0
	if letters > 0 then
		name, owner = Shorten(name, letters), owner and Shorten(owner, letters)
	end
	if not card.pet or not owner or db.petnames == "pet" then return name end
	if db.petnames == "inline" then return owner .. "'s " .. name end
	if db.petnames == "under" then return name .. "\n(" .. owner .. ")" end
	if db.petnames == "short" then return name .. " (" .. Shorten(owner, 3) .. ")" end
	if db.petnames == "small" or (db.petnames == "hover" and not card.hovered) then return name end
	return owner
end

function ShowName(card)
	local text = NameText(card)
	card.label:SetText(card.parts.name.upper and string.upper(text) or text)
	card.note:SetText(card.pet and card.owner or "")
end

local function MakeCard(pool, name, index)
	local card = CreateFrame("Button", name .. index, root)
	card.state = {}

	card.select = card:CreateTexture(nil, "BACKGROUND")
	card.select:Hide()

	card.back = card:CreateTexture(nil, "BORDER")
	card.back:SetTexture(0, 0, 0, 1)

	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetTexture(CLASS_ICONS)

	-- Everything drawn on top of the portrait sits on its own frame, above the 3D model.
	local over = CreateFrame("Frame", nil, card)
	over:SetAllPoints(card)
	over:SetFrameLevel(card:GetFrameLevel() + 2)
	card.over, card.modelRise = over, 1

	card.frame = over:CreateTexture(nil, "ARTWORK")
	card.frame:SetTexture(ART .. "frame")
	card.back:SetPoint("CENTER", card.frame, "CENTER", 0, 0)

	card.status = over:CreateFontString(nil, "OVERLAY")
	Font(card.status, 9)

	card.mark = over:CreateTexture(nil, "OVERLAY")
	card.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	card.mark:Hide()

	card.debuff = over:CreateTexture(nil, "OVERLAY")
	card.debuff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.debuff:Hide()

	card.count = over:CreateFontString(nil, "OVERLAY")
	Font(card.count, 8)

	-- Hunter prompt: Trueshot Aura missing, or Feign Death when you have aggro.
	card.hint = over:CreateTexture(nil, "OVERLAY")
	card.hint:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.hint:Hide()

	card.health = MakeBar(card)
	card.power = MakeBar(card)

	card.label = card:CreateFontString(nil, "OVERLAY")
	Font(card.label, 8)

	-- The owner's name in small, dim letters, for one of the pet name styles.
	card.note = card:CreateFontString(nil, "OVERLAY")
	Font(card.note, 6)

	card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	card:SetScript("OnClick", Card_OnClick)
	card:SetScript("OnEnter", Card_OnEnter)
	card:SetScript("OnLeave", Card_OnLeave)
	pool[index] = card
	return card
end

------------------------------------------------------------------------
-- Panel and theme
------------------------------------------------------------------------

-- Works out everything as if the art was upright, then turns it clockwise with its panel:
-- "point" of the texture on the frame's "to", with a size and offsets.
local NEXT = { TOPLEFT = "TOPRIGHT", TOP = "RIGHT", TOPRIGHT = "BOTTOMRIGHT", RIGHT = "BOTTOM", BOTTOMRIGHT = "BOTTOMLEFT",
	BOTTOM = "LEFT", BOTTOMLEFT = "TOPLEFT", LEFT = "TOP", CENTER = "CENTER" }

local function Pin(texture, turn, width, height, point, frame, to, x, y)
	for i = 1, turn do
		width, height, point, to, x, y = height, width, NEXT[point], NEXT[to], y, -x
	end
	texture:SetWidth(width)
	texture:SetHeight(height)
	texture:ClearAllPoints()
	texture:SetPoint(point, frame, to, x, y)
end

-- How many quarter turns the border art is turned.
local function ArtTurn() return tonumber(Tune("panel", "turn", "0")) / 90 end

local function Crop(texture, turn, art, fromU, toU, fromV, toV)
	local w, h = art[1], art[2]
	local left, right, top, bottom = art[3] / w, art[4] / w, art[5] / h, art[6] / h
	Turned(texture, turn, left + (right - left) * fromU, left + (right - left) * toU,
		top + (bottom - top) * fromV, top + (bottom - top) * toV)
end

-- The race picked in the options, or whichever theme WIIIUI is using. Its settings
-- can't be read while it's disabled, so remember the last theme seen.
local function ThemeName()
	if db.race then return db.race end
	if IsAddOnLoaded("WIIIUI") then
		db.lasttheme = wc3UI_Options and wc3UI_Options.theme or "orc"
	end
	return db.lasttheme or "nightelf"
end

-- WIIIUI's custom themes start from a copy of the orc art.
local function Race()
	local name = ThemeName()
	return THEMES[name] and name or "orc"
end

-- Each piece of art can be from another theme: "from" is its name, or nil for the usual one.
local function HasThemeArt(from)
	return THEMES[from or Race()].own or HasArt()
end

-- The files for the theme's top beam and side trim.
local function BeamFile(from)
	local race = from or Race()
	return THEMES[race].own and ART .. race .. "_beam" or WC3 .. (from or ThemeName()) .. "\\actionbar\\ext1"
end

local function SideFile(from)
	local race = from or Race()
	return THEMES[race].own and ART .. race .. "_side" or WC3 .. (from or ThemeName()) .. "\\bottom right\\BottomRight_Middle"
end

local function Tint(texture, tune)
	local c = tune.color or NOTHING
	texture:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, tune.alpha or 1)
end

-- One edge of the thin border: repeats the race's trim along the edge, centred on it.
local TRIM, TRIM_LENGTH, CORNER = 12, 96, 14
local ThinBorder, ApplyTheme

do

local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

local function TrimPiece(frame, pool, used, layer, file)
	local t = pool[used]
	if not t then
		t = frame:CreateTexture(nil, layer)
		pool[used] = t
	end
	t:SetDrawLayer(layer)
	t:SetTexture(ART .. file)
	t:ClearAllPoints()
	t:Show()
	return t
end

local function LayTrim(frame, pool, used, race, vertical, point, length, thick, x, y)
	local at = 0
	while at < length do
		local piece = math.min(TRIM_LENGTH, length - at)
		used = used + 1
		local t = TrimPiece(frame, pool, used, "ARTWORK", race .. (vertical and "_v" or "_h"))
		if vertical then
			t:SetTexCoord(0, 1, 0, piece / TRIM_LENGTH)
			t:SetWidth(thick)
			t:SetHeight(piece)
			t:SetPoint("TOP", frame, point, x, y - at)
		else
			t:SetTexCoord(0, piece / TRIM_LENGTH, 0, 1)
			t:SetWidth(piece)
			t:SetHeight(thick)
			t:SetPoint("LEFT", frame, point, x + at, y)
		end
		at = at + piece
	end
	return used
end

-- "tune" is advanced mode's changes; "out" moves the border away from the panel.
function ThinBorder(frame, pool, race, width, height, tune, turn)
	tune = tune or NOTHING
	race = tune.art or race
	local thick, out, corner = tune.w or TRIM, tune.out or 0, tune.corner or CORNER
	for i = 1, table.getn(pool) do pool[i]:Hide() end
	local used = LayTrim(frame, pool, 0, race, true, "TOPLEFT", height + 2 * out, thick, -out, out)
	used = LayTrim(frame, pool, used, race, true, "TOPRIGHT", height + 2 * out, thick, out, out)
	used = LayTrim(frame, pool, used, race, false, "TOPLEFT", width + 2 * out, thick, -out, out)
	used = LayTrim(frame, pool, used, race, false, "BOTTOMLEFT", width + 2 * out, thick, -out, -out)
	-- Vines just cross at the corners; the others get a stud, plate or skull.
	if race ~= "nightelf" and tune.corners ~= false then
		for i = 1, 4 do
			used = used + 1
			local t = TrimPiece(frame, pool, used, "OVERLAY", race .. "_c")
			Turned(t, turn or 0, 0, 1, 0, 1)
			t:SetWidth(corner)
			t:SetHeight(corner)
			t:SetPoint("CENTER", frame, CORNERS[i], (i == 1 or i == 3) and -out or out, i < 3 and out or -out)
		end
	end
	for i = 1, used do Tint(pool[i], tune) end
end

-- One edge of the four-sided border, made of whole pieces that are mirrored in turn so
-- their ends meet. The outer side of the beam always faces out.
local function LayRail(frame, pool, used, turn, edge, file, art, info, length, scale, from, drop)
	local w, h = info.beam[1], info.beam[2]
	local out, into = art[3] / h, art[4] / h
	local thick = (art[4] - art[3]) * scale
	local count = math.max(1, math.floor(length / ((art[2] - art[1]) * scale) + 0.5))
	local step = length / count
	local vertical = edge == "LEFT" or edge == "RIGHT"
	for i = 1, count do
		used = used + 1
		local t = pool[used]
		if not t then
			t = frame:CreateTexture(nil, "BORDER")
			pool[used] = t
		end
		t:SetDrawLayer(vertical and "BORDER" or "ARTWORK")
		t:SetTexture(file)
		local a, b = art[1] / w, art[2] / w
		if math.floor(i / 2) * 2 == i then a, b = b, a end
		local at = from + (i - 1) * step
		-- The sides are the top edge turned a quarter, and mirrored so the pieces still meet.
		if edge == "LEFT" then
			Turned(t, math.mod(turn + 3, 4), b, a, out, into)
			Pin(t, turn, thick, step, "TOPRIGHT", frame, "TOPLEFT", drop, -at)
		elseif edge == "RIGHT" then
			Turned(t, math.mod(turn + 1, 4), a, b, out, into)
			Pin(t, turn, thick, step, "TOPLEFT", frame, "TOPRIGHT", -drop, -at)
		elseif edge == "TOP" then
			Turned(t, turn, a, b, out, into)
			Pin(t, turn, step, thick, "BOTTOMLEFT", frame, "TOPLEFT", at, -drop)
		else
			Turned(t, turn, a, b, into, out)
			Pin(t, turn, step, thick, "TOPLEFT", frame, "BOTTOMLEFT", at, drop)
		end
		t:Show()
	end
	return used
end

local function FrameArt(frame, pool, width, height)
	local tune = Tuned("rails")
	local race = tune.art or Race()
	local info, rail = THEMES[race], RAILS[race]
	local file = BeamFile(tune.art)
	-- Smaller sizes get thinner beams.
	local k = PanelWidth(size) / PanelWidth(NORMAL) * (tune.scale or 1)
	local out = tune.out or 0
	local scale, drop = rail.scale * k, rail.drop * k - out
	local art = rail.side
	-- The top and bottom reach a little past the outside of the sides.
	local over = (art[4] - art[3]) * scale - drop + 4 * k
	local used, turn = 0, ArtTurn()
	if turn == 1 or turn == 3 then width, height = height, width end
	-- The switches are for the panel's edges, whichever edge of the art is there.
	local function Wanted(edge)
		for i = 1, turn do edge = NEXT[edge] end
		return tune[string.lower(edge)] ~= false
	end
	if Wanted("LEFT") then used = LayRail(frame, pool, used, turn, "LEFT", file, art, info, height, scale, 0, drop) end
	if Wanted("RIGHT") then used = LayRail(frame, pool, used, turn, "RIGHT", file, art, info, height, scale, 0, drop) end
	local long, longDrop = rail.long or art, (rail.longDrop or rail.drop) * k - out
	if Wanted("TOP") then used = LayRail(frame, pool, used, turn, "TOP", file, long, info, width + over * 2, scale, -over, longDrop) end
	if Wanted("BOTTOM") then used = LayRail(frame, pool, used, turn, "BOTTOM", file, long, info, width + over * 2, scale, -over, longDrop) end
	local corner = rail.corner
	if corner and tune.corners ~= false and Wanted("TOP") then
		used = used + 1
		local t = pool[used]
		if not t then
			t = frame:CreateTexture(nil, "OVERLAY")
			pool[used] = t
		end
		t:SetDrawLayer("OVERLAY")
		t:SetTexture(file)
		Turned(t, turn, corner[1] / info.beam[1], corner[2] / info.beam[1], corner[3] / info.beam[2], corner[4] / info.beam[2])
		-- Lined up with the top edge, so the beam runs on from it.
		Pin(t, turn, (corner[2] - corner[1]) * scale, (corner[4] - corner[3]) * scale,
			"TOPLEFT", frame, "TOPLEFT", -over - 3 * k, (long[4] - long[3]) * scale - longDrop)
		t:Show()
	end
	for i = 1, used do Tint(pool[i], tune) end
end

-- The panel's dark background, which can have its own colour.
local function PaintBackground(frame)
	local c = Tune("panel", "color", NOTHING)
	frame:SetBackdropColor(c[1] or 0, c[2] or 0, c[3] or 0, db.nobg and 0 or db.dark)
end

-- The pet window is too small for the usual beam, so it gets the thin border instead.
local function ApplyPetTheme()
	if not petWidth then return end
	local border, race = Border(), Race()
	local look = ThemeName() .. size.key .. petWidth .. "x" .. petHeight .. border .. (db.nobg and "clear" or db.dark) .. "r" .. revision
	if look == petLook then return end
	petLook = look
	PaintBackground(petRoot)
	for i = 1, table.getn(petThin) do petThin[i]:Hide() end
	for i = 1, table.getn(petRails) do petRails[i]:Hide() end
	if border == "frame" and HasThemeArt(Tuned("rails").art) then
		FrameArt(petRoot, petRails, petWidth, petHeight)
	elseif border ~= "none" then
		ThinBorder(petRoot, petThin, race, petWidth, petHeight, Tuned("thin"), ArtTurn())
	end
end

-- The beam along the top of the art.
local function LayBeam(k, turn, width)
	local tune = Tuned("beam")
	if tune.show ~= false and HasThemeArt(tune.art) then
		local info = THEMES[tune.art or Race()]
		local art, extra = info.beam, tune.w or 28 * k
		beam:SetTexture(BeamFile(tune.art))
		Crop(beam, turn, art, tune.mirror and 1 or 0, tune.mirror and 0 or 1, 0, 1)
		-- Pets next to their owners widen the panel; the beam gets longer, not thicker.
		Pin(beam, turn, math.max(1, width + extra), (PanelWidth(size) + 28 * k) * (art[6] - art[5]) / (art[4] - art[3]) * (tune.scale or 1),
			"BOTTOM", root, "TOP", (info.shift or 0) * k, -info.drop * k)
		-- Your own offsets are the same whichever way the art is turned.
		if tune.x or tune.y then
			local point, frame, to, x, y = beam:GetPoint(1)
			beam:SetPoint(point, frame, to, x + (tune.x or 0), y + (tune.y or 0))
		end
		Tint(beam, tune)
		beam:Show()
	else
		beam:Hide()
	end
end

-- Trim down both sides, repeated instead of stretched.
local function LaySides(k, turn, height)
	local tune = Tuned("sides")
	if tune.show == false or not HasThemeArt(tune.art) then return end
	local info = THEMES[tune.art or Race()]
	local art, sideW = info.side, tune.w or info.sideW * k
	local pieceH = sideW * (art[6] - art[5]) / (art[4] - art[3])
	local x, top, length = 2 - (tune.x or 0), tune.y or 0, height + (tune.h or 0)
	local used, y = 0, 0
	while y < length do
		local h = length - y
		if h > pieceH then h = pieceH end
		for side = 1, 2 do
			used = used + 1
			local t = sides[used]
			if not t then
				t = root:CreateTexture(nil, "ARTWORK")
				sides[used] = t
			end
			t:SetTexture(SideFile(tune.art))
			if side == 1 then
				Crop(t, turn, art, 0, 1, 0, h / pieceH)
				Pin(t, turn, sideW, h, "TOPRIGHT", root, "TOPLEFT", x, top - y)
			else
				Crop(t, turn, art, 1, 0, 0, h / pieceH)
				Pin(t, turn, sideW, h, "TOPLEFT", root, "TOPRIGHT", -x, top - y)
			end
			Tint(t, tune)
			t:Show()
		end
		y = y + h
	end
end

function ApplyTheme()
	ApplyPetTheme()
	local width, height = currentWidth, currentHeight
	local name = ThemeName()
	local border = Border()
	local look = name .. width .. "x" .. height .. size.key .. border .. (db.nobg and "clear" or db.dark) .. "r" .. revision
	if look == currentLook then return end
	currentLook = look

	for i = 1, table.getn(sides) do sides[i]:Hide() end
	for i = 1, table.getn(thin) do thin[i]:Hide() end
	for i = 1, table.getn(rails) do rails[i]:Hide() end
	if border == "frame" and not HasThemeArt(Tuned("rails").art) then border = "theme" end
	-- The drag strip: the whole beam, or just the top edge.
	handle:SetHeight((border == "theme" and ArtTurn() == 0 or border == "frame") and 24 or TRIM)
	PaintBackground(root)
	local edge = Tune("panel", "edgeColor", NOTHING)
	root:SetBackdropBorderColor(edge[1] or 0.45, edge[2] or 0.42, edge[3] or 0.36, (border == "theme" and not db.nobg) and 1 or 0)
	if border ~= "theme" then
		beam:Hide()
		if border == "vines" then ThinBorder(root, thin, Race(), width, height, Tuned("thin"), ArtTurn()) end
		if border == "frame" then FrameArt(root, rails, width, height) end
		return
	end
	-- A narrower panel gets a proportionally smaller beam and trim.
	local k, turn = PanelWidth(size) / PanelWidth(NORMAL), ArtTurn()
	if turn == 1 or turn == 3 then width, height = height, width end
	LayBeam(k, turn, width)
	LaySides(k, turn, height)
end

end -- of the theme art

local Within, Corner, Offsets, Place, PlacePets, Redock, Hold, StopPetDrag, StopDrag

do

-- Room for the four-sided border, where nothing has been moved yet.
local function FrameRoom()
	return Border() == "frame" and HasThemeArt() and 30 * PanelWidth(size) / PanelWidth(NORMAL) or 0
end

-- What the panels can be attached to, besides the main panel for the pet window.
local ANCHORS = { screen = "UIParent", player = "PlayerFrame", target = "TargetFrame", minimap = "MinimapCluster", chat = "ChatFrame1" }

-- Whether a frame is another one, or somewhere inside it.
function Within(frame, outer)
	for i = 1, 100 do
		if not frame then return false end
		if frame == outer then return true end
		frame = frame.GetParent and frame:GetParent()
	end
	return true
end

-- The frame a panel is attached to. One that doesn't exist (yet) counts as the screen.
local function Anchor(place, frame)
	if place.to == "panel" then return root end
	local anchor = getglobal(place.to == "other" and place.frame ~= "" and place.frame or ANCHORS[place.to] or "UIParent")
	if type(anchor) ~= "table" or type(anchor.GetFrameLevel) ~= "function" or Within(anchor, frame) then return UIParent end
	return anchor
end

-- The corner everything starts from, and the panel grows away from.
function Corner() return Spacing().corner end

local function Held(place) return place.point == "auto" and Corner() or place.point end

-- Where a point of a frame is on the screen, in UIParent's units.
local function PointOf(frame, point)
	local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local left, right, top, bottom = (frame:GetLeft() or 0) * k, (frame:GetRight() or 0) * k, (frame:GetTop() or 0) * k, (frame:GetBottom() or 0) * k
	local x, y = (left + right) / 2, (top + bottom) / 2
	if string.find(point, "LEFT") then x = left elseif string.find(point, "RIGHT") then x = right end
	if string.find(point, "TOP") then y = top elseif string.find(point, "BOTTOM") then y = bottom end
	return x, y
end

-- The offsets that keep a panel where it is now, attached another way.
function Offsets(frame, place)
	local x, y = PointOf(frame, Held(place))
	local toX, toY = PointOf(Anchor(place, frame), place.rel)
	return math.floor(x - toX + 0.5), math.floor(y - toY + 0.5)
end

-- Makes a panel part of what it's attached to, or of the screen again.
local function Adopt(frame, place)
	local parent = place and place.follow and Anchor(place, frame) or UIParent
	if frame:GetParent() ~= parent then
		frame:SetParent(parent)
		-- A new parent brings its own.
		frame:SetFrameStrata("LOW")
		frame:SetFrameLevel(frame.usual)
	end
	-- The pet window gets the main panel's scale through it.
	frame:SetScale(parent == root and 1 or db.scale)
	frame:ClearAllPoints()
end

local function Attach(frame, place)
	local anchor, k = Anchor(place, frame), UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	-- The game refuses if the anchor is itself attached to this panel.
	if not pcall(frame.SetPoint, frame, Held(place), anchor, place.rel, place.x * k, place.y * k) then
		anchor = UIParent
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
	frame.anchor = anchor
end

-- Saves where a panel was dragged to, if advanced mode has attached it to something.
local function Dropped(frame, key)
	local place = db.adv.all and db.adv.all[key]
	if place then place.x, place.y = Offsets(frame, place) end
	return place
end

function Place()
	local place = db.adv.all and db.adv.all.place
	Adopt(root, place)
	if place then
		Attach(root, place)
	elseif db.x then
		root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x / db.scale, db.y / db.scale)
	else
		root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24 / db.scale + FrameRoom(), -150 / db.scale)
	end
end

-- Under the main panel until it's been moved.
function PlacePets()
	local place = db.adv.all and db.adv.all.petplace
	Adopt(petRoot, place)
	if place then
		Attach(petRoot, place)
	elseif db.petx then
		petRoot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.petx / db.scale, db.pety / db.scale)
	else
		petRoot:SetPoint("TOPLEFT", root, "BOTTOMLEFT", 0, -16 - 2 * FrameRoom())
	end
end

-- Frames made after this addon loaded, or by an addon that loads on demand.
function Redock()
	for key, frame in pairs({ place = root, petplace = petRoot }) do
		local place = db.adv.all and db.adv.all[key]
		if place and not frame.moving and frame.anchor ~= Anchor(place, frame) then
			Place()
			PlacePets()
			return
		end
	end
end

-- After the panel's directions may have changed: keeps it where it is, but held by the
-- corner it grows away from now. "before" is the corner it was held by.
function Hold(before)
	local place, after = db.adv.all and db.adv.all.place, Corner()
	if place and place.point ~= "auto" then return end
	if not place then
		-- Without advanced mode it's always held by its top left.
		before = "TOPLEFT"
		if after == before then return end
		local left, top = db.x, db.y and db.y - UIParent:GetHeight()
		if not left then left, top = 24 + FrameRoom() * db.scale, -150 end
		place = { point = "auto", to = "screen", rel = "TOPLEFT", x = left, y = top }
		db.adv.all = db.adv.all or {}
		db.adv.all.place = place
	end
	local k = root:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local function Right(point) return string.find(point, "RIGHT") and root:GetWidth() * k or 0 end
	local function Down(point) return string.find(point, "BOTTOM") and root:GetHeight() * k or 0 end
	place.x, place.y = place.x + Right(after) - Right(before), place.y - Down(after) + Down(before)
end

function StopPetDrag()
	if not petRoot.moving then return end
	petRoot.moving = nil
	petRoot:StopMovingOrSizing()
	if not Dropped(petRoot, "petplace") then
		db.petx, db.pety = petRoot:GetLeft() * db.scale, petRoot:GetTop() * db.scale
	end
	PlacePets()
end

function StopDrag()
	if not root.moving then return end
	root.moving = nil
	root:StopMovingOrSizing()
	if not Dropped(root, "place") then
		db.x, db.y = root:GetLeft() * db.scale, root:GetTop() * db.scale
	end
	Place()
end

end -- of placing

-- The game's own frames that this panel stands in for: the party frames and
-- Turtle's raid frames. They're only hidden, so their settings stay as they are.
local DEFAULT_FRAMES = { "PartyMemberBackground", "GroupPetsClusterFrame" }
for i = 1, 4 do table.insert(DEFAULT_FRAMES, "PartyMemberFrame" .. i) end
for i = 1, 8 do table.insert(DEFAULT_FRAMES, "GroupClusterFrame" .. i) end

local function Replacing()
	if not active or db.keepdefault then return false end
	-- Turtle's frames are unlocked: let the player see what they're moving.
	return not (GroupFrame and GroupFrame.IsMouseEnabled and GroupFrame:IsMouseEnabled())
end

local function HideDefaults()
	if not Replacing() then return end
	for i = 1, table.getn(DEFAULT_FRAMES) do
		local f = getglobal(DEFAULT_FRAMES[i])
		if f and f:IsShown() then f:Hide() end
	end
end

-- The game's own functions decide what to show, so its settings are respected.
local function RestoreDefaults()
	if RaidOptionsFrame_UpdatePartyFrames then RaidOptionsFrame_UpdatePartyFrames() end
	if GROUP_ENABLED == "1" and GroupFrame_Update then
		GroupFrame_Update()
		if GroupMemberFrame_UpdateRaidIcons then GroupMemberFrame_UpdateRaidIcons() end
	end
end

-- The strip along a panel's top edge: shift-drag to move, right-click for options.
local function MakeHandle(frame, stop)
	local h = CreateFrame("Frame", nil, frame)
	h:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, -5)
	h:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, -5)
	h:SetHeight(24)
	h:EnableMouse(true)
	h:RegisterForDrag("LeftButton")
	h:SetScript("OnDragStart", function()
		if IsShiftKeyDown() and not db.locked then
			frame.moving = true
			frame:StartMoving()
		end
	end)
	h:SetScript("OnDragStop", stop)
	h:SetScript("OnHide", stop)
	h:SetScript("OnMouseUp", function()
		if arg1 == "RightButton" then ToggleOptions() end
	end)
	h:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_TOPLEFT")
		GameTooltip:SetText((db.locked and "" or "Shift-drag to move\n") .. "Right-click for options")
		GameTooltip:Show()
	end)
	h:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return h
end

local function Build()
	root = CreateFrame("Frame", "WIIIUI_RaidPanel", UIParent)
	root:SetFrameStrata("LOW")
	root:SetWidth(PanelWidth(size))
	root:SetHeight(size.h + size.pad * 2)
	root:SetMovable(true)
	root:SetClampedToScreen(true)
	root:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 10,
		insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	root:SetBackdropColor(0, 0, 0, 0.8)
	root:SetBackdropBorderColor(0.45, 0.42, 0.36)
	root:Hide()

	-- The beam is on its own frame so it draws over the cards' tops.
	handle = MakeHandle(root, StopDrag)

	petRoot = CreateFrame("Frame", "WIIIUI_RaidPetPanel", UIParent)
	petRoot:SetFrameStrata("LOW")
	petRoot:SetWidth(size.w)
	petRoot:SetHeight(size.h)
	petRoot:SetMovable(true)
	petRoot:SetClampedToScreen(true)
	root.usual, petRoot.usual = root:GetFrameLevel(), petRoot:GetFrameLevel()
	petRoot:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
	petRoot:Hide()
	MakeHandle(petRoot, StopPetDrag):SetHeight(TRIM)

	beam = handle:CreateTexture(nil, "ARTWORK")

	root.groups = {}
	for i = 1, 9 do
		local fs = root:CreateFontString(nil, "OVERLAY")
		Font(fs, 10)
		fs:SetTextColor(1, 0.82, 0.2)
		root.groups[i] = fs
	end
	root.petIcon = root:CreateTexture(nil, "OVERLAY")
	root.petIcon:Hide()

	dropdown = CreateFrame("Frame", "WIIIUI_RaidDropDown", UIParent, "UIDropDownMenuTemplate")
	UIDropDownMenu_Initialize(dropdown, InitMenu, "MENU")
	if UnitPopupFrames then table.insert(UnitPopupFrames, "WIIIUI_RaidDropDown") end

	-- The game shows its frames again on every roster change.
	for i = 1, table.getn(DEFAULT_FRAMES) do
		local f = getglobal(DEFAULT_FRAMES[i])
		if f then
			local old = f:GetScript("OnShow")
			f:SetScript("OnShow", function()
				if old then old() end
				if Replacing() then this:Hide() end
			end)
		end
	end
	Place()
	PlacePets()
end

------------------------------------------------------------------------
-- Roster
------------------------------------------------------------------------

local UpdateRoster

do -- a block, because Lua allows only 200 locals at once in a file

local function TestRoster()
	local list = {}
	local classes = { "WARRIOR", "HUNTER", "ROGUE", "DRUID", "PRIEST", "MAGE", "WARLOCK", "PALADIN" }
	local names = { "Bearwall", "Esix", "Shivs", "Mosspaw", "Lunara", "Frostine", "Hexby", "Dawnmane" }
	for i = 1, testing do
		local c = i - math.floor((i - 1) / 8) * 8
		local power = 0
		if classes[c] == "WARRIOR" then power = 1 elseif classes[c] == "ROGUE" then power = 3 end
		local seed = i * 37 - math.floor(i * 37 / 100) * 100
		local s = { online = i ~= 19, dead = i == 13, hp = i == 13 and 0 or 25 + seed * 0.75, hpMax = 100,
			mp = 100 - seed * 0.6, mpMax = 100, power = power, range = i ~= 9 and i ~= 17 }
		if i == 1 then s.mark = 8; s.aggro = true; s.target = true end
		if i == 3 then s.hint = "Interface\\Icons\\Ability_TrueShot" end
		if i == 4 then s.debuff = "Interface\\Icons\\Spell_Shadow_ShadowWordPain" end
		table.insert(list, { fake = s, name = names[c], class = classes[c], group = math.floor((i - 1) / 5) + 1 })
		if db.pets ~= "off" and (classes[c] == "HUNTER" or classes[c] == "WARLOCK") then
			local hunter = classes[c] == "HUNTER"
			table.insert(list, { pet = true, name = hunter and "Ashpaw" or "Zaljub", owner = names[c], class = classes[c], group = math.floor((i - 1) / 5) + 1,
				fake = { online = true, hp = 100 - seed * 0.5, hpMax = 100, mp = 80, mpMax = 100, power = hunter and 2 or 0,
					range = s.range, family = hunter and "Cat" or "Voidwalker" } })
		end
	end
	return list
end

-- Adds a member's pet right after them. Your own is always "pet", which gets every event.
local function AddPet(list, unit, class, group, owner)
	if db.pets == "off" or not UnitExists(unit) then return end
	if UnitIsUnit(unit, "pet") then unit = "pet" end
	table.insert(list, { unit = unit, pet = true, name = UnitName(unit), owner = owner, class = class, group = group })
end

local function RealRoster()
	local list = {}
	local raid = GetNumRaidMembers()
	if raid > 0 then
		for i = 1, raid do
			local name, _, group, _, _, class = GetRaidRosterInfo(i)
			if name then
				table.insert(list, { unit = "raid" .. i, name = name, class = class, group = group, raidIndex = i })
				AddPet(list, "raidpet" .. i, class, group, name)
			end
		end
	elseif GetNumPartyMembers() > 0 and db.party then
		local _, class = UnitClass("player")
		table.insert(list, { unit = "player", name = UnitName("player"), class = class, group = 1 })
		AddPet(list, "pet", class, 1, UnitName("player"))
		for i = 1, 4 do
			local unit = "party" .. i
			if GetPartyMember(i) then
				_, class = UnitClass(unit)
				table.insert(list, { unit = unit, name = UnitName(unit), class = class, group = 1 })
				AddPet(list, "partypet" .. i, class, 1, UnitName(unit))
			end
		end
	end
	return list
end

local function ClearCards(pool, from)
	for i = from, table.getn(pool) do
		pool[i].unit, pool[i].face, pool[i].hovered = nil, nil, nil
		pool[i]:Hide()
	end
end

-- A group's number, centred on x, y.
local function LabelGroup(fs, g, corner, x, y)
	local tune = Tuned("numbers")
	local c = tune.color or NOTHING
	Font(fs, tune.font or 10, tune.face, tune.outline)
	fs:SetTextColor(c[1] or 1, c[2] or 0.82, c[3] or 0.2, tune.alpha or 1)
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", root, corner, x + (tune.x or 0), y + (tune.y or 0))
	Spin(fs, tune.angle)
	-- "Group #" and so on.
	fs:SetText(tune.text and string.gsub(tune.text, "#", g) or g)
	fs:Show()
end

-- The pet group's label, in place of its number: a paw, an icon or a word.
local function LabelPets(fs, space, x, y)
	local icon, kind, tune = root.petIcon, db.petlabel, Tuned("petlabel")
	local c = tune.color or NOTHING
	icon:Hide()
	fs:Hide()
	if tune.show == false then return end
	x, y = x + (tune.x or 0), y + (tune.y or 0)
	if kind ~= "paw" and kind ~= "icon" then
		if kind == "text" or tune.font or tune.face or tune.outline then
			Font(fs, tune.font or (kind == "text" and 8 or 10), tune.face, tune.outline)
		end
		if tune.color or tune.alpha then fs:SetTextColor(c[1] or 1, c[2] or 0.82, c[3] or 0.2, tune.alpha or 1) end
		fs:ClearAllPoints()
		if kind == "text" and not space.columns then
			fs:SetPoint(space.toRight and "LEFT" or "RIGHT", root, space.corner, (space.toRight and 3 or -3) + (tune.x or 0), y)
		else
			fs:SetPoint("CENTER", root, space.corner, x, y)
		end
		if kind == "text" then fs:SetText(tune.text or "Pets") end
		Spin(fs, tune.angle)
		fs:Show()
		return
	end
	local side = tune.w or math.min(12, size.petcard.icon)
	if kind == "paw" then
		icon:SetTexture(ART .. "paw")
		Turned(icon, Quarters(icon, tune.angle), 0, 1, 0, 1)
	else
		icon:SetTexture("Interface\\Icons\\Ability_Hunter_Pet_Bear")
		Turned(icon, Quarters(icon, tune.angle), 0.08, 0.92, 0.08, 0.92)
	end
	Spin(icon, tune.angle)
	Tint(icon, tune)
	icon:SetWidth(side)
	icon:SetHeight(side)
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", root, space.corner, x, y)
	icon:Show()
end

-- Everything UpdateRoster needs to know about spacing. Groups are normally rows. If the
-- members run up or down the groups are columns, with the numbers at their start.
-- Everything is measured from "corner", where the first member is.
function Spacing()
	local tune = Tuned("panel")
	local members, groups = tune.members or "right", tune.groups
	local s = { columns = members == "up" or members == "down", numbers = Tune("numbers", "show", db.numbers),
		gap = tune.gap or 0, groupGap = tune.groupGap or 0, petGap = tune.petGap or 0 }
	-- Groups can't go the same way as their members.
	if s.columns then
		if groups ~= "left" then groups = "right" end
	elseif groups ~= "up" then
		groups = "down"
	end
	s.members, s.groups = members, groups
	s.toRight, s.down = members ~= "left" and groups ~= "left", members ~= "up" and groups ~= "up"
	s.corner = (s.down and "TOP" or "BOTTOM") .. (s.toRight and "LEFT" or "RIGHT")
	-- The numbers need room on the side the groups start from.
	local first, above = s.columns and size.pad or size.gutter, s.columns and s.numbers and 10 or 0
	s.left, s.right = tune.left or (s.toRight and first or size.pad), tune.right or (s.toRight and size.pad or first)
	s.top, s.bottom = tune.top or size.pad + (s.down and above or 0), tune.bottom or size.pad + (s.down and 0 or above)
	s.startX, s.startY = s.toRight and s.left or s.right, s.down and s.top or s.bottom
	return s
end

-- The number of each group, beside its row or above its column.
local function PlaceLabels(space, row, rows, start, side, deep, petsAt, petDeep)
	for g = 1, 9 do
		local fs = root.groups[g]
		if row[g] and (rows > 1 or row[9]) and space.numbers then
			local x, y = size.gutter / 2 + 2, nil
			local at, height, icon = side + (row[g] - 1) * (deep + space.groupGap), deep, size.icon
			if g == 9 then at, height, icon = petsAt, petDeep, size.petcard.icon end
			if space.columns then
				x, y = at + height / 2, start - 5
			else
				-- Level with the portraits, which are at the top of the row.
				y = at + icon / 2 + 1
				if not space.down then y = at + height - icon / 2 - 1 end
			end
			x, y = space.toRight and x or -x, space.down and -y or y
			LabelGroup(fs, g, space.corner, x, y)
			if g == 9 then LabelPets(fs, space, x, y) end
		else
			fs:Hide()
			if g == 9 then root.petIcon:Hide() end
		end
	end
end

-- "long" and "across" are the size of all the groups; "petsFrom" is where group 9 starts.
local function SizePanels(space, long, across, petsFrom, petLines, petLong, petDeep, perLine, pets, petPad)
	local columns, gap, groupGap = space.columns, space.gap, space.groupGap
	if petLines > 0 then across = petsFrom + petLines * (petDeep + groupGap) - groupGap end
	currentWidth = space.left + (columns and across or long) + space.right
	currentHeight = space.top + (columns and long or across) + space.bottom
	root:SetWidth(currentWidth)
	root:SetHeight(currentHeight)
	if db.pets == "window" and pets > 0 then
		long, across = math.min(perLine, pets) * (petLong + gap) - gap, math.ceil(pets / perLine) * (petDeep + groupGap) - groupGap
		petWidth = petPad * 2 + (columns and across or long)
		petHeight = petPad * 2 + (columns and long or across)
		petRoot:SetWidth(petWidth)
		petRoot:SetHeight(petHeight)
		petRoot:Show()
	else
		petRoot:Hide()
	end
end

function UpdateRoster()
	rosterDirty = false
	local list = testing and TestRoster() or RealRoster()
	local wasActive = active
	shown = table.getn(list)
	active = shown > 0
	unitCard, nameCard = {}, {}

	live = {}
	if not active then
		root:Hide()
		petRoot:Hide()
		ClearCards(cards, 1)
		ClearCards(petCards, 1)
		if wasActive and not db.keepdefault then RestoreDefaults() end
		return
	end

	-- "deep" is a group's size across: a row's height, or a column's width. "long" is the
	-- other way, and the longest group so far.
	local space = Spacing()
	local columns, gap, groupGap = space.columns, space.gap, space.groupGap
	local cell, near, petCell = Resolve(size).card, Resolve(size.pet).card, Resolve(size.petcard).card
	local deep, petLong, petDeep = columns and cell.w or cell.h, columns and petCell.h or petCell.w, columns and petCell.w or petCell.h
	local start, side = columns and space.startY or space.startX, columns and space.startX or space.startY

	-- Empty groups take no space.
	local filled, row, rows, long = {}, {}, 0, 5 * (columns and cell.h or cell.w) + 4 * gap
	for i = 1, shown do filled[list[i].group] = 0 end
	for g = 1, 8 do
		if filled[g] then rows = rows + 1; row[g] = rows end
	end
	-- Pets can be a ninth group after the others, with as many to a line as fit.
	local petLines, perLine, petCount = 0, Tune("petgroup", "perline", size.petcard.perLine), 0
	for i = 1, shown do
		if list[i].pet then petCount = petCount + 1 end
	end
	if db.pets == "owner" and petCount > 0 then
		deep = columns and math.max(deep, near.w) or math.max(deep, size.pet.drop + near.h)
	elseif db.pets == "group" and petCount > 0 then
		perLine = Tune("petgroup", "perline", math.max(1, math.floor((long + gap) / (petLong + gap) + 0.001)))
		petLines = math.ceil(petCount / perLine)
		long = math.max(long, math.min(perLine, petCount) * (petLong + gap) - gap)
		row[9] = rows + 1
	end
	local petsAt = side + rows * (deep + groupGap) + space.petGap
	PlaceLabels(space, row, rows, start, side, deep, petsAt, petDeep)

	local members, pets, petPad = 0, 0, Tune("petgroup", "pad", size.pad)
	for i = 1, shown do
		local m = list[i]
		local card, layout, anchor, x, y = nil, size, root, nil, nil
		if m.pet then
			pets = pets + 1
			card = petCards[pets] or MakeCard(petCards, "WIIIUI_RaidPetCard", pets)
		else
			members = members + 1
			card = cards[members] or MakeCard(cards, "WIIIUI_RaidCard", members)
		end
		-- "along" runs down the group, "across" from group to group.
		local along, across
		if m.pet and db.pets ~= "owner" then
			layout = size.petcard
			local line = math.floor((pets - 1) / perLine)
			along, across = (pets - 1 - line * perLine) * (petLong + gap), line * (petDeep + groupGap)
			if db.pets == "window" then
				anchor = petRoot
				along, across = along + petPad, across + petPad
			else
				along, across = along + start, across + petsAt
			end
		else
			along, across = start + filled[m.group], side + (row[m.group] - 1) * (deep + groupGap)
			local own, drop = cell, 0
			if m.pet then
				layout, own = size.pet, near
				if not columns then along, drop = along - layout.near, layout.drop end
			end
			-- Rows are lined up by the tops of their cards, also when they start at the bottom.
			if not columns then across = across + (space.down and drop or deep - drop - own.h) end
			if columns then across = across + (deep - own.w) / 2 end
			filled[m.group] = filled[m.group] + (columns and own.h or own.w) + gap
			long = math.max(long, filled[m.group] - gap)
		end
		if columns then x, y = across, along else x, y = along, across end
		x, y = space.toRight and x or -x, space.down and -y or y
		live[i] = card
		card.unit, card.fake, card.name, card.class, card.pet = m.unit, m.fake, m.name, m.class, m.pet
		card.group, card.raidIndex, card.owner = m.group, m.raidIndex, m.owner
		SizeCard(card, layout)
		card:ClearAllPoints()
		card:SetPoint(space.corner, anchor, space.corner, x, y)

		local color = RAID_CLASS_COLORS[m.class or ""] or { r = 1, g = 1, b = 1 }
		ShowName(card)
		local tint = card.parts.name.color
		if tint then
			card.label:SetTextColor(tint[1], tint[2], tint[3], card.parts.name.alpha)
		else
			card.label:SetTextColor(color.r, color.g, color.b, card.parts.name.alpha)
		end

		if m.unit then
			unitCard[m.unit] = card
			if m.name and not m.pet then nameCard[m.name] = card end
		end
		card.hint:Hide()
		UpdateCard(card)
		UpdateDebuff(card)
		card:Show()
	end
	ClearCards(cards, members + 1)
	ClearCards(petCards, pets + 1)

	SizePanels(space, long, rows * deep + (rows - 1) * groupGap, petsAt - side, petLines, petLong, petDeep, perLine, pets, petPad)
	ApplyTheme()
	UpdateTarget()
	HideDefaults()
	root:Show()
end

end -- of the roster

------------------------------------------------------------------------
-- Range, aggro and hunter prompts
------------------------------------------------------------------------

local Tick

do

local function ScanSpells()
	spellsDirty = false
	trueshotSlot, feignSlot = nil, nil
	if not isHunter then return end
	local i = 1
	while GetSpellName(i, "spell") do
		local texture = string.lower(GetSpellTexture(i, "spell") or "")
		if string.find(texture, TRUESHOT, 1, true) then trueshotSlot = i end
		if string.find(texture, FEIGN, 1, true) then feignSlot = i end
		i = i + 1
	end
end

-- An enemy that a group member has targeted is attacking whoever it targets.
local function FindAggro()
	for i = 1, shown do live[i].aggro = live[i].fake and live[i].fake.aggro end
	if testing then return end
	for i = 1, shown do
		local enemy = live[i].unit .. "target"
		if UnitExists(enemy) and UnitCanAttack("player", enemy) and UnitAffectingCombat(enemy) then
			local victim = enemy .. "target"
			if UnitExists(victim) and UnitIsPlayer(victim) then
				local card = nameCard[UnitName(victim)]
				if card then card.aggro = true end
			elseif UnitExists(victim) then
				-- Pets often share names, so compare the units themselves.
				for k = 1, shown do
					if live[k].pet and UnitIsUnit(live[k].unit, victim) then live[k].aggro = true end
				end
			end
		end
	end
end

-- Time to feign: something is attacking you and Feign Death is ready. "brief" stops
-- after a few seconds; a gap in the attack starts it again.
local FEIGN_SHOWN, FEIGN_GAP = 5, 3
local feignStart, feignLast

local function WantFeign(me)
	if db.feign == "off" or not feignSlot or not me.aggro then return false end
	if GetSpellCooldown(feignSlot, "spell") ~= 0 or HasBuff("player", FEIGN) then return false end
	local now = GetTime()
	if not feignLast or now - feignLast > FEIGN_GAP then feignStart = now end
	feignLast = now
	return db.feign == "always" or now - feignStart < FEIGN_SHOWN
end

local function UpdateHints()
	for i = 1, shown do live[i].wanted = db.trueshot and live[i].fake and live[i].fake.hint end
	if not testing and isHunter then
		local me = nameCard[UnitName("player")]
		if me and not UnitIsDeadOrGhost("player") then
			if trueshotSlot and db.trueshot then
				if not HasBuff("player", TRUESHOT) then
					-- Your own aura is off: one prompt on yourself, not five.
					me.wanted = "Interface\\Icons\\Ability_TrueShot"
				else
					for i = 1, shown do
						local c = live[i]
						if c.group == me.group and c ~= me and not c.pet and not c.away and not NO_TRUESHOT[c.class]
							and UnitIsVisible(c.unit) and not HasBuff(c.unit, TRUESHOT) then
							-- Too far from you to get it (45 yards).
							c.wanted = "Interface\\Icons\\Ability_TrueShot"
						end
					end
				end
			end
			if WantFeign(me) then me.wanted = "Interface\\Icons\\Ability_Rogue_FeignDeath" end
		end
	end
	for i = 1, shown do
		local c = live[i]
		if c.wanted and c.parts.hint.show then
			c.hint:SetTexture(c.wanted)
			c.hint:Show()
		else
			c.hint:Hide()
		end
	end
end

function Tick(full)
	if spellsDirty then ScanSpells() end
	if full then Redock() end
	FindAggro()
	UpdateHints()
	for i = 1, shown do
		local c = live[i]
		if full then
			-- A new pet's name can arrive late.
			if c.pet and c.unit then
				c.name = UnitName(c.unit) or c.name
				ShowName(c)
			end
			UpdateCard(c)
			UpdateDebuff(c)
		end
		local near
		if c.fake then near = c.fake.range else near = InRange(c.unit) end
		c:SetAlpha(near and 1 or db.fade)
		UpdatePortrait(c)
		if c.cameraDue then
			c.cameraDue = c.cameraDue > 1 and c.cameraDue - 1 or nil
			if c.model:IsShown() then c.model:SetCamera(0) end
		end
		if not (c.aggro and db.flash) then c.frame:SetVertexColor(c.r, c.g, c.b, c.parts.frame.alpha) end
	end
	ApplyTheme()
end

end -- of range and prompts

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

do

local HEALTH_EVENTS = {
	UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_MANA = true, UNIT_MAXMANA = true,
	UNIT_RAGE = true, UNIT_MAXRAGE = true, UNIT_ENERGY = true, UNIT_MAXENERGY = true,
	UNIT_DISPLAYPOWER = true,
}

local PET_NAME_STYLES = { pet = true, hover = true, small = true, short = true, under = true, inline = true, owner = true }

local DEFAULTS = {
	party = true, names = true, mana = true, marks = true, debuffs = true, numbers = true, tooltips = true,
	flash = true, trueshot = true, locked = false, feign = "brief", health = "health", fade = 0.45, dark = 0.8, petscale = 1, petnames = "pet", petlabel = "paw",
}

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("VARIABLES_LOADED")

driver:SetScript("OnEvent", function()
	if event == "VARIABLES_LOADED" then
		if type(WIIIUI_RaidFramesDB) ~= "table" then WIIIUI_RaidFramesDB = {} end
		db = WIIIUI_RaidFramesDB
		for key, value in pairs(DEFAULTS) do
			if type(db[key]) ~= type(value) then db[key] = value end
		end
		if Share.Presets then Share.Presets.Load() end
		db.scale = tonumber(db.scale) or 1
		if Share.Clean then db.adv = Share.Clean(db.adv) else db.adv = {} end
		if db.health ~= "class" then db.health = "health" end
		if db.feign ~= "off" and db.feign ~= "always" then db.feign = "brief" end
		db.fade, db.dark = math.max(0.1, math.min(1, db.fade)), math.max(0.1, math.min(1, db.dark))
		if not THEMES[db.race or ""] then db.race = nil end
		if db.portrait ~= "2d" and db.portrait ~= "3d" then db.portrait = "icon" end
		if type(db.lasttheme) ~= "string" then db.lasttheme = nil end
		if db.pets ~= "owner" and db.pets ~= "group" and db.pets ~= "window" then db.pets = "off" end
		db.petscale = math.max(0.5, math.min(2, db.petscale))
		if db.petlabel ~= "icon" and db.petlabel ~= "text" and db.petlabel ~= "number" then db.petlabel = "paw" end
		if not PET_NAME_STYLES[db.petnames] then db.petnames = "pet" end
		db.inset = math.max(0, math.min(6, tonumber(db.inset) or 2))
		if type(db.border) ~= "table" then
			db.border = {}
			for key, on in pairs(db.vines or {}) do db.border[key] = on and "vines" or "theme" end
			db.vines = nil
		end
		PickSize()
		Build()
		this:RegisterEvent("RAID_ROSTER_UPDATE")
		this:RegisterEvent("PARTY_MEMBERS_CHANGED")
		this:RegisterEvent("PLAYER_TARGET_CHANGED")
		this:RegisterEvent("RAID_TARGET_UPDATE")
		this:RegisterEvent("UNIT_AURA")
		this:RegisterEvent("UNIT_PORTRAIT_UPDATE")
		this:RegisterEvent("UNIT_MODEL_CHANGED")
		this:RegisterEvent("SPELLS_CHANGED")
		this:RegisterEvent("UNIT_PET")
		for e in pairs(HEALTH_EVENTS) do this:RegisterEvent(e) end
	elseif event == "PLAYER_ENTERING_WORLD" then
		local _, class = UnitClass("player")
		isHunter = class == "HUNTER"
		spellsDirty, rosterDirty = true, true
	elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
		rosterDirty = true
	elseif event == "UNIT_PET" then
		if db.pets ~= "off" then rosterDirty = true end
	elseif event == "SPELLS_CHANGED" then
		spellsDirty = true
	elseif not active then
		return
	elseif event == "PLAYER_TARGET_CHANGED" then
		UpdateTarget()
	elseif event == "RAID_TARGET_UPDATE" then
		for i = 1, shown do UpdateCard(live[i]) end
	elseif arg1 and unitCard[arg1] then
		local card = unitCard[arg1]
		if event == "UNIT_AURA" then UpdateDebuff(card)
		elseif event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then UpdatePortrait(card, true)
		else UpdateCard(card) end
	end
end)

local sinceTick, sinceFull, pulse = 0, 0, 0
driver:SetScript("OnUpdate", function()
	if not db then return end
	if rosterDirty then UpdateRoster(); sinceTick = TICK end
	if not active then return end

	sinceTick, sinceFull = sinceTick + arg1, sinceFull + arg1
	if sinceTick >= TICK then
		local full = sinceFull >= FULL_REFRESH
		sinceTick = 0
		if full then sinceFull = 0 end
		Tick(full)
	end

	-- A few models per frame, so a full raid doesn't cause a hitch.
	local loads = 0
	for i = 1, shown do
		if live[i].modelDue and loads < 3 then
			LoadModel(live[i])
			loads = loads + 1
		end
	end

	-- Members under attack flash red.
	pulse = pulse + arg1 * 6
	if pulse > 6.2832 then pulse = pulse - 6.2832 end
	local v = 0.3 + 0.3 * math.sin(pulse)
	for i = 1, shown do
		if live[i].aggro and db.flash then live[i].frame:SetVertexColor(1, v, v, live[i].parts.frame.alpha) end
	end
end)

end -- of the events

------------------------------------------------------------------------
-- Settings, shared by the options window and /wc3rf
------------------------------------------------------------------------

local SIZE_NAMES = { normal = "normal", compact = "compact", super = "super compact" }
local BORDER_NAMES = { theme = "theme art", vines = "thin", none = "none", frame = "theme art on all sides" }
local RACES = { "nightelf", "human", "orc", "undead", "highelf", "bloodelf", "tauren", "gnome", "goblin", "nerubian", "queensland", "void" }
local RACE_NAMES = { nightelf = "Night Elf", human = "Human", orc = "Orc", undead = "Undead",
	highelf = "High Elf", bloodelf = "Blood Elf", tauren = "Tauren", gnome = "Gnome", goblin = "Goblin",
	nerubian = "Nerubian", queensland = "Queensland", void = "Void" }
local options

local function RefreshOptions()
	if options and options:IsShown() then options.Refresh() end
	if Share.Refresh then Share.Refresh() end
end

local function SetSize(key)
	local before = Corner()
	if key == "super" then db.compact = "super" else db.compact = key == "compact" end
	PickSize()
	Hold(before)
	Place()
	PlacePets()
	rosterDirty = true
	RefreshOptions()
end

local function SetBorder(key)
	db.border[size.key] = key
	Place()
	PlacePets()
	if active then ApplyTheme() end
	RefreshOptions()
end

-- nil matches WIIIUI.
local function SetRace(race)
	db.race = race
	if active then ApplyTheme() end
	RefreshOptions()
end

local function RaceText()
	return db.race and RACE_NAMES[db.race] or "Match WIIIUI"
end

local PORTRAITS = { "icon", "2d", "3d" }
local PORTRAIT_NAMES = { icon = "Class icon", ["2d"] = "2D portrait", ["3d"] = "3D portrait" }

local function SetPortrait(kind)
	db.portrait = kind
	for i = 1, shown do UpdatePortrait(live[i]) end
	RefreshOptions()
end

local PETS = { "off", "owner", "group", "window" }
local PET_NAMES = { off = "Off", owner = "Next to owner", group = "Raid group 9", window = "Separate window" }

local function SetPets(where)
	db.pets = where
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

local PETNAMES = { "pet", "hover", "small", "short", "under", "inline", "owner" }
local PETNAME_NAMES = { pet = "Petname", hover = "Owner on hover", small = "Small owner", short = "Petname (Own)", inline = "Owner's Petname", under = "Petname (Owner)", owner = "Owner" }

local PETLABELS = { "paw", "icon", "text", "number" }
local PETLABEL_NAMES = { paw = "Paw", icon = "Pet icon", text = "Pets", number = "9" }

local function SetPetLabel(kind)
	db.petlabel = kind
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

local function SetPetNames(style)
	db.petnames = style
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

local function SetPetScale(value)
	db.petscale = math.max(0.5, math.min(2, value))
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

-- How far the picture sits inside its frame, in pixels at 100% scale.
local function SetInset(value)
	db.inset = math.max(0, math.min(6, value))
	PickSize()
	if active then UpdateRoster() end
	RefreshOptions()
end

local function SetBackground(on)
	db.nobg = not on
	if active then ApplyTheme() end
	RefreshOptions()
end

local function SetParty(on)
	db.party = on and true or false
	rosterDirty = true
	RefreshOptions()
end

-- On/off settings: saved name, name in the window, and what the command says.
local TOGGLES = {
	{ key = "names", text = "Names", say = "names" },
	{ key = "mana", text = "Mana bars", say = "mana bars" },
	{ key = "marks", text = "Raid marks", say = "raid marks" },
	{ key = "debuffs", text = "Debuffs", say = "debuffs" },
	{ key = "numbers", text = "Group numbers", say = "group numbers" },
	{ key = "tooltips", text = "Tooltips", say = "tooltips" },
	{ key = "flash", text = "Flash if attacked", say = "attack flash" },
	{ key = "trueshot", text = "Trueshot prompt", say = "Trueshot Aura prompt" },
	{ key = "locked", text = "Lock position", say = "position lock", command = "lock" },
}

local TOGGLE_PARTS = { names = "name", mana = "power", marks = "mark", debuffs = "debuff", numbers = "numbers" }

local function SetToggle(key, on)
	db[key] = on and true or false
	-- The plain switches win over advanced mode's "Show".
	local part = TOGGLE_PARTS[key]
	for _, changes in pairs(part and db.adv or NOTHING) do
		for _, element in ipairs({ part, "member." .. part, "pet." .. part }) do
			if changes[element] then changes[element].show = nil end
		end
	end
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

local HEALTHS = { "health", "class" }
local HEALTH_NAMES = { health = "By health", class = "Class colour" }
local FEIGNS = { "off", "brief", "always" }
local FEIGN_NAMES = { off = "Off", brief = "First 5 seconds", always = "While attacked" }

local function SetHealth(kind)
	db.health = kind
	rosterDirty = true
	RefreshOptions()
end

local function SetFeign(kind)
	db.feign = kind
	RefreshOptions()
end

local function Percent(value) return math.floor(value * 100 + 0.5) .. "%" end

local function SetFade(value)
	db.fade = math.max(0.1, math.min(1, value))
	RefreshOptions()
end

local function SetDark(value)
	db.dark = math.max(0.1, math.min(1, value))
	if active then ApplyTheme() end
	RefreshOptions()
end

local function SetReplace(on)
	db.keepdefault = not on
	if active then
		if on then HideDefaults() else RestoreDefaults() end
	end
	RefreshOptions()
end

local function SetScale(value)
	db.scale = math.max(0.5, math.min(2, value))
	Place()
	PlacePets()
	RefreshOptions()
end

local function SetPreview(count)
	testing = count
	rosterDirty = true
	RefreshOptions()
end

local function ResetPlace()
	db.x, db.y, db.petx, db.pety, db.scale, db.adv.all = nil, nil, nil, nil, 1, nil
	Hold("TOPLEFT")
	Place()
	PlacePets()
	RefreshOptions()
end

------------------------------------------------------------------------
-- Options window
------------------------------------------------------------------------
-- A list of sections down the left; clicking one scrolls to it. All the settings are
-- one long page on the right, built top to bottom: "content" is that page and "at" is
-- how far down it the next control goes. "updaters" bring the controls up to date.

do -- a block, because Lua allows only 200 locals at once in a file

local WIDTH, HEIGHT = 424, 400
local SIDEBAR, VIEW_TOP, VIEW_BOTTOM = 112, 42, 72
local VIEW_WIDTH = WIDTH - SIDEBAR - 40
local content, scroll
local at, sections, updaters = 0, {}, {}

local function OptionText(parent, text, size, x, y, r, g, b)
	local fs = parent:CreateFontString(nil, "ARTWORK")
	Font(fs, size)
	fs:SetText(text)
	fs:SetTextColor(r or 1, g or 0.82, b or 0.2)
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	return fs
end

-- Global names, which the templates need: letters and numbers only.
local function OptionName(text)
	return "WIIIUI_RaidOption" .. string.gsub(text, "[^%a%d]", "")
end

local function OptionButton(parent, text, width, x, y, onClick)
	local b = CreateFrame("Button", OptionName("Button" .. text), parent, "UIPanelButtonTemplate")
	b:SetWidth(width)
	b:SetHeight(20)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", function()
		PlaySound("igMainMenuOptionCheckBoxOn")
		onClick()
	end)
	return b
end

local function OptionCheck(template, side, text, x, isOn, onClick)
	local name = OptionName(text)
	local b = CreateFrame("CheckButton", name, content, template)
	b:SetWidth(side)
	b:SetHeight(side)
	b:SetPoint("LEFT", content, "TOPLEFT", x, at - 11)
	local label = getglobal(name .. "Text")
	Font(label, 11)
	label:SetText(text)
	label:SetTextColor(1, 1, 1)
	b:SetHitRectInsets(0, -60, 0, 0)
	b:SetScript("OnClick", function()
		PlaySound("igMainMenuOptionCheckBoxOn")
		onClick(this:GetChecked())
		options.Refresh()
	end)
	table.insert(updaters, function() b:SetChecked(isOn() and 1 or nil) end)
end

local function Section(name)
	if at < 0 then at = at - 12 end
	table.insert(sections, { name = name, top = -at })
	OptionText(content, name, 14, 4, at)
	local line = content:CreateTexture(nil, "ARTWORK")
	line:SetTexture(1, 0.82, 0.2, 0.35)
	line:SetHeight(1)
	line:SetWidth(VIEW_WIDTH - 8)
	line:SetPoint("TOPLEFT", content, "TOPLEFT", 4, at - 18)
	at = at - 26
end

-- One choice from a list. keys and names say what's in it.
local function DropDown(title, keys, names, get, set)
	OptionText(content, title, 12, 4, at - 8)
	local menu = CreateFrame("Frame", OptionName(title), content, "UIDropDownMenuTemplate")
	menu:SetPoint("TOPLEFT", content, "TOPLEFT", 78, at)
	UIDropDownMenu_Initialize(menu, function()
		for i = 1, table.getn(keys) do
			local key = keys[i]
			UIDropDownMenu_AddButton({ text = names[key], checked = get() == key and 1 or nil, func = function() set(key) end })
		end
	end)
	UIDropDownMenu_SetWidth(130, menu)
	table.insert(updaters, function() UIDropDownMenu_SetText(names[get()], menu) end)
	at = at - 32
end

-- title() is the heading above the choices.
local function Radios(title, choices, get, set)
	local heading = OptionText(content, "", 12, 4, at)
	table.insert(updaters, function() heading:SetText(title()) end)
	at = at - 17
	for i = 1, table.getn(choices) do
		local key = choices[i][1]
		if i == 4 then at = at - 20 end
		OptionCheck("UIRadioButtonTemplate", 16, choices[i][2], 4 + math.mod(i - 1, 3) * 82, function() return get() == key end, function() set(key) end)
	end
	at = at - 28
end

local function Check(text, isOn, onClick)
	OptionCheck("UICheckButtonTemplate", 24, text, 0, isOn, onClick)
	at = at - 24
end

-- On/off settings from TOGGLES, two to a line.
local function Toggles(...)
	for i = 1, arg.n do
		local key = arg[i]
		local toggle
		for k = 1, table.getn(TOGGLES) do
			if TOGGLES[k].key == key then toggle = TOGGLES[k] end
		end
		local right = math.floor(i / 2) * 2 == i
		OptionCheck("UICheckButtonTemplate", 24, toggle.text, right and 132 or 0,
			function() return db[key] end, function(on) SetToggle(key, on) end)
		if right or i == arg.n then at = at - 24 end
	end
end

-- The title shows the value.
local function SliderAt(x, name, title, low, high, step, lowText, highText, get, set)
	local heading = OptionText(content, "", 12, x, at - 4)
	local slider = CreateFrame("Slider", OptionName(name), content, "OptionsSliderTemplate")
	slider:SetWidth(118)
	slider:SetHeight(17)
	slider:SetPoint("TOPLEFT", content, "TOPLEFT", x, at - 20)
	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(step)
	getglobal(OptionName(name) .. "Text"):SetText("")
	getglobal(OptionName(name) .. "Low"):SetText(lowText)
	getglobal(OptionName(name) .. "High"):SetText(highText)
	local updating
	slider:SetScript("OnValueChanged", function()
		if not updating then set(math.floor(this:GetValue() / step + 0.5) * step) end
	end)
	table.insert(updaters, function()
		heading:SetText(title())
		updating = true
		slider:SetValue(get())
		updating = nil
	end)
end

local function Slider(...)
	SliderAt(4, unpack(arg))
	at = at - 54
end

-- Layouts from Presets.lua: pick one, save your own, share them as a code.
local function BuildPresets()
	local presets = Share.Presets
	Section("Presets")
	OptionText(content, "Preset", 12, 4, at - 8)
	local menu = CreateFrame("Frame", OptionName("Preset"), content, "UIDropDownMenuTemplate")
	menu:SetPoint("TOPLEFT", content, "TOPLEFT", 78, at)
	UIDropDownMenu_Initialize(menu, function()
		local inUse = presets.InUse()
		local function List(title, list)
			if table.getn(list) == 0 then return end
			UIDropDownMenu_AddButton({ text = title, isTitle = 1, notCheckable = 1 })
			for i = 1, table.getn(list) do
				local layout = list[i]
				UIDropDownMenu_AddButton({ text = layout.name, checked = layout == inUse and 1 or nil, func = function()
					-- Something to look at.
					if not active then SetPreview(10) end
					presets.Use(layout, db.presetplace)
				end })
			end
		end
		List("My presets", presets.Own())
		List("Built in", presets.BuiltIn)
	end)
	UIDropDownMenu_SetWidth(130, menu)
	table.insert(updaters, function() UIDropDownMenu_SetText(presets.Text(), menu) end)
	at = at - 36

	OptionText(content, "Name", 12, 4, at - 4)
	local note, save, delete
	local function Tell(text, bad)
		note:SetText(text)
		if bad then note:SetTextColor(1, 0.45, 0.35) else note:SetTextColor(0.7, 0.7, 0.7) end
	end
	local name = CreateFrame("EditBox", OptionName("PresetName"), content, "InputBoxTemplate")
	name:SetWidth(120)
	name:SetHeight(18)
	name:SetAutoFocus(false)
	name:SetMaxLetters(24)
	name:SetPoint("TOPLEFT", content, "TOPLEFT", 60, at - 1)
	name:SetScript("OnEscapePressed", function() this:ClearFocus() end)

	-- Replacing or deleting a preset takes a second click.
	local function Sure(b, text, question)
		b.Reset = function()
			b.sure = nil
			b:SetText(text)
		end
		b.Ask = function()
			b.sure = true
			b:SetText(question)
		end
		b:SetScript("OnLeave", function() b.Reset() end)
	end
	local function Save()
		name:ClearFocus()
		local _, own = presets.Find(name:GetText())
		if own and not save.sure then
			save.Ask()
			Tell("There's already one called that.")
			return
		end
		save.Reset()
		local layout, why = presets.Save(name:GetText())
		Tell(layout and "Saved \"" .. layout.name .. "\"." or why, not layout)
	end
	save = OptionButton(content, "Save", 72, 190, at, Save)
	Sure(save, "Save", "Replace?")
	name:SetScript("OnEnterPressed", Save)
	at = at - 26

	local undo = OptionButton(content, "Undo", 60, 4, at, function()
		if presets.Undo() then Tell("Back to how it was. Undo again to change your mind.") end
	end)
	delete = OptionButton(content, "Delete", 62, 67, at, function()
		local _, own = presets.Find(name:GetText())
		if own and not delete.sure then
			delete.Ask()
			return
		end
		delete.Reset()
		local layout, why = presets.Delete(name:GetText())
		if layout then name:SetText("") end
		Tell(layout and "Deleted \"" .. layout.name .. "\"." or why, not layout)
	end)
	Sure(delete, "Delete", "Sure?")
	OptionButton(content, "Export", 62, 132, at, function() presets.ShowExport() end)
	OptionButton(content, "Import", 62, 197, at, presets.ShowImport)
	at = at - 24
	note = OptionText(content, "", 9, 4, at, 0.7, 0.7, 0.7)
	note:SetWidth(VIEW_WIDTH - 8)
	note:SetHeight(24)
	note:SetJustifyH("LEFT")
	note:SetJustifyV("TOP")
	at = at - 26
	Check("Presets also move and scale the panel", function() return db.presetplace end, function(on) db.presetplace = on and true or false end)

	-- The box follows the preset in use, unless you're typing.
	local shownName
	table.insert(updaters, function()
		if presets.CanUndo() then undo:Enable() else undo:Disable() end
		local inUse = presets.InUse()
		local text = inUse and inUse.name or ""
		if text ~= shownName then
			shownName = text
			name:SetText(text)
			Tell("Your presets are there on all your characters.\nA * means it's been changed since.")
		end
	end)
end

local function BuildLook()
	local keys, names = { "auto" }, { auto = "Match WIIIUI" }
	for i = 1, table.getn(RACES) do
		keys[i + 1] = RACES[i]
		names[RACES[i]] = RACE_NAMES[RACES[i]]
	end
	Section("Look")
	DropDown("Theme", keys, names, function() return db.race or "auto" end,
		function(key) if key == "auto" then SetRace(nil) else SetRace(key) end end)
	at = at - 6
	Radios(function() return "Border for " .. SIZE_NAMES[size.key] .. " size" end,
		{ { "theme", "Theme art" }, { "vines", "Thin" }, { "none", "None" }, { "frame", "Theme art on all sides" } }, Border, SetBorder)
	Check("Dark background", function() return not db.nobg end, SetBackground)
	Slider("Dark", function() return "Background: " .. Percent(db.dark) end, 0.1, 1, 0.05, "10%", "100%",
		function() return db.dark end, SetDark)
end

local function BuildLayout()
	Section("Layout")
	Radios(function() return "Size" end, { { "normal", "Normal" }, { "compact", "Compact" }, { "super", "Super compact" } },
		function() return size.key end, SetSize)
	Slider("Scale", function() return "Scale: " .. Percent(db.scale) end, 0.5, 2, 0.05, "50%", "200%",
		function() return db.scale end, SetScale)
	Check("Show in 5-man groups", function() return db.party end, SetParty)
	Check("Replace the default frames", function() return not db.keepdefault end, SetReplace)
	Toggles("numbers", "locked")
	at = at - 6
	OptionButton(content, "Reset position and scale", 170, 4, at, ResetPlace)
	at = at - 26
	OptionText(content, "Shift-drag a panel's top edge to move it.", 9, 4, at, 0.7, 0.7, 0.7)
	at = at - 14
end

local function BuildMembers()
	Section("Portraits")
	DropDown("Portrait", PORTRAITS, PORTRAIT_NAMES, function() return db.portrait end, SetPortrait)
	Slider("Inset", function() return "Portrait inset: " .. db.inset end, 0, 6, 0.5, "0", "6",
		function() return db.inset end, SetInset)

	Section("Pets")
	DropDown("Pets", PETS, PET_NAMES, function() return db.pets end, SetPets)
	DropDown("Group 9 label", PETLABELS, PETLABEL_NAMES, function() return db.petlabel end, SetPetLabel)
	DropDown("Pet names", PETNAMES, PETNAME_NAMES, function() return db.petnames end, SetPetNames)
	Slider("PetScale", function() return "Pet scale: " .. Percent(db.petscale) end, 0.5, 2, 0.05, "50%", "200%",
		function() return db.petscale end, SetPetScale)

	Section("Bars and text")
	DropDown("Health bars", HEALTHS, HEALTH_NAMES, function() return db.health end, SetHealth)
	Toggles("mana", "names", "tooltips")
end

local function BuildAlerts()
	Section("Alerts")
	Toggles("flash", "debuffs", "marks")
	Slider("Fade", function() return "Out of range: " .. Percent(db.fade) end, 0.1, 1, 0.05, "10%", "100%",
		function() return db.fade end, SetFade)

	Section("Hunter")
	DropDown("Feign Death", FEIGNS, FEIGN_NAMES, function() return db.feign end, SetFeign)
	Toggles("trueshot")
	OptionText(content, "These icons are reminders to use the ability.", 9, 4, at - 4, 0.7, 0.7, 0.7)
	at = at - 18
end

-- Marks the section being read in the sidebar.
local function MarkSection(chosen)
	for i = 1, table.getn(sections) do
		local s = sections[i]
		if i == chosen then
			s.mark:Show()
			s.label:SetTextColor(1, 1, 1)
		else
			s.mark:Hide()
			s.label:SetTextColor(1, 0.82, 0.2)
		end
	end
end

local function BuildSidebar()
	local bar = getglobal(scroll:GetName() .. "ScrollBar")
	local jumping
	for i = 1, table.getn(sections) do
		local n, s = i, sections[i]
		local b = CreateFrame("Button", OptionName("Section" .. s.name), options)
		b:SetWidth(SIDEBAR - 20)
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", options, "TOPLEFT", 12, -VIEW_TOP - (i - 1) * 22)
		s.mark = b:CreateTexture(nil, "BACKGROUND")
		s.mark:SetTexture(1, 0.82, 0.2, 0.25)
		s.mark:SetAllPoints(b)
		s.label = OptionText(b, s.name, 12, 6, -4)
		b:SetScript("OnClick", function()
			PlaySound("igMainMenuOptionCheckBoxOn")
			-- The last sections can't reach the top, so mark what was clicked.
			jumping = true
			bar:SetValue(s.top)
			jumping = nil
			MarkSection(n)
		end)
	end

	local divider = options:CreateTexture(nil, "ARTWORK")
	divider:SetTexture(1, 0.82, 0.2, 0.35)
	divider:SetWidth(1)
	divider:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM)
	divider:SetPoint("TOPLEFT", options, "TOPLEFT", SIDEBAR - 4, -VIEW_TOP)

	local old = scroll:GetScript("OnVerticalScroll")
	scroll:SetScript("OnVerticalScroll", function()
		if old then old() end
		if jumping then return end
		local where, chosen = scroll:GetVerticalScroll(), 1
		for i = 1, table.getn(sections) do
			if sections[i].top <= where + 30 then chosen = i end
		end
		if where > 0 and where >= scroll:GetVerticalScrollRange() - 1 then chosen = table.getn(sections) end
		MarkSection(chosen)
	end)
	MarkSection(1)
end

local function BuildPreview()
	local y = VIEW_BOTTOM - HEIGHT - 10
	OptionText(options, "Preview", 12, 18, y)
	local x = 18
	for _, count in ipairs({ 5, 10, 25, 40 }) do
		local n = count
		local b = OptionButton(options, tostring(n), 56, x, y - 18, function() SetPreview(n) end)
		table.insert(updaters, function()
			if testing == n then b:LockHighlight() else b:UnlockHighlight() end
		end)
		x = x + 60
	end
	OptionButton(options, "Off", 56, x, y - 18, function() SetPreview(false) end)
	if Share.Toggle then OptionButton(options, "Advanced", 86, WIDTH - 104, y - 18, function() Share.Toggle(options) end) end
end

local function BuildOptions()
	options = CreateFrame("Frame", "WIIIUI_RaidOptions", UIParent)
	options:Hide()
	options:SetFrameStrata("DIALOG")
	options:SetWidth(WIDTH)
	options:SetHeight(HEIGHT)
	options:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
	options:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
	options:SetBackdropColor(0, 0, 0, 0.92)
	options:EnableMouse(true)
	options:SetMovable(true)
	options:SetClampedToScreen(true)
	options:RegisterForDrag("LeftButton")
	options:SetScript("OnDragStart", function() this:StartMoving() end)
	options:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	-- Closing the window (also with Escape) ends the preview.
	options:SetScript("OnHide", function()
		this:StopMovingOrSizing()
		if Share.Close then Share.Close() end
		if Share.Presets then Share.Presets.CloseCodes() end
		if testing then SetPreview(false) end
	end)
	table.insert(UISpecialFrames, "WIIIUI_RaidOptions")

	local close = CreateFrame("Button", "WIIIUI_RaidOptionsClose", options, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", options, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() options:Hide() end)
	OptionText(options, "Raid Frames", 16, 18, -14)

	scroll = CreateFrame("ScrollFrame", "WIIIUI_RaidOptionScroll", options, "UIPanelScrollFrameTemplate")
	scroll:SetWidth(VIEW_WIDTH)
	scroll:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM)
	scroll:SetPoint("TOPLEFT", options, "TOPLEFT", SIDEBAR + 4, -VIEW_TOP)
	content = CreateFrame("Frame", "WIIIUI_RaidOptionContent", scroll)
	content:SetWidth(VIEW_WIDTH)
	content:SetHeight(1)
	scroll:SetScrollChild(content)

	if Share.Presets then BuildPresets() end
	BuildLook()
	BuildLayout()
	BuildMembers()
	BuildAlerts()
	content:SetHeight(-at)
	BuildSidebar()
	BuildPreview()

	local trim = {}
	options.Refresh = function()
		ThinBorder(options, trim, Race(), WIDTH, HEIGHT)
		for i = 1, table.getn(updaters) do updaters[i]() end
	end
end

ToggleOptions = function()
	if not options then BuildOptions() end
	if options:IsShown() then
		options:Hide()
	else
		options:Show()
		options.Refresh()
		scroll:UpdateScrollChildRect()
	end
end

end -- of the options window

------------------------------------------------------------------------
-- For Advanced.lua
------------------------------------------------------------------------

do

Share.PARTS, Share.RACES, Share.RACE_NAMES = PARTS, RACES, RACE_NAMES
Share.SIZE_NAMES = SIZE_NAMES
Share.Font, Share.ThinBorder, Share.Race, Share.SetSize, Share.SetPreview = Font, ThinBorder, Race, SetSize, SetPreview

function Share.Saved() return db.adv end
function Share.Size() return size.key end
function Share.Pets() return db.pets end
function Share.Active() return active end
Share.Print, Share.Shorten, Share.RefreshOptions = Print, Shorten, RefreshOptions

-- The settings, the size and its border.
function Share.Settings() return db, size.key, Border() end

-- Changes any number of settings at once. The panel stays where it is, held by the corner
-- it grows away from, unless "moved" says its position is among the changes.
function Share.Relayout(change, moved)
	local before = Corner()
	change(db)
	PickSize()
	if not moved then Hold(before) end
	Place()
	PlacePets()
	if active then
		UpdateRoster()
		for i = 1, shown do UpdatePortrait(live[i]) end
	end
	RefreshOptions()
end

-- The size a scope's cards are using now.
local function ScopeSize(scope)
	if scope ~= "pet" then return size, 1 end
	return db.pets == "owner" and size.pet or size.petcard, db.petscale
end

-- What a property is when it hasn't been changed.
function Share.Normal(element, property)
	local _, _, scope, part = string.find(element, "^(%a+)%.(%a+)$")
	if part then
		local s, k = ScopeSize(scope)
		if part == "card" then
			if property == "w" or property == "h" then return s[property] / k end
			return nil
		end
		local value = Resolve(s).normal[part][property]
		if property == "x" or property == "y" then
			local changes = Tuned(element)
			if changes.point or changes.to or changes.rel then return 0 end
		elseif property ~= "w" and property ~= "h" and property ~= "font" then
			return value
		end
		return value and value / k
	end
	local k = PanelWidth(size) / PanelWidth(NORMAL)
	if element == "place" or element == "petplace" then
		local pets = element == "petplace"
		local place = { point = pets and "TOPLEFT" or "auto", to = pets and not db.petx and "panel" or "screen", rel = pets and not db.petx and "BOTTOMLEFT" or "TOPLEFT" }
		place.x, place.y = Offsets(pets and petRoot or root, place)
		return place[property]
	elseif element == "panel" then
		if property == "members" then return "right" end
		if property == "groups" then return Spacing().columns and "right" or "down" end
		if Spacing()[property] ~= nil then
			local changes = Tuned("panel")
			local was = changes[property]
			if was == nil then return Spacing()[property] end
			-- Look past the change itself.
			changes[property] = nil
			local normal = Spacing()[property]
			changes[property] = was
			return normal
		end
	elseif element == "petgroup" then
		if property == "pad" then return size.pad end
		if property == "perline" then return size.petcard.perLine end
	elseif element == "numbers" and property == "show" then return db.numbers
	elseif element == "petlabel" and property == "w" then return math.min(12, size.petcard.icon)
	elseif element == "petlabel" and property == "font" then return db.petlabel == "text" and 8 or 10
	elseif element == "beam" and property == "w" then return 28 * k
	elseif element == "sides" and property == "w" then return THEMES[Tuned("sides").art or Race()].sideW * k
	end
end

-- Whether attaching a part to another ("to"), or making it its parent, would go in a circle.
function Share.Circles(element, link, other)
	if other == "card" then return false end
	local _, _, scope, part = string.find(element, "^(%a+)%.(%a+)$")
	local parts, links = Resolve((ScopeSize(scope))), {}
	for i = 1, table.getn(PARTS) do links[PARTS[i]] = { [link] = parts[PARTS[i]][link] } end
	links[part][link] = other
	return Loops(links, part, link)
end

Share.Corner, Share.Hold, Share.Spacing = Corner, Hold, Spacing

-- A name for a frame, or for the nearest thing around it that has one.
function Share.NameOf(frame)
	for i = 1, 20 do
		if not frame or frame == UIParent or frame == WorldFrame then return end
		local name = frame.GetName and frame:GetName()
		if name and getglobal(name) == frame then return not Within(frame, root) and not Within(frame, petRoot) and name or nil end
		frame = frame:GetParent()
	end
end

-- The offsets that keep a panel where it is with another attach point.
function Share.Offsets(element, place)
	return Offsets(element == "petplace" and petRoot or root, place)
end

-- Something on screen for an element: its region, and how many screen pixels one of
-- its units is, for dragging it.
function Share.Region(element)
	if not active then return end
	local _, _, scope, part = string.find(element, "^(%a+)%.(%a+)$")
	if part then
		for i = 1, shown do
			local card = live[i]
			if (card.pet and true or false) == (scope == "pet") then
				local by = part ~= "card" and card.parts[part].total / (Tuned(element).scale or 1) or 1
				return Part(card, part), card:GetEffectiveScale() * by * (scope == "pet" and db.petscale or 1)
			end
		end
		return
	end
	local region
	if element == "beam" then region = beam
	elseif element == "sides" then region = sides[1]
	elseif element == "petlabel" then region = root.petIcon:IsShown() and root.petIcon or root.groups[9]
	elseif element == "numbers" then
		for g = 8, 1, -1 do
			if root.groups[g]:IsShown() then region = root.groups[g] end
		end
	elseif element == "petplace" or (element == "petgroup" and db.pets == "window") then region = petRoot
	elseif element ~= "petgroup" then region = root end
	if region and region:IsShown() then return region, root:GetEffectiveScale() end
end

-- After a change.
function Share.Changed(element)
	PickSize()
	if element == "place" or element == "petplace" or not element then
		Place()
		PlacePets()
	end
	rosterDirty = true
	RefreshOptions()
end

function Share.OpenOptions()
	if not options or not options:IsShown() then ToggleOptions() end
	return options
end

end -- of what's shared

------------------------------------------------------------------------
-- /wc3rf
------------------------------------------------------------------------

do

local NEXT_BORDER = { theme = "vines", vines = "none", none = "frame", frame = "theme" }
local COMMANDS = {}

for i = 1, table.getn(TOGGLES) do
	local t = TOGGLES[i]
	COMMANDS[t.command or t.key] = function()
		SetToggle(t.key, not db[t.key])
		Print(t.say .. (db[t.key] and " on." or " off."))
	end
end

COMMANDS[""] = function() ToggleOptions() end

COMMANDS.test = function(arg)
	local n = tonumber(arg)
	if n then
		SetPreview(math.max(1, math.min(40, math.floor(n))))
	else
		SetPreview(not testing and 40 or false)
	end
	Print(testing and ("showing " .. testing .. " pretend members. /wc3rf test again to stop.") or "preview off.")
end

COMMANDS.party = function()
	SetParty(not db.party)
	Print(db.party and "shown in parties and raids." or "shown in raids only.")
end

COMMANDS.replace = function()
	SetReplace(db.keepdefault)
	Print(db.keepdefault and "the default party and raid frames are left alone." or "replacing the default party and raid frames.")
end

local function SizeCommand(key)
	return function()
		SetSize(size.key == key and "normal" or key)
		Print(SIZE_NAMES[size.key] .. " size." .. (size.names and "" or " Hover a member for their name."))
	end
end
COMMANDS.compact = SizeCommand("compact")
COMMANDS.super = SizeCommand("super")

COMMANDS.race = function(arg)
	local pick
	for i = 1, table.getn(RACES) do
		if not pick and arg ~= "" and string.find(RACES[i], arg, 1, true) == 1 then pick = RACES[i] end
	end
	if pick or arg == "auto" then
		SetRace(pick)
		Print("theme: " .. RaceText() .. ".")
	else
		Print("theme: " .. RaceText() .. ". Choose with /wc3rf theme auto, " .. table.concat(RACES, ", ") .. ".")
	end
end

COMMANDS.theme = COMMANDS.race

COMMANDS.portrait = function(arg)
	if PORTRAIT_NAMES[arg] then SetPortrait(arg) end
	Print("portrait: " .. PORTRAIT_NAMES[db.portrait] .. "." .. (PORTRAIT_NAMES[arg] and "" or " Choose with /wc3rf portrait icon, 2d or 3d."))
end

COMMANDS.inset = function(arg)
	if tonumber(arg) then SetInset(tonumber(arg)) end
	Print("portrait inset " .. db.inset .. "." .. (tonumber(arg) and "" or " Set it with /wc3rf inset 0 to 6 (normally 2)."))
end

COMMANDS.pets = function(arg)
	local pick
	for i = 1, table.getn(PETS) do
		if arg == PETS[i] then pick = arg end
		if arg == "" and db.pets == PETS[i] then pick = PETS[i + 1] or PETS[1] end
	end
	if arg == "9" then pick = "group" end
	if pick then SetPets(pick) end
	Print("pets: " .. string.lower(PET_NAMES[db.pets]) .. "." .. (pick and "" or " Choose with /wc3rf pets off, owner, group or window."))
end

COMMANDS.petscale = function(arg)
	if tonumber(arg) then SetPetScale(tonumber(arg)) end
	Print("pet scale " .. db.petscale .. "." .. (tonumber(arg) and "" or " Set it with /wc3rf petscale 0.5 to 2."))
end

COMMANDS.petlabel = function(arg)
	if arg == "pets" then arg = "text" elseif arg == "9" then arg = "number" end
	if PETLABEL_NAMES[arg] then SetPetLabel(arg) end
	Print("raid group 9's label: " .. PETLABEL_NAMES[db.petlabel] .. "." .. (PETLABEL_NAMES[arg] and "" or " Choose with /wc3rf petlabel paw, icon, pets or 9."))
end

COMMANDS.petnames = function(arg)
	if PETNAME_NAMES[arg] then SetPetNames(arg) end
	Print("pet names: " .. PETNAME_NAMES[db.petnames] .. "." .. (PETNAME_NAMES[arg] and "" or " Choose with /wc3rf petnames pet, hover, small, short, under, inline or owner."))
end

COMMANDS.health = function(arg)
	SetHealth(HEALTH_NAMES[arg] and arg or (db.health == "class" and "health" or "class"))
	Print("health bar colour: " .. string.lower(HEALTH_NAMES[db.health]) .. ".")
end

COMMANDS.feign = function(arg)
	if FEIGN_NAMES[arg] then SetFeign(arg) end
	Print("Feign Death prompt: " .. string.lower(FEIGN_NAMES[db.feign]) .. "." .. (FEIGN_NAMES[arg] and "" or " Choose with /wc3rf feign off, brief or always."))
end

COMMANDS.fade = function(arg)
	if tonumber(arg) then SetFade(tonumber(arg) / 100) end
	Print("out of range members show at " .. Percent(db.fade) .. "." .. (tonumber(arg) and "" or " Set it with /wc3rf fade 10 to 100."))
end

COMMANDS.dark = function(arg)
	if tonumber(arg) then SetDark(tonumber(arg) / 100) end
	Print("background " .. Percent(db.dark) .. "." .. (tonumber(arg) and "" or " Set it with /wc3rf dark 10 to 100."))
end

COMMANDS.border = function(arg)
	if arg == "thin" then arg = "vines" elseif arg == "all" then arg = "frame" end
	SetBorder(BORDER_NAMES[arg] and arg or NEXT_BORDER[Border()])
	Print("border for the " .. SIZE_NAMES[size.key] .. " size: " .. BORDER_NAMES[Border()] .. ".")
end

COMMANDS.background = function()
	SetBackground(db.nobg)
	Print(db.nobg and "background off." or "background on.")
end

COMMANDS.scale = function(arg)
	if tonumber(arg) then SetScale(tonumber(arg)) end
	Print("scale " .. db.scale .. "." .. (tonumber(arg) and "" or " Set it with /wc3rf scale 0.5 to 2."))
end

COMMANDS.reset = function()
	ResetPlace()
	Print("position and scale reset.")
end

COMMANDS.advanced = function()
	if Share.Toggle then
		Share.Toggle(Share.OpenOptions())
	else
		Print("advanced mode needs a full restart of the game after updating.")
	end
end

-- /wc3rf dock [frame name]: without a name, whatever is under the mouse.
COMMANDS.dock = function(_, name)
	if not Share.Dock then return end
	if not name or name == "" then name = Share.NameOf(GetMouseFocus()) end
	local frame = name and getglobal(name)
	if type(frame) ~= "table" or type(frame.GetFrameLevel) ~= "function" or not Share.NameOf(frame) then
		Print("point at a part of the interface while you press Enter, or give its name: /wc3rf dock MinimapCluster. /wc3rf undock lets go.")
		return
	end
	Share.Dock(name)
	Print("docked to " .. name .. ". Shift-drag moves the panel, and it stays attached. /wc3rf undock lets go.")
end

COMMANDS.undock = function()
	if Share.Dock then Share.Dock(nil) end
	Print("the panel is attached to the screen.")
end

-- /wc3rf rotate [90, 180, 270]
COMMANDS.rotate = function(arg)
	if not Share.Rotate then return end
	local turns = math.floor((tonumber(arg) or 90) / 90 + 0.5)
	Share.Rotate(math.mod(turns, 4) + (turns < 0 and 4 or 0))
	Print("layout and art turned. Again for another quarter turn, or /wc3rf rotate 180.")
end

-- /wc3rf preset [name]: without a name, lists them.
COMMANDS.preset = function(_, _, name)
	local presets = Share.Presets
	if not presets then return end
	local layout = name ~= "" and presets.Find(name)
	if layout then
		presets.Use(layout, db.presetplace)
		Print("using the preset " .. layout.name .. ". /wc3rf undo goes back.")
		return
	end
	local function Names(list)
		local names = {}
		for i = 1, table.getn(list) do names[i] = list[i].name end
		return table.concat(names, ", ")
	end
	Print("presets: " .. Names(presets.BuiltIn) .. ".")
	if table.getn(presets.Own()) > 0 then Print("yours: " .. Names(presets.Own()) .. ".") end
end
COMMANDS.presets = COMMANDS.preset

COMMANDS.save = function(_, _, name)
	if not Share.Presets then return end
	local layout, why = Share.Presets.Save(name)
	Print(layout and "saved this layout as " .. layout.name .. "." or why)
end

COMMANDS.undo = function()
	if not Share.Presets then return end
	Print(Share.Presets.Undo() and "back to how it was before the preset." or "there's no preset to undo.")
end

COMMANDS.export = function(arg)
	if Share.Presets then Share.Presets.ShowExport(arg == "all") end
end

COMMANDS.import = function()
	if Share.Presets then Share.Presets.ShowImport() end
end

COMMANDS.help = function()
	Print("/wc3rf opens the options, /wc3rf advanced the detailed ones. Click a member to target, Alt-click to assist, right-click for the menu.")
	Print("Look: theme [auto, or a name: /wc3rf theme lists them], border [theme, all, thin, none], background, dark [10-100], portrait [icon, 2d, 3d], inset [0-6], health [health, class]")
	Print("Layout: compact, super, scale [0.5-2], pets [off, owner, group, window], petscale [0.5-2], petlabel [paw, icon, pets, 9], petnames [pet, hover, small, short, under, inline, owner], party, replace, numbers, lock, reset, dock [frame], undock, rotate [90, 180, 270], test [1-40]")
	Print("Presets: preset [name], save [name], undo, export, export all, import")
	Print("Show: names, mana, marks, debuffs, tooltips, flash, trueshot, feign [off, brief, always], fade [10-100]")
end

SLASH_WIIIUIRAID1 = "/wc3rf"
SlashCmdList["WIIIUIRAID"] = function(msg)
	if not db then return end
	local _, _, cmd, arg = string.find(string.lower(msg or ""), "^%s*(%a*)%s*(%S*)")
	local run = COMMANDS[cmd] or COMMANDS.help
	-- Frame names need their capitals, and presets can have spaces in their names.
	local _, _, name = string.find(msg or "", "^%s*%a+%s+(%S+)")
	local _, _, rest = string.find(msg or "", "^%s*%a+%s+(.-)%s*$")
	run(arg, name, rest or "")
end

end -- of the commands
