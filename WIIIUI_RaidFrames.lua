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
	health = 5, healthY = -31, power = 2, powerY = -37, names = true }
local COMPACT = { key = "compact", gutter = 12, pad = 6, w = 28, h = 31, icon = 21, badge = 10, status = 7,
	health = 4, healthY = -23, power = 1, powerY = -28 }
local SUPER = { key = "super", gutter = 13, pad = 5, w = 20, h = 22, icon = 16, badge = 9, status = 8,
	health = 3, healthY = -17, letters = true, border = "vines" }
local size = NORMAL
local db

local function PanelWidth(s) return s.gutter + 5 * s.w + s.pad end

-- "theme" (WIIIUI's beam and trim), "vines" or "none", remembered for each size.
local function Border()
	return db.border[size.key] or size.border or "theme"
end

local function PickSize()
	size = (db.compact == "super" and SUPER) or (db.compact and COMPACT) or NORMAL
end
local TICK, FULL_REFRESH = 0.25, 2

local CLASS_COORDS = {
	WARRIOR = {0, 0.25, 0, 0.25},     MAGE    = {0.25, 0.5, 0, 0.25},
	ROGUE   = {0.5, 0.75, 0, 0.25},   DRUID   = {0.75, 1, 0, 0.25},
	HUNTER  = {0, 0.25, 0.25, 0.5},   SHAMAN  = {0.25, 0.5, 0.25, 0.5},
	PRIEST  = {0.5, 0.75, 0.25, 0.5}, WARLOCK = {0.75, 1, 0.25, 0.5},
	PALADIN = {0, 0.25, 0.5, 0.75},
}

-- Trueshot Aura only gives attack power, so these never need it.
local NO_TRUESHOT = { MAGE = true, WARLOCK = true, PRIEST = true }

-- The part of each WIIIUI texture that holds art, in pixels:
-- file width, file height, left, right, top, bottom.
local THEMES = {
	nightelf = { beam = {512, 128, 0, 512, 50, 128}, side = {64, 512, 27, 64, 22, 512}, sideW = 14, drop = 13 },
	human    = { beam = {512, 64, 61, 512, 15, 56},  side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 3 },
	orc      = { beam = {512, 64, 0, 512, 17, 64},   side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 3 },
	undead   = { beam = {512, 64, 0, 295, 1, 64},    side = {32, 512, 0, 32, 0, 512},   sideW = 8,  drop = 16 },
}

local cards, unitCard, nameCard = {}, {}, {}
local shown = 0
local active, testing = false, false
local isHunter, trueshotSlot, feignSlot
local currentHeight, currentLook
local spellsDirty, rosterDirty = true, true
local root, beam, handle, dropdown
local ToggleOptions
local sides, vines = {}, {}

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
	s.online = UnitIsConnected(u)
	s.hp, s.hpMax = UnitHealth(u), UnitHealthMax(u)
	s.mp, s.mpMax, s.power = UnitMana(u), UnitManaMax(u), UnitPowerType(u)
	s.feign, s.dead = false, false
	if UnitIsDeadOrGhost(u) then
		-- A feigning hunter looks dead to the client but keeps their buffs.
		if card.class == "HUNTER" and HasBuff(u, FEIGN) then
			s.feign = true
		else
			s.dead = true
		end
	end
	s.mark = GetRaidTargetIndex(u)
	return s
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
		card.health:SetStatusBarColor(HealthColor(pct))
		local maxMp = s.mpMax or 0
		card.power:SetValue(maxMp > 0 and (s.mp or 0) / maxMp or 0)
		if s.power == 1 then card.power:SetStatusBarColor(0.85, 0.1, 0.1)
		elseif s.power == 3 then card.power:SetStatusBarColor(0.95, 0.85, 0.15)
		else card.power:SetStatusBarColor(0.15, 0.35, 1) end
		card.icon:SetVertexColor(1, 1, 1)
	end
	-- Only the first letter fits on super compact icons.
	if label and size.letters then label = string.sub(label, 1, 1) end
	card.status:SetText(label or "")

	if s.mark then
		SetRaidTargetIconTexture(card.mark, s.mark)
		card.mark:Show()
	else
		card.mark:Hide()
	end
end

local function UpdateDebuff(card)
	local texture, count
	if card.fake then texture = card.fake.debuff else texture, count = UnitDebuff(card.unit, 1) end
	if texture and not card.away then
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
		local card = cards[i]
		local on
		if card.fake then on = card.fake.target
		else on = UnitExists("target") and UnitIsUnit("target", card.unit) end
		if on then card.select:Show() else card.select:Hide() end
	end
end

local function OpenMenu(card)
	if card.fake then return end
	dropdown.card = card
	HideDropDownMenu(1)
	ToggleDropDownMenu(1, nil, dropdown, "cursor")
end

local function InitMenu()
	local card = dropdown and dropdown.card
	if not card or not card.unit then return end
	local unit = card.unit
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

local function Card_OnEnter()
	if this.fake or not this.unit then return end
	if SetMouseoverUnit then SetMouseoverUnit(this.unit) end
	GameTooltip_SetDefaultAnchor(GameTooltip, this)
	GameTooltip:SetUnit(this.unit)
	GameTooltip:Show()
end

local function Card_OnLeave()
	if SetMouseoverUnit then SetMouseoverUnit() end
	GameTooltip:Hide()
end

local function Font(fs, size)
	local path = IsAddOnLoaded("WIIIUI") and (WC3 .. "other\\fonts\\blq55.TTF") or STANDARD_TEXT_FONT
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

local function SizeBar(bar, card, y, height)
	bar:SetWidth(size.w - (size.names and 8 or 4))
	bar:SetHeight(height)
	bar:ClearAllPoints()
	bar:SetPoint("TOP", card, "TOP", 0, y)
end

local function SizeCard(card)
	if card.layout == size then return end
	card.layout = size
	card:SetWidth(size.w)
	card:SetHeight(size.h)
	Square(card.icon, size.icon - 4)
	Square(card.frame, size.icon)
	Square(card.mark, size.badge)
	Square(card.debuff, size.badge - 1)
	Square(card.hint, size.badge + 1)
	card.debuff:ClearAllPoints()
	card.debuff:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -size.icon + size.badge - 1)
	Font(card.status, size.status)
	SizeBar(card.health, card, size.healthY, size.health)
	if size.power then
		SizeBar(card.power, card, size.powerY, size.power)
		card.power:Show()
	else
		card.power:Hide()
	end
	if size.names then card.label:Show() else card.label:Hide() end
