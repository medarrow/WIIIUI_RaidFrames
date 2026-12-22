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
	if not db.numbers then size.gutter = size.pad end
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
		model:SetFrameLevel(card:GetFrameLevel() + 1)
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

-- Shows the class icon, 2D face or 3D model. Does nothing if it's already right,
-- unless fresh is set (the player's looks changed).
local function UpdatePortrait(card, fresh)
	local kind, unit = db.portrait, card.unit
	if card.fake then
		unit = card.pet and "pet" or "player"
		if card.pet and not UnitExists("pet") then kind = "icon" end
	elseif kind ~= "icon" and not ((card.pet or UnitIsConnected(unit)) and UnitIsVisible(unit)) then
		-- Too far away: the client has no model to show.
		kind = "icon"
	end
	if kind == "3d" and card.away then kind = "2d" end

	local petIcon = card.pet and kind == "icon" and PetIcon(card)
	local face = kind .. unit .. (card.name or "") .. (card.class or "") .. (petIcon or "")
	if face == card.face and not (fresh and kind ~= "icon") then return end
	card.face = face

	local icon, color = card.icon, RAID_CLASS_COLORS[card.class or ""]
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
		icon:SetTexCoord(0.15, 0.85, 0.15, 0.85)
	elseif petIcon then
		icon:SetTexture(petIcon)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		local coords = CLASS_COORDS[card.class or ""]
		if coords then
			icon:SetTexture(CLASS_ICONS)
			-- Trim each cell's own border.
			icon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
		else
			icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end

	-- A face doesn't tell you the class, so portraits get a class-coloured frame.
	-- Pets get their owner's colour.
	if (db.portrait ~= "icon" or card.pet) and color then
		card.frame:SetTexture(ART .. "ring")
		card.r, card.g, card.b = color.r, color.g, color.b
	else
		card.frame:SetTexture(ART .. "frame")
		card.r, card.g, card.b = 1, 1, 1
	end
	card.frame:SetVertexColor(card.r, card.g, card.b)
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

	local label
	if not s.online then label = "Off"
	elseif s.dead then label = "Dead"
	elseif s.feign then label = "Feign" end
	card.away = (not s.online or s.dead) and true or false

	if card.away then
		card.health:SetValue(0)
		card.power:SetValue(0)
		card.icon:SetVertexColor(0.35, 0.35, 0.35)
	else
		card.health:SetValue(pct)
		local color = db.health == "class" and RAID_CLASS_COLORS[card.class or ""]
		if color then
			card.health:SetStatusBarColor(color.r, color.g, color.b)
		else
			card.health:SetStatusBarColor(HealthColor(pct))
		end
		local maxMp = s.mpMax or 0
		card.power:SetValue(maxMp > 0 and (s.mp or 0) / maxMp or 0)
		if s.power == 1 then card.power:SetStatusBarColor(0.85, 0.1, 0.1)
		elseif s.power == 2 then card.power:SetStatusBarColor(1, 0.5, 0.25)
		elseif s.power == 3 then card.power:SetStatusBarColor(0.95, 0.85, 0.15)
		else card.power:SetStatusBarColor(0.15, 0.35, 1) end
		card.icon:SetVertexColor(1, 1, 1)
	end
	-- Only the first letter fits on super compact icons.
	if label and card.layout.letters then label = string.sub(label, 1, 1) end
	card.status:SetText(label or "")

	if s.mark and db.marks then
		SetRaidTargetIconTexture(card.mark, s.mark)
		card.mark:Show()
	else
		card.mark:Hide()
	end
	UpdatePortrait(card)
end

local function UpdateDebuff(card)
	local texture, count
	if card.fake then texture = card.fake.debuff else texture, count = UnitDebuff(card.unit, 1) end
	if texture and db.debuffs and not card.away then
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
		if on then card.select:Show() else card.select:Hide() end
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
	this.over = true
	ShowName(this)
	if this.fake or not this.unit then return end
	if SetMouseoverUnit then SetMouseoverUnit(this.unit) end
	if not db.tooltips then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, this)
	GameTooltip:SetUnit(this.unit)
	GameTooltip:Show()
end

