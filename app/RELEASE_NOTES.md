Roblox Game Maker is not made by or affiliated with Roblox Corporation.

## How to use it
1. Download **RobloxGameMaker.exe** below.
2. Double-click it. Windows shows **"Windows protected your PC"** because the app isn't signed with a paid certificate: click **More info**, then **Run anyway**. Only do this for the file from this page.
3. Press **Install** (or **Update**, if an older version is on this PC). It puts Roblox Game Maker in your Windows user folder, adds a **Roblox Game Maker** shortcut to your desktop and the Start menu, and opens the app. Use those shortcuts from then on; you can delete the downloaded file. To remove the app later, use Settings > Apps.
4. Follow page 1 of the window from the top down. It installs what's missing (asking first) and downloads the game template.

Full guide: see the README on the main page of this repo.

## Checking the download (optional)
`SHA256SUMS.txt` holds the exe's checksum. In PowerShell, in your Downloads folder:
```
Get-FileHash ".\RobloxGameMaker.exe"
```
The Hash it shows should match the one in `SHA256SUMS.txt` (capital or small letters don't matter).

The app's **Check for updates** does this check itself before it installs an update, and the release is only published after the built exe has passed its own checks.

The exe is built from this repo's code by GitHub Actions (`.github/workflows/release.yml`). The app itself is `app/RobloxGameMaker.ps1`, which you can read.
