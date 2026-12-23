-- Warcraft III - UI: Raid Frames, advanced mode
-- A second options window that changes every part of the frames: pick a part on the
-- left, change its size, placement, look and text on the right.
-- Changes are saved as db.adv[size][element][property], only for what was changed.
-- An element is a part of the members' cards ("member.health"), the same part of the
-- pets' cards ("pet.health"), or something there is one of ("panel", "beam").

local Share = WIIIUI_RaidFramesShare

------------------------------------------------------------------------
-- What can be changed
------------------------------------------------------------------------

local function Names(list)
	local keys, names = {}, {}
	for i = 1, table.getn(list), 2 do
		table.insert(keys, list[i])
		names[list[i]] = list[i + 1]
	end
	return keys, names
end

-- Property types: a heading, number, switch, choice, colour or line of text.
-- low and high are the slider's ends; "limit" is how far the number box goes.
local function Heading(text) return { type = "heading", label = text } end
local function Number(key, label, low, high, step, normal, limit)
	return { type = "number", key = key, label = label, low = low, high = high, step = step, normal = normal,
		least = limit and low < 0 and -limit or low, most = limit or high }
end
local function Share100(key, label, low, high)
	local p = Number(key, label, low, high, 0.05, 1)
	p.percent = true
	return p
end
local function Switch(key, label, normal) return { type = "switch", key = key, label = label, normal = normal } end
local function Choice(key, label, normal, list)
	local p = { type = "choice", key = key, label = label, normal = normal }
	p.keys, p.names = Names(list)
	return p
end
local function Colour(key, label) return { type = "colour", key = key, label = label } end
local function Words(key, label, normal) return { type = "words", key = key, label = label, normal = normal } end

local POINTS = { "TOPLEFT", "Top left", "TOP", "Top", "TOPRIGHT", "Top right", "LEFT", "Left", "CENTER", "Centre", "RIGHT", "Right",
	"BOTTOMLEFT", "Bottom left", "BOTTOM", "Bottom", "BOTTOMRIGHT", "Bottom right" }
local PART_NAMES = { frame = "Portrait frame", portrait = "Portrait", health = "Health bar", power = "Mana bar", name = "Name",
	note = "Owner's name", status = "Status text", mark = "Raid mark", debuff = "Debuff", count = "Debuff count",
	hint = "Hunter prompt", select = "Target highlight" }
local PART_CHOICES = { "card", "Whole card" }
for i = 1, table.getn(Share.PARTS) do
	table.insert(PART_CHOICES, Share.PARTS[i])
	table.insert(PART_CHOICES, PART_NAMES[Share.PARTS[i]])
end
local THEME_CHOICES = { "auto", "Same as the panel" }
for i = 1, table.getn(Share.RACES) do
	table.insert(THEME_CHOICES, Share.RACES[i])
	table.insert(THEME_CHOICES, Share.RACE_NAMES[Share.RACES[i]])
end

local function Join(...)
	local all = {}
	for i = 1, arg.n do
		for k = 1, table.getn(arg[i]) do table.insert(all, arg[i][k]) end
	end
	return all
end

local SHOW = { Switch("show", "Show", true) }
-- Clockwise. Text needs ClassicAPI for this; pictures only do quarter turns without it.
local ANGLE = Number("angle", "Rotate (degrees)", -180, 180, 5, 0, 360)
local TEXT_ANGLE = Number("angle", "Rotate (degrees)", -180, 180, 5, 0, 360)
TEXT_ANGLE.needs = "SetRotation"
local WAYS = { "right", "Right", "left", "Left", "down", "Down", "up", "Up" }
local BOX = { Heading("Size"), Number("w", "Width", 1, 100, 1, nil, 400), Number("h", "Height", 1, 100, 1, nil, 400), Share100("scale", "Scale", 0.25, 3) }
local LETTERING = { Heading("Text"), Number("font", "Font size", 4, 24, 1, nil, 60), Share100("scale", "Scale", 0.25, 3),
	Choice("face", "Font", "auto", { "auto", "Warcraft III", "game", "Game font", "arial", "Arial Narrow", "morpheus", "Morpheus", "skurri", "Skurri" }),
	Choice("outline", "Outline", "OUTLINE", { "NONE", "None", "OUTLINE", "Thin", "THICKOUTLINE", "Thick" }), TEXT_ANGLE }
local ALIGN = { Number("w", "Text width", 1, 150, 1, nil, 400), Choice("justify", "Alignment", "CENTER", { "LEFT", "Left", "CENTER", "Centre", "RIGHT", "Right" }) }
local PLACEMENT = { Heading("Placement"), Choice("to", "Attached to", nil, PART_CHOICES), Choice("rel", "At its", nil, POINTS),
	Choice("point", "By this part's", nil, POINTS), Number("x", "Right / left", -60, 60, 1, nil, 400), Number("y", "Up / down", -60, 60, 1, nil, 400),
	Choice("parent", "Parent", "card", PART_CHOICES), Choice("layer", "Layer", "normal", { "back", "Behind the portrait", "normal", "Normal", "front", "In front" }) }