local function Card_OnLeave()
	this.over = nil
	ShowName(this)
	if SetMouseoverUnit then SetMouseoverUnit() end
	GameTooltip:Hide()
end

local function Font(fs, size)
	local path = HasArt() and (WC3 .. "other\\fonts\\blq55.TTF") or STANDARD_TEXT_FONT
	if not fs:SetFont(path, size, "OUTLINE") then fs:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE") end
end

local function MakeBar(card)
	local bar = CreateFrame("StatusBar", nil, card)
	bar:SetStatusBarTexture(ART .. "bar")
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetTexture(0, 0, 0, 1)
	back:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	back:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	return bar
end

local function Square(region, side)
	region:SetWidth(side)
	region:SetHeight(side)
end

local function SizeBar(bar, card, size, y, height)
	bar:SetWidth(size.w - (size.margin or 4))
	bar:SetHeight(height)
	bar:ClearAllPoints()
	bar:SetPoint("TOP", card, "TOP", 0, y)
end

local function SizeCard(card, size)
	if card.layout == size and card.inset == db.inset then return end
	card.layout, card.inset = size, db.inset
	card:SetWidth(size.w)
	card:SetHeight(size.h)
	-- Always leave enough of the picture to recognise on the smallest icons.
	Square(card.icon, math.max(size.icon * 0.4, size.icon - 2 * db.inset))
	Square(card.back, size.icon - 3)
	Square(card.frame, size.icon)
	if card.model then
		if card.model.RefreshCamera then card.model:RefreshCamera() else card.cameraDue = 4 end
	end
	Square(card.mark, size.badge)
	Square(card.debuff, size.badge - 1)
	Square(card.hint, size.badge + 1)
	card.debuff:ClearAllPoints()
	card.debuff:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -size.icon + size.badge - 1)
	Font(card.status, size.status)
	SizeBar(card.health, card, size, size.healthY, size.health)
	if size.power then
		SizeBar(card.power, card, size, size.powerY, size.power)
		card.power:Show()
	else
		card.power:Hide()
	end
	card.label:ClearAllPoints()
	card.label:SetPoint("TOP", card, "TOP", 0, size.nameY)
	card.label:SetWidth(size.w)
	card.label:SetHeight((size.nameSize + 1) * (size.nameLines or 1))
	Font(card.label, size.nameSize)
	if size.names and size.noteSize then
		Font(card.note, size.noteSize)
		card.note:SetWidth(size.w)
		card.note:SetHeight(size.noteSize + 1)
		card.note:Show()
	else
		card.note:Hide()
	end
	if size.names then card.label:Show() else card.label:Hide() end
end

-- The first letters of a name, without cutting an accented letter in half.
local function Shorten(name)
	local last = 3
	while (string.byte(name, last + 1) or 0) >= 128 and string.byte(name, last + 1) < 192 do last = last + 1 end
	return string.sub(name, 1, last)
end

-- Pets can show their owner's name too.
local function NameText(card)
	local name, owner = card.name or "", card.owner
	if not card.pet or not owner or db.petnames == "pet" then return name end
	if db.petnames == "inline" then return owner .. "'s " .. name end
	if db.petnames == "under" then return name .. "\n(" .. owner .. ")" end
	if db.petnames == "short" then return name .. " (" .. Shorten(owner) .. ")" end
	if db.petnames == "small" or (db.petnames == "hover" and not card.over) then return name end
	return owner
end

function ShowName(card)
	card.label:SetText(NameText(card))
	card.note:SetText(card.pet and card.owner or "")
end

