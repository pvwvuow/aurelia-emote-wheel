# Releasing

Releases go to CurseForge (and a GitHub release) by themselves.

## One-time setup

1. CurseForge: create the project (name `Emote Wheel: Aurelia`, text from `docs/CURSEFORGE.md`,
   logo `docs/logo.png`, license MIT). Note the Project ID shown on the project's page.
2. CurseForge API token: CurseForge > account > API tokens > generate.
   On GitHub: Settings > Secrets and variables > Actions > New repository secret,
   name `CF_API_KEY`, value the token.
3. Put the ID in `Aurelia.toc`: `## X-Curse-Project-ID: <id>`.
4. Copy `ci/release.yml` to `.github/workflows/release.yml` on GitHub
   (Add file > Create new file, paste, commit to main). Do this last: it runs on the next
   change of `Aurelia.toc`.

## Each release

1. Change the code, add a `## <version>` section to `CHANGELOG.md` (that section
   becomes the CurseForge changelog).
2. Raise `## Version:` in `Aurelia.toc`: `1.2.2` = Release,
   `1.2.2-beta` = Beta, `1.2.2-alpha` = Alpha.
3. Push to main. The workflow runs the static checks and the simulator tests (`ci/test.sh`);
   if they pass, `ci/release.py` builds the zip (TOC files, `Bindings.xml`, the icons from
   `assets/Media.zip`, README, CHANGELOG, LICENSE), uploads it to CurseForge for every game in
   `## Interface:` (WoW Forever included), then tags the version and makes the GitHub release.

A version that already has a GitHub release is never uploaded twice. The tag is
made only after CurseForge took the file, so a failed run can just be run again:
Actions > release > Run workflow. The run's log lists which game version each
interface number was matched to.

## Notes

- The icons are one file, `assets/Media.zip` (a `Media/` folder with 258 emote icons and the UI
  textures, all `.tga`). To run the addon straight from the repo, unzip it next to `Aurelia.toc`
  and put the folder in `Interface/AddOns/Aurelia`.
- `ci/check.py` fails the build if an emote has no icon, a texture path in the code is missing from
  `Media.zip`, a TOC file is missing, or `CHANGELOG.md` has no section for the version.
- The tests (`tests/`) run the addon in a small fake of the WoW API with Lua 5.4:
  `sh ci/test.sh` (set `LUA=` to another interpreter). They cannot replace a look in the real game.