local ALPHA = Share100("alpha", "Opacity", 0, 1)
local ALPHA_FAINT = Share100("alpha", "Opacity", 0, 1)
ALPHA_FAINT.normal = nil
local PLAIN_COLOUR = { Heading("Look"), ALPHA, Colour("color", "Colour") }
local PANEL_CHOICES = { "screen", "Screen", "player", "Your portrait", "target", "Target's portrait", "minimap", "Minimap", "chat", "Chat window" }

local function BarLook()
	return { Heading("Look"), ALPHA, Colour("color", "Colour"),
		Choice("art", "Texture", "wc3", { "wc3", "Warcraft III", "game", "Game bars", "skill", "Smooth", "flat", "Flat" }),
		Choice("fill", "Fills to the", "right", { "right", "Right", "left", "Left", "up", "Top", "down", "Bottom" }), Number("edge", "Border size", 0, 6, 0.5, 1), Colour("edgeColor", "Border colour") }
end

local FRAME_NAME = Words("frame", "Its name", "")
FRAME_NAME.longest = 80

local function PlaceProps(choices, points)
	return { Heading("Docking"), Choice("to", "Attached to", nil, Join(choices, { "other", "Another frame" })), FRAME_NAME, Switch("follow", "Make it the parent", false),
		Heading("Placement"), Choice("rel", "At its", nil, POINTS), Choice("point", "By the panel's", nil, points),
		Number("x", "Right / left", -800, 800, 1, nil, 4000), Number("y", "Up / down", -800, 800, 1, nil, 4000) }
end

