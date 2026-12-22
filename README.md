# Mod List

![Mod List: installed mods on the left, details on the right (illustration)](banner.svg)

A mod for DataCenter Tycoon. It adds a **Mods** button to the title screen and the Esc menu that shows your installed mods with their icon and details.

Unofficial. Not made or checked by the game's developer.

## Requirements

- [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0 or newer
- [DCT ModKit](https://github.com/ModworksDCT/DCTModKit) (made with 0.8.8, game build 27475435)

## Install

Put this folder at `DataCenter Tycoon\DCTMods\ModList` and restart the game.

The buttons need the game set to English. **F3** opens the list in any language.

## For mod authors

The list reads your `mod.json`: `name`, `author`, `version` and `description`. All are optional.

For an icon, put `icon.png`, `icon.jpg`, `icon.jpeg` or `icon.ico` next to `mod.json`. A square picture works best. Without one, the first letter of the name shows.

ModKit sample mods (ids starting with `Example`, and `ModKitSelfTest`) are not listed.