end

local function MakeCard(index)
	local card = CreateFrame("Button", "WIIIUI_RaidCard" .. index, root)
	card.state = {}

	card.select = card:CreateTexture(nil, "BACKGROUND")
	card.select:SetTexture(0.2, 1, 0.2, 0.45)
	card.select:SetPoint("TOPLEFT", card, "TOPLEFT", 1, 0)
	card.select:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
	card.select:Hide()

	card.icon = card:CreateTexture(nil, "BORDER")
	card.icon:SetTexture(CLASS_ICONS)
	card.icon:SetPoint("TOP", card, "TOP", 0, -3)

	card.frame = card:CreateTexture(nil, "ARTWORK")
	card.frame:SetTexture(ART .. "frame")
	card.frame:SetPoint("TOP", card, "TOP", 0, -1)

	card.status = card:CreateFontString(nil, "OVERLAY")
	Font(card.status, 9)
	card.status:SetPoint("CENTER", card.icon, "CENTER", 0, 0)
	card.status:SetTextColor(1, 0.35, 0.25)

	card.mark = card:CreateTexture(nil, "OVERLAY")
	card.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	card.mark:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -1)
	card.mark:Hide()

	card.debuff = card:CreateTexture(nil, "OVERLAY")
	card.debuff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.debuff:Hide()

	card.count = card:CreateFontString(nil, "OVERLAY")
	Font(card.count, 8)
	card.count:SetPoint("BOTTOMRIGHT", card.debuff, "BOTTOMRIGHT", 2, -1)

	-- Hunter prompt: Trueshot Aura missing, or Feign Death when you have aggro.
	card.hint = card:CreateTexture(nil, "OVERLAY")
	card.hint:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	card.hint:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.hint:Hide()

	card.health = MakeBar(card)
	card.power = MakeBar(card)

	card.label = card:CreateFontString(nil, "OVERLAY")
	Font(card.label, 8)
	card.label:SetWidth(NORMAL.w)
	card.label:SetHeight(9)
	card.label:SetPoint("TOP", card, "TOP", 0, -40)

	card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	card:SetScript("OnClick", Card_OnClick)
	card:SetScript("OnEnter", Card_OnEnter)
	card:SetScript("OnLeave", Card_OnLeave)
	cards[index] = card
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