-- The list on the left. "part" ones exist for members and for pets.
local ELEMENTS = {
	{ heading = "Layout" },
	{ key = "place", name = "Panel position", all = true, props = PlaceProps(PANEL_CHOICES, Join({ "auto", "Automatic" }, POINTS)),
		about = "A parent also hides, fades and scales it. Quick way: /wc3rf dock" },
	{ key = "panel", name = "Panel and spacing", props = { Heading("Layout"),
		Choice("members", "Members go", nil, WAYS), Choice("groups", "New groups go", nil, WAYS),
		Choice("turn", "Border art's top", "0", { "0", "Top (normal)", "90", "Right (90)", "180", "Bottom (180)", "270", "Left (270)" }),
		{ type = "turner", label = "Rotate it all" },
		Heading("Spacing"), Number("gap", "Between members", -20, 40, 1, 0, 200), Number("groupGap", "Between groups", -20, 40, 1, 0, 200), Number("petGap", "Before group 9", -20, 40, 1, 0, 200),
		Number("left", "Left edge", 0, 60, 1, nil, 200), Number("right", "Right edge", 0, 60, 1, nil, 200),
		Number("top", "Top edge", 0, 60, 1, nil, 200), Number("bottom", "Bottom edge", 0, 60, 1, nil, 200),
		Heading("Look"), Colour("color", "Background"), Colour("edgeColor", "Edge line") } },
	{ key = "petplace", name = "Pet window position", all = true, props = PlaceProps(Join({ "panel", "Main panel" }, PANEL_CHOICES), POINTS),
		about = "Used when pets are in a separate window." },
	{ key = "petgroup", name = "Pet group", props = { Heading("Layout"), Number("perline", "Pets to a line", 1, 10, 1, nil, 40), Number("pad", "Window's edges", 0, 40, 1, nil, 200) },
		about = "Used when pets are raid group 9 or in a separate window." },
	{ key = "numbers", name = "Group numbers", props = { Switch("show", "Show"), Heading("Text"), Words("text", "Text (# = number)", "#"),
		Number("font", "Font size", 4, 24, 1, 10, 60), LETTERING[4], LETTERING[5], TEXT_ANGLE,
		Heading("Placement"), Number("x", "Right / left", -60, 60, 1, 0, 400), Number("y", "Up / down", -60, 60, 1, 0, 400), Heading("Look"), ALPHA, Colour("color", "Colour") } },
	{ key = "petlabel", name = "Group 9 label", props = Join(SHOW, { Heading("Icon"), Number("w", "Size", 4, 40, 1, nil, 100), ANGLE, Heading("Text"), Words("text", "Text", "Pets"),
		Number("font", "Font size", 4, 24, 1, nil, 60), LETTERING[4], LETTERING[5],
		Heading("Placement"), Number("x", "Right / left", -60, 60, 1, 0, 400), Number("y", "Up / down", -60, 60, 1, 0, 400), Heading("Look"), ALPHA, Colour("color", "Colour") }),
		about = "Paw, icon, word or number is chosen in the normal options, under Pets." },
	{ heading = "Cards" },
	{ key = "card", part = true, name = "Whole card", props = Join(BOX, { Heading("Look"), ALPHA }),
		about = "Width and height are the space each card takes. Scale changes everything on it." },
	{ key = "frame", part = true, name = PART_NAMES.frame, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA, Colour("color", "Colour"),
		Choice("art", "Art", "auto", { "auto", "Automatic", "frame", "Gold frame", "ring", "Class coloured" }), Switch("fill", "Black behind it", true), ANGLE }) },
	{ key = "portrait", part = true, name = PART_NAMES.portrait, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA, Share100("zoom", "Zoom", 1, 3), ANGLE }),
		about = "Zoom and rotation don't change 3D portraits." },
	{ key = "health", part = true, name = PART_NAMES.health, props = Join(SHOW, BOX, PLACEMENT, BarLook()) },
	{ key = "power", part = true, name = PART_NAMES.power, props = Join(SHOW, BOX, PLACEMENT, BarLook()) },
	{ key = "name", part = true, name = PART_NAMES.name, props = Join(SHOW, LETTERING, ALIGN, { Number("letters", "Letters (0 = all)", 0, 12, 1, 0, 40), Switch("upper", "Capitals", false) }, PLACEMENT, PLAIN_COLOUR) },
	{ key = "note", part = "pet", name = PART_NAMES.note, props = Join(SHOW, LETTERING, ALIGN, PLACEMENT, { Heading("Look"), ALPHA_FAINT, Colour("color", "Colour") }) },
	{ key = "status", part = true, name = PART_NAMES.status, props = Join(SHOW, LETTERING, { Words("deadText", "When dead", "Dead"), Words("offText", "When offline", "Off"), Words("feignText", "When feigning", "Feign") }, PLACEMENT, PLAIN_COLOUR) },
	{ key = "mark", part = true, name = PART_NAMES.mark, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA, ANGLE }) },
	{ key = "debuff", part = true, name = PART_NAMES.debuff, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA, ANGLE }) },
	{ key = "count", part = true, name = PART_NAMES.count, props = Join(SHOW, LETTERING, PLACEMENT, PLAIN_COLOUR) },
	{ key = "hint", part = true, name = PART_NAMES.hint, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA, ANGLE }) },
	{ key = "select", part = true, name = PART_NAMES.select, props = Join(SHOW, BOX, PLACEMENT, { Heading("Look"), ALPHA_FAINT, Colour("color", "Colour") }) },
	{ heading = "Border art" },
	{ key = "beam", name = "Top beam", about = "Part of the \"Theme art\" border.", props = Join(SHOW, { Heading("Art"), Choice("art", "From theme", "auto", THEME_CHOICES), Switch("mirror", "Mirrored", false),
		Heading("Size"), Number("w", "Past the panel", -100, 200, 1, nil, 600), Share100("scale", "Thickness", 0.25, 3),
		Heading("Placement"), Number("x", "Right / left", -60, 60, 1, 0, 400), Number("y", "Up / down", -60, 60, 1, 0, 400), Heading("Look"), ALPHA, Colour("color", "Tint") }) },
	{ key = "sides", name = "Side trim", about = "Part of the \"Theme art\" border.", props = Join(SHOW, { Heading("Art"), Choice("art", "From theme", "auto", THEME_CHOICES),
		Heading("Size"), Number("w", "Thickness", 1, 40, 1, nil, 100), Number("h", "Extra length", -60, 60, 1, 0, 400),
		Heading("Placement"), Number("x", "Away from panel", -30, 30, 1, 0, 200), Number("y", "Up / down", -60, 60, 1, 0, 400), Heading("Look"), ALPHA, Colour("color", "Tint") }) },
	{ key = "rails", name = "Beams on all sides", about = "The \"Theme art on all sides\" border.", props = { Heading("Art"), Choice("art", "From theme", "auto", THEME_CHOICES),
		Switch("top", "Top", true), Switch("bottom", "Bottom", true), Switch("left", "Left", true), Switch("right", "Right", true), Switch("corners", "Corner skull", true),
		Heading("Size"), Share100("scale", "Thickness", 0.25, 3), Number("out", "Away from panel", -30, 30, 1, 0, 200), Heading("Look"), ALPHA, Colour("color", "Tint") } },
	{ key = "thin", name = "Thin border", about = "The \"Thin\" border, and the pet window's border.", props = { Heading("Art"), Choice("art", "From theme", "auto", THEME_CHOICES), Switch("corners", "Corner pieces", true),
		Heading("Size"), Number("w", "Thickness", 1, 40, 1, 12, 100), Number("corner", "Corner size", 1, 60, 1, 14, 100), Number("out", "Away from panel", -30, 30, 1, 0, 200), Heading("Look"), ALPHA, Colour("color", "Tint") } },
}

-- Every element by its saved name.
local DEFS = {}
for i = 1, table.getn(ELEMENTS) do
	local e = ELEMENTS[i]
	if e.part then
		DEFS["member." .. e.key], DEFS["pet." .. e.key] = e, e
	elseif e.key then
		DEFS[e.key] = e
	end
end

------------------------------------------------------------------------
-- Reading and saving changes
------------------------------------------------------------------------

-- A value as it may be saved, or nil if it's no good.
local function Checked(prop, value)
	if prop.type == "number" then
		value = tonumber(value)
		-- The second test is false for "not a number".
		if not value or value ~= value then return nil end
		return math.max(prop.least, math.min(prop.most, value))
	elseif prop.type == "switch" then
		if type(value) == "boolean" then return value end
	elseif prop.type == "choice" then
		-- These are the same as no change.
		local usual = prop.normal == value and (value == "auto" or value == "normal" or value == "0")
		if type(value) == "string" and prop.names[value] and not usual then return value end
	elseif prop.type == "colour" then
		if type(value) ~= "table" then return nil end
		local c = {}
		for i = 1, 3 do
			if type(value[i]) ~= "number" or value[i] ~= value[i] then return nil end
			c[i] = math.max(0, math.min(1, value[i]))
		end
		return c
	elseif prop.type == "words" and type(value) == "string" then
		-- A bar character would start one of the game's colour codes.
		return string.sub(string.gsub(value, "|", ""), 1, prop.longest or 24)
	end
