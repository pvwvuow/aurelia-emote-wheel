# Changelog

## 1.2.15

- **Fixed emotes in battlegrounds.** The secure slot buttons had no `SetFrameRef`, so setting up the overlay stopped with a Lua error; and in combat the overlay was placed in the screen corner instead of under the wheel.
- The overlay now follows the same screen-edge clamp as the wheel, is refreshed when combat starts, and no longer stays behind after letting go or clicking in the middle.
- Rebinding no longer re-enters itself.

## 1.2.14

- **Fixed the wheel key doing nothing (1.2.13 regression).** The secure toggle snippet read the mouse position from UIParent, a non-protected frame; restricted snippets may only call a few methods on those, so the snippet errored, the click aborted before the visible wheel could open, and the shortcut appeared dead in the default cursor position mode. The snippet now uses a protected full-screen secure anchor for mouse position and placement.

## 1.2.13

- **Emotes now fire mid-combat in battlegrounds and arenas.** A pre-armed secure overlay (the pattern OPie and Charades use) sits invisibly over the wheel icons: `SecureActionButtonTemplate` buttons created and configured out of combat with each slot's macro baked in, shown and hidden in combat only by a `SecureHandler` snippet on your own wheel key press. Clicking an icon runs its emote as your own macro, in combat and in restricted chat, one click per emote. Hold mode in a battleground keeps the wheel open on key release so you click the icon; click mode works the same as before.
- **Pages cannot change during combat**, because secure macros are set before the fight and a page change mid-fight would leave icons and macros pointing at different pages.
- Close the wheel in combat with the wheel key, an icon click, or right-click. Esc in combat can leave the invisible overlay armed until combat ends or you open the wheel again out of combat.

## 1.2.12

- **Emotes work in battlegrounds, arenas, and restricted chat (M+ / raid encounters).** Clicking an icon on the wheel runs the slot's slash command as a real player macro through Blizzard's `InsecureActionButtonTemplate`, with `useOnKeyDown = false` (so clicks are no longer swallowed on clients where `ActionButtonUseKeyDown` defaults to `1`) and `*type1`/`*macrotext1` (so clicking while holding Shift/Ctrl/Alt from a modified keybind also works).
- **No combat taint or stuck wheel.** Using `InsecureActionButtonTemplate` instead of `SecureActionButtonTemplate` keeps the wheel itself unprotected, so opening, closing, moving, and hovering during combat never triggers `ADDON_ACTION_BLOCKED` or traps mouse clicks. Outside restricted zones, in-combat clicks fall back to the normal emote call.
- **Hold-mode key release in restricted zones.** Letting go of the wheel key over an emote out of combat keeps the wheel open with that emote lit, and one click on its icon runs it. During combat in a restricted zone, the wheel closes cleanly with a short chat note instead of leaving a click-catcher up. Clicks beside the icon, `/aur do`, and the "Perform now" buttons no longer call the blocked API or print a false `-> Wave`.
- **Automatic restriction detection.** Checks `C_ChatInfo.InChatMessagingLockdown()`, battleground/arena instance types, and learns from `ADDON_ACTION_BLOCKED` (including `UNKNOWN()` on 12.x) until the next loading screen.
- **Move-wheel edit mode** disables slot macros so dragging or clicking an icon while repositioning the wheel cannot fire an emote.
- Updated tests `t24` and `t25`.

## 1.2.11

- **No more "the game doesn't allow this emote right now" after an emote that worked.** On some clients (Classic, Forever) the game's emote call answers "no" even though it has just done the emote, so Aurelia printed a refusal under every emote. That answer is no longer trusted: the emote is done once, nothing is printed, and when the game really refuses an emote it says so in chat itself.

## 1.2.10

- **The mouse wheel turns pages anywhere on the screen**, not only with the pointer over the wheel. A hold wheel (key held down) and a "keep the wheel open" wheel used to pass the mouse wheel to the game as soon as the pointer left the wheel, so the camera zoomed and the page did not change. While such a wheel is open, the mouse wheel now goes to the pages; clicks still go to the game as before. When "Mouse wheel changes pages" is off, the game keeps its mouse wheel.

## 1.2.9

- **The mouse wheel stops at the first and the last page.** Scrolling past the last page used to throw you back to the first one (and up from the first page to the last), so one flick too many lost your place. Now the wheel simply stays on the last or the first page. The next / previous page keys and `/aur page next` still go round.

## 1.2.8

- **Your own opacity is no longer thrown away by a theme.** An opacity set by hand on the Appearance page (the shade behind the emotes, the light on hover, the haze, the rune, or the small opacity slider beside any color) went back to the theme's value the moment a color theme was chosen, also when the same theme was chosen again. It now stays as you set it; a theme only changes the opacities you never touched. "Reset appearance to default" still resets everything.
- **The Library page remembers** its category and "Hide emotes this client doesn't have". They were forgotten at every start.
- **The saved settings can no longer become unreadable.** If a broken value ever got into them, the game would throw the whole settings file away at the next start: every profile and every option. Such a value is now taken out when the game saves, and only that one value goes back to its default.
- "Delete ALL Aurelia data" also removes the copy kept under the add-on's old name.
- New test: every control of the settings window is changed, the game is closed and started again, and all of it has to be there still.