local function ThemeName()
	if not IsAddOnLoaded("WIIIUI") then return "none" end
	return wc3UI_Options and wc3UI_Options.theme or "orc"
end

-- One edge of the vine border: repeats the vine along the edge, centred on it.
local VINE, VINE_LENGTH = 12, 96
local function LayVine(frame, pool, used, vertical, point, length)
	local at = 0
	while at < length do
		local piece = math.min(VINE_LENGTH, length - at)
		used = used + 1
		local t = pool[used]
		if not t then
			t = frame:CreateTexture(nil, "OVERLAY")
			pool[used] = t
		end
		t:ClearAllPoints()
		if vertical then
			t:SetTexture(ART .. "vine_v")
			t:SetTexCoord(0, 1, 0, piece / VINE_LENGTH)
			t:SetWidth(VINE)
			t:SetHeight(piece)
			t:SetPoint("TOP", frame, point, 0, -at)
		else
			t:SetTexture(ART .. "vine_h")
			t:SetTexCoord(0, piece / VINE_LENGTH, 0, 1)
			t:SetWidth(piece)
			t:SetHeight(VINE)
			t:SetPoint("LEFT", frame, point, at, 0)
		end
		t:Show()
		at = at + piece
	end
	return used
end

local function VineBorder(frame, pool, width, height)
	local used = LayVine(frame, pool, 0, true, "TOPLEFT", height)
	used = LayVine(frame, pool, used, true, "TOPRIGHT", height)
	used = LayVine(frame, pool, used, false, "TOPLEFT", width)
	LayVine(frame, pool, used, false, "BOTTOMLEFT", width)
end

local function ApplyTheme(height)
	local name = ThemeName()
	local border = Border()
	local look = name .. height .. size.key .. border .. (db.nobg and "clear" or "dark")
	if look == currentLook then return end
	currentHeight, currentLook = height, look

	for i = 1, table.getn(sides) do sides[i]:Hide() end
	for i = 1, table.getn(vines) do vines[i]:Hide() end
	-- The drag strip: the whole beam, or just the top edge.
	handle:SetHeight(border == "theme" and 24 or VINE)
	root:SetBackdropColor(0, 0, 0, db.nobg and 0 or 0.8)
	root:SetBackdropBorderColor(0.45, 0.42, 0.36, (border == "theme" and not db.nobg) and 1 or 0)
	if border ~= "theme" then
		beam:Hide()
		if border == "vines" then VineBorder(root, vines, PanelWidth(size), height) end
		return
	end
	if name == "none" then
		beam:Hide()
		return
	end

	-- WIIIUI's custom themes start from a copy of the orc art.
	local info = THEMES[name] or THEMES.orc
	local art = info.beam
	-- A narrower panel gets a proportionally smaller beam and trim.
	local k = PanelWidth(size) / PanelWidth(NORMAL)
	local beamW, sideW = (PanelWidth(NORMAL) + 28) * k, info.sideW * k
	beam:SetTexture(WC3 .. name .. "\\actionbar\\ext1")
	Crop(beam, art, 0, 1, 0, 1)
	beam:SetWidth(beamW)
	beam:SetHeight(beamW * (art[6] - art[5]) / (art[4] - art[3]))
	beam:ClearAllPoints()
	beam:SetPoint("BOTTOM", root, "TOP", 0, -info.drop * k)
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
			t:SetTexture(WC3 .. name .. "\\bottom right\\BottomRight_Middle")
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