end

local function CleanElement(def, changes)
	local clean, some = {}, false
	for i = 1, table.getn(def.props) do
		local prop = def.props[i]
		local value = prop.key and changes[prop.key]
		if value ~= nil then clean[prop.key] = Checked(prop, value) end
		if prop.key and clean[prop.key] ~= nil then some = true end
	end
	-- Positions are saved whole or not at all.
	if def.all and not (clean.point and clean.to and clean.rel and clean.x and clean.y) then return nil end
	return some and clean or nil
end

-- Drops anything in the saved settings that doesn't belong there.
function Share.Clean(saved)
	local clean = {}
	for _, size in ipairs({ "normal", "compact", "super", "all" }) do
		local changes = type(saved) == "table" and saved[size]
		if type(changes) == "table" then
			clean[size] = {}
			for element, def in pairs(DEFS) do
				if type(changes[element]) == "table" and (def.all or false) == (size == "all") then
					clean[size][element] = CleanElement(def, changes[element])
				end
			end
		end
	end
	return clean
end

local window
local current, scope = "card", "member"

-- The saved name of the element being changed.
local function Element()
	local def = DEFS[current] or DEFS["member." .. current]
	return def.part and scope .. "." .. current or current, def
end

local function Changes(element)
	local sizes = Share.Saved()[DEFS[element].all and "all" or Share.Size()]
	return sizes and sizes[element]
end

local function Changed(element, key)
	local changes = Changes(element)
	return changes and changes[key] ~= nil
end

local function Value(element, prop)
	local changes = Changes(element)
	if changes and changes[prop.key] ~= nil then return changes[prop.key] end
	local value = Share.Normal(element, prop.key)
	if value == nil then value = prop.normal end
	return value
end

local function PropOf(element, key)
	local props = DEFS[element].props
	for i = 1, table.getn(props) do
		if props[i].key == key then return props[i] end
	end
end

-- nil goes back to normal.
local function Set(element, prop, value)
	local saved, where = Share.Saved(), DEFS[element].all and "all" or Share.Size()
	if value ~= nil then
		value = Checked(prop, value)
		if value == nil and prop.type ~= "choice" then return end
	end
	if DEFS[element].all then
		-- Changing how a panel is attached leaves it where it is.
		if value == nil then return end
		local place = {}
		for _, key in ipairs({ "point", "to", "rel", "x", "y", "frame", "follow" }) do place[key] = Value(element, PropOf(element, key)) end
		place[prop.key] = value
		if prop.type == "choice" or prop.key == "frame" then place.x, place.y = Share.Offsets(element, place) end
		saved.all = saved.all or {}
		saved.all[element] = place
	else
		local before = Share.Corner()
		saved[where] = saved[where] or {}
		local changes = saved[where][element] or {}
		changes[prop.key] = value
		-- Groups can't go the same way as their members.
		if prop.key == "members" and changes.groups and Share.Along(value) == Share.Along(changes.groups) then changes.groups = nil end
		saved[where][element] = next(changes) ~= nil and changes or nil
		if element == "panel" then Share.Hold(before) end
	end
	Share.Changed(element == "panel" and "place" or element)
end

-- Whether a direction is up or down.
function Share.Along(way) return way == "up" or way == "down" end

-- Forgets the changes to one element, or to a whole size if there's none given.
local function Forget(element)
	local before = Share.Corner()
	local where = element and DEFS[element].all and "all" or Share.Size()
	local saved = Share.Saved()
	if not element then
		saved[where], saved.all = nil, nil
	elseif saved[where] then
		saved[where][element] = nil
	end
	Share.Hold(before)
	Share.Changed()
end

-- Attaches the panel to a frame by name and makes that its parent; nil is the screen again.
function Share.Dock(name)
	Set("place", PropOf("place", "to"), name and "other" or "screen")
	Set("place", PropOf("place", "frame"), name or "")
	Set("place", PropOf("place", "follow"), name and true or false)
end

-- Turns the layout and the border art clockwise by quarter turns.
local CLOCKWISE = { right = "down", down = "left", left = "up", up = "right" }

function Share.Rotate(turns)
	local before, space, saved = Share.Corner(), Share.Spacing(), Share.Saved()
	local members, groups = space.members, space.groups
	for i = 1, turns do members, groups = CLOCKWISE[members], CLOCKWISE[groups] end
	saved[Share.Size()] = saved[Share.Size()] or {}
	local changes = saved[Share.Size()].panel or {}
	local art = math.mod(tonumber(changes.turn or 0) / 90 + turns, 4) * 90
	changes.members, changes.groups, changes.turn = members, groups, tostring(art)
	-- All the way round is the same as never having turned.
	if members == "right" then changes.members = nil end
	if members == "right" and groups == "down" or Share.Along(members) and groups == "right" then changes.groups = nil end
	if art == 0 then changes.turn = nil end
	saved[Share.Size()].panel = next(changes) ~= nil and changes or nil
	Share.Hold(before)
	Share.Changed("place")
