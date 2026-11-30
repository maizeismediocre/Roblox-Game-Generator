---
name: open-studio
description: Open {{GAME_NAME}} in Roblox Studio from its cloud save when Studio isn't open (or another place is open instead), check which window and place are open, then carry on working in it. Use whenever list_roblox_studios is empty or lacks the game's place, a Studio MCP call fails because no Studio is connected, or the user types /open-studio.
---

# Open {{GAME_NAME}} in Studio, then carry on

Do this yourself; never ask the user to open Studio (they only need to step in for a sign-in, and in the first session, before the game exists on Roblox).

## 1. Which place?
The place id is on the `Place id:` line of `.claude/skills/save-game/SKILL.md`.
- Digits = the game is saved on Roblox: open its cloud save (step 3a).
- Still `{{PLACE_ID}}` = never saved to Roblox (only in the first session; there is no backup file yet either): this skill can't open it. Ask the user to open Roblox Studio with a new Baseplate (README Part 2, step 1), then do save-game's "First save".
- If the project has more than one place (e.g. a staging copy for pictures), save-game lists them: pick the one the work needs (the open HANDOFF or task usually says). Unsure: ask.

## 2. Is it open already?
`list_roblox_studios`. If a studio with that **placeId** is listed, use its `id` and skip to step 4.

## 3. Open it
From the project folder, with the PowerShell tool (timeout 200000 ms; this spelling is approved in advance):
- a. Cloud save: `powershell -ExecutionPolicy Bypass -File .claude/skills/open-studio/scripts/open-place.ps1 -PlaceId <place id>`
- b. Backup file (only if the user asks to open the backup instead of the cloud save): `powershell -ExecutionPolicy Bypass -File .claude/skills/open-studio/scripts/open-place.ps1 -File "{{PROJECT_DIR}}\{{BACKUP_FILE}}"`

It finds the newest installed Studio, looks up the place's universe id (Roblox's public API, sends only the place id), starts Studio on it and waits for the new window. It prints:
- `OPENED ... -> window '<title>'` + every Studio window: go on to step 4.
- `TIMEOUT`: take a screenshot (`screen-capture`; a full-screen grab with `.claude/skills/start-2p-test/scripts/studio-input.ps1 -Action shot`) to see what is in the way:
  - a sign-in prompt: tell the user they need to sign in to Studio, then run this skill again;
  - a Studio update: wait for it and check again;
  - an auto-recovery dialog: ask the user before opening a recovery file (it may hold unsaved work that differs from the cloud save).
- `ERROR`: say what it printed (Studio not installed, offline, place id wrong).

Leave any other open Studio window alone (it may hold unsaved work). Two places open at once is fine: every MCP call names its `studio_id`.

## 4. Check it really is that place, then continue
1. `list_roblox_studios` again. The Studio plugin can take 10-30 s to connect after the window appears: retry a few times. The entry's **placeId** must match step 1 and `mode` should be `Edit` (a backup file shows `file: <file name>` and `persistedToCloud: false` instead of a placeId). Wrong place, or still missing after about a minute: stop and say so (check Studio's MCP server is switched on: README Part 1 step 4). Never work in the wrong place.
2. Quick load check with `execute_luau` (Edit) on that `studio_id`: `return #game:GetDescendants()`. Compare with the number noted below. Far fewer = it didn't load properly: stop and say so. Write today's count below each time it changes a lot (the game grows).
3. Post one short line ("Opened {{GAME_NAME}} from the cloud, connected, carrying on") and carry on with the task in that `studio_id`. The save rules are unchanged (`save-game`).

## Instance count (last checked)
- (none yet: write `<count> (<date>)` here the first time)