local function Place()
	root:SetScale(db.scale)
	root:ClearAllPoints()
	if db.x then
		root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x / db.scale, db.y / db.scale)
	else
		root:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24 / db.scale, -150 / db.scale)
	end
end

local function StopDrag()
	if not root.moving then return end
	root.moving = nil
	root:StopMovingOrSizing()
	db.x, db.y = root:GetLeft() * db.scale, root:GetTop() * db.scale
	Place()
end

local function HidePartyFrames()
	for i = 1, 4 do
		local f = getglobal("PartyMemberFrame" .. i)
		if f and f:IsShown() then f:Hide() end
	end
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
	handle = CreateFrame("Frame", nil, root)
	handle:SetPoint("BOTTOMLEFT", root, "TOPLEFT", 0, -5)
	handle:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", 0, -5)
	handle:SetHeight(24)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if IsShiftKeyDown() then
			root.moving = true
			root:StartMoving()
		end
	end)
	handle:SetScript("OnDragStop", StopDrag)
	handle:SetScript("OnHide", StopDrag)
	handle:SetScript("OnMouseUp", function()
		if arg1 == "RightButton" then ToggleOptions() end
	end)
	handle:SetScript("OnEnter", function()
		GameTooltip:SetOwner(this, "ANCHOR_TOPLEFT")
		GameTooltip:SetText("Shift-drag to move\nRight-click for options")
		GameTooltip:Show()
	end)
	handle:SetScript("OnLeave", function() GameTooltip:Hide() end)
	beam = handle:CreateTexture(nil, "ARTWORK")

	root.groups = {}
	for i = 1, 8 do
		local fs = root:CreateFontString(nil, "OVERLAY")
		Font(fs, 10)
		fs:SetTextColor(1, 0.82, 0.2)
		root.groups[i] = fs
	end

	dropdown = CreateFrame("Frame", "WIIIUI_RaidDropDown", UIParent, "UIDropDownMenuTemplate")
	UIDropDownMenu_Initialize(dropdown, InitMenu, "MENU")
	if UnitPopupFrames then table.insert(UnitPopupFrames, "WIIIUI_RaidDropDown") end

	-- Blizzard shows its party frames again on every roster change.
	for i = 1, 4 do
		local f = getglobal("PartyMemberFrame" .. i)
		if f then
			local old = f:GetScript("OnShow")
			f:SetScript("OnShow", function()
				if old then old() end
				if active then this:Hide() end
			end)
		end
	end
	Place()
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
	end
	return list
end

local function RealRoster()
	local list = {}
	local raid = GetNumRaidMembers()
	if raid > 0 then
		for i = 1, raid do
			local name, _, group, _, _, class = GetRaidRosterInfo(i)
			if name then
				table.insert(list, { unit = "raid" .. i, name = name, class = class, group = group, raidIndex = i })
			end
		end
	elseif GetNumPartyMembers() > 0 and db.party then
		local _, class = UnitClass("player")
		table.insert(list, { unit = "player", name = UnitName("player"), class = class, group = 1 })
		for i = 1, 4 do
			local unit = "party" .. i
			if GetPartyMember(i) then
				_, class = UnitClass(unit)
				table.insert(list, { unit = unit, name = UnitName(unit), class = class, group = 1 })
			end
		end
	end
	return list