end

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in pairs(value) do copy[key] = Copy(inner) end
	return copy
end

-- Gives the pets' cards the members' changes.
local function CopyToPets()
	local saved = Share.Saved()[Share.Size()] or {}
	Share.Saved()[Share.Size()] = saved
	for element, def in pairs(DEFS) do
		if def.part and def.part ~= "pet" and string.find(element, "^pet%.") then saved[element] = Copy(saved["member." .. def.key]) end
	end
	Share.Changed("pet.card")
end

------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------

local WIDTH, HEIGHT = 452, 520
local LIST, VIEW_TOP, VIEW_BOTTOM = 132, 66, 48
local VIEW_WIDTH = WIDTH - LIST - 44
local LABEL = 104
local scroll, content, about, marker, resetAll, copyButton
local lines, buttons, spares = {}, {}, {}
local made = 0
local Refresh, ShowElement

local function Click() PlaySound("igMainMenuOptionCheckBoxOn") end

local function Text(parent, text, size, x, y)
	local fs = parent:CreateFontString(nil, "ARTWORK")
	Share.Font(fs, size)
	fs:SetText(text)
	fs:SetTextColor(1, 0.82, 0.2)
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	return fs
end

-- The templates need a name.
local function Name(kind)
	made = made + 1
	return "WIIIUI_RaidAdvanced" .. kind .. made
end

local function PushButton(parent, name, text, width, x, y, onClick)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	b:SetWidth(width)
	b:SetHeight(20)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", function()
		Click()
		onClick()
	end)
	return b
end

-- The colour picker belongs to the game; only close it if it's ours.
local picking

local function StopPicking()
	if picking and ColorPickerFrame.func == picking then
		ColorPickerFrame.func, ColorPickerFrame.cancelFunc = nil, nil
		ColorPickerFrame:Hide()
	end
	picking = nil
end

local function PickColour(element, prop)
	StopPicking()
	local before = Copy((Changes(element) or {})[prop.key])
	local start = before or { 1, 1, 1 }
	-- Setting the colour calls func, which mustn't be a change yet.
	ColorPickerFrame.func, ColorPickerFrame.opacityFunc, ColorPickerFrame.hasOpacity = nil, nil, nil
	ColorPickerFrame:SetColorRGB(start[1], start[2], start[3])
	picking = function()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		Set(element, prop, { r, g, b })
	end
	ColorPickerFrame.func = picking
	ColorPickerFrame.cancelFunc = function() Set(element, prop, before) end
	ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
	ColorPickerFrame:Show()
end

local function Round(value) return math.floor(value * 100 + 0.5) / 100 end

local function EditBox(parent, width, onText)
	local box = CreateFrame("EditBox", Name("Box"), parent, "InputBoxTemplate")
	box:SetWidth(width)
	box:SetHeight(18)
	box:SetAutoFocus(false)
	box:SetScript("OnEnterPressed", function() this:ClearFocus() end)
	box:SetScript("OnEscapePressed", function()
		this:SetText(this.shownText or "")
		this:ClearFocus()
	end)
	box:SetScript("OnEditFocusLost", function()
		this:HighlightText(0, 0)
		if this:GetText() ~= this.shownText then onText(this:GetText()) end
		Refresh()
	end)
	return box
end

local function ShowText(box, text)
	text = tostring(text)
	if box.shownText == text and box:GetText() == text then return end
	box.shownText = text
	box:SetText(text)
end

-- One line of the page for each type of property. They're reused as you go from part to
-- part: line.element and line.prop are what a line is for now, line.Update() shows its value.
local MAKE = {}

function MAKE.heading(line)
	line.rule = line:CreateTexture(nil, "ARTWORK")
	line.rule:SetTexture(1, 0.82, 0.2, 0.35)
	line.rule:SetHeight(1)
	line.rule:SetWidth(VIEW_WIDTH - 8)
	line.rule:SetPoint("TOPLEFT", line, "TOPLEFT", 4, -20)
	line.Update = function() end
end

function MAKE.number(line)
	local updating
	local slider = CreateFrame("Slider", Name("Slider"), line, "OptionsSliderTemplate")
	slider:SetWidth(96)
	slider:SetHeight(15)
	slider:SetPoint("LEFT", line, "LEFT", LABEL, 0)
	for _, part in ipairs({ "Text", "Low", "High" }) do getglobal(slider:GetName() .. part):SetText("") end
	slider:SetScript("OnValueChanged", function()
		if updating then return end
		local step = line.prop.step
		Set(line.element, line.prop, Round(math.floor(this:GetValue() / step + 0.5) * step))
	end)
	line.slider = slider
	line.box = EditBox(line, 36, function(text)
		local _, _, digits = string.find(text, "(-?[%d%.]+)")
		local value = tonumber(digits or "")
		if value then Set(line.element, line.prop, line.prop.percent and value / 100 or value) end
	end)
	line.box:SetPoint("LEFT", line, "LEFT", LABEL + 108, 0)
	line.Update = function()
		local prop, value = line.prop, Value(line.element, line.prop) or 0
		updating = true
		slider:SetMinMaxValues(prop.low, prop.high)
		slider:SetValueStep(prop.step)
		slider:SetValue(math.max(prop.low, math.min(prop.high, value)))
		updating = nil
		ShowText(line.box, prop.percent and math.floor(value * 100 + 0.5) .. "%" or Round(value))
	end
