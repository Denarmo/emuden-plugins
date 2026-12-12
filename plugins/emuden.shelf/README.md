# Shelf

An interface plugin for EmuDEN's Home screen. Pick it under Settings, Interface.

Every game is a studio-lit 3D object on a frosted glass shelf, in the shape of what that console's games came in:
cartridges, cards, keep cases, acrylic-edged jewel cases and folded cardboard boxes, each console's cartridge in its own true-3D mould (NES, Famicom, NA & PAL/SFC SNES, N64, Mega Drive, Game Gear, Switch 1 & 2, Atari, Neo Geo Pocket, WonderSwan, HuCard and more), regional case variants (PAL thick PS1/Dreamcast/DS cases, PAL blue vs NTSC dark PS2 cases), and PSP games in frosted UMDs. A ROM hack's cartridge or disc is the original game's with a small holographic HACK sticker; only its box shows the hack's art. The selected one stands forward and sways gently (nudge the right stick or drag directly on it to inspect 360°),
and a case with a disc slides it out, spinning with radial diffraction. The side objects turn towards it, with procedural spines when no spine scan exists and a softly blurred reflection on the glass floor. Starting a game lifts its cartridge, card or disc off the
shelf and drops it into a slot that closes, before EmuDEN's start-up screen. Consoles are
tabs along the top (L and R step through them), after a Continue tab with
the games last played on any of your devices and the moment each one was left.

It holds no code: EmuDEN's "shelf3d" layout draws it from `plugin.json`, with simple shapes
of its own (no models or artwork from anywhere else). See `docs/interface-plugins.md`.