end

local function UpdateRoster()
	rosterDirty = false
	local list = testing and TestRoster() or RealRoster()
	local wasActive = active
	shown = table.getn(list)
	active = shown > 0
	unitCard, nameCard = {}, {}

	if not active then
		root:Hide()
		for i = 1, table.getn(cards) do cards[i].unit = nil; cards[i]:Hide() end
		-- Blizzard's own function respects the "hide party" settings.
		if wasActive and RaidOptionsFrame_UpdatePartyFrames then RaidOptionsFrame_UpdatePartyFrames() end
		return
	end

	-- Empty groups take no space.
	local filled, row, rows = {}, {}, 0
	for i = 1, shown do filled[list[i].group] = 0 end
	for g = 1, 8 do
		if filled[g] then rows = rows + 1; row[g] = rows end
	end
	for g = 1, 8 do
		local fs = root.groups[g]
		if row[g] and rows > 1 then
			fs:ClearAllPoints()
			fs:SetPoint("CENTER", root, "TOPLEFT", size.gutter / 2 + 2, -size.pad - (row[g] - 1) * size.h - size.icon / 2 - 1)
			fs:SetText(g)
			fs:Show()
		else
			fs:Hide()
		end
	end

	for i = 1, shown do
		local m = list[i]
		local card = cards[i] or MakeCard(i)
		SizeCard(card)
		card.unit, card.fake, card.name, card.class = m.unit, m.fake, m.name, m.class
		card.group, card.raidIndex = m.group, m.raidIndex
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", root, "TOPLEFT", size.gutter + filled[m.group] * size.w, -size.pad - (row[m.group] - 1) * size.h)
		filled[m.group] = filled[m.group] + 1

		local coords = CLASS_COORDS[m.class or ""]
		if coords then
			card.icon:SetTexture(CLASS_ICONS)
			-- Trim each cell's own border.
			card.icon:SetTexCoord(coords[1] + 0.02, coords[2] - 0.02, coords[3] + 0.02, coords[4] - 0.02)
		else
			card.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		local color = RAID_CLASS_COLORS[m.class or ""] or { r = 1, g = 1, b = 1 }
		card.label:SetText(m.name or "")
		card.label:SetTextColor(color.r, color.g, color.b)

		if m.unit then
			unitCard[m.unit] = card
			if m.name then nameCard[m.name] = card end
		end
		card.hint:Hide()
		UpdateCard(card)
		UpdateDebuff(card)
		card:Show()
	end
	for i = shown + 1, table.getn(cards) do cards[i].unit = nil; cards[i]:Hide() end

	local height = size.pad * 2 + rows * size.h
	root:SetWidth(PanelWidth(size))
	root:SetHeight(height)
	ApplyTheme(height)
	UpdateTarget()
	HidePartyFrames()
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
	for i = 1, shown do cards[i].aggro = cards[i].fake and cards[i].fake.aggro end
	if testing then return end
	for i = 1, shown do
		local enemy = cards[i].unit .. "target"
		if UnitExists(enemy) and UnitCanAttack("player", enemy) and UnitAffectingCombat(enemy) then
			local victim = enemy .. "target"
			if UnitExists(victim) and UnitIsPlayer(victim) then
				local card = nameCard[UnitName(victim)]
				if card then card.aggro = true end
			end
		end
	end
end

