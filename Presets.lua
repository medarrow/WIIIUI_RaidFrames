-- Warcraft III - UI: Raid Frames, layout presets
-- Ready-made layouts, layouts saved by the player, and codes to share them.
-- A layout is one size with its border, what's shown on the cards, and advanced mode's
-- changes for that size. "place" is where the panels were, used only if asked for.
-- The player's own are in WIIIUI_RaidFramesPresets, for all characters.

local Share = WIIIUI_RaidFramesShare
if not Share.Clean then return end

local Presets = {}
Share.Presets = Presets

local LONGEST_NAME = 24

------------------------------------------------------------------------
-- Checking layouts, from saved settings or from someone else's code
------------------------------------------------------------------------

local function OneOf(...)
	local set = {}
	for i = 1, arg.n do set[arg[i]] = true end
	return set
end

local function Between(low, high) return { low = low, high = high } end

-- The plain settings in a layout: true or false, one of a set, or a number.
local FIELDS = {
	border = OneOf("theme", "vines", "none", "frame"), theme = OneOf("auto", unpack(Share.RACES)),
	names = true, mana = true, marks = true, debuffs = true, numbers = true,
	background = true, dark = Between(0.1, 1), health = OneOf("health", "class"),
	portrait = OneOf("icon", "2d", "3d"), inset = Between(0, 6),
	pets = OneOf("off", "owner", "group", "window"), petscale = Between(0.5, 2),
	petlabel = OneOf("paw", "icon", "text", "number"),
	petnames = OneOf("pet", "hover", "small", "short", "under", "inline", "owner"),
}
local SIZES = OneOf("normal", "compact", "super")

local function Checked(kind, value)
	if kind == true then
		if type(value) == "boolean" then return value end
	elseif kind.low then
		-- The second test is false for "not a number".
		if type(value) == "number" and value == value then return math.max(kind.low, math.min(kind.high, value)) end
	elseif kind[value or ""] then
		return value
	end
end

local ANYWHERE = Between(-10000, 10000)

local function CleanPlace(place)
	if type(place) ~= "table" then return nil end
	local clean = { scale = Checked(Between(0.5, 2), place.scale), all = Share.Clean({ all = place.all }).all }
	for _, pair in ipairs({ { "x", "y" }, { "petx", "pety" } }) do
		local x, y = Checked(ANYWHERE, place[pair[1]]), Checked(ANYWHERE, place[pair[2]])
		if x and y then clean[pair[1]], clean[pair[2]] = x, y end
	end
	return clean
end

local function CleanName(name)
	if type(name) ~= "string" then return "" end
	-- A bar character would start one of the game's colour codes.
	name = string.gsub(string.gsub(name, "[%c|]", ""), "^%s+", "")
	return (string.gsub(Share.Shorten(name, LONGEST_NAME), "%s+$", ""))
end

-- A layout with only what belongs in one, or nil if it isn't a layout.
local function Clean(layout)
	if type(layout) ~= "table" or not SIZES[layout.size or ""] then return nil end
	local clean = { name = CleanName(layout.name), size = layout.size, place = CleanPlace(layout.place) }
	for key, kind in pairs(FIELDS) do clean[key] = Checked(kind, layout[key]) end
	clean.adv = Share.Clean({ [layout.size] = layout.adv })[layout.size] or {}
	return clean
end

------------------------------------------------------------------------
-- Layouts as text
------------------------------------------------------------------------

-- Written like a Lua table, with the keys in order so the same layout is always the same text.
local function Write(value)
	if type(value) == "table" then
		local keys, out = {}, {}
		for key in pairs(value) do table.insert(keys, key) end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		for i = 1, table.getn(keys) do out[i] = keys[i] .. "=" .. Write(value[keys[i]]) end
		return "{" .. table.concat(out, ",") .. "}"
	elseif type(value) == "string" then
		return '"' .. string.gsub(value, '[%c"\\]', function(c) return string.format("\\%03d", string.byte(c)) end) .. '"'
	elseif type(value) == "number" then
		return tostring(math.floor(value * 10000 + 0.5) / 10000)
	end
	return tostring(value)