local function MakeCard(pool, name, index)
	local card = CreateFrame("Button", name .. index, root)
	card.state = {}

	card.select = card:CreateTexture(nil, "BACKGROUND")
	card.select:SetTexture(0.2, 1, 0.2, 0.45)
	card.select:SetPoint("TOPLEFT", card, "TOPLEFT", 1, 0)
	card.select:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
	card.select:Hide()

	-- Fills the gap when the picture is inset from its frame.
	card.back = card:CreateTexture(nil, "BORDER")
	card.back:SetTexture(0, 0, 0, 1)

	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetTexture(CLASS_ICONS)

	-- Everything drawn on top of the portrait sits on its own frame, above the 3D model.
	local over = CreateFrame("Frame", nil, card)
	over:SetAllPoints(card)
	over:SetFrameLevel(card:GetFrameLevel() + 2)

	card.frame = over:CreateTexture(nil, "ARTWORK")
	card.frame:SetTexture(ART .. "frame")
	card.frame:SetPoint("TOP", card, "TOP", 0, -1)
	card.back:SetPoint("CENTER", card.frame, "CENTER", 0, 0)
	card.icon:SetPoint("CENTER", card.frame, "CENTER", 0, 0)

	card.status = over:CreateFontString(nil, "OVERLAY")
	Font(card.status, 9)
	card.status:SetPoint("CENTER", card.icon, "CENTER", 0, 0)
	card.status:SetTextColor(1, 0.35, 0.25)

	card.mark = over:CreateTexture(nil, "OVERLAY")
	card.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	card.mark:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -1)
	card.mark:Hide()

	card.debuff = over:CreateTexture(nil, "OVERLAY")
	card.debuff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.debuff:Hide()

	card.count = over:CreateFontString(nil, "OVERLAY")
	Font(card.count, 8)
	card.count:SetPoint("BOTTOMRIGHT", card.debuff, "BOTTOMRIGHT", 2, -1)

	-- Hunter prompt: Trueshot Aura missing, or Feign Death when you have aggro.
	card.hint = over:CreateTexture(nil, "OVERLAY")
	card.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	card.hint:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.hint:Hide()

	card.health = MakeBar(card)
	card.power = MakeBar(card)

	card.label = card:CreateFontString(nil, "OVERLAY")
	Font(card.label, 8)
	card.label:SetWidth(NORMAL.w)
	card.label:SetHeight(9)

	-- The owner's name in small, dim letters, for one of the pet name styles.
	card.note = card:CreateFontString(nil, "OVERLAY")
	Font(card.note, 6)
	card.note:SetPoint("TOP", card.label, "BOTTOM", 0, 1)
	card.note:SetTextColor(0.75, 0.75, 0.75, 0.8)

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

