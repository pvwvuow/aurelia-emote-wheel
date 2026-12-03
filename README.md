# Aurelia

A minimal, fantasy-styled emote wheel for World of Warcraft, with **its own icon for every emote**.

Hold a key, flick the mouse toward an emote, let go. No discs, no rings, no clutter: just white
pictograms floating over the game, a soft light under the one you are about to use, and its name in
the middle.

## Features

- **258 emotes, 258 icons.** Every emote has its own white pictogram, drawn in one consistent style.
- **Works on every current client** from one download: Classic Era, TBC Anniversary, Titan Reforged,
  Mists Classic, Retail and WoW Forever. Emotes that do not exist in your client are dimmed and skipped.
- **Your wheel, your pages.** 3 to 16 slots per page, up to 24 pages. A slot can be an
  emote, your own text or chat command (with any of the 258 icons), or a jump to another page.
- **Hold or click.** Hold the key and let go over an emote, or press once and click.
- **Where you want it.** Around the cursor, always in the middle of the screen, or at a fixed spot.
- **A real appearance editor** with a live preview: size, radius, icon size, light strength and size,
  zoom, idle brightness, names, 8 color themes (including Monochrome and High contrast) and 7 separate colors.
- **Profiles** per character or shared, with one-line import / export.
- **Comfort options:** reduce motion, scalable settings window, fine-step arrows on every slider,
  section shortcuts, tooltips, everything closes with Esc.

## Install

1. Download and unzip.
2. Put the `Aurelia` folder into `World of Warcraft/<your game version>/Interface/AddOns/`.
3. Restart the game (or `/reload`).

## Use

- On first login the wheel is bound to **G** (or **T** if G is taken). Hold it, move toward an emote, let go. Change the key in `/aur` > General.
- Type **`/aur`** to open the settings. There is also a minimap button (left-click: settings,
  right-click: wheel).
- With the wheel open: mouse wheel changes the page, right-click or Esc closes it. In click mode a click anywhere
  uses the highlighted emote.

## Slash commands

| Command | What it does |
| --- | --- |
| `/aur` | open or close the settings |
| `/aur wheel` | open or close the wheel |
| `/aur do <emote>` | perform an emote, e.g. `/aur do dance` |
| `/aur page next` / `prev` / `<number>` | change the wheel page |
| `/aur profile <name>` | switch profile |
| `/aur minimap` | show or hide the minimap button |
| `/aur center` | bring the settings window back to the middle of the screen |
| `/aur list` | how many emotes your game version has |
| `/aur close` | close every Aurelia window |

## Good to know

- Custom slots run chat commands line by line. A line without a slash is said out loud.
  Commands that cast spells or use items are blocked by the game for all add-ons.
- Key bindings cannot be changed during combat (a game rule).
- All settings are stored in `AureliaDB` (account-wide file, profiles inside).

## Feedback

Found a bug or an emote icon that reads badly? Open an issue and say which game version you play.

## Development

- `sh ci/test.sh` runs the static checks and the simulator tests (needs Lua 5.4 and Python 3).
- The icons are packed in `Media.zip`; see `docs/RELEASING.md` for how a release is made.