local function UpdateHints()
	for i = 1, shown do cards[i].wanted = cards[i].fake and cards[i].fake.hint end
	if not testing and isHunter then
		local me = nameCard[UnitName("player")]
		if me and not UnitIsDeadOrGhost("player") then
			if trueshotSlot then
				if not HasBuff("player", TRUESHOT) then
					-- Your own aura is off: one prompt on yourself, not five.
					me.wanted = "Interface\\Icons\\Ability_TrueShot"
				else
					for i = 1, shown do
						local c = cards[i]
						if c.group == me.group and c ~= me and not c.away and not NO_TRUESHOT[c.class]
							and UnitIsVisible(c.unit) and not HasBuff(c.unit, TRUESHOT) then
							-- Too far from you to get it (45 yards).
							c.wanted = "Interface\\Icons\\Ability_TrueShot"
						end
					end
				end
			end
			if me.aggro and feignSlot then
				local start = GetSpellCooldown(feignSlot, "spell")
				if start == 0 then me.wanted = "Interface\\Icons\\Ability_Rogue_FeignDeath" end
			end
		end
	end
	for i = 1, shown do
		local c = cards[i]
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
		local c = cards[i]
		if full then UpdateCard(c); UpdateDebuff(c) end
		local near
		if c.fake then near = c.fake.range else near = InRange(c.unit) end
		c:SetAlpha(near and 1 or 0.45)
		if not c.aggro then c.frame:SetVertexColor(1, 1, 1) end
	end
	ApplyTheme(currentHeight)
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local HEALTH_EVENTS = {
	UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_MANA = true, UNIT_MAXMANA = true,
	UNIT_RAGE = true, UNIT_MAXRAGE = true, UNIT_ENERGY = true, UNIT_MAXENERGY = true,
	UNIT_DISPLAYPOWER = true,
}

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("VARIABLES_LOADED")

driver:SetScript("OnEvent", function()
	if event == "VARIABLES_LOADED" then
		if type(WIIIUI_RaidFramesDB) ~= "table" then WIIIUI_RaidFramesDB = {} end
		db = WIIIUI_RaidFramesDB
		if db.party == nil then db.party = true end
		db.scale = tonumber(db.scale) or 1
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
		this:RegisterEvent("SPELLS_CHANGED")
		for e in pairs(HEALTH_EVENTS) do this:RegisterEvent(e) end
	elseif event == "PLAYER_ENTERING_WORLD" then
		local _, class = UnitClass("player")
		isHunter = class == "HUNTER"
		spellsDirty, rosterDirty = true, true
	elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
		rosterDirty = true
	elseif event == "SPELLS_CHANGED" then
		spellsDirty = true
	elseif not active then
		return
	elseif event == "PLAYER_TARGET_CHANGED" then
		UpdateTarget()
	elseif event == "RAID_TARGET_UPDATE" then
		for i = 1, shown do UpdateCard(cards[i]) end
	elseif arg1 and unitCard[arg1] then
		if event == "UNIT_AURA" then UpdateDebuff(unitCard[arg1]) else UpdateCard(unitCard[arg1]) end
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

	-- Members under attack flash red.
	pulse = pulse + arg1 * 6
	if pulse > 6.2832 then pulse = pulse - 6.2832 end
	local v = 0.3 + 0.3 * math.sin(pulse)
	for i = 1, shown do
		if cards[i].aggro then cards[i].frame:SetVertexColor(1, v, v) end
	end
end)

------------------------------------------------------------------------
-- Settings, shared by the options window and /wc3rf
------------------------------------------------------------------------

local SIZE_NAMES = { normal = "normal", compact = "compact", super = "super compact" }
local BORDER_NAMES = { theme = "theme art", vines = "vines", none = "none" }
local options

local function RefreshOptions()
	if options and options:IsShown() then options.Refresh() end
end

local function SetSize(key)
	if key == "super" then db.compact = "super" else db.compact = key == "compact" end
	PickSize()
	rosterDirty = true
	RefreshOptions()
end

local function SetBorder(key)
	db.border[size.key] = key
	if active then ApplyTheme(currentHeight) end
	RefreshOptions()
end

local function SetBackground(on)
	db.nobg = not on
	if active then ApplyTheme(currentHeight) end
	RefreshOptions()
end

local function SetParty(on)
	db.party = on and true or false
	rosterDirty = true
	RefreshOptions()
