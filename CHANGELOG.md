# Changelog

## 1.2.1

- Renamed to **Aurelia** (CurseForge: *Emote Wheel: Aurelia*). New logo: a golden four-point star.
- Commands are now `/aurelia` and `/aur`. The old name's saved settings, profiles and key binds are carried over automatically on first login.
- Profile strings exported under the old name (`GOBS1:`) still import; new ones start with `AUR1:`.

## 1.2.0

- New settings window in the same minimal fantasy style as the wheel: dark glass, hairlines, gold
  corner ticks, serif headings.
- Section shortcuts on the long pages (General, Appearance).
- Every slider has fine-step arrows; the gold fill shows the value at a glance.
- The settings window remembers where you dragged it (`/aur center` brings it back).
- New option: Reduce motion.
- "Reset this profile" moved to the Profiles page, next to rename and delete.
- An open wheel now follows option changes immediately.
- Fixed: "Choose nothing when the cursor is far outside the wheel" had no effect. It now works, and
  only applies when the wheel opens around the cursor.
- Fixed: a "jump to page" slot used in hold mode now keeps the wheel open on the new page.
- Fixed: dragging the "size of this window" slider no longer makes the window run away from the cursor.
- Updated for Midnight 12.1.5 / 12.1.7, Mists 5.5.4, Titan Reforged 3.80.2, TBC Anniversary 2.5.6,
  Classic Era 1.15.9 and Forever 1.60.1.

## 1.1.0

- The wheel was redesigned from scratch: no disc, no ring, no slot backgrounds. Floating icons with a
  soft shade that turns into light under the cursor, a thin beam from the middle, a small rune.
- Appearance page rebuilt around the new design; 8 themes.

## 1.0.x

- Wheel can open around the cursor, in the middle of the screen or at a fixed spot.
- Every window closes with Esc, its X, or `/aur close`.
- Key capture rewritten (full-screen prompt, mouse buttons and wheel supported).
- First version: 258 emote icons, pages, custom slots, profiles, import / export.
