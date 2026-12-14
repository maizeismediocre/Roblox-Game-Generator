# Roblox game template (for Claude Code + Roblox Studio)

Roblox Game Maker and this template are not made by or affiliated with Roblox Corporation.

> **Disclaimer:** this guide is written for the **Claude Code terminal app (CLI)**, which Roblox Game Maker installs and starts for you. The Code tab in the Claude desktop app also runs Claude Code, but **Keep building** and the game's desktop shortcut always open the terminal app (they name the Remote Control session after your game and type the first message for you), and a few typed commands don't work in the desktop app. The desktop app has Remote Control too: type `/rc` there. The template is made for Claude Code, so the normal chat in the Claude app can't build the game with it.

A starter kit for making a Roblox game with Claude Code doing the building through the Roblox Studio MCP. Claude asks what genre you want (or rolls a random one you can reroll), invents an original game idea, writes a full step-by-step build plan for it, and then builds and tests the game in Studio task by task. It works on its own for hours at a time and stops for you at a few points: an early "is it fun?" check, a sign-off before the store pictures, publishing, and a look at the first week's player numbers. Games that depend on how the controls feel (racing, parkour, sports) get short controls checks too.

You don't need to know how to code. You do need a Windows PC, a Roblox account and a paid Claude plan, and about 30 minutes for the one-time setup below. **Roblox Game Maker**, a small setup window, does most of it for you: it checks what your PC has, installs what's missing (asking first), downloads the template, helps you sign in to Claude safely, and starts a new game.