end

function MAKE.switch(line)
	local check = CreateFrame("CheckButton", Name("Check"), line, "UICheckButtonTemplate")
	check:SetWidth(22)
	check:SetHeight(22)
	check:SetPoint("LEFT", line, "LEFT", LABEL - 4, 0)
	check:SetScript("OnClick", function()
		Click()
		Set(line.element, line.prop, this:GetChecked() and true or false)
	end)
	line.check = check
	line.Update = function() check:SetChecked(Value(line.element, line.prop) and 1 or nil) end
end

-- Something to ask whether the game (or ClassicAPI) has a method.
local probes = {}
local function Probe(kind)
	if not probes[kind] then
		probes[kind] = kind == "StatusBar" and CreateFrame("StatusBar", nil, window) or window:CreateFontString(nil, "ARTWORK")
	end
	return probes[kind]
end

function MAKE.turner(line)
	PushButton(line, "WIIIUI_RaidAdvancedTurnLeft", "Left", 54, LABEL - 4, -2, function() Share.Rotate(3) end)
	PushButton(line, "WIIIUI_RaidAdvancedTurnRight", "Right", 54, LABEL + 54, -2, function() Share.Rotate(1) end)
	line.Update = function() end
end

function MAKE.choice(line)
	local menu = CreateFrame("Frame", Name("Menu"), line, "UIDropDownMenuTemplate")
	menu:SetPoint("TOPLEFT", line, "TOPLEFT", LABEL - 20, 2)
	UIDropDownMenu_Initialize(menu, function()
		local element, prop = line.element, line.prop
		if not prop then return end
		local now = Value(element, prop)
		for i = 1, table.getn(prop.keys) do
			local key = prop.keys[i]
			local _, _, part = string.find(element, "%.(%a+)$")
			local fits = true
			if element == "panel" and prop.key == "groups" then fits = Share.Along(key) ~= Share.Spacing().columns end
			-- Filling from the other end needs ClassicAPI.
			if prop.key == "fill" and (key == "left" or key == "down") then fits = line.probe.SetReverseFill end
			-- A part can't be attached to itself, or to something attached to it.
			if fits and not (part and (prop.key == "to" or prop.key == "parent") and (key == part or Share.Circles(element, prop.key, key))) then
				UIDropDownMenu_AddButton({ text = prop.names[key], checked = key == now and 1 or nil, func = function() Set(element, prop, key) end })
			end
		end
	end)
	UIDropDownMenu_SetWidth(112, menu)
	line.menu, line.probe = menu, Probe("StatusBar")
	line.Update = function() UIDropDownMenu_SetText(line.prop.names[Value(line.element, line.prop) or ""] or "", menu) end
end

function MAKE.colour(line)
	local b = CreateFrame("Button", nil, line)
	b:SetWidth(40)
	b:SetHeight(14)
	b:SetPoint("LEFT", line, "LEFT", LABEL, 0)
	local edge, fill = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "ARTWORK")
	edge:SetTexture(0.6, 0.6, 0.6, 1)
	edge:SetAllPoints(b)
	fill:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
	b:SetScript("OnClick", function()
		Click()
		PickColour(line.element, line.prop)
	end)
	line.swatch = b
	line.word = Text(line, "Automatic", 10, LABEL + 48, -7)
	line.word:SetTextColor(0.7, 0.7, 0.7)
	line.Update = function()
		local c = Value(line.element, line.prop)
		if c then
			fill:SetTexture(c[1], c[2], c[3], 1)
			line.word:Hide()
		else
			fill:SetTexture(0.15, 0.15, 0.15, 1)
			line.word:Show()
		end
	end
end

function MAKE.words(line)
	line.box = EditBox(line, 130, function(text) Set(line.element, line.prop, text) end)
	line.box:SetPoint("LEFT", line, "LEFT", LABEL + 8, 0)
	line.Update = function() ShowText(line.box, Value(line.element, line.prop) or "") end
end

local HEIGHTS = { heading = 26, choice = 30, turner = 26 }

local function MakeLine(kind)
	local line = CreateFrame("Frame", nil, content)
	line.kind = kind
	line:SetWidth(VIEW_WIDTH)
	line:SetHeight(HEIGHTS[kind] or 24)
	line.label = Text(line, "", kind == "heading" and 13 or 11, 4, kind == "heading" and -5 or -7)
	MAKE[kind](line)
	-- Puts one setting back to normal; only there when it's been changed.
	line.undo = PushButton(line, Name("Undo"), "x", 18, VIEW_WIDTH - 20, -3, function()
		StopPicking()
		Set(line.element, line.prop, nil)
	end)
	line.undo:SetHeight(18)
	line.undo:Hide()
	return line
end

local function ClearLines()
	for i = 1, table.getn(lines) do
		local line = lines[i]
		-- Saves a number that was typed but not entered, while the line still knows what it's for.
		if line.box then line.box:ClearFocus() end
		line:Hide()
		spares[line.kind] = spares[line.kind] or {}
		table.insert(spares[line.kind], line)
	end
	lines = {}
end