## 1.2.7

- **Keys are taken in their English names.** On another keyboard language the game names a symbol key after the letter printed on it (the same key can be a sign or a Persian letter there and "`" on an English keyboard), so a key chosen that way only worked in that one language. Aurelia now refuses such a key and asks you to choose it again with the keyboard on English. Letters, digits, F keys and mouse buttons are the same in every language and were never affected. A key like that which is already set gets one note in chat at login.
- Takes out the second-keyboard-language setup of 1.2.5 and 1.2.6. Keys work as in 1.2.4 again: they survive a restart, and a right-click anywhere cancels the wheel.

## 1.2.6

- **Keys on another keyboard language, done properly.** 1.2.5 guessed the name of each key on a Persian keyboard; that did not work. Now nothing is guessed: after you choose a letter or digit key in /aur, Aurelia asks for the same key once more on your other keyboard language (Esc skips it) and binds whatever name the game gives it. It works for every language. The settings window shows the first key only; unbinding it removes both. Keys that do not depend on the language (F keys, mouse buttons, the mouse wheel) ask nothing.
- Names in other scripts are shown whole on the key buttons.
- The automatic Persian twin keys of 1.2.5 are gone. If you got some, press your key's button in /aur once and choose the key again; that clears them.
- A one-time chat tip says how to set the second language.

## 1.2.5

- **Your keys work in every keyboard language.** The game names a key after the letter on it, so with a Persian keyboard the key that says G is a Persian letter and a key bound as "G" did nothing (and the other way round). Aurelia now binds each letter and digit key twice, as the English key and as the same key on a Persian keyboard, so the wheel, the page keys and the settings key work whichever language is on. The settings window shows the English key only; press a key on a Persian keyboard while choosing and it is turned into the English one. Unbinding a key removes both.
- Another language (Russian, Arabic...): put the same key twice, once typed on that keyboard, in "Key 1" and "Key 2".
- Includes everything from 1.2.4 below (keys survive a restart, right-click anywhere cancels the wheel).

## 1.2.4

- **Keys survive a restart.** Aurelia now saves your keys in the game's file in both ways the game offers, and keeps its own copy too. If the game forgets a key at the next start, Aurelia gives it back (only when the key is still free, and never one you removed yourself).
- **A right-click anywhere cancels the wheel**, in hold mode too (before, only a right-click on the wheel itself worked). A wheel opened with a key on the right mouse button does not close at once. While you move the wheel in the editor, right-click still finishes the move.

## 1.2.3

A full pass over behavior, the settings window and ease of use.

- **Custom slots and typed commands** are now sent with the game's current chat functions (the old one only exists when the game loads its deprecation fallbacks). Plain text goes straight to the chat API.
- **Click mode:** a click anywhere on the screen uses the highlighted emote. Before, a click outside the wheel went to the game world even though an emote was highlighted. With "keep the wheel open after choosing" only clicks on the wheel count and the rest of the screen stays usable.
- **No accidental emotes:** a wheel that opens with the cursor away from its middle (pushed in from a screen edge, or shown in the middle of the screen / at a fixed spot) waits for a small mouse movement before it highlights anything.
- **Esc closes one thing at a time:** a menu or question first, then the wheel, then the settings window. Before, one Esc closed everything.
- **Hold mode** also notices a released mouse button. A mouse-wheel key opens a click wheel, because it cannot be held.
- **Wheel editor:** the text fields no longer keep the previous slot's or page's text when you click another one while typing. The command box scrolls with the cursor, the icon preview updates while you type, and the fields have the same length limits as what is saved.
- If the game refuses an emote, you are told instead of nothing happening. Plain text of a custom slot is not sent while the game blocks add-on chat (it says so).
- Next / previous page keys and `/aur page N` also work with a closed wheel when "Reopen on the page I used last" is off.
- Names in non-Latin scripts show in the middle of the wheel (the fantasy font only has Latin letters) and are never cut in the middle of a letter. Characters with long names can get their own profile.
- Long menus show small arrows when there is more to scroll.
- Key capture ends when combat starts and no longer uses a call the game blocks in combat. Logging in during a fight: the first key is set when the fight is over.
- `/aur wheel` and the minimap button say so when Aurelia is turned off. Damaged saved settings no longer stop the addon from loading.

## 1.2.2

- Hold mode is now really hold: keep the key down, let go over an emote to use it, let go anywhere else to close. A quick tap no longer leaves the wheel open (use "Press the key, then click a slot" for that). If the game misses the key release, the wheel notices the key is up and closes anyway.
- New default key: **G** (or **T** if G is taken) instead of Alt+G. If Alt+G is still the wheel's only key, it moves to the new one once.
- The name Aurelia is in the middle of the wheel when no emote is under the cursor, with the page name under it.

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