end

-- Reads only what Write makes. A code is never run, so it can't do anything but describe
-- a layout. Returns nil for anything else.
local function Read(text)
	local at = 1
	-- Takes the pattern if it's next.
	local function Take(pattern)
		local from, to, found = string.find(text, "^" .. pattern, at)
		if from then
			at = to + 1
			return found or true
		end
	end
	local Value

	local function Table(depth)
		local t = {}
		if depth > 6 then return nil end
		if Take("}") then return t end
		repeat
			local key = Take("([%w%.]+)=")
			if not key then return nil end
			local value = Value(depth)
			if value == nil then return nil end
			t[tonumber(key) or key] = value
		until not Take(",")
		return Take("}") and t or nil
	end

	function Value(depth)
		if Take("{") then return Table(depth + 1) end
		if Take("true") then return true end
		if Take("false") then return false end
		local words = Take('"([^"]*)"')
		if words then
			return (string.gsub(words, "\\(%d%d%d)", function(code) return string.char(math.min(255, tonumber(code))) end))
		end
		return tonumber(Take("(%-?[%d%.]+)") or "")
	end

	local value = Value(0)
	if at > string.len(text) then return value end
end

-- LZW compression: whatever has come by before is written as one number below 4096,
-- which is two characters of the code.
local DIGITS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local MOST_CODES, LONGEST_TEXT = 4096, 100000

local function Digits(n)
	local high, low = math.floor(n / 64) + 1, math.mod(n, 64) + 1
	return string.sub(DIGITS, high, high) .. string.sub(DIGITS, low, low)
end

local function Pack(text)
	local codes, count, out, seen = {}, 256, {}, ""
	for i = 0, 255 do codes[string.char(i)] = i end
	for i = 1, string.len(text) do
		local c = string.sub(text, i, i)
		if codes[seen .. c] then
			seen = seen .. c
		else
			table.insert(out, Digits(codes[seen]))
			if count < MOST_CODES then
				codes[seen .. c] = count
				count = count + 1
			end
			seen = c
		end
	end
	if seen ~= "" then table.insert(out, Digits(codes[seen])) end
	return table.concat(out)
end

local VALUES = {}
for i = 1, 64 do VALUES[string.sub(DIGITS, i, i)] = i - 1 end

local function Number(text, at)
	return VALUES[string.sub(text, at, at)] * 64 + VALUES[string.sub(text, at + 1, at + 1)]
end

local function Unpack(packed)
	local words, count, out, last, length = {}, 256, {}, nil, 0
	for i = 0, 255 do words[i] = string.char(i) end
	for at = 1, string.len(packed) - 1, 2 do
		local code = Number(packed, at)
		local word = words[code]
		-- The one code that can be used before it's known repeats the last word.
		if not word and last and code == count then word = last .. string.sub(last, 1, 1) end
		if not word then return nil end
		if last and count < MOST_CODES then
			words[count] = last .. string.sub(word, 1, 1)
			count = count + 1
		end
		length = length + string.len(word)
		if length > LONGEST_TEXT then return nil end
		table.insert(out, word)
		last = word
	end
	return table.concat(out)
end

-- Two characters that change if part of the code is missing or mistyped.
local function Check(packed)
	local sum = 0
	for i = 1, string.len(packed) do sum = math.mod(sum * 31 + VALUES[string.sub(packed, i, i)] + 1, 4093) end
	return Digits(sum)
end

-- "WC3RF1:" and then the code, in lines of 64.
local function Encode(layouts)
	local packed = Pack(Write(layouts))
	local code, lines = "WC3RF1:" .. Check(packed) .. packed, {}
	for i = 1, string.len(code), 64 do table.insert(lines, string.sub(code, i, i + 63)) end
	return table.concat(lines, "\n")
end