-- The outline around the part being changed. Dragging it moves the part.
local function MakeMarker()
	marker = CreateFrame("Frame", "WIIIUI_RaidAdvancedMarker", UIParent)
	marker:SetFrameStrata("MEDIUM")
	marker:Hide()
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local t = marker:CreateTexture(nil, "OVERLAY")
		t:SetTexture(1, 0.9, 0.3, 0.9)
		if i < 3 then t:SetHeight(1) else t:SetWidth(1) end
		t:SetPoint(side[1], marker, side[1], 0, 0)
		t:SetPoint(side[2], marker, side[2], 0, 0)
	end
	local drag
	marker:SetScript("OnMouseDown", function()
		local element, def = Element()
		local _, unit = Share.Region(element)
		if arg1 ~= "LeftButton" or def.all or not unit or not PropOf(element, "x") or element == "sides" and Changed("panel", "turn") then return end
		local x, y = GetCursorPosition()
		drag = { element = element, unit = unit, x = x, y = y,
			fromX = Value(element, PropOf(element, "x")) or 0, fromY = Value(element, PropOf(element, "y")) or 0 }
	end)
	marker:SetScript("OnMouseUp", function() drag = nil end)
	marker:SetScript("OnHide", function() drag = nil end)
	marker:SetScript("OnUpdate", function()
		if not drag then return end
		local x, y = GetCursorPosition()
		-- The side trim's x is "away from the panel", and the outlined piece is the left one.
		local way = drag.element == "sides" and -1 or 1
		local toX = math.floor(drag.fromX + way * (x - drag.x) / drag.unit + 0.5)
		local toY = math.floor(drag.fromY + (y - drag.y) / drag.unit + 0.5)
		local propX, propY = PropOf(drag.element, "x"), PropOf(drag.element, "y")
		if toX ~= Value(drag.element, propX) then Set(drag.element, propX, toX) end
		if toY ~= Value(drag.element, propY) then Set(drag.element, propY, toY) end
	end)
end

local function PlaceMarker()
	local element, def = Element()
	local region = Share.Region(element)
	marker:ClearAllPoints()
	if not region then
		marker:Hide()
		return
	end
	marker:SetPoint("TOPLEFT", region, "TOPLEFT", -2, 2)
	marker:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 2, -2)
	-- The panels are moved by their top edge as usual, so don't get in the way.
	marker:EnableMouse(not def.all and PropOf(element, "x") and true or false)
	marker:Show()
end

local refreshing

function Refresh()
	if refreshing or not window or not window:IsShown() then return end
	refreshing = true
	local element, def = Element()
	for i = 1, table.getn(lines) do
		local line = lines[i]
		line.Update()
		if not def.all and line.prop.key and Changed(element, line.prop.key) then line.undo:Show() else line.undo:Hide() end
	end
	for i = 1, table.getn(buttons) do
		local b = buttons[i]
		local name = b.def.part and scope .. "." .. b.def.key or b.def.key
		if b.def.key == current then b.mark:Show() else b.mark:Hide() end
		-- White: something here has been changed.
		if Changes(name) then b.label:SetTextColor(1, 1, 1) else b.label:SetTextColor(1, 0.82, 0.2) end
	end
	for _, tab in ipairs(window.tabs) do
		if tab.isOn() then tab:LockHighlight() else tab:UnlockHighlight() end
	end
	if scope == "pet" then copyButton:Show() else copyButton:Hide() end
	local note = def.about or PropOf(element, "x") and "Drag the yellow outline to move this." or ""
	if string.find(element, "^pet") and Share.Pets() == "off" then note = "Pets are off. Turn them on in the normal options to see this." end
	about:SetText(note)
	Share.ThinBorder(window, window.trim, Share.Race(), WIDTH, HEIGHT)
	refreshing = nil
end

function ShowElement(key)
	StopPicking()
	ClearLines()
	current = key
	local element, def = Element()
	-- Only pets have an owner's name.
	if def.part == "pet" then
		scope = "pet"
		element = Element()
	end
	local y = 0
	for i = 1, table.getn(def.props) do
		local prop = def.props[i]
		if not prop.needs or Probe("FontString")[prop.needs] then
			local spare = spares[prop.type]
			local line = spare and table.remove(spare) or MakeLine(prop.type)
			line.element, line.prop = element, prop
			line.label:SetText(prop.label)
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			line:Show()
			y = y + line:GetHeight()
			table.insert(lines, line)
		end
	end
	content:SetHeight(math.max(1, y))
	scroll:UpdateScrollChildRect()
	getglobal(scroll:GetName() .. "ScrollBar"):SetValue(0)
	Refresh()
	PlaceMarker()
end

local function SetScope(which)
	local def = DEFS[current] or DEFS["member." .. current]
	scope = which
	ShowElement(which == "member" and def.part == "pet" and "name" or current)
end