end

local function SetScale(value)
	db.scale = math.max(0.5, math.min(2, value))
	Place()
	RefreshOptions()
end

local function SetPreview(count)
	testing = count
	rosterDirty = true
	RefreshOptions()
end

local function ResetPlace()
	db.x, db.y, db.scale = nil, nil, 1
	Place()
	RefreshOptions()
end

------------------------------------------------------------------------
-- Options window
------------------------------------------------------------------------

local function OptionText(parent, text, size, x, y, r, g, b)
	local fs = parent:CreateFontString(nil, "ARTWORK")
	Font(fs, size)
	fs:SetText(text)
	fs:SetTextColor(r or 1, g or 0.82, b or 0.2)
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	return fs
end

local function OptionCheck(template, side, text, x, y, onClick)
	local name = "WIIIUI_RaidOption" .. string.gsub(text, "[^%a%d]", "")
	local b = CreateFrame("CheckButton", name, options, template)
	b:SetWidth(side)
	b:SetHeight(side)
	b:SetPoint("LEFT", options, "TOPLEFT", x, y)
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
	return b
end

local function OptionButton(text, width, x, y, onClick)
	local b = CreateFrame("Button", "WIIIUI_RaidOptionButton" .. string.gsub(text, "[^%a%d]", ""), options, "UIPanelButtonTemplate")
	b:SetWidth(width)
	b:SetHeight(20)
	b:SetPoint("TOPLEFT", options, "TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", function()
		PlaySound("igMainMenuOptionCheckBoxOn")
		onClick()
	end)
	return b
end