-- A list of layouts, or nil and what's wrong.
local function Decode(text)
	text = string.gsub(text or "", "%s", "")
	if text == "" then return nil, "Paste a code first." end
	local _, _, version, check, packed = string.find(text, "WC3RF(%d+):([%w%+/][%w%+/])([%w%+/]+)$")
	if not version then return nil, "That isn't a layout code. They start with WC3RF1:" end
	if version ~= "1" then return nil, "That code is from a newer version of this addon." end
	if Check(packed) ~= check then return nil, "Part of the code is missing. Copy all of it." end
	local plain = Unpack(packed)
	local raw = plain and Read(plain)
	local layouts = {}
	if type(raw) == "table" then
		for i = 1, table.getn(raw) do
			local layout = Clean(raw[i])
			if layout then table.insert(layouts, layout) end
		end
	end
	if table.getn(layouts) == 0 then return nil, "There's no layout in that code." end
	return layouts
end

Presets.Encode, Presets.Decode = Encode, Decode

------------------------------------------------------------------------
-- The ready-made ones
------------------------------------------------------------------------
-- What a layout doesn't mention stays as it is: the theme, portraits, pets and position.
-- "parts" are changes to the cards, for members and pets alike.

local BUILT_IN = {}

local function Add(name, size, fields, parts, others)
	local layout = { name = name, size = size, names = true, mana = true, numbers = true, background = true, health = "health",
		border = size == "super" and "vines" or "theme", adv = others or {} }
	for key, value in pairs(fields or {}) do layout[key] = value end
	for key, changes in pairs(parts or {}) do
		layout.adv["member." .. key], layout.adv["pet." .. key] = changes, changes
	end
	table.insert(BUILT_IN, layout)
end

local HIDDEN = { show = false }
local WHITE = { 1, 1, 1 }
-- For names written over a bar.
local function Over(w, font, y, letters)
	return { w = w, font = font, color = WHITE, layer = "front", point = "CENTER", to = "health", rel = "CENTER", y = y, letters = letters }
end
-- The gold frame stretched around a bar, so it can still flash when someone's attacked.
local function Around(w, h)
	return { w = w, h = h, point = "CENTER", to = "health", rel = "CENTER", fill = false, art = "frame" }
end

Add("Warcraft III", "normal")
Add("Compact", "compact")
Add("Super compact", "super")
Add("Groups side by side", "normal", nil, nil, { panel = { members = "down" } })
Add("Growing upwards", "normal", nil, nil, { panel = { groups = "up" } })
Add("Right edge of the screen", "compact", nil, nil, { panel = { members = "down", groups = "left" } })
Add("Framed", "normal", { border = "frame" }, nil, { panel = { gap = 2, groupGap = 2, left = 14, right = 10, top = 10, bottom = 8 } })
Add("No frills", "super", { border = "none", background = false, numbers = false }, nil, { panel = { gap = 2, groupGap = 2 } })

-- Warcraft III's heroes in the top left corner: a face in a silver frame, and both bars
-- right under it, as wide as the frame.
Add("Hero icons", "normal", { border = "none", background = false, numbers = false, names = false, portrait = "2d" }, {
	card = { w = 50, h = 60 }, frame = { w = 44, h = 44, y = -2, color = { 0.72, 0.74, 0.78 } }, portrait = { w = 40, h = 40 },
	health = { w = 44, h = 5, point = "TOP", to = "frame", rel = "BOTTOM", y = -1 }, power = { w = 44, h = 4, point = "TOP", to = "health", rel = "BOTTOM", y = -1 },
	status = { font = 12 }, mark = { w = 17, h = 17, point = "TOPRIGHT", to = "frame", rel = "TOPRIGHT", x = 2, y = 2 },
	debuff = { w = 16, h = 16, point = "BOTTOMRIGHT", to = "frame", rel = "BOTTOMRIGHT" }, hint = { w = 17, h = 17, point = "TOPLEFT", to = "frame", rel = "TOPLEFT" },
}, { panel = { members = "down", gap = 2, groupGap = 4 } })

