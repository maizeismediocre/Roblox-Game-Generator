## How to use it
1. Download **Roblox Game Maker.exe** below.
2. Double-click it. Windows shows **"Windows protected your PC"** because the app isn't signed with a paid certificate: click **More info**, then **Run anyway**. Only do this for the file from this page.
3. Follow page 1 of the window from the top down. It installs what's missing (asking first), downloads the game template and puts a **Roblox Game Maker** shortcut on your desktop. Use that shortcut from then on.

Full guide: see the README on the main page of this repo.

## Checking the download (optional)
`SHA256SUMS.txt` holds the exe's checksum. In PowerShell, in your Downloads folder:
```
Get-FileHash ".\Roblox Game Maker.exe"
```
The Hash it shows should match the one in `SHA256SUMS.txt` (capital or small letters don't matter).

The exe is built from this repo's code by GitHub Actions (`.github/workflows/release.yml`). The app itself is `app/RobloxGameMaker.ps1`, which you can read.