local function BuildList()
	local y = -VIEW_TOP
	for i = 1, table.getn(ELEMENTS) do
		local e = ELEMENTS[i]
		if e.heading then
			if i > 1 then y = y - 4 end
			Text(window, e.heading, 12, 12, y - 2)
			y = y - 17
		else
			local b = CreateFrame("Button", "WIIIUI_RaidAdvancedElement" .. e.key, window)
			b:SetWidth(LIST - 20)
			b:SetHeight(15)
			b:SetPoint("TOPLEFT", window, "TOPLEFT", 12, y)
			b.mark = b:CreateTexture(nil, "BACKGROUND")
			b.mark:SetTexture(1, 0.82, 0.2, 0.25)
			b.mark:SetAllPoints(b)
			b.label = Text(b, e.name, 10, 8, -3)
			b.def = e
			b:SetScript("OnClick", function()
				Click()
				ShowElement(this.def.key)
			end)
			table.insert(buttons, b)
			y = y - 15
		end
	end
end

local function BuildTabs()
	window.tabs = {}
	local function Tab(name, text, width, x, isOn, onClick)
		local b = PushButton(window, "WIIIUI_RaidAdvanced" .. name, text, width, x, -38, onClick)
		b.isOn = isOn
		table.insert(window.tabs, b)
	end
	Tab("Members", "Members", 68, 12, function() return scope == "member" end, function() SetScope("member") end)
	Tab("Pets", "Pets", 50, 82, function() return scope == "pet" end, function() SetScope("pet") end)
	for i, size in ipairs({ { "normal", "Normal" }, { "compact", "Compact" }, { "super", "Super" } }) do
		local key = size[1]
		Tab(size[2], size[2], 66, 170 + i * 68, function() return Share.Size() == key end, function()
			StopPicking()
			for k = 1, table.getn(lines) do
				if lines[k].box then lines[k].box:ClearFocus() end
			end
			if Share.Size() ~= key then Share.SetSize(key) end
		end)
	end
	Text(window, "Size", 12, 206, -42)
end

local function Build()
	window = CreateFrame("Frame", "WIIIUI_RaidAdvanced", UIParent)
	window:Hide()
	window:SetFrameStrata("DIALOG")
	window:SetWidth(WIDTH)
	window:SetHeight(HEIGHT)
	window:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
	window:SetBackdropColor(0, 0, 0, 0.92)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function() this:StartMoving() end)
	window:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	window:SetScript("OnHide", function()
		this:StopMovingOrSizing()
		StopPicking()
		marker:Hide()
	end)
	table.insert(UISpecialFrames, "WIIIUI_RaidAdvanced")
	window.trim = {}

	local close = CreateFrame("Button", "WIIIUI_RaidAdvancedClose", window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() window:Hide() end)
	Text(window, "Advanced", 16, 14, -14)

	scroll = CreateFrame("ScrollFrame", "WIIIUI_RaidAdvancedScroll", window, "UIPanelScrollFrameTemplate")
	scroll:SetWidth(VIEW_WIDTH)
	scroll:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM - 18)
	scroll:SetPoint("TOPLEFT", window, "TOPLEFT", LIST + 8, -VIEW_TOP - 18)
	content = CreateFrame("Frame", "WIIIUI_RaidAdvancedContent", scroll)
	content:SetWidth(VIEW_WIDTH)
	content:SetHeight(1)
	scroll:SetScrollChild(content)
	about = Text(window, "", 9, LIST + 12, -VIEW_TOP - 2)
	about:SetTextColor(0.7, 0.7, 0.7)

	local divider = window:CreateTexture(nil, "ARTWORK")
	divider:SetTexture(1, 0.82, 0.2, 0.35)
	divider:SetWidth(1)
	divider:SetHeight(HEIGHT - VIEW_TOP - VIEW_BOTTOM)
	divider:SetPoint("TOPLEFT", window, "TOPLEFT", LIST, -VIEW_TOP)

	MakeMarker()
	BuildList()
	BuildTabs()

	local y = 34 - HEIGHT
	PushButton(window, "WIIIUI_RaidAdvancedReset", "Reset this part", 112, LIST + 8, y, function()
		StopPicking()
		Forget((Element()))
	end)
	-- Asks once, by changing its own text.
	resetAll = PushButton(window, "WIIIUI_RaidAdvancedResetAll", "Reset everything", 124, LIST + 126, y, function()
		if resetAll.sure then
			resetAll.sure = nil
			resetAll:SetText("Reset everything")
			StopPicking()
			Forget()
		else
			resetAll.sure = true
			resetAll:SetText("Really reset?")
		end
	end)
	resetAll:SetScript("OnLeave", function()
		resetAll.sure = nil
		resetAll:SetText("Reset everything")
	end)
	copyButton = PushButton(window, "WIIIUI_RaidAdvancedCopy", "Copy members", 112, 12, y, CopyToPets)

	-- The frames are laid out again a moment after each change, so the outline follows then.
	local wait = 0
	window:SetScript("OnUpdate", function()
		wait = wait + arg1
		if wait < 0.1 then return end
		wait = 0
		PlaceMarker()
	end)
end

Share.Text, Share.PushButton = Text, PushButton
Share.Refresh = function() if window then Refresh() end end

function Share.Close()
	if window then window:Hide() end
end

function Share.Toggle(options)
	if not window then
		Build()
		window:SetPoint("TOPLEFT", options, "TOPRIGHT", 20, 60)
	end
	if window:IsShown() then
		window:Hide()
		return
	end
	-- Something to look at.
	if not Share.Active() then Share.SetPreview(10) end
	window:Show()
	ShowElement(current)
end