Add("Healing grid", "normal", { border = "vines", health = "class" }, {
	card = { w = 72, h = 40 }, portrait = HIDDEN, frame = Around(66, 34),
	health = { w = 60, h = 28, point = "CENTER", rel = "CENTER" }, power = { w = 60, h = 3, point = "BOTTOM", to = "health", rel = "BOTTOM", layer = "front" },
	name = Over(58, 10, 6), status = { point = "CENTER", to = "health", rel = "CENTER", y = -6, layer = "front" },
	mark = { point = "TOPRIGHT", rel = "TOPRIGHT", x = -2, y = -1, layer = "front" }, debuff = { w = 14, h = 14, point = "BOTTOMRIGHT", rel = "BOTTOMRIGHT", x = -4, y = 4, layer = "front" },
	hint = { point = "TOPLEFT", rel = "TOPLEFT", x = 2, y = -2, layer = "front" },
}, { panel = { members = "down" } })

Add("Healing squares", "normal", { border = "vines", health = "class", mana = false }, {
	card = { w = 43, h = 43 }, portrait = HIDDEN, frame = Around(38, 38), health = { w = 32, h = 32, point = "CENTER", rel = "CENTER", fill = "up" },
	name = Over(36, 10, 5, 5), status = { font = 8, point = "CENTER", to = "health", rel = "CENTER", y = -7, layer = "front" },
	mark = { point = "TOPRIGHT", rel = "TOPRIGHT", x = -1, y = 0, layer = "front" }, debuff = { w = 14, h = 14, point = "BOTTOMRIGHT", rel = "BOTTOMRIGHT", x = -3, y = 3, layer = "front" },
	hint = { point = "TOPLEFT", rel = "TOPLEFT", x = 1, y = -1, layer = "front" },
}, { panel = { left = 15 }, numbers = { y = -6 } })

Add("Raid list", "normal", { border = "vines" }, {
	card = { w = 104, h = 26 }, frame = { w = 24, h = 24, point = "LEFT", rel = "LEFT", x = 1 }, portrait = { w = 20, h = 20 },
	name = { w = 74, justify = "LEFT", point = "TOPLEFT", to = "frame", rel = "TOPRIGHT", x = 3, y = -1 },
	health = { w = 72, h = 6, point = "TOPLEFT", to = "frame", rel = "TOPRIGHT", x = 4, y = -13 }, power = { w = 72, h = 2, point = "TOPLEFT", to = "health", rel = "BOTTOMLEFT", y = -2 },
	mark = { w = 12, h = 12, point = "TOPRIGHT", rel = "TOPRIGHT", x = -1, y = 0 }, debuff = { w = 12, h = 12, point = "BOTTOMRIGHT", to = "frame", rel = "BOTTOMRIGHT" },
}, { panel = { members = "down", gap = 1, groupGap = 4 } })

Add("Slim bars", "normal", { border = "none", health = "class", mana = false }, {
	card = { w = 80, h = 17 }, portrait = HIDDEN, frame = HIDDEN, health = { w = 74, h = 11, point = "CENTER", rel = "CENTER" },
	name = Over(54, 9, 0), status = { font = 9, point = "RIGHT", to = "health", rel = "RIGHT", x = -2, layer = "front" },
	mark = { w = 11, h = 11, point = "LEFT", to = "health", rel = "LEFT", layer = "front" }, debuff = { w = 11, h = 11, point = "RIGHT", to = "health", rel = "RIGHT", layer = "front" },
	hint = { w = 11, h = 11, point = "LEFT", to = "health", rel = "LEFT", layer = "front" },
}, { panel = { members = "down" } })

Add("Picture wall", "normal", { mana = false, names = false }, {
	card = { w = 42, h = 42 }, frame = { w = 40, h = 40 }, portrait = { w = 36, h = 36 },
	health = { w = 32, h = 4, point = "BOTTOM", to = "frame", rel = "BOTTOM", y = 4, layer = "front" },
	mark = { w = 15, h = 15 }, debuff = { w = 14, h = 14, point = "BOTTOMRIGHT", to = "frame", rel = "BOTTOMRIGHT", x = -2, y = 10 },
}, { numbers = { y = -6 } })