local function Crop(texture, art, fromU, toU, fromV, toV)
	local w, h = art[1], art[2]
	local left, right, top, bottom = art[3] / w, art[4] / w, art[5] / h, art[6] / h
	texture:SetTexCoord(left + (right - left) * fromU, left + (right - left) * toU,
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

local function HasThemeArt()
	return THEMES[Race()].own or HasArt()
end

-- The files for the theme's top beam and side trim.
local function BeamFile()
	return THEMES[Race()].own and ART .. Race() .. "_beam" or WC3 .. ThemeName() .. "\\actionbar\\ext1"
end

local function SideFile()
	return THEMES[Race()].own and ART .. Race() .. "_side" or WC3 .. ThemeName() .. "\\bottom right\\BottomRight_Middle"
end

-- One edge of the thin border: repeats the race's trim along the edge, centred on it.
local TRIM, TRIM_LENGTH, CORNER = 12, 96, 14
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

local function LayTrim(frame, pool, used, race, vertical, point, length)
	local at = 0
	while at < length do
		local piece = math.min(TRIM_LENGTH, length - at)
		used = used + 1
		local t = TrimPiece(frame, pool, used, "ARTWORK", race .. (vertical and "_v" or "_h"))
		if vertical then
			t:SetTexCoord(0, 1, 0, piece / TRIM_LENGTH)
			t:SetWidth(TRIM)
			t:SetHeight(piece)
			t:SetPoint("TOP", frame, point, 0, -at)
		else
			t:SetTexCoord(0, piece / TRIM_LENGTH, 0, 1)
			t:SetWidth(piece)
			t:SetHeight(TRIM)
			t:SetPoint("LEFT", frame, point, at, 0)
		end
		at = at + piece
	end
	return used
end

local function ThinBorder(frame, pool, race, width, height)
	for i = 1, table.getn(pool) do pool[i]:Hide() end
	local used = LayTrim(frame, pool, 0, race, true, "TOPLEFT", height)
	used = LayTrim(frame, pool, used, race, true, "TOPRIGHT", height)
	used = LayTrim(frame, pool, used, race, false, "TOPLEFT", width)
	used = LayTrim(frame, pool, used, race, false, "BOTTOMLEFT", width)
	-- Vines just cross at the corners; the others get a stud, plate or skull.
	if race == "nightelf" then return end
	for i = 1, 4 do
		local t = TrimPiece(frame, pool, used + i, "OVERLAY", race .. "_c")
		t:SetTexCoord(0, 1, 0, 1)
		t:SetWidth(CORNER)
		t:SetHeight(CORNER)
		t:SetPoint("CENTER", frame, CORNERS[i], 0, 0)
	end
end

-- One edge of the four-sided border, made of whole pieces that are mirrored in turn so
-- their ends meet. The outer side of the beam always faces out.
local function LayRail(frame, pool, used, edge, file, art, info, length, scale, from, drop)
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
		t:ClearAllPoints()
		local a, b = art[1] / w, art[2] / w
		if math.floor(i / 2) * 2 == i then a, b = b, a end
		local at = from + (i - 1) * step
		if vertical then
			t:SetWidth(thick)
			t:SetHeight(step)
			if edge == "LEFT" then
				t:SetTexCoord(a, out, b, out, a, into, b, into)
				t:SetPoint("TOPRIGHT", frame, "TOPLEFT", drop, -at)
			else
				t:SetTexCoord(a, into, b, into, a, out, b, out)
				t:SetPoint("TOPLEFT", frame, "TOPRIGHT", -drop, -at)
			end
		else
			t:SetWidth(step)
			t:SetHeight(thick)
			if edge == "TOP" then
				t:SetTexCoord(a, b, out, into)
				t:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", at, -drop)
			else
				t:SetTexCoord(a, b, into, out)
				t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", at, drop)
			end
		end
		t:Show()
	end
	return used
end

local function FrameArt(frame, pool, width, height)
	local race = Race()
	local info, rail = THEMES[race], RAILS[race]
	local file = BeamFile()
	-- Smaller sizes get thinner beams.
	local k = PanelWidth(size) / PanelWidth(NORMAL)
	local scale, drop = rail.scale * k, rail.drop * k
	local art = rail.side
	-- The top and bottom reach a little past the outside of the sides.
	local over = (art[4] - art[3]) * scale - drop + 4 * k
	local used = LayRail(frame, pool, 0, "LEFT", file, art, info, height, scale, 0, drop)
	used = LayRail(frame, pool, used, "RIGHT", file, art, info, height, scale, 0, drop)
	local long, longDrop = rail.long or art, (rail.longDrop or rail.drop) * k
	used = LayRail(frame, pool, used, "TOP", file, long, info, width + over * 2, scale, -over, longDrop)
	used = LayRail(frame, pool, used, "BOTTOM", file, long, info, width + over * 2, scale, -over, longDrop)
	local corner = rail.corner
	if corner then
		used = used + 1
		local t = pool[used]
		if not t then
			t = frame:CreateTexture(nil, "OVERLAY")
			pool[used] = t
		end
		t:SetDrawLayer("OVERLAY")
		t:SetTexture(file)
		t:SetTexCoord(corner[1] / info.beam[1], corner[2] / info.beam[1], corner[3] / info.beam[2], corner[4] / info.beam[2])
		t:SetWidth((corner[2] - corner[1]) * scale)
		t:SetHeight((corner[4] - corner[3]) * scale)
		t:ClearAllPoints()
		-- Lined up with the top edge, so the beam runs on from it.
		t:SetPoint("TOPLEFT", frame, "TOPLEFT", -over - 3 * k, (long[4] - long[3]) * scale - longDrop)
		t:Show()
	end
end

-- The pet window is too small for the usual beam, so it gets the thin border instead.
local function ApplyPetTheme()
	if not petWidth then return end
	local border, race = Border(), Race()
	local look = ThemeName() .. size.key .. petWidth .. "x" .. petHeight .. border .. (db.nobg and "clear" or db.dark)
	if look == petLook then return end
	petLook = look
	petRoot:SetBackdropColor(0, 0, 0, db.nobg and 0 or db.dark)
	for i = 1, table.getn(petThin) do petThin[i]:Hide() end
	for i = 1, table.getn(petRails) do petRails[i]:Hide() end
	if border == "frame" and HasThemeArt() then
		FrameArt(petRoot, petRails, petWidth, petHeight)
	elseif border ~= "none" then
		ThinBorder(petRoot, petThin, race, petWidth, petHeight)
	end
end

local function ApplyTheme()
	ApplyPetTheme()
	local width, height = currentWidth, currentHeight
	local name = ThemeName()
	local border = Border()
	local look = name .. width .. "x" .. height .. size.key .. border .. (db.nobg and "clear" or db.dark)
	if look == currentLook then return end
	currentLook = look

	for i = 1, table.getn(sides) do sides[i]:Hide() end
	for i = 1, table.getn(thin) do thin[i]:Hide() end
	for i = 1, table.getn(rails) do rails[i]:Hide() end
	if border == "frame" and not HasThemeArt() then border = "theme" end
	-- The drag strip: the whole beam, or just the top edge.
	handle:SetHeight((border == "theme" or border == "frame") and 24 or TRIM)
	root:SetBackdropColor(0, 0, 0, db.nobg and 0 or db.dark)
	root:SetBackdropBorderColor(0.45, 0.42, 0.36, (border == "theme" and not db.nobg) and 1 or 0)
	if border ~= "theme" then
		beam:Hide()
		if border == "vines" then ThinBorder(root, thin, Race(), width, height) end
		if border == "frame" then FrameArt(root, rails, width, height) end
		return
	end
	if not HasThemeArt() then
		beam:Hide()
		return
	end

	local info = THEMES[Race()]
	local art = info.beam
	-- A narrower panel gets a proportionally smaller beam and trim.
	local k = PanelWidth(size) / PanelWidth(NORMAL)
	local beamW, sideW = width + 28 * k, info.sideW * k
	beam:SetTexture(BeamFile())
	Crop(beam, art, 0, 1, 0, 1)
	beam:SetWidth(beamW)
	-- Pets next to their owners widen the panel; the beam gets longer, not thicker.
	beam:SetHeight((PanelWidth(size) + 28 * k) * (art[6] - art[5]) / (art[4] - art[3]))
	beam:ClearAllPoints()
	beam:SetPoint("BOTTOM", root, "TOP", (info.shift or 0) * k, -info.drop * k)
	beam:Show()

	-- Trim down both sides, repeated instead of stretched.
	art = info.side
	local pieceH = sideW * (art[6] - art[5]) / (art[4] - art[3])
	local used, y = 0, 0
	while y < height do
		local h = height - y
		if h > pieceH then h = pieceH end
		for side = 1, 2 do
			used = used + 1
			local t = sides[used]
			if not t then
				t = root:CreateTexture(nil, "ARTWORK")
				sides[used] = t
			end
			t:SetTexture(SideFile())
			t:SetWidth(sideW)
			t:SetHeight(h)
			t:ClearAllPoints()
			if side == 1 then
				Crop(t, art, 0, 1, 0, h / pieceH)
				t:SetPoint("TOPRIGHT", root, "TOPLEFT", 2, -y)
			else
				Crop(t, art, 1, 0, 0, h / pieceH)
				t:SetPoint("TOPLEFT", root, "TOPRIGHT", -2, -y)
			end
			t:Show()
		end
		y = y + h
	end
end

-- Room for the four-sided border, where nothing has been moved yet.
local function FrameRoom()
	return Border() == "frame" and HasThemeArt() and 30 * PanelWidth(size) / PanelWidth(NORMAL) or 0
end

local function Place()
	root:SetScale(db.scale)
	root:ClearAllPoints()
	if db.x then
		root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x / db.scale, db.y / db.scale)
	else
		root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24 / db.scale + FrameRoom(), -150 / db.scale)
	end
