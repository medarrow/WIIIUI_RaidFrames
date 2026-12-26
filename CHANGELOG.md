# Changelog

## 1.8.1

- New preset, Hero icons: like the heroes in Warcraft III's top left corner, with silver-framed 2D portraits and both bars right under them

## 1.8.0

- Advanced mode: a second window, opened with the Advanced button in the options (also `/wc3rf advanced`), that changes every part of the frames
- Every part of a card has its own size, scale, position, attach point, parent, layer, opacity and colour, for each size and separately for pets. Drag the yellow outline to move a part
- Text and labels: font, size, outline, alignment, colour, shorter names, capitals, and your own words for dead, offline, feigning, group numbers and group 9
- Layout: spacing between members and groups, and the panel's edges
- Growth: members and new groups can each go right, left, up or down. The panel stays put at the corner it grows away from
- Rotation: turn the border art, or the layout and art together, by quarter turns (also `/wc3rf rotate`). Portraits, icons and text can be turned too
- Docking: attach the panel to the screen, the minimap or any other frame, and make that frame its parent if you like (also `/wc3rf dock` and `/wc3rf undock`)
- Presets: 17 ready-made layouts in a dropdown, such as healing grids, lists, slim bars and party frames. Save your own too, for all your characters, and undo if you don't like one (also `/wc3rf preset`, `save` and `undo`)
- Import and export: share a layout, or all your presets, as a code (also `/wc3rf import` and `/wc3rf export`)
- Border art: thickness, position, tint and opacity, and each piece can come from a different theme
- Every change can be undone on its own, for one part, or all at once

## 1.7.1

- Raid group 9 is now labelled with a paw. You can choose a pet icon, the word "Pets" or the number 9 instead (also `/wc3rf petlabel`)

## 1.7.0

- Eight player-made themes: High Elf, Blood Elf, Tauren, Gnome and Goblin by Jirry, and Nerubian, Queensland and Void by nobrains21. They have theme art, all sides and thin borders, and work without WIIIUI
- "Race" in the options is now "Theme" (also `/wc3rf theme`; `/wc3rf race` still works)

## 1.6.0

- Pet names can include the owner's: "Esix's Ashpaw", "Ashpaw" with "(Esix)" underneath, or just "Esix" (also `/wc3rf petnames`)
- Quieter styles too: a short tag ("Ashpaw (Esi)"), the owner in small dim letters underneath, or the owner only while you hover

## 1.5.0

- New border: "Theme art on all sides" puts WIIIUI's top beam around the whole panel, and the pet window (also `/wc3rf border all`)
- Pets can be raid group 9, under the other groups (also `/wc3rf pets group`)
- Pet scale slider, separate from the panel's scale (also `/wc3rf petscale`). It works wherever pets are shown
- WIIIUI's art now works when WIIIUI is installed but disabled. "Match WIIIUI" keeps using the last theme it saw

## 1.4.0

- Pets: show them next to their owner or in their own window (off by default; also `/wc3rf pets`)
- Pets work like members: click to target, range fading, aggro flash, debuffs and raid marks
- Portrait inset slider: how far the pictures sit inside their frames (also `/wc3rf inset`)
- New options window: sections down the side and a scrolling list of settings
- New settings: class-coloured health bars, how faded out-of-range members are, how dark the background is, position lock, and switches for names, mana bars, raid marks, debuffs, group numbers, tooltips, the attack flash and the Trueshot Aura prompt
- The Feign Death prompt now shows for the first 5 seconds of an attack instead of the whole time, and never while you're feigning. You can change it back or turn it off

## 1.3.0

- Turtle's own raid frames are now hidden while this panel is shown, like the default party frames. Their settings aren't changed
- New option to turn that off: "Replace the default frames" (also `/wc3rf replace`)

## 1.2.0

- Race dropdown: Night Elf, Human, Orc, Undead, or match WIIIUI automatically (also `/wc3rf race`)
- The vine border is now "Thin", with its own art for each race: vines, castle stone, spiked iron or bones
- Portrait dropdown: class icon, 2D portrait or 3D portrait (also `/wc3rf portrait`), with class-coloured frames
- The options window's border matches the race
- The undead skull no longer covers the first group's number

## 1.1.0

First public release.

- Party and raid frames styled like Warcraft III's unit selection, one row per raid group
- Three sizes: normal, compact and super compact
- Three borders: WIIIUI theme art, vines or none, remembered for each size
- Hunter prompts for Trueshot Aura and Feign Death
- Aggro flash, range fading, raid marks, debuffs, Alt-click assist and mouseover macro support
- Options window (`/wc3rf`) with a preview of up to 40 pretend members
