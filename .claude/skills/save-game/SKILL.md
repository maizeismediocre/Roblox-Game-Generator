---
name: save-game
description: Save the open {{GAME_NAME}} place twice - to Roblox (cloud) and to the backup "{{BACKUP_FILE}}" in the repo - without clicks (save_place + downloading the saved version), falling back to real clicks only if that fails, then refresh the text copies of the scripts in src/. Includes the very first Save to Roblox of a new place. Use after every finished task (before the commit), or when the user types /save-game or asks to save.
---

# Save {{GAME_NAME}} (to Roblox + backup file)

Place id: `{{PLACE_ID}}` (if this still shows the placeholder, do "First save" in `fallback_clicks.md` first).
Backup file: `{{PROJECT_DIR}}\{{BACKUP_FILE}}` (the only backup; overwrite it every time, never make numbered copies).
Download permission: not set up yet (required: full access, set in "First save" of `fallback_clicks.md`; until it works, step 2 uses the clicks).

Steps 1-2 use no clicks: far fewer tokens, and the user can keep using the PC. Only when a step below says so, read `fallback_clicks.md` (in this folder) and do that step with clicks.

## 0. Before saving
- Stop any playtest first (`start_stop_play false`, and close any multi-client test windows). Saving during a test saves the wrong thing.
- Make sure no script editor has unsaved, half-typed changes.
- Camera: run (Edit) `workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed` (see `screen-capture`).

## 1. Save to Roblox (no clicks)
`save_place` with the place's `studio_id` (no notes). Answers:
- **Saved**: it gives the new `version` number, which proves the cloud save landed. Go on.
- **NotNeeded**: nothing changed since the last save; the cloud copy is already up to date. Go on.
- **Busy**: a playtest or another save is running: stop it (step 0), then call again.
- **NeedsUserAction** / **Failed**: do "1. Save to Roblox" in `fallback_clicks.md`, then go on.
It never publishes. Never change the place just to force a save.

## 2. Backup file (no clicks: download the version just saved)
1. `open_cloud_invoke` method GET, endpoint `/asset-delivery-api/v1/assetId/{{PLACE_ID}}` (a place's id is also its asset id), with the place's `studio_id` and **no `scopes` field** (naming the scope was refused even with the permission granted, 2026-11-30). The answer has `"location": "https://...rbxcdn.com/..."` and `"assetTypeId": 9` (a Place).
2. In Bash, from the project folder: `py -I tools/download_backup.py "<location>" "{{BACKUP_FILE}}"`. It prints `OK <bytes> bytes, sha256 ...` and only then replaces the backup; `FAILED ...` leaves the old backup untouched.
3. Size: if the backup is over 50 MB, tell the user (GitHub refuses files over 100 MB, and every committed version adds to the repo).
- Refused (403 "Scope not authorized", or a scope "not granted" message) or FAILED: do "2. Save to File" in `fallback_clicks.md`. If it was refused, the permission is missing or was turned off: after this save, ask the user to set it to full access ("First save" step 2, item 3; once per session), and note it on the `Download permission:` line.
- Proven 2026-11-30 (on another Roblox game): the download of a place's saved version was byte-identical to the backup Studio wrote with Save to File.

## 3. Refresh the script copies
In Bash, from the project folder: `py -I tools/export_scripts.py "{{BACKUP_FILE}}" src`. It reads the backup just saved and writes every script as a text file under `src/`, so git shows what changed in the code and scripts can be read without Studio. It must print `EXPORTED <n> scripts`. If it prints `EXPORT FAILED`, the saves are still good: say so in the report, carry on, and fix `tools/export_scripts.py` when the current item is done. If the reason is zstd, Python is older than 3.14: tell the user to install Python 3.14 (README Part 1, step 6). Until then leave `src/` out and read code with `script_read`. Never edit files in `src/` by hand: the game doesn't read them, and the next save overwrites them.

## 4. Report
One line, e.g. "Saved to Roblox and overwrote {{BACKUP_FILE}} (13:42), 48 scripts exported". If a save failed, say which one and why. Don't commit a backup that failed to save.

## What goes in the commit
- Every commit: `src/`, `devnotes/`, task files and any other changed text files.
- The backup `.rbxl`: only the commit before a STOP and a HANDOFF commit. It is still overwritten on disk at every save; it is left out of the other commits because git keeps every version and the repo grows fast.