local function BuildOptions()
	local W, H = 290, 318
	options = CreateFrame("Frame", "WIIIUI_RaidOptions", UIParent)
	options:Hide()
	options:SetFrameStrata("DIALOG")
	options:SetWidth(W)
	options:SetHeight(H)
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
	VineBorder(options, {}, W, H)

	local close = CreateFrame("Button", "WIIIUI_RaidOptionsClose", options, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", options, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() options:Hide() end)

	OptionText(options, "Raid Frames", 16, 18, -14)

	local sizes, borders, previews = {}, {}, {}
	OptionText(options, "Size", 12, 18, -42)
	sizes.normal = OptionCheck("UIRadioButtonTemplate", 16, "Normal", 18, -66, function() SetSize("normal") end)
	sizes.compact = OptionCheck("UIRadioButtonTemplate", 16, "Compact", 98, -66, function() SetSize("compact") end)
	sizes.super = OptionCheck("UIRadioButtonTemplate", 16, "Super compact", 180, -66, function() SetSize("super") end)

	local borderTitle = OptionText(options, "Border", 12, 18, -86)
	borders.theme = OptionCheck("UIRadioButtonTemplate", 16, "Theme art", 18, -110, function() SetBorder("theme") end)
	borders.vines = OptionCheck("UIRadioButtonTemplate", 16, "Vines", 98, -110, function() SetBorder("vines") end)
	borders.none = OptionCheck("UIRadioButtonTemplate", 16, "None", 180, -110, function() SetBorder("none") end)

	local background = OptionCheck("UICheckButtonTemplate", 24, "Dark background", 14, -136, SetBackground)
	local party = OptionCheck("UICheckButtonTemplate", 24, "Show in 5-man groups", 14, -158, SetParty)

	local scaleTitle = OptionText(options, "Scale", 12, 18, -178)
	local scale = CreateFrame("Slider", "WIIIUI_RaidOptionScale", options, "OptionsSliderTemplate")
	scale:SetWidth(W - 40)
	scale:SetHeight(17)
	scale:SetPoint("TOPLEFT", options, "TOPLEFT", 20, -194)
	scale:SetMinMaxValues(0.5, 2)
	scale:SetValueStep(0.05)
	getglobal("WIIIUI_RaidOptionScaleText"):SetText("")
	getglobal("WIIIUI_RaidOptionScaleLow"):SetText("50%")
	getglobal("WIIIUI_RaidOptionScaleHigh"):SetText("200%")
	local refreshing
	scale:SetScript("OnValueChanged", function()
		if not refreshing then SetScale(math.floor(this:GetValue() * 20 + 0.5) / 20) end
	end)

	OptionText(options, "Preview", 12, 18, -228)
	local x = 18
	for _, count in ipairs({ 5, 10, 25, 40 }) do
		local n = count
		previews[n] = OptionButton(tostring(n), 46, x, -244, function() SetPreview(n) end)
		x = x + 50
	end
	OptionButton("Off", 46, x, -244, function() SetPreview(false) end)
	OptionButton("Reset position and scale", 170, 18, -272, ResetPlace)
	OptionText(options, "Shift-drag the panel's top edge to move it.", 9, 18, -298, 0.7, 0.7, 0.7)

	options.Refresh = function()
		local border = Border()
		for key, b in pairs(sizes) do b:SetChecked(key == size.key and 1 or nil) end
		for key, b in pairs(borders) do b:SetChecked(key == border and 1 or nil) end
		borderTitle:SetText("Border for " .. SIZE_NAMES[size.key] .. " size")
		background:SetChecked(not db.nobg and 1 or nil)
		party:SetChecked(db.party and 1 or nil)
		scaleTitle:SetText("Scale: " .. math.floor(db.scale * 100 + 0.5) .. "%")
		refreshing = true
		scale:SetValue(db.scale)
		refreshing = nil
		for n, b in pairs(previews) do
			if testing == n then b:LockHighlight() else b:UnlockHighlight() end
		end
	end
end

ToggleOptions = function()
	if not options then BuildOptions() end
	if options:IsShown() then
		options:Hide()
	else
		options:Show()
		options.Refresh()
	end
end

------------------------------------------------------------------------
-- /wc3rf
------------------------------------------------------------------------

local NEXT_BORDER = { theme = "vines", vines = "none", none = "theme" }

SLASH_WIIIUIRAID1 = "/wc3rf"
SlashCmdList["WIIIUIRAID"] = function(msg)
	if not db then return end
	local _, _, cmd, arg = string.find(string.lower(msg or ""), "^%s*(%a*)%s*(%S*)")
	if cmd == "" then
		ToggleOptions()
	elseif cmd == "test" then
		local n = tonumber(arg)
		if n then
			SetPreview(math.max(1, math.min(40, math.floor(n))))
		else
			SetPreview(not testing and 40 or false)
		end
		Print(testing and ("showing " .. testing .. " pretend members. /wc3rf test again to stop.") or "preview off.")
	elseif cmd == "party" then
		SetParty(not db.party)
		Print(db.party and "shown in parties and raids." or "shown in raids only.")
	elseif cmd == "compact" or cmd == "super" then
		SetSize(size.key == cmd and "normal" or cmd)
		Print(SIZE_NAMES[size.key] .. " size." .. (size.names and "" or " Hover a member for their name."))
	elseif cmd == "border" then
		SetBorder(BORDER_NAMES[arg] and arg or NEXT_BORDER[Border()])
		Print("border for the " .. SIZE_NAMES[size.key] .. " size: " .. BORDER_NAMES[Border()] .. ".")
	elseif cmd == "background" then
		SetBackground(db.nobg)
		Print(db.nobg and "background off." or "background on.")
	elseif cmd == "scale" and tonumber(arg) then
		SetScale(tonumber(arg))
		Print("scale " .. db.scale .. ".")
	elseif cmd == "reset" then
		ResetPlace()
		Print("position and scale reset.")
	else
		Print("/wc3rf opens the options. Click a member to target, Alt-click to assist, right-click for the menu.")
		Print("Commands: test [1-40], compact, super, border [theme, vines, none], background, party, scale [0.5-2], reset")
	end
end
