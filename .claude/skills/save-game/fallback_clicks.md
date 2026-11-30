# save-game FALLBACK: saving with real clicks

Read this only for the "First save" of a new game, or when a no-click step in SKILL.md fails
(save_place says NeedsUserAction or Failed, or the backup download is refused or prints FAILED).
Do "0. Before saving" in SKILL.md first, and afterwards carry on with SKILL.md "3. Refresh the script copies".

Tools: `.claude/skills/start-2p-test/scripts/studio-input.ps1`, run with the PowerShell tool from the project folder as `powershell -ExecutionPolicy Bypass -File .claude/skills/start-2p-test/scripts/studio-input.ps1 -Action ...` (this spelling is approved in advance, so it doesn't stop to ask). Actions: `shot`, `click`, `keys` for shortcuts and special keys (SendKeys: `^`=Ctrl, `+`=Shift, `%`=Alt, `{ENTER}`), and `text` for typing a path or name exactly as written (never send a path with `keys`: brackets and `+ ^ % ~` in it would be read as shortcuts). The script only clicks and types in Roblox Studio windows and refuses anything else. If it refuses while Studio is in front, its message names the program it found: tell the user and stop; never look for a way round it. Save screenshots to the scratchpad and look at them with Read. Screen sizes differ between PCs and menus move, so ALWAYS find a menu item on a fresh screenshot before clicking it. Never click blind. When a click position is proven, write it into "Proven positions" below with the date, so later saves are faster.

- `-Text ''` fails (PowerShell drops the empty argument). To bring Studio to the front send a harmless key: `-Action keys -Text '{F15}' -Window 'Roblox Studio'`.
- If Studio isn't maximised, menu positions shift: press `{ESC}`, maximise the window, then screenshot again.

## First save (only once, for a brand-new place: one stop for the user)
The place must exist on Roblox before DataStores work in Studio tests. Three things here need the user, so ask for all three in ONE message and wait once: the user sits down for about two minutes, then the build runs on its own.

1. **Open the dialog.** Bring Studio to the front, screenshot, click **File**, screenshot, click **Save to Roblox**. A dialog opens to create a new experience. Fill in the name "{{GAME_NAME}}" and a one-line description from the README pitch, then screenshot to check. Do NOT pick "Publish".
2. **One message to the user**, then wait for them to say they're done. Number the steps, say why each is needed, and give exact click paths (more detail if they are new to Studio):
   1. In the **Save to Roblox** window (already open, with the name filled in): check the **Creator** box shows the account or group that should own the game. Choose the two switches: **Team Create** (others can edit with you, and it autosaves to the cloud) and **Data Sharing** (Roblox uses the game's data to train its AI models unless it is switched off). Then click **Create** (or **Save**), not Publish.
   2. **Home > Game Settings > Security:** turn on **Enable Studio Access to API Services** and click **Save**. Studio tests need it to save player data.
   3. **Assistant** window > **...** (top right) > **Settings** > **MCP Permissions:** set this game to **Full access**. Without it every save uses their mouse (and more of their Claude plan), and the backup download and picture uploads (`upload_image` in `add-asset` and `model-photos`) don't work. Only the user can switch this on, and it is set per game.

   End with: type **done** when all three are finished. Never change the switches or the permission yourself, and don't click in Studio while they work.
3. **Check each step** (no clicks), then report one line per step. For a step that didn't work, repeat only that step's instructions and check it again.
   - **Created:** in execute_luau (Edit): `return game.PlaceId .. " " .. game.GameId`. A PlaceId of 0 means the game wasn't created (the dialog is still open, or was cancelled): screenshot to see. Otherwise replace every `{{PLACE_ID}}` with the PlaceId in SKILL.md and in this file (Edit tool with replace_all, on these two files only).
   - **API Services:** in execute_luau (Edit), a read that writes nothing: `local ok, err = pcall(function() return game:GetService("DataStoreService"):GetDataStore("SetupCheck"):GetAsync("check") end) return tostring(ok) .. " | " .. tostring(err)`. `true` means it is on. An error about Studio access to APIs means it is off. Any other answer: tell the user what it said. (This check is new: write down here what the answers looked like the first time it runs.)
   - **Full access:** run SKILL.md "2. Backup file" (the download). If it works, the permission is on and the backup now exists. Write the result on the `Download permission:` line at the top of SKILL.md. If it is refused, ask the user to check MCP Permissions shows **Full access** for this game (**Custom** means one permission was changed: pick Full access again).
4. If the backup download didn't work, do "2. Save to File" below with the dialog way, so the backup file exists.
## 1. Save to Roblox
1. Bring Studio to the front (see above).
2. Screenshot, then click **File** in the top-left of the menu bar.
3. Screenshot, then click **Save to Roblox**. Do NOT click "Publish to Roblox": publishing makes the change live for players.
4. Screenshot. If a dialog appears (e.g. about collaborative editing or unpublished scripts), read it and choose the option that saves. If you're unsure, stop and ask the user.
5. **Prove the cloud save landed (no clicks):** in Bash, from the project folder, `py -I tools/cloud_save_time.py {{PLACE_ID}}`. It prints the last cloud save time (UTC) and how many seconds ago that was, then a `STUDIO SAID:` line with what Studio's log recorded for the last Save to Roblox.
   - Saved: the time is under about 120 seconds ago.
   - Nothing to save: the time is old, but `STUDIO SAID` (with a time from the last minute) is "No changes to the place detected. Did not save." Studio skips the upload when nothing changed since the last cloud save, so the cloud copy is already up to date. Count it as saved and say so in the report. Never change the place just to force a save.
   - Failed: the time is old and `STUDIO SAID` is missing, older than the click, or anything else. The click missed or the save failed: screenshot, then save again.
   Never report a cloud save without this check. (Proven on 2026-11-10: clicking Save to Roblox on a linked place with no changes gave the "No changes" line and no dialog.) (If it prints CHECK FAILED because the place is private, check the window title and Output for errors instead, and note that here.)

## 2. Save to File (overwrite the backup)
**Fast way (try first):** once the backup has been "Save to File As"'d in this Studio session, File > **Save to File** overwrites it straight away with no dialog, and the window title stays the cloud place. Then check the backup's modified time (step 4); if it did NOT change (Studio was restarted, or a dialog opened), use the dialog way.

Dialog way:
1. Bring Studio to the front, then press `^+s` (**Save to File As**). A Windows "Save As" dialog opens. If not, use File > **Save to File As** from the menu.
2. Screenshot. Click the File name box, press `^a`, then type the full path with `-Action text -Text '{{PROJECT_DIR}}\{{BACKUP_FILE}}'` and press `{ENTER}` with `-Action keys`. Screenshot before pressing Enter if the path has brackets or other unusual characters, and check the box shows it exactly.
3. If "already exists. Do you want to replace it?" appears, its default button is **No**: press `%y` (Alt+Y) or click **Yes**. Screenshot to confirm.
4. Check it worked: in Bash, `ls -la "{{PROJECT_DIR}}/{{BACKUP_FILE}}"` (forward slashes are fine). The modified time must be now.
5. Check the window title. If Studio now points at the local file instead of the cloud place, tell the user and record it here (future cloud saves may need File > Open from Roblox again).
6. Size: if the backup is over 50 MB, tell the user (GitHub refuses files over 100 MB, and every committed version adds to the repo).

## Proven positions
(Add dated notes here as you learn them, e.g. "2026-01-05, 1920x1080 maximised: File (17,32), Save to Roblox (62,323), Save to File (50,287)".)