## Everything you need (with links)
| What | Needed? | Link |
|------|---------|------|
| Roblox account | Yes | https://www.roblox.com/account/signupredir |
| Roblox Studio | Yes | https://create.roblox.com/docs/studio/setup |
| A paid Claude plan: Pro, Max, Ultra, Team or Enterprise (the free plan doesn't include Claude Code) | Yes | https://claude.com/pricing |
| Roblox Game Maker (the setup window; it downloads the template, with Claude's rules and skills) | Yes | https://github.com/maizeismediocre/Roblox-Game-Generator/releases/latest |
| Git for Windows (the window can install it) | Yes | https://git-scm.com/downloads/win |
| Claude Code (the window can install it) | Yes | https://code.claude.com/docs/en/setup |
| The template (the window downloads it) | Yes | https://github.com/maizeismediocre/Roblox-Game-Generator |
| Studio's MCP server (a setting in Studio, nothing to download) | Yes | https://create.roblox.com/docs/studio/mcp |
| winget (Windows' app installer, used by the commands below; already on Windows 10/11) | Optional | https://learn.microsoft.com/en-us/windows/package-manager/winget/ |
| Python 3.14 or newer (runs the save tools and the picture tools; the window can install it) | Yes | https://www.python.org/downloads/windows/ |
| Pillow and NumPy (Python add-ons for the picture tools) | Optional | https://pypi.org/project/pillow/ and https://pypi.org/project/numpy/ |
| GitHub account (online backup) | Optional (recommended for an online backup) | https://github.com/signup |
| GitHub CLI (lets Claude make the private backup repo) | Optional | https://cli.github.com/ |

---

## Part 1 — One-time setup (do this once per PC)

### The quick way: Roblox Game Maker
1. **Roblox Studio:** if it isn't installed yet, install it from https://create.roblox.com/docs/studio/setup and sign in with your Roblox account (no account yet? make one at https://www.roblox.com/account/signupredir). The window can't install Studio for you.
2. **Download Roblox Game Maker:** go to https://github.com/maizeismediocre/Roblox-Game-Generator/releases/latest and click **RobloxGameMaker.exe** under **Assets**. Only download it from this page. The template lets Claude run some commands and use Studio without asking you each time, so a changed copy from somewhere else (a video, a Discord link, a "fixed" version) could run things on your PC that you never agreed to. You don't download the template itself: the window does that.
3. **Open it:** double-click `RobloxGameMaker.exe` in your **Downloads** folder. Windows shows **"Windows protected your PC"**, because the app isn't signed with a paid-for certificate: click **More info**, then **Run anyway**. (If your browser asks whether to keep the file, choose **Keep**.) A small **Install Roblox Game Maker** window opens: press **Install**. It puts the app in `%LOCALAPPDATA%\Roblox Game Maker` (no administrator needed), adds a **Roblox Game Maker** shortcut to your desktop and the Start menu, and opens the app (untick **Open Roblox Game Maker when it has finished** if you'd rather not). Use those shortcuts from now on; you can delete the file in Downloads. The downloaded file is only the installer: double-clicking it again doesn't open the app, it offers **Reinstall**, which puts the app and its shortcuts back if any go missing. To remove the app, use **Settings > Apps > Installed apps**, find **Roblox Game Maker** and choose **Uninstall** (see Troubleshooting).

   Only do this for the file from the page above. GitHub builds the exe from this repo's code, and the app itself is `app/RobloxGameMaker.ps1`, which you can read. The release page explains how to check the download's checksum. Only one Roblox Game Maker window opens at a time; you make every game from it, one after another.
   The pages are along the top of the window (Alt+1 to Alt+4, Ctrl+PageDown and Ctrl+PageUp also change page). At the bottom right, **Text size** makes the writing bigger (**Large**) and **Theme** picks **Match Windows**, **Light** or **Dark**.
4. **Page 1, "Check this PC":** work from the top down. Green ticks are ready. Everything else has a button next to it:
   - **Install** (Git, Claude Code, Python, the optional extras): the window says what it installs and where from, then opens a separate window so you can watch. Windows may ask for permission: say **Yes**. When that window says it has finished, press a key to close it and the list updates.
   - **Download** (the game template): downloads the template, with Claude's rules (`CLAUDE.md`), its skills and the build plan templates, from the official GitHub page into `%LOCALAPPDATA%\Roblox Game Maker\template`. You never need to open that folder.
   - **Check for updates** (the **Roblox Game Maker** line): one check for both the game template and the app. The window also does this once a day when it opens, and only says something when there is an update. It lists what's new and asks once. A newer template is updated straight away (games you already made don't change). A newer app is downloaded from the official Releases page and checked against the release's `SHA256SUMS.txt`, then the window closes and the installer opens: press **Update**. It replaces the old version and opens it, and the shortcuts open the new one from then on. If the download doesn't work, the Releases page opens instead with the steps to do it by hand.
   - **Sign in** (Claude): read the safety tips it shows, then your browser opens Claude's sign-in page. Choose your Claude account with the paid plan. The window never sees your password or sign-in codes. It only asks Claude Code whether you're signed in, which account and which plan.
   - **Show me how** (Studio link, the MCP server): the steps for turning on the setting inside Studio (also in step 4 below).
   - **Test connection** (Studio link, the MCP server): with Studio open, starts Studio's MCP server the same way Claude does and asks it which Studio windows are connected. It tells you whether Claude can reach Studio, and whether a place is open in it yet.
5. When the top items are green, page 1 says **All set**. Optional items (the picture add-ons Pillow and NumPy, GitHub backup) can be left for later.
6. Have a look at the **Staying safe** page: signing in, API keys, Remote Control and the "Do you want to proceed?" question.

If a step in the window doesn't work, do that step by hand below, then press **Check again**. To ask someone for help, press **Copy details** on page 1 and paste the result into your message: it lists what the window found, without your email address or Windows user name.

### Doing it by hand
The window runs these same steps. You only need this part if one of them didn't work in the window.

#### How to use PowerShell
PowerShell is a window where you type commands instead of clicking. You only need it for a few copy-and-paste steps.
- **Open it:** press the **Start** button (or the Windows key), type **PowerShell**, and click **Windows PowerShell**. A dark window opens with a line like `PS C:\Users\YourName>`. That line is the *prompt*: whatever you type appears after it.
- **Paste a command:** copy the command from this page, click inside the PowerShell window, then press **Ctrl+V** (or right-click) and press **Enter**.
- **Open it in a specific folder:** in File Explorer, open the folder, click the address bar at the top (where the folder path is), type `powershell` and press **Enter**. Or, on Windows 11, right-click an empty space in the folder and choose **Open in Terminal**.
- **"Close and reopen PowerShell"** means close the window with the **X** and open a new one as above. Newly installed programs only work in windows opened *after* the install.

### 1. Roblox Studio
1. No Roblox account yet? Make one at https://www.roblox.com/account/signupredir.
2. Go to https://create.roblox.com/docs/studio/setup, follow "Install Studio", and sign in with your Roblox account.
3. Leave it installed; you'll use it for every game.

### 2. Git (saves the history of your game; install it before Claude Code)
Claude Code on Windows works best with Git already installed, so do this step first.
1. Go to https://git-scm.com/downloads/win, download the installer and run it. Click **Next** on every page (the default options are fine), then **Install**, then **Finish**.
   Or, quicker: open PowerShell, paste this and press Enter (say **Yes** if Windows asks for permission):
   ```
   winget install --id Git.Git -e
   ```
   (winget is Windows' built-in app installer: https://learn.microsoft.com/en-us/windows/package-manager/winget/. If PowerShell says `winget` is not recognised, use the download page instead.)
2. Close and reopen PowerShell, type `git --version` and press Enter. If it shows something like `git version 2.x`, it worked.

### 3. Claude Code
Claude Code is the version of Claude that can work with files and programs on your PC. It needs a paid Claude plan: **Pro**, **Max**, **Ultra**, **Team** or **Enterprise** (https://claude.com/pricing; the free plan can't use it). Full install guide: https://code.claude.com/docs/en/setup
1. Open PowerShell.
2. Paste this and press Enter. It shows nothing while it downloads, so wait until the prompt (`PS C:\...>`) comes back:
   ```
   irm https://claude.ai/install.ps1 | iex
   ```
3. Close and reopen PowerShell. Type `claude --version` and press Enter. If it shows a version number, it worked.
4. **Start Claude and sign in:** type `claude` and press Enter. Claude opens *inside* the PowerShell window. The first time, it walks you through a few screens. Use the **arrow keys** to choose and **Enter** to confirm:
   - Pick any colour theme.
   - Choose to log in with your **Claude account (subscription)**. Your web browser opens: sign in to Claude and click **Authorize**, then go back to the PowerShell window and press **Enter** to carry on.
   - If it asks whether you trust the files in this folder, choose **Yes**.
5. When you see a box where you can type a message, Claude is ready. Type `/exit` and press Enter to close it for now (you stay signed in).
   (If the install command doesn't work, follow the current instructions at https://code.claude.com/docs/en/setup.)

Useful to know: you **start** Claude by typing `claude` in PowerShell, and **close** it by typing `/exit` (or by closing the window). Commands that start with `/` are for Claude itself; everything else you type is a message to Claude.

### 4. Turn on Studio's MCP server (lets Claude control Studio)
"MCP" is the link that lets Claude click, build and test inside Roblox Studio. Roblox's guide: https://create.roblox.com/docs/studio/mcp
1. Open Roblox Studio and open any place (e.g. **File > New > Baseplate**, or click **Baseplate** on Studio's start page).
2. Open the **Assistant** window: click the **Assistant** button in Studio's toolbar (near the top right), or find **Assistant** in the **Window** / **View** menu.
3. In the Assistant window, click the **...** (three dots) button (top right), then click **Settings** (in some Studio versions it's called **Manage MCP Servers**). This opens the **Assistant Settings** window.
4. Click **MCP Servers** on the left (skip this if it's already showing).
5. Turn on **Enable Studio as MCP server**, then close the Assistant Settings window. Skip the **Quick connect** dropdown (don't paste its Claude Code command anywhere): the template's `.mcp.json` file already connects Claude Code to Studio.
6. Check it worked: in a PowerShell window, paste this and press Enter. It should say **True**:
   ```
   Test-Path "$env:LOCALAPPDATA\Roblox\mcp.bat"
   ```
Roblox sometimes moves menus. If yours look different, follow the current steps in Roblox's guide (link above). You only do this once: after this, the template's `.mcp.json` file connects Claude to Studio by itself every time you start Claude in a game folder. Once your game has been saved to Roblox, Claude opens it in Studio itself if Studio isn't open.

### 5. Download this template
Roblox Game Maker does this with its **Download** button. By hand, after installing Git, paste this into PowerShell:
```
git clone https://github.com/maizeismediocre/Roblox-Game-Generator.git "$env:LOCALAPPDATA\Roblox Game Maker\template"
```
Only use a copy from this link. The template's settings let Claude use Studio without asking first, so a changed copy from somewhere else (a video, a Discord link, a "fixed" version) could run things on your PC that you never agreed to. A copy made with git can be checked and updated by the window. A ZIP download (green **Code** button, **Download ZIP**, then **Extract All...**) also works, but the window can't check where it came from or update it. To use a ZIP copy, open the extracted folder (the one with `README.md`, `SETUP.md` and `CLAUDE.md` in it) in PowerShell and run `powershell -NoProfile -ExecutionPolicy Bypass -STA -File app\RobloxGameMaker.ps1`: the window then uses that folder as the template.

This folder is the **template folder** and stays as your master copy. Each new game is made as a copy of it in a separate folder, so you can reuse the template for as many games as you like.

### 6. Python (Claude uses it every time it saves your game)
Claude's save tools and picture tools are small Python programs, so Python must be installed. It has to be version 3.14 or newer: Roblox Studio packs its files in a way that older versions can't read.
1. Open PowerShell, paste this and press Enter (say **Yes** if Windows asks for permission):
   ```
   winget install --id Python.Python.3.14 -e
   ```
   Or go to https://www.python.org/downloads/windows/, download the newest installer and run it. Tick **Add python.exe to PATH** on its first page.
2. Close and reopen PowerShell, type `py --version` and press Enter. It should show `Python 3.14` or a higher number.

Already have an older Python? Install 3.14 as well; the old one can stay. `py` uses the newest one by itself.

### 7. Optional extras
- **Pillow + NumPy** (Python add-ons for making icons and store-page images later on; Claude asks before using them). Add-ons are installed per Python version, so install them after Python 3.14. Pillow: https://pypi.org/project/pillow/, NumPy: https://pypi.org/project/numpy/. In PowerShell:
  ```
  py -m pip install pillow numpy
  ```
- **GitHub backup** (keeps a copy of your game online, private). Recommended if you want an online backup of your work: without it, your game folder (the build plan, the backup copy of the game and Claude's notes on unfinished work) is only on this PC. The game itself is still saved to your Roblox account either way. Make a free account at https://github.com/signup, install the GitHub CLI from https://cli.github.com/, or in PowerShell:
  ```
  winget install --id GitHub.cli -e
  gh auth login
  ```
  Then pick GitHub.com, HTTPS, and "Login with a web browser". If this is set up, Claude offers to make a private GitHub repo for each new game. Keep it private: it holds a full copy of your game, including the server scripts and the admin list, and exploiters can use those to look for ways to cheat.

---

## Part 2 — Start a new game (every time you want a new game)

1. Open **Roblox Studio** with a new place: **File > New > Baseplate**. Leave it open. (Always open Studio *before* starting Claude, so Claude can connect to it.)
2. Double-click the **Roblox Game Maker** shortcut on your desktop. Page 1 checks your PC again; if anything turned red since last time, sort it out first.
3. Go to page 2, **Start a new game**, and choose:
   - **Genre:** pick one from the list, press **Pick a random one** (press it again to reroll), or choose **My own idea** and type it (any genre or mix works, e.g. "cosy fishing + farming"). The template has a short profile for each genre on the list (what its main loop is and what it must have), and Claude builds the plan from it: a racing game gets real races and controls checks where you try the handling, a hide and seek game gets computer players so it can be played alone, and an obby gets stages and checkpoints with rewards in place of a shop.
   - **Folder:** where your games go (e.g. Documents\Roblox Games). Each game gets its own folder inside it, named after the game. The template stays untouched, so you can reuse it for the next game.
   - **GitHub backup:** only available if you set up the GitHub extra on page 1.
   - **Remote Control:** see below. You can change it later on the **My games** page.
   - **Desktop shortcut:** optional and off to start with. It's handy if you'd rather start from your desktop without opening this window first. The **My games** page does the same job (see step 7).
4. Press **Start making my game**. A Claude window opens in the template folder. The first time, Claude may ask:
   - **Do you trust the files in this folder?** Choose **Yes** (only for a template the window downloaded, or one from the link in Part 1, step 5).
   - **Allow the Roblox_Studio MCP server?** Choose **Yes**. Don't pick "use this and all future MCP servers": that would also allow any server added to the folder later without asking you.

   Claude already has your choices from the window, so it doesn't ask them again.
   (By hand, without the window: open the template folder in PowerShell, type `claude`, press Enter, then type `read SETUP.md` and press Enter. Claude then asks the questions from step 3 itself.)
5. Answer Claude's questions. They appear as a list of choices: use the **arrow keys** and **Enter** to pick one, or choose **Other** / just type to write your own answer.

   Claude will also sometimes ask **"Do you want to proceed?"** before running a command or changing a file. The template already approves its own everyday commands (saving, git, its picture and save tools), so this mostly comes up for something new. Pick **Yes**, or **Yes, and don't ask again** for that kind of command, so it asks less often. Pick plain **Yes** (or **No**, then ask Claude what it's for) when the command installs something, deletes files outside the game folder, or is one you don't recognise. "Don't ask again" stays on for that whole kind of command in future sessions too.
   - **Game idea:** Claude shows a short pitch card. Say yes, ask for a new idea, change the genre, or type what you'd like changed. Then it asks about the game's name.
   - **Shortcut** (only if you ticked it in the window, or asked here without the window): a **<Game> - Keep Building** shortcut on your Windows desktop. It opens Claude in the game folder and carries on with the next task (it types "read instructions.md and continue" for you). Want to ask Claude something or request a change instead? Press **Esc** once it starts and type your message.
   - **Remote Control** (chosen in the window, or asked here without it): turns on Remote Control when Claude builds the game (the same as typing `/rc` in Claude). It lets you watch and control your Claude session from the Claude app on your phone, or from https://claude.ai/code on another computer. This is useful because building takes hours, and Claude often stops to ask a question or "Do you want to proceed?". With Remote Control you can answer from your phone instead of the build sitting and waiting until you're back at your PC. To use it, sign in to the Claude app with the same account and open the session named after your game. To get a phone notification when Claude needs an answer, type `/config` in Claude and turn on **Push when actions required**. Your PC must stay on with the Claude window open, because the work still happens there. Anyone signed in to your Claude account can control the session, so for extra safety turn on **Require trusted devices** in your Claude account settings. On a Team or Enterprise plan, an owner of the plan has to allow Remote Control first. Said no? You can still turn it on for one session by typing `/rc` in Claude.
6. When setup says it's done, close that Claude window (it's still in the template folder, not your game's folder).
7. Open **Roblox Game Maker** (the desktop shortcut), go to the **My games** page and press **Keep building** for your game. Claude starts **Build Phase 1**. (If you made a **<Game> - Keep Building** shortcut, double-clicking it does the same.)
   Without the window? Open your new **game folder** (the one inside the folder you chose in step 3, not the template) in PowerShell (see "How to use PowerShell" in Part 1), type `claude`, press Enter, then type `read instructions.md and continue` and press Enter.

### The first session
- Near the start, Claude stops **once** for about two minutes for the first **Save to Roblox**, which creates the game on your Roblox account. It opens Studio's save window with the name filled in, then gives you one numbered checklist:
  1. In the save window: check the owner (**Creator**), choose the **Team Create** and **Data Sharing** switches (Claude says what each does; the choice is yours), and click **Create**.
  2. **Game Settings** (in the **File** menu, or the **Game Settings** button on the **Home** tab) > **Security**: turn on **Enable Studio Access to API Services** and click **Save**. Studio tests need it to save player data.
  3. **Assistant** window > **...** (top right) > **Settings** > **MCP Permissions**: set your game to **full access**. It lets Claude's Studio tools use Roblox's online services for your game (saving in the background, downloading the backup, uploading pictures). Without it Claude has to save with your mouse, and some skills may not work. It is set per game, so a second game needs it again. Only you can switch it on.

  Type `done` when all three are finished. Claude then checks each one and tells you if one needs doing again.- After that Claude works on its own: it builds, tests, saves and moves on. You can watch, but don't click around in Studio while it's working, because it uses Studio too.
- **The fun check:** as soon as the main loop of the game can be played from start to finish (usually after the second or third build phase), Claude stops and asks you to play for about 10 minutes and say whether it's fun. This is the cheapest moment to change the idea, so be honest. Claude waits for your answer before building anything else.
- **Saving:** after every finished item Claude saves the game in the background (Save to Roblox, then it downloads that save as the backup file). This needs the **full access** permission above, and you can keep using your PC.
- **Hands off when Claude clicks:** for the very first save, and whenever a background save fails, Claude saves the old way instead: it moves your **real mouse and keyboard**, brings Studio to the front, and clicks through the menus. You can't use your PC while it does this: if you move the mouse, type, or switch windows, its clicks can land in the wrong place, and the save fails or something else gets clicked. Claude does the same for 2-player tests and model pictures. If you see Studio come to the front and the mouse move by itself, leave the PC alone until it stops. If a save goes wrong because you used the PC, tell Claude and it will save again.
- Claude sometimes takes pictures of the **whole screen** to check Studio: when it clicks through menus (the first save, or a save that couldn't run in the background), during 2-player tests, when it takes pictures of models or the store page, and when Studio won't open. The picture shows everything on your screen, not just Studio, and it is sent to Claude, so keep private things (emails, passwords, bank pages, chats) closed or minimised while it works.
- **Model:** on paid plans Claude Code uses Opus unless someone changed it, and Anthropic recommends Opus for coding and other complex, multi-step work. To check, type `/model` and press Enter; if it shows another model, pick Opus.
- **Effort level:** each time Claude stops, it says which effort level suits the next task. To change it, type `/effort high` (or `/effort medium`) and press Enter before you tell it to continue. Higher effort gives better 3D models and art but uses more of your Claude plan.
- **Notifications:** when Claude has been waiting for you for about a minute, or is asking before it runs something, Windows shows a notification naming the game (and the check, if it's your turn for a HUMAN CHECK). So you can do other things while it builds. Turn them off in Windows' **Settings > System > Notifications** (they come from **Windows PowerShell**) if you don't want them.
- **To stop Claude** in the middle of something, press **Esc**. Type a message to tell it what to do next.

### Every session after that
1. Open **Roblox Game Maker** and press **Keep building** for your game on the **My games** page (it opens on that page once you have a game). The page also shows each game's icon from Roblox (after its first save), a bar showing how much of its checklist is done, what's next, and **Waiting for you** when the next item is a check only you can do, such as the fun check. A game's **Keep Building** shortcut, if you made one, does the same. If Studio isn't open, Claude opens your game in it by itself from the cloud save (the `open-studio` skill), checks the right place opened, and carries on. You can still open it yourself first if you like: press **Open in Studio** for the game on **My games** (once it has been saved to Roblox), or use Studio's start page (**Recent** or **My Games**) or **File > Open from Roblox**.
2. That's it: Claude starts on its own (or open the game folder in PowerShell, type `claude`, then `read instructions.md and continue`).
3. When Claude finishes a task file or a topic, it stops and says "Good time to /clear now". Type `/clear` and press Enter. This wipes Claude's short-term memory of the conversation so the next task starts fresh (your game and its progress are saved, so nothing is lost). Then type `continue` and press Enter.
   - You only need the one word because of a hook in the template (`.claude/settings.json`): straight after `/clear`, it tells Claude to read `instructions.md`, check for unfinished work and start the next task. It does the same when Claude squeezes a long conversation down by itself.
   - Claude can't start on its own after `/clear`: it always waits for you to type something. Anything short works (`continue`, `go`, `carry on`).
   - Or close the window and press **Keep building** again.

### Usage limits
Claude plans have usage limits. Type `/usage` to see yours. If Claude says you've hit your limit, it tells you when it resets. Leave Studio and Claude open and, after the reset, type `continue`. If you closed everything, press **Keep building** in Roblox Game Maker (Claude opens Studio with the game itself): Claude saves its place in git as it goes and picks up where it left off.

### Handy Claude commands
Type these in the Claude window and press Enter. The **Claude commands** button on Roblox Game Maker's **My games** page opens this list.
| Command or key | What it does |
|----------------|--------------|
| `continue` | Carries on with the next task (after `/clear`, a usage limit or a check Claude asked you to do) |
| **Esc** | Stops Claude in the middle of something. Then type what it should do instead |
| `/clear` | Starts a fresh conversation when Claude says "Good time to /clear now" |
| `/effort high` or `/effort medium` | Sets how hard Claude thinks (see **Effort level** above) |
| `/model` | Shows which model Claude uses, and lets you switch it back to Opus |
| `/usage` | Shows your plan's usage limits |
| `/rc` | Turns on Remote Control for this session, so you can answer from your phone |
| `/mcp` | Reconnects the Studio tools if you opened Studio after Claude |
| `/login` | Signs in to Claude again |
| `/exit` | Closes Claude |

---

## If something goes wrong
| Problem | Fix |
|---------|-----|
| `claude` is "not recognized" | Close and reopen PowerShell after installing. If it still fails, reinstall Claude Code (Part 1, step 3), or see https://code.claude.com/docs/en/troubleshoot-install. |
| `git` is "not recognized" | Close and reopen PowerShell after installing Git. If it still fails, run the Git installer again (Part 1, step 2). |
| `py` is "not recognized", or Claude says Python is missing or too old | Install Python 3.14 (Part 1, step 6), then close and reopen PowerShell and start Claude again. |
| Claude says it can't log in, or your plan doesn't include Claude Code | Claude Code needs a paid plan (Pro, Max, Ultra, Team or Enterprise). Type `/login` in Claude to sign in again. |
| Claude says it can't open Studio, or Studio is waiting for a sign-in | Sign in to Roblox Studio (it remembers you after that), then type `continue`. If Studio shows an auto-recovery message, Claude asks you before opening the recovered file, because it may have unsaved work that isn't in the cloud save. |
| Claude saves with your mouse again, or says a permission is "not granted" / "Scope not authorized", or MCP Permissions shows **Custom** instead of **Full access** | Open Studio with your game (permissions are saved per game, so check with the right game open), then Assistant > **...** > **Settings** > **MCP Permissions** and pick **Full access** again. **Custom** only means a single permission was switched on or off after a level was picked (for example when you approved a permission Claude asked for), so pick Full access again to be sure everything is on. Permissions only work in a game saved to Roblox, not in a local `.rbxl` file. Then type `continue`: Claude uses the background save again from the next save. |
| Claude says the Studio tools aren't connected | Studio must be open with a place, and its MCP server on (Part 1, step 4). If you opened Studio *after* Claude, type `/mcp` in Claude, pick **Roblox_Studio** and choose **Reconnect** (or type `/exit` and start Claude again). In Studio, **Assistant > ... > Settings > MCP Servers** shows a green light and "1 client connected" when Claude is connected. |
| `mcp.bat` doesn't exist (the check says **False**) | Studio's MCP server isn't turned on yet (Part 1, step 4). |
| **Test connection** in Roblox Game Maker says no Studio window is connected | Open Roblox Studio with a place (File > New > Baseplate), wait about 30 seconds and test again. Still none? Check **Enable Studio as MCP server** is still on (Assistant > **...** > **Settings** > **MCP Servers**). |
| PowerShell opened in the wrong folder | Close it and open the right folder in File Explorer first, then type `powershell` in its address bar. Setup must start in the template folder; game sessions must start in the game folder. |
| Player data doesn't save in tests | The game must be saved to Roblox once, and **Enable Studio Access to API Services** must be on (Game Settings > Security). |
| Claude stopped halfway | Start it again with **Keep building** in Roblox Game Maker (or the game's shortcut). It reads the last "HANDOFF" note in git and carries on. |
| Setup was interrupted | Delete the half-made game folder, then press **Start making my game** in Roblox Game Maker again (or run `read SETUP.md` in the template). |
| Windows warns you when you open Roblox Game Maker | Windows does this for programs downloaded from the internet that aren't signed with a paid-for certificate. If you downloaded it from the official Releases page, click **More info** > **Run anyway**. Your antivirus may also ask about it the first time. The desktop shortcut the window makes doesn't warn again. |
| Roblox Game Maker still shows something as missing after installing it | Press **Check again**. If it is still missing, close the window and open it again from the shortcut, or restart the PC: a few installers only finish after that. |
| Roblox Game Maker says the template comes from somewhere else, or was downloaded as a ZIP | Press **Download official copy**. It downloads the template from the official page with git, so the window can check and update it. |
| Roblox Game Maker shows a warning under **Sign-in safety** | An API key, or a setting that sends Claude's traffic to another server, is set on this PC. Unless you or your work set it up on purpose, press **Remove** (or **How to remove**), then start Claude again. |
| A game is missing from **My games** | The page finds games in the folders you used on page 2 and in Documents\Roblox Games. For a game somewhere else, or one you removed from the list, press **Add a game folder...** and pick its folder (the one with `instructions.md` in it). |
| You want to move a game to another folder or drive | Close Roblox Studio and any Claude window for the game, then press **More** > **Move folder...** for it on the **My games** page. It moves the whole folder (with its git history), updates the folder path written in the game's files, its desktop shortcut and the list, and saves that change in the game's git history. Moving it yourself in File Explorer leaves the old path in the game's files. The next time Claude starts there, it asks whether you trust the folder again: choose **Yes**. |
| A game on **My games** shows the block icon | It hasn't been saved to Roblox yet, it has no icon yet, or Roblox is still checking the picture. Press **Refresh** to fetch the icons again. |
| You want to uninstall Roblox Game Maker | Close it first, then go to **Settings > Apps > Installed apps**, find **Roblox Game Maker**, click **...** and choose **Uninstall**. It removes the app, its desktop and Start menu shortcuts and the game template it downloaded. Your games stay in their folders, and the list of them is kept in `%LOCALAPPDATA%\Roblox Game Maker\settings.json`, so if you install it again they show up on **My games**. To remove that list too, delete the `Roblox Game Maker` folder in `%LOCALAPPDATA%` after uninstalling. |
| You want a copy of a game without GitHub | Press **More** > **Back up to ZIP...** for it on the **My games** page and choose where to save it (a USB stick or cloud drive is best). The ZIP holds the whole game folder, with its history and the Studio backup file. To use it later, unzip it and press **Add a game folder...**. Don't share it: it holds the game's server scripts. |
| You want a desktop shortcut for a game | Press **More** > **Make desktop shortcut** for it on the **My games** page. Or open the game folder in PowerShell and run `powershell -ExecutionPolicy Bypass -File tools\make-shortcuts.ps1 -ProjectDir "<game folder>" -Name "<Game Name>"`, replacing `<game folder>` with the folder's full path (copy it from File Explorer's address bar) and `<Game Name>` with your game's name. Add `-NoRemoteControl` at the end if you don't want Remote Control. Or just ask Claude to remake it. |

---

## What's inside
| Path | What it is |
|------|------------|
| `app/` | Roblox Game Maker, the setup window: `RobloxGameMaker.ps1` is the app (checks the PC, installs what's missing after asking, downloads and updates the template, helps with signing in, starts Claude on `SETUP.md` with your choices). `Launcher.cs` is the small exe that runs it, `build.ps1` builds the exe into `build/`, and `RELEASE_NOTES.md` goes on each release. Not copied into game folders |
| `.github/workflows/release.yml` | Builds `RobloxGameMaker.exe` and publishes it on the Releases page when a version tag (e.g. `v1.0.0`) is pushed |
| `SETUP.md` | The first-run setup Claude follows (deleted from the game copy when done) |
| `setup/` | Genre list, the genre guide (`genre_guide.md`: one profile per genre, with `check_genres.py` to check the two files agree), the task-file and instructions templates, the placeholder filler |
| `CLAUDE.md` | The rules Claude follows in every session |
| `.mcp.json` | Connects Claude to Roblox Studio's MCP server automatically |
| `.claude/settings.json` | Auto-approves the Studio MCP server and its tools (except inserting Creator Store models, which asks you first), plus the template's own everyday commands: git status/log/diff/add/commit/push, the Python tools in `tools/`, the script that clicks, types and takes screenshots for saves and tests (it refuses to click or type in anything except Roblox Studio), and the script that opens your game in Studio (it only starts Studio, never clicks or types). Blocks force-pushes. Has a hook that reminds Claude where it was after `/clear` (and after it compacts a long conversation), so typing `continue` is enough |
| `.claude/skills/` | Step-by-step skills: save-game, model-qa, new-character, seasonal-event, model-photos, log-phase, handoff, health-check, start-2p-test, open-studio, screen-capture, player-text, add-asset |
| `studio_tools/` | Studio tool modules (ModelKit: blocky model builder + quality checkers; SceneryScan) installed into the game in Build Phase 1 |
| `tools/` | Picture tools (model cut-outs, store-page image editing, a font), `export_scripts.py` (copies the game's scripts into `src/` as text), `download_backup.py` (makes the backup file without clicks), `cloud_save_time.py` (checks a save reached Roblox) and `make-shortcuts.ps1` |
| `devnotes/` | Claude's progress log: `Progress.md` (what is open now, including anything waiting for you) and `ProgressArchive.md` (finished work) |
| `src/` | Made in your game folder at the first save: a text copy of every script in the game, refreshed on each save, so the git history shows what changed in the code. The game doesn't read it |
| `CREDITS.md` | Credits for outside assets whose licence asks for one (also shown in the game's Settings > Credits) |
| `store_page/` | Where the store description, thumbnails and icons go. **More** > **Store page** on **My games** opens it |
| `TEMPLATE_MASTER.txt` | Marks this folder as the master copy (setup copies instead of changing it) |

## How the work is organised
- Numbered task files (`01_build.md` ... `09_weekly_rotation.md`), each a checklist: build, economy, art, polish, live-ops foundations, quality QA, store page, launch, weekly rotation. Claude does the first unticked item, tests it itself, logs it in `devnotes/Progress.md`, saves the place (Save to Roblox + a backup `.rbxl` file + the script copies in `src/`), commits, and moves on. It stops at the end of each task file or when the topic changes, so you can `/clear` and continue fresh.
- `01_build.md` starts with a genre checklist: the things the game must have to count as its genre, each with a test Claude runs. It is checked again in the quality QA, so a racing game stays a racing game and doesn't turn into a shop with upgrades.
- A few items are marked "(HUMAN CHECK)". Claude can test rules and numbers, but it can't tell whether a game is fun, so at these it stops and waits for you however long that takes:
  1. The fun check, early in `01_build.md`: you play the main loop for about 10 minutes. Games that depend on how the controls feel also have feel checks here: you try the controls for a few minutes and Claude tunes them to your answers.
  2. The sign-off at the end of `06_quality_qa.md`: you play the finished game before the store pictures are taken.
  3. Publishing, in `08_launch.md`: Claude writes a click-by-click launch checklist and you publish the game yourself (File > Publish to Roblox). Claude never publishes it.
  4. The first-week review, in `08_launch.md`: you read a few numbers from the Creator Dashboard to Claude (it tells you where they are), and it proposes fixes.
- The weekly rotation and seasonal events (`09_weekly_rotation.md`) are built after launch, and only if you choose to in the first-week review. They give returning players something new each week, so they are worth building once players are coming back.
- Unfinished work is handed over in a "HANDOFF" note in the git commit, so the next session picks it up.