Add("Upright bars", "normal", nil, {
	card = { w = 48, h = 42 }, frame = { x = -6 },
	health = { w = 5, h = 26, point = "LEFT", to = "frame", rel = "RIGHT", x = 2, fill = "up" }, power = { w = 3, h = 26, point = "LEFT", to = "health", rel = "RIGHT", x = 2, fill = "up" },
	name = { y = -31 }, mark = { point = "TOPLEFT", to = "frame", rel = "TOPLEFT", x = -1, y = 1 }, debuff = { point = "BOTTOMRIGHT", to = "frame", rel = "BOTTOMRIGHT" },
	hint = { point = "BOTTOMLEFT", to = "frame", rel = "BOTTOMLEFT" },
})

Add("Big debuffs", "normal", { debuffs = true }, {
	debuff = { w = 22, h = 22, point = "CENTER", to = "frame", rel = "CENTER" }, count = { font = 12 },
})

Add("Party: big cards", "normal", { numbers = false }, { card = { scale = 1.6 } }, { panel = { gap = 2, groupGap = 2 } })

Add("Party: list", "normal", { numbers = false }, {
	card = { w = 158, h = 44 }, frame = { w = 42, h = 42, point = "LEFT", rel = "LEFT", x = 1 }, portrait = { w = 37, h = 37 },
	name = { w = 108, font = 12, justify = "LEFT", point = "TOPLEFT", to = "frame", rel = "TOPRIGHT", x = 4, y = -2 },
	health = { w = 108, h = 11, point = "TOPLEFT", to = "frame", rel = "TOPRIGHT", x = 5, y = -18 }, power = { w = 108, h = 6, point = "TOPLEFT", to = "health", rel = "BOTTOMLEFT", y = -3 },
	status = { font = 12 }, mark = { w = 18, h = 18, point = "TOPRIGHT", rel = "TOPRIGHT", x = -2, y = 0 }, debuff = { w = 18, h = 18, point = "BOTTOMRIGHT", to = "frame", rel = "BOTTOMRIGHT" },
	hint = { w = 18, h = 18, point = "TOPLEFT", to = "frame", rel = "TOPLEFT" },
}, { panel = { members = "down", gap = 3, groupGap = 6 } })

for i = 1, table.getn(BUILT_IN) do
	local layout = Clean(BUILT_IN[i])
	-- Not mentioned means left alone, but an own place would mean moving the panel.
	layout.place = nil
	BUILT_IN[i] = layout
end
Presets.BuiltIn = BUILT_IN

------------------------------------------------------------------------
-- Using and saving them
------------------------------------------------------------------------

-- The dropdown can't have more lines than this, and two are headings.
local MOST = math.min(20, (UIDROPDOWNMENU_MAXBUTTONS or 32) - table.getn(BUILT_IN) - 2)

function Presets.Own() return WIIIUI_RaidFramesPresets end

-- Once the saved settings are loaded.
function Presets.Load()
	local clean = {}
	if type(WIIIUI_RaidFramesPresets) == "table" then
		for i = 1, table.getn(WIIIUI_RaidFramesPresets) do
			local layout = Clean(WIIIUI_RaidFramesPresets[i])
			if layout and layout.name ~= "" then table.insert(clean, layout) end
		end
	end
	WIIIUI_RaidFramesPresets = clean
end

-- A preset by name, in any capitals, and its number if it's one of the player's.
local function Find(name)
	name = string.lower(CleanName(name))
	local own = Presets.Own()
	for i = 1, table.getn(own) do
		if string.lower(own[i].name) == name then return own[i], i end
	end
	for i = 1, table.getn(BUILT_IN) do
		if string.lower(BUILT_IN[i].name) == name then return BUILT_IN[i] end
	end
end
Presets.Find = Find

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in pairs(value) do copy[key] = Copy(inner) end
	return copy
end