end

-- Under the main panel until it's been moved.
local function PlacePets()
	petRoot:SetScale(db.scale)
	petRoot:ClearAllPoints()
	if db.petx then
		petRoot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.petx / db.scale, db.pety / db.scale)
	else
		petRoot:SetPoint("TOPLEFT", root, "BOTTOMLEFT", 0, -16 - 2 * FrameRoom())
	end
end

local function StopPetDrag()
	if not petRoot.moving then return end
	petRoot.moving = nil
	petRoot:StopMovingOrSizing()
	db.petx, db.pety = petRoot:GetLeft() * db.scale, petRoot:GetTop() * db.scale
	PlacePets()
end

local function StopDrag()
	if not root.moving then return end
	root.moving = nil
	root:StopMovingOrSizing()
	db.x, db.y = root:GetLeft() * db.scale, root:GetTop() * db.scale
	Place()
end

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
		pool[i].unit, pool[i].face, pool[i].over = nil, nil, nil
		pool[i]:Hide()
	end
end

local function UpdateRoster()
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

	-- Empty groups take no space.
	local filled, row, rows, widest = {}, {}, 0, 5 * size.w
	for i = 1, shown do filled[list[i].group] = 0 end
	for g = 1, 8 do
		if filled[g] then rows = rows + 1; row[g] = rows end
	end
	-- Pets can be a ninth group under the others, with as many to a line as fit.
	local rowHeight, petLines, perLine, petCount = size.h, 0, size.petcard.perLine, 0
	for i = 1, shown do
		if list[i].pet then petCount = petCount + 1 end
	end
	if db.pets == "owner" and petCount > 0 then
		rowHeight = math.max(rowHeight, size.pet.drop + size.pet.h)
	elseif db.pets == "group" and petCount > 0 then
		perLine = math.max(1, math.floor(widest / size.petcard.w + 0.001))
		petLines = math.ceil(petCount / perLine)
		widest = math.max(widest, math.min(perLine, petCount) * size.petcard.w)
		row[9] = rows + 1
	end
	local petsTop = -size.pad - rows * rowHeight
	for g = 1, 9 do
		local fs = root.groups[g]
		if row[g] and (rows > 1 or row[9]) and db.numbers then
			local y = -size.pad - (row[g] - 1) * rowHeight - size.icon / 2 - 1
			if g == 9 then y = petsTop - size.petcard.icon / 2 - 1 end
			fs:ClearAllPoints()
			fs:SetPoint("CENTER", root, "TOPLEFT", size.gutter / 2 + 2, y)
			fs:SetText(g)
			fs:Show()
		else
			fs:Hide()
		end
	end

	local members, pets = 0, 0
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
		if m.pet and db.pets ~= "owner" then
			layout = size.petcard
			local line = math.floor((pets - 1) / perLine)
			x, y = (pets - 1 - line * perLine) * layout.w, -line * layout.h
			if db.pets == "window" then
				anchor = petRoot
				x, y = x + size.pad, y - size.pad
			else
				x, y = x + size.gutter, y + petsTop
			end
		else
			if m.pet then layout = size.pet end
			x = size.gutter + filled[m.group] - (layout.near or 0)
			y = -size.pad - (row[m.group] - 1) * rowHeight - (layout.drop or 0)
			filled[m.group] = filled[m.group] + layout.w
			widest = math.max(widest, filled[m.group])
		end
		live[i] = card
		card.unit, card.fake, card.name, card.class, card.pet = m.unit, m.fake, m.name, m.class, m.pet
		card.group, card.raidIndex, card.owner = m.group, m.raidIndex, m.owner
		SizeCard(card, layout)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", anchor, "TOPLEFT", x, y)

		local color = RAID_CLASS_COLORS[m.class or ""] or { r = 1, g = 1, b = 1 }
		ShowName(card)
		card.label:SetTextColor(color.r, color.g, color.b)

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

	currentWidth, currentHeight = size.gutter + widest + size.pad, size.pad * 2 + rows * rowHeight + petLines * size.petcard.h
	root:SetWidth(currentWidth)
	root:SetHeight(currentHeight)
	if db.pets == "window" and pets > 0 then
		petWidth = size.pad * 2 + math.min(perLine, pets) * size.petcard.w
		petHeight = size.pad * 2 + math.ceil(pets / perLine) * size.petcard.h
		petRoot:SetWidth(petWidth)
		petRoot:SetHeight(petHeight)
		petRoot:Show()
	else
		petRoot:Hide()
	end
	ApplyTheme()
	UpdateTarget()
	HideDefaults()
	root:Show()