-- The frames as they are now.
local function Current(name)
	local db, size, border = Share.Settings()
	local layout = Clean({ name = name, size = size, border = border, theme = db.race or "auto",
		names = db.names, mana = db.mana, marks = db.marks, debuffs = db.debuffs, numbers = db.numbers,
		background = not db.nobg, dark = db.dark, health = db.health, portrait = db.portrait, inset = db.inset,
		pets = db.pets, petscale = db.petscale, petlabel = db.petlabel, petnames = db.petnames, adv = db.adv[size] })
	layout.place = CleanPlace({ x = db.x, y = db.y, petx = db.petx, pety = db.pety, scale = db.scale, all = db.adv.all })
	return layout
end

-- Whether the frames look like a layout, going by what it mentions.
local function Same(layout, now)
	if now.size ~= layout.size or Write(now.adv) ~= Write(layout.adv) then return false end
	for key in pairs(FIELDS) do
		if layout[key] ~= nil and Write(layout[key]) ~= Write(now[key]) then return false end
	end
	return true
end

-- The preset in use, and whether something was changed since. If none was picked yet,
-- the frames may still be just like a built-in one.
function Presets.InUse()
	local name, now = Share.Settings().preset, Current()
	local layout = type(name) == "string" and Find(name)
	if layout then return layout, not Same(layout, now) end
	for i = 1, table.getn(BUILT_IN) do
		if Same(BUILT_IN[i], now) then return BUILT_IN[i], false end
	end
end

function Presets.Text()
	local layout, changed = Presets.InUse()
	return layout and layout.name .. (changed and " *" or "") or "Custom"
end

-- What Undo goes back to: everything a preset can change.
local KEPT = { "compact", "border", "race", "names", "mana", "marks", "debuffs", "numbers", "nobg", "dark", "health",
	"portrait", "inset", "pets", "petscale", "petlabel", "petnames", "preset" }
local PLACES = { "x", "y", "petx", "pety", "scale" }
-- "before" is for Undo. A preset holds the panel by the corner it grows away from, so going
-- through a few would make it wander. Each one is placed from "origin" instead, how things
-- were before the first, for as long as the panel is still where the last one left it.
local before, origin, landed

local function Where()
	local db, places = Share.Settings(), {}
	for _, key in ipairs(PLACES) do places[key] = db[key] end
	places.all = db.adv.all
	return Write(places)
end

local function Remember(moved)
	local db = Share.Settings()
	local was = { moved = moved, adv = Copy(db.adv), values = {} }
	for _, key in ipairs(KEPT) do was.values[key] = Copy(db[key]) end
	for _, key in ipairs(PLACES) do was.values[key] = db[key] end
	return was
end

local function PutBack(db, was, places)
	local all = db.adv.all
	db.adv = Copy(was.adv)
	for _, key in ipairs(KEPT) do db[key] = Copy(was.values[key]) end
	if places then
		for _, key in ipairs(PLACES) do db[key] = was.values[key] end
	else
		db.adv.all = all
	end
end

-- moved: also use the layout's position and scale.
function Presets.Use(layout, moved)
	local place = moved and layout.place
	local was = Remember(place and true or false)
	if place or not origin or Where() ~= landed then
		origin = not place and was or nil
	else
		Share.Relayout(function(db) PutBack(db, origin, true) end, true)
	end
	before = was
	Share.Relayout(function(db)
		PutBack(db, was, false)
		db.adv[layout.size] = Copy(layout.adv)
		if place then
			db.adv.all = Copy(place.all)
			db.x, db.y, db.petx, db.pety, db.scale = place.x, place.y, place.petx, place.pety, place.scale or 1
		end
		db.compact = layout.size == "super" and "super" or layout.size == "compact"
		if layout.border then db.border[layout.size] = layout.border end
		if layout.theme then db.race = layout.theme ~= "auto" and layout.theme or nil end
		if layout.background ~= nil then db.nobg = not layout.background end
		for key in pairs(FIELDS) do
			if key ~= "border" and key ~= "theme" and key ~= "background" and layout[key] ~= nil then db[key] = layout[key] end
		end
		db.preset = layout.name ~= "" and layout.name or nil
	end, place)
	landed = Where()