end

------------------------------------------------------------------------
-- Range, aggro and hunter prompts
------------------------------------------------------------------------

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
		if c.wanted then
			c.hint:SetTexture(c.wanted)
			c.hint:Show()
		else
			c.hint:Hide()
		end
	end
end

local function Tick(full)
	if spellsDirty then ScanSpells() end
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
		if not (c.aggro and db.flash) then c.frame:SetVertexColor(c.r, c.g, c.b) end
	end
	ApplyTheme()
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local HEALTH_EVENTS = {
	UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_MANA = true, UNIT_MAXMANA = true,
	UNIT_RAGE = true, UNIT_MAXRAGE = true, UNIT_ENERGY = true, UNIT_MAXENERGY = true,
	UNIT_DISPLAYPOWER = true,
}

local PET_NAME_STYLES = { pet = true, hover = true, small = true, short = true, under = true, inline = true, owner = true }

local DEFAULTS = {
	party = true, names = true, mana = true, marks = true, debuffs = true, numbers = true, tooltips = true,
	flash = true, trueshot = true, locked = false, feign = "brief", health = "health", fade = 0.45, dark = 0.8, petscale = 1, petnames = "pet",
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
		db.scale = tonumber(db.scale) or 1
		if db.health ~= "class" then db.health = "health" end
		if db.feign ~= "off" and db.feign ~= "always" then db.feign = "brief" end
		db.fade, db.dark = math.max(0.1, math.min(1, db.fade)), math.max(0.1, math.min(1, db.dark))
		if not THEMES[db.race or ""] then db.race = nil end
		if db.portrait ~= "2d" and db.portrait ~= "3d" then db.portrait = "icon" end
		if type(db.lasttheme) ~= "string" then db.lasttheme = nil end
		if db.pets ~= "owner" and db.pets ~= "group" and db.pets ~= "window" then db.pets = "off" end
		db.petscale = math.max(0.5, math.min(2, db.petscale))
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
		if live[i].aggro and db.flash then live[i].frame:SetVertexColor(1, v, v) end
	end
end)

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
end