end

function Presets.CanUndo() return before ~= nil end

-- Undoing twice is back where you were. If the panel was moved since, it stays there.
function Presets.Undo()
	local was = before
	if not was then return false end
	local places = was.moved or Where() == landed
	before = Remember(was.moved)
	Share.Relayout(function(db) PutBack(db, was, places) end, places)
	landed = Where()
	return true
end

-- Adds or replaces one of the player's own. Returns nil and why if that can't be done.
local function Keep(layout)
	local own = Presets.Own()
	local found, at = Find(layout.name)
	if layout.name == "" then return nil, "Give it a name first." end
	if found and not at then return nil, "\"" .. found.name .. "\" is a built-in preset. Pick another name." end
	if not at and table.getn(own) >= MOST then return nil, "You have " .. MOST .. " presets, which is the most there's room for. Delete one first." end
	if at then own[at] = layout else table.insert(own, layout) end
	return layout
end

function Presets.Save(name)
	local layout, why = Keep(Current(name))
	if not layout then return nil, why end
	Share.Settings().preset = layout.name
	Share.RefreshOptions()
	return layout
end

function Presets.Delete(name)
	local layout, at = Find(name)
	if not at then return nil, layout and "Built-in presets can't be deleted." or "There's no preset with that name." end
	table.remove(Presets.Own(), at)
	local db = Share.Settings()
	if type(db.preset) == "string" and string.lower(db.preset) == string.lower(layout.name) then db.preset = nil end
	Share.RefreshOptions()
	return layout
end

-- Keeps layouts from a code, under another name if theirs is taken. One by itself is used
-- right away. Returns what to tell the player, or nil and what's wrong.
function Presets.Import(text, moved)
	local layouts, why = Decode(text)
	if not layouts then return nil, why end
	local kept, full = 0, nil
	for i = 1, table.getn(layouts) do
		local layout = layouts[i]
		if layout.name == "" then layout.name = "Imported" end
		local name, n = layout.name, 1
		local found, at = Find(name)
		-- Importing the same thing twice doesn't make another one.
		while found and not (at and Write(found) == Write(layout)) do
			n = n + 1
			layout.name = CleanName(Share.Shorten(name, LONGEST_NAME - 3) .. " " .. n)
			found, at = Find(layout.name)
		end
		local added
		added, why = Keep(layout)
		if added then kept = kept + 1 else full = why end
	end
	if table.getn(layouts) == 1 then
		Presets.Use(layouts[1], moved)
		if full then return "Using \"" .. layouts[1].name .. "\", but it isn't saved. " .. full end
		return "Using \"" .. layouts[1].name .. "\". It's in your presets now."
	end
	Share.RefreshOptions()
	return "Added " .. kept .. " presets." .. (full and " " .. full or "")
end

-- What's in a code, for under the box.
local function Describe(text)
	local layouts, why = Decode(text)
	if not layouts then return nil, why end
	if table.getn(layouts) > 1 then return table.getn(layouts) .. " presets" end
	local layout = layouts[1]
	return "\"" .. (layout.name ~= "" and layout.name or "Imported") .. "\", " .. Share.SIZE_NAMES[layout.size] .. " size"
end

------------------------------------------------------------------------
-- The window for codes
------------------------------------------------------------------------

local WIDTH, HEIGHT = 420, 300
local window, box, scroll, title, note, action, allButton
local code, wait

local function Tell(text, bad)
	note:SetText(text)
	if bad then note:SetTextColor(1, 0.45, 0.35) else note:SetTextColor(0.7, 0.7, 0.7) end
end