local function SetSize(key)
	if key == "super" then db.compact = "super" else db.compact = key == "compact" end
	PickSize()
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
	rosterDirty = true
	RefreshOptions()
end

local PETNAMES = { "pet", "hover", "small", "short", "under", "inline", "owner" }
local PETNAME_NAMES = { pet = "Petname", hover = "Owner on hover", small = "Small owner", short = "Petname (Own)", inline = "Owner's Petname", under = "Petname (Owner)", owner = "Owner" }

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
	for i = 1, shown do SizeCard(live[i], live[i].layout) end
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

local function SetToggle(key, on)
	db[key] = on and true or false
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
	db.x, db.y, db.petx, db.pety, db.scale = nil, nil, nil, nil, 1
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
-- /wc3rf
------------------------------------------------------------------------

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

COMMANDS.help = function()
	Print("/wc3rf opens the options. Click a member to target, Alt-click to assist, right-click for the menu.")
	Print("Look: theme [auto, or a name: /wc3rf theme lists them], border [theme, all, thin, none], background, dark [10-100], portrait [icon, 2d, 3d], inset [0-6], health [health, class]")
	Print("Layout: compact, super, scale [0.5-2], pets [off, owner, group, window], petscale [0.5-2], petnames [pet, hover, small, short, under, inline, owner], party, replace, numbers, lock, reset, test [1-40]")
	Print("Show: names, mana, marks, debuffs, tooltips, flash, trueshot, feign [off, brief, always], fade [10-100]")
end

SLASH_WIIIUIRAID1 = "/wc3rf"
SlashCmdList["WIIIUIRAID"] = function(msg)
	if not db then return end
	local _, _, cmd, arg = string.find(string.lower(msg or ""), "^%s*(%a*)%s*(%S*)")
	local run = COMMANDS[cmd] or COMMANDS.help
	run(arg)
end