local function Build()
	window = CreateFrame("Frame", "WIIIUI_RaidCodes", UIParent)
	window:Hide()
	window:SetFrameStrata("FULLSCREEN_DIALOG")
	window:SetWidth(WIDTH)
	window:SetHeight(HEIGHT)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	window:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
	window:SetBackdropColor(0, 0, 0, 0.95)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function() this:StartMoving() end)
	window:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
	window:SetScript("OnHide", function() this:StopMovingOrSizing() end)
	table.insert(UISpecialFrames, "WIIIUI_RaidCodes")
	window.trim = {}

	local close = CreateFrame("Button", "WIIIUI_RaidCodesClose", window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() window:Hide() end)
	title = Share.Text(window, "", 14, 16, -14)

	scroll = CreateFrame("ScrollFrame", "WIIIUI_RaidCodesScroll", window, "UIPanelScrollFrameTemplate")
	scroll:SetWidth(WIDTH - 58)
	scroll:SetHeight(HEIGHT - 110)
	scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 20, -44)
	local back = window:CreateTexture(nil, "BORDER")
	back:SetTexture(1, 1, 1, 0.06)
	back:SetPoint("TOPLEFT", scroll, "TOPLEFT", -6, 6)
	back:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 6, -6)

	box = CreateFrame("EditBox", "WIIIUI_RaidCodesText", scroll)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject(GameFontHighlightSmall)
	box:SetWidth(WIDTH - 62)
	box:SetHeight(HEIGHT - 110)
	box:SetScript("OnEscapePressed", function() window:Hide() end)
	box:SetScript("OnTextChanged", function()
		-- Typing doesn't change a code that's there to be copied.
		if code and this:GetText() ~= code then
			this:SetText(code)
			this:HighlightText()
		end
		scroll:UpdateScrollChildRect()
		wait = 0.2
	end)
	scroll:SetScrollChild(box)
	-- The empty space under the text counts as the box too.
	scroll:EnableMouse(true)
	scroll:SetScript("OnMouseDown", function() box:SetFocus() end)

	note = Share.Text(window, "", 10, 18, 52 - HEIGHT)
	action = Share.PushButton(window, "WIIIUI_RaidCodesImport", "Import", 80, WIDTH - 98, 34 - HEIGHT, function()
		local done, why = Presets.Import(box:GetText(), Share.Settings().presetplace)
		if not done then
			Tell(why, true)
			return
		end
		Share.Print(done)
		window:Hide()
	end)
	allButton = Share.PushButton(window, "WIIIUI_RaidCodesAll", "All my presets", 110, 16, 34 - HEIGHT, function() Presets.ShowExport(true) end)

	-- Says what's in a pasted code, a moment after the last change.
	window:SetScript("OnUpdate", function()
		if not wait or code then return end
		wait = wait - arg1
		if wait > 0 then return end
		wait = nil
		if box:GetText() == "" then
			Tell("Paste a code with Ctrl+V.")
			return
		end
		local what, why = Describe(box:GetText())
		Tell(what or why, not what)
	end)
end

local function Open(heading, text)
	if not window then Build() end
	-- Before the text, so the box knows whether it may be changed.
	code = text
	title:SetText(heading)
	Share.ThinBorder(window, window.trim, Share.Race(), WIDTH, HEIGHT)
	window:Show()
	box:SetText(text or "")
	scroll:UpdateScrollChildRect()
	scroll:SetVerticalScroll(0)
	box:SetFocus()
	box:HighlightText()
end

-- The layout as it is now, or all of the player's presets.
function Presets.ShowExport(all)
	local own = Presets.Own()
	if all and table.getn(own) == 0 then
		Share.Print("you haven't saved any presets yet.")
		return
	end
	if all then
		Open("Export: all my presets", Encode(own))
	else
		local layout = Presets.InUse()
		Open("Export: this layout", Encode({ Current(layout and layout.name or "My layout") }))
	end
	action:Hide()
	if all or table.getn(own) == 0 then allButton:Hide() else allButton:Show() end
	Tell("Press Ctrl+C to copy the code.")
end

function Presets.ShowImport()
	Open("Import", nil)
	action:Show()
	allButton:Hide()
	Tell("Paste a code with Ctrl+V.")
end

function Presets.CloseCodes()
	if window then window:Hide() end
end
