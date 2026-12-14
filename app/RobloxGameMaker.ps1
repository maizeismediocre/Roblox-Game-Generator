# Roblox Game Maker: the setup window for the Roblox game template.
# This is the whole app. RobloxGameMaker.exe (from the GitHub Releases page) is a small launcher
# (app/Launcher.cs) that runs this script inside itself; app/build.ps1 builds it, and the GitHub Actions
# workflow .github/workflows/release.yml builds it from this repo for every release.
# Once the template is downloaded, the exe runs the copy of this script inside the template, so updating the
# template updates the app as well. Before that it runs the copy built into it.
# One Check for updates (page 1, on the Roblox Game Maker line; also once a day when the window opens) looks at
# both: it updates the template with git, and if the Releases page has a newer exe it opens that page. Running
# the downloaded exe updates the installed copy (Invoke-Installer). See Update-All.
# The exe started from anywhere other than %LOCALAPPDATA%\Roblox Game Maker (usually Downloads) is only the
# installer: it installs, updates or reinstalls the copy there and closes, and never just opens that copy
# (Invoke-Installer). Installing also adds a Start menu shortcut and an entry in Settings > Apps (Register-App),
# whose Uninstall runs the installed exe with --uninstall (Invoke-Uninstall). Uninstalling keeps the games and
# the My games list.
#
#   Page 1 checks this PC: Git, the game template, Claude Code and its sign-in, Python, Roblox Studio and its
#          MCP server, and the optional extras. Anything missing gets a button. Every install asks first and runs
#          in its own window, so you can see what it does.
#   Page 2 starts Claude in the template with your choices for SETUP.md (genre, folder, GitHub, shortcut).
#   My games (the third page) lists the games made from the template: Keep building, what's next, and whether a game is
#          waiting for you (a HUMAN CHECK). Claude commands opens the README's list of them. Its list is kept in %LOCALAPPDATA%\Roblox Game Maker\settings.json.
#          A game this window didn't see being made is asked about once before Claude, a shortcut or git runs in
#          its folder (Confirm-GameTrusted), since a folder from someone else can run programs.
#   Staying safe (the fourth page) covers signing in, keys and Remote Control.
#   The Text size and Theme boxes (bottom right) pick Normal or Large text and Match Windows, Light or Dark (see "light and dark mode").
#
# The template (CLAUDE.md, the skills, SETUP.md and the build plan templates) is downloaded with git from the
# official GitHub page into %LOCALAPPDATA%\Roblox Game Maker\template, and can be updated from page 1.
# Run from inside a template folder, this file uses that folder instead.
#
# It never asks for, reads or stores a password, sign-in code, login token or API key. Signing in happens in
# Claude's own sign-in (claude auth login) and your web browser; this window only reads
# "claude auth status" to show whether you are signed in.
#
# Run it without the exe (from the template folder):
#   powershell -NoProfile -ExecutionPolicy Bypass -STA -File app\RobloxGameMaker.ps1
#   ... -SelfTest              runs the checks and prints them, no window
#   ... -WriteIcon <file.ico>  writes the app's icon (app/build.ps1 uses it)
param([switch]$SelfTest, [string]$WriteIcon)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace RGT -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
[DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);
'@

$AppName    = 'Roblox Game Maker'
$RepoUrl   = 'https://github.com/maizeismediocre/Roblox-Game-Generator'
$CloneUrl   = 'https://github.com/maizeismediocre/Roblox-Game-Generator.git'
$RepoMatch  = '(?i)^(https://github\.com/|git@github\.com:)maizeismediocre/Roblox-Game-Generator(\.git)?/?$'
$InstallDir = Join-Path $env:LOCALAPPDATA 'Roblox Game Maker\template'
$AppHome    = Split-Path -Parent $InstallDir                 # %LOCALAPPDATA%\Roblox Game Maker
$InstalledExe = Join-Path $AppHome 'Roblox Game Maker.exe'
$DesktopLnk   = Join-Path ([Environment]::GetFolderPath('Desktop')) "$AppName.lnk"
$StartMenuLnk = Join-Path ([Environment]::GetFolderPath('Programs')) "$AppName.lnk"
# the entry in Settings > Apps (per user, so no administrator is needed)
$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RobloxGameMaker'
# set by the exe launcher; empty when this script is run with powershell -File
$AppExe     = ''
$fromLauncher = Get-Variable -Name RgtExePath -ValueOnly -ErrorAction SilentlyContinue
if ($fromLauncher) { $AppExe = "$fromLauncher" }
$SelfScript = $PSCommandPath
$GoodPlans  = @('pro', 'max', 'team', 'enterprise')
# settings that make Claude Code use something other than your own Claude sign-in
$KeyVars    = @('ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN', 'CLAUDE_CODE_OAUTH_TOKEN')
$RouteVars  = @('ANTHROPIC_BASE_URL', 'CLAUDE_CODE_USE_BEDROCK', 'CLAUDE_CODE_USE_VERTEX', 'CLAUDE_CODE_USE_FOUNDRY')
$Links = @{
    Git     = 'https://git-scm.com/downloads/win'
    Claude  = 'https://code.claude.com/docs/en/setup'
    Pricing = 'https://claude.com/pricing'
    Python  = 'https://www.python.org/downloads/windows/'
    Studio  = 'https://create.roblox.com/docs/studio/setup'
    Mcp     = 'https://create.roblox.com/docs/studio/mcp'
    Gh      = 'https://cli.github.com/'
    Pillow  = 'https://pypi.org/project/pillow/'
    Commands = "$RepoUrl#handy-claude-commands"   # the README's list of Claude commands
}
$script:Form = $null
$script:Busy = $false
$script:Checking = $false
$script:IconRound = 0
$script:TextScale = 1.0
# where one-click updates download from, and where the checked installer waits until it runs
$script:ReleaseBase = "$RepoUrl/releases/download"
$script:UpdateDir = Join-Path $env:TEMP 'Roblox Game Maker update'
$script:Pages = @()
$script:NavButtons = @()
$script:PageIndex = 0
$script:DrawHooked = New-Object 'System.Collections.Generic.HashSet[object]'
$script:Results = @()
$script:Genres = @()
$script:Scale = 1.0
$script:McpTest = $null   # the last Test connection result

# ---------------------------------------------------------------- helpers

function Update-Path {
    # programs installed while this window is open are only on the saved PATH, not this window's copy of it
    $parts = @()
    foreach ($scope in 'Machine', 'User') {
        $v = [Environment]::GetEnvironmentVariable('Path', $scope)
        if ($v) { $parts += $v.Split(';') }
    }
    $parts += $env:Path.Split(';')
    $seen = @{}
    $keep = New-Object System.Collections.Generic.List[string]
    foreach ($p in $parts) {
        $t = $p.Trim()
        if ($t -and -not $seen.ContainsKey($t.ToLower())) { $seen[$t.ToLower()] = 1; $keep.Add($t) }
    }
    $env:Path = $keep -join ';'
}

function Find-Exe([string]$Name) {
    $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    if ($Name -eq 'claude') {
        $p = Join-Path $env:USERPROFILE '.local\bin\claude.exe'
        if (Test-Path -LiteralPath $p) { return $p }
    }
    $null
}

function Invoke-Quiet([string]$Exe, [string]$Arguments, [int]$TimeoutSec = 30) {
    # runs a program without a window and returns its exit code and output
    $path = Find-Exe $Exe
    if (-not $path) { return $null }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $path
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    $p = [System.Diagnostics.Process]::Start($psi)
    $out = $p.StandardOutput.ReadToEndAsync()
    $err = $p.StandardError.ReadToEndAsync()
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    while (-not $p.WaitForExit(100)) {
        if ($script:Form) { [System.Windows.Forms.Application]::DoEvents() }
        if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) {
            try { $p.Kill() } catch {}
            return [pscustomobject]@{ Code = -1; Out = ''; Err = 'It took too long and was stopped.' }
        }
    }
    $p.WaitForExit()
    [pscustomobject]@{ Code = $p.ExitCode; Out = $out.Result; Err = $err.Result }
}

function Test-TemplateDir([string]$Dir) {
    if (-not $Dir) { return $false }
    foreach ($f in 'SETUP.md', 'CLAUDE.md', '.claude\skills', 'setup\genres.txt') {
        if (-not (Test-Path -LiteralPath (Join-Path $Dir $f))) { return $false }
    }
    $true
}

function Find-Template {
    if ($SelfScript) {
        # run as app\RobloxGameMaker.ps1 inside a template folder: use that folder
        $d = Split-Path -Parent (Split-Path -Parent $SelfScript)
        if (Test-TemplateDir $d) { return $d.TrimEnd('\') }
    }
    if (Test-TemplateDir $InstallDir) { return $InstallDir }
    $null
}

function Find-Studio {
    # Studio's exe is in a version folder right inside Versions, so those are looked in first: searching every folder
    # under Versions was the slowest check on page 1. The full search is only for an unusual layout.
    $v = Join-Path $env:LOCALAPPDATA 'Roblox\Versions'
    $found = Get-ChildItem -LiteralPath $v -Directory -ErrorAction SilentlyContinue |
        ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'RobloxStudioBeta.exe') -ErrorAction SilentlyContinue } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($found) { return $found }
    Get-ChildItem -LiteralPath $v -Recurse -Filter RobloxStudioBeta.exe -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

function Test-Inside([string]$Path, [string]$Folder) {
    if (-not $Path -or -not $Folder) { return $false }
    $a = $Path.TrimEnd('\').ToLower()
    $b = $Folder.TrimEnd('\').ToLower()
    ($a -eq $b) -or $a.StartsWith($b + '\')
}

function Get-CleanText([string]$Text) {
    # a typed genre goes into the command that starts Claude, so only plain characters are kept
    $t = "$Text" -replace "[^A-Za-z0-9 +,.'/-]", ' '
    $t = ($t -replace '\s+', ' ').Trim()
    if ($t.Length -gt 80) { $t = $t.Substring(0, 80).Trim() }
    $t
}

function Get-SetupPrompt([string]$Genre, [string]$Source, [string]$Folder, [bool]$GitHub, [bool]$Shortcut, [bool]$Remote) {
    $yn = @{ $true = 'yes'; $false = 'no' }
    $parts = @("genre=$Genre", "genre-source=$Source")
    if ($Folder) { $parts += "folder=$Folder" }
    $parts += "github=$($yn[$GitHub])"
    $parts += "shortcut=$($yn[$Shortcut])"
    $parts += "remote=$($yn[$Remote])"
    'read SETUP.md and follow it. SETUP-WINDOW: ' + ($parts -join '; ')
}

function Read-Genres {
    $script:Genres = @()
    if (-not $script:Template) { return }
    $f = Join-Path $script:Template 'setup\genres.txt'
    if (-not (Test-Path -LiteralPath $f)) { return }
    $list = @()
    foreach ($line in [IO.File]::ReadAllLines($f)) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $bits = $t.Split('|', 2)
        $desc = ''
        if ($bits.Count -gt 1) { $desc = $bits[1].Trim() }
        $list += [pscustomobject]@{ Name = (Get-CleanText $bits[0]); Desc = $desc }
    }
    $script:Genres = $list
}

# ---------------------------------------------------------------- checks

function New-Row($Key, $Name, $State, $Detail, $Actions = @(), [switch]$Optional) {
    [pscustomobject]@{
        Key = $Key; Name = $Name; State = $State; Detail = $Detail
        Actions = @($Actions | Where-Object { $_ }); Optional = [bool]$Optional
    }
}
function Act($Text, $Kind, $Arg = $null) { @{ Text = $Text; Kind = $Kind; Arg = $Arg } }
function Get-WingetAct($What, $Id) {
    if (Find-Exe winget) { Act 'Install' 'winget' @{ What = $What; Id = $Id } } else { $null }
}

function Test-Git {
    $r = Invoke-Quiet git '--version'
    if ($r -and $r.Code -eq 0) { return New-Row git 'Git' ok "$($r.Out.Trim()). Keeps the history of your game." }
    New-Row git 'Git' bad 'Not installed. Git keeps the history of your game and downloads the template, and Claude Code needs it on Windows. Install it first.' @(
        (Get-WingetAct 'Git' 'Git.Git'), (Act 'Download page' url $Links.Git))
}

function Test-Template {
    $T = $script:Template
    $hasGit = [bool](Find-Exe git)
    $get = $null
    if ($hasGit) { $get = Act 'Download' 'template-get' }
    if (-not $T) {
        $d = "Not downloaded yet. It holds Claude's rules (CLAUDE.md), its skills and the build plan templates, and comes from the official page: $RepoUrl"
        if (-not $hasGit) { $d += '. Install Git first: the download uses it.' }
        return New-Row template 'Game template' bad $d @($get)
    }
    if (-not (Test-Path -LiteralPath (Join-Path $T '.git'))) {
        if ($hasGit) { $get = Act 'Download official copy' 'template-get' }
        return New-Row template 'Game template' warn "Using the copy in $T. It was downloaded as a ZIP, so this window can't check where it came from or update it. The official copy is safer: the template lets Claude run some commands without asking." @($get)
    }
    $r = Invoke-Quiet git "-C `"$T`" remote get-url origin"
    $u = ''
    if ($r -and $r.Code -eq 0) { $u = $r.Out.Trim() }
    if ($u -notmatch $RepoMatch) {
        if ($hasGit) { $get = Act 'Download official copy' 'template-get' }
        if (-not $u) { $u = 'an unknown place' }
        return New-Row template 'Game template' warn "The copy in $T comes from $u, not the official page ($RepoUrl). The template lets Claude run some commands without asking, so only use the official copy." @($get)
    }
    $v = Invoke-Quiet git "-C `"$T`" log -1 --format=%h,%cs"
    $ver = ''
    if ($v -and $v.Code -eq 0 -and $v.Out.Trim()) {
        $b = $v.Out.Trim().Split(',')
        $ver = " Version $($b[0])"
        if ($b.Count -gt 1) { $ver += " from $($b[1])" }
        $ver += '.'
    }
    $acts = @()
    if (-not $AppExe) { $acts = @((Act 'Check for updates' 'update-all')) }
    New-Row template 'Game template' ok "Official copy, with CLAUDE.md and the skills.$ver" $acts
}

function ConvertTo-AppVersion([string]$Text) {
    # "v1.2.0" or "1.2.0.0" -> [Version] 1.2.0.0; $null if it isn't a version
    $t = "$Text".Trim().TrimStart('v', 'V')
    if ($t -notmatch '^\d{1,5}(\.\d{1,5}){0,3}$') { return $null }
    $p = @($t.Split('.'))
    while ($p.Count -lt 4) { $p += '0' }
    [Version]($p -join '.')
}
function Get-ExeVersion([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return $null }
    try { ConvertTo-AppVersion ([Diagnostics.FileVersionInfo]::GetVersionInfo($Path).FileVersion) } catch { $null }
}
function Format-AppVersion($V) { '{0}.{1}.{2}' -f $V.Major, $V.Minor, $V.Build }

function Test-App {
    # only when started from the exe: run with powershell -File, there is no exe to update
    $v = Get-ExeVersion $InstalledExe
    if (-not $v) { $v = Get-ExeVersion $AppExe }
    $ver = ''
    if ($v) { $ver = "Version $(Format-AppVersion $v). " }
    New-Row app $AppName ok "${ver}This window. Check for updates looks for a newer version of this app and of the game template, and asks before updating. It also looks once a day." @((Act 'Check for updates' 'update-all'))
}

function Test-Claude {
    $r = Invoke-Quiet claude '--version'
    if ($r -and $r.Code -eq 0) {
        $ver = ($r.Out.Trim() -replace '\s*\(Claude Code\)', '')
        return New-Row claude 'Claude Code' ok "Version $ver. The part of Claude that builds the game."
    }
    $acts = @()
    $d = 'Not installed. It needs a paid Claude plan (Pro, Max, Ultra, Team or Enterprise).'
    if (Find-Exe git) { $acts += Act 'Install' 'claude-install' } else { $d += ' Install Git first.' }
    $acts += Act 'Install guide' url $Links.Claude
    New-Row claude 'Claude Code' bad $d $acts
}

function Test-SignIn {
    $name = 'Claude sign-in'
    if (-not (Find-Exe claude)) { return New-Row signin $name off 'Install Claude Code first.' }
    $r = Invoke-Quiet claude 'auth status --json' 45
    $s = $null
    if ($r -and $r.Out) { try { $s = $r.Out | ConvertFrom-Json } catch {} }
    if (-not $s) {
        return New-Row signin $name warn "Couldn't read the sign-in status. Press Check again. If it keeps happening, sign in again or update Claude Code." @((Act 'Sign in' 'claude-login'))
    }
    if (-not $s.loggedIn) {
        return New-Row signin $name bad 'Not signed in. Sign in with the Claude account that has your paid plan. Read the safety tips first if this is your first time.' @(
            (Act 'Sign in' 'claude-login'), (Act 'Safety tips' 'tips'))
    }
    $who = 'Signed in'
    if ($s.email) { $who = "Signed in as $($s.email)" }
    if ("$($s.authMethod)" -ne 'claude.ai') {
        return New-Row signin $name warn "$who, but Claude Code is using '$($s.authMethod)' instead of a Claude plan. That is an Anthropic Console (API) account or key, billed for each use. To use your plan, sign out and then sign in with your Claude account." @(
            (Act 'Sign out' 'claude-logout'), (Act 'Sign in' 'claude-login'))
    }
    $plan = "$($s.subscriptionType)".ToLower()
    if ($GoodPlans -notcontains $plan) {
        $what = "Claude Code didn't say which plan this account has"
        if ($plan) { $what = "the plan name '$plan' isn't one this window knows" }
        return New-Row signin $name warn "$who, but $what, so this window can't tell whether the plan includes Claude Code. Claude Code needs Pro, Max, Ultra, Team or Enterprise (not the free plan). If your plan is one of those, you can carry on." @(
            (Act 'See plans' url $Links.Pricing), (Act 'Sign out' 'claude-logout'))
    }
    $planName = $plan.Substring(0, 1).ToUpper() + $plan.Substring(1)
    New-Row signin $name ok "$who ($planName plan). Not your account? Sign out, then sign in with yours." @((Act 'Sign out' 'claude-logout'))
}

function Get-KeyFinds {
    $finds = @()
    foreach ($n in ($KeyVars + $RouteVars)) {
        foreach ($scope in 'User', 'Machine', 'Process') {
            $v = [Environment]::GetEnvironmentVariable($n, $scope)
            if ($v) {
                $shown = ''
                if ($RouteVars -contains $n) { $shown = $v }   # never show a key's value
                $finds += [pscustomobject]@{ Name = $n; Scope = $scope; Value = $shown }
                break
            }
        }
    }
    $dir = $env:CLAUDE_CONFIG_DIR
    if (-not $dir) { $dir = Join-Path $env:USERPROFILE '.claude' }
    $f = Join-Path $dir 'settings.json'
    if (Test-Path -LiteralPath $f) {
        try {
            $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json
            if ($j.apiKeyHelper) { $finds += [pscustomobject]@{ Name = 'apiKeyHelper'; Scope = 'Claude settings'; Value = '' } }
            if ($j.env) {
                foreach ($p in $j.env.PSObject.Properties) {
                    if (($KeyVars + $RouteVars) -contains $p.Name) {
                        $shown = ''
                        if ($RouteVars -contains $p.Name) { $shown = "$($p.Value)" }
                        $finds += [pscustomobject]@{ Name = $p.Name; Scope = 'Claude settings'; Value = $shown }
                    }
                }
            }
        } catch {}
    }
    $finds
}

function Test-KeySettings {
    $name = 'Sign-in safety'
    $finds = @(Get-KeyFinds)
    if (-not $finds) { return New-Row keys $name ok 'No API keys or other servers are set on this PC, so Claude only uses your own sign-in.' }
    $lines = @()
    $acts = @()
    $scopeText = @{ User = 'your Windows account settings'; Machine = 'the settings for every user of this PC'; Process = 'the window that opened this one'; 'Claude settings' = "Claude's settings file" }
    foreach ($x in $finds) {
        $l = "$($x.Name) (in $($scopeText[$x.Scope]))"
        if ($x.Value) { $l += " = $($x.Value)" }
        $lines += $l
    }
    $d = 'Found: ' + ($lines -join '; ') + '. '
    if ($finds | Where-Object { $KeyVars -contains $_.Name -or $_.Name -eq 'apiKeyHelper' }) {
        $d += 'A key set like this is used instead of your Claude sign-in, is billed for each use, and any program you run can read it. '
    }
    if ($finds | Where-Object { $RouteVars -contains $_.Name }) {
        $d += "A server setting sends your Claude conversations somewhere other than Anthropic's own servers. "
    }
    $d += 'Remove it unless you or your work set it up on purpose.'
    $user = @($finds | Where-Object { $_.Scope -eq 'User' } | ForEach-Object { $_.Name })
    if ($user) { $acts += Act 'Remove' 'env-remove' $user }
    if ($finds | Where-Object { $_.Scope -ne 'User' }) { $acts += Act 'How to remove' 'env-help' }
    New-Row keys $name warn $d $acts
}

function Test-Python {
    $r = Invoke-Quiet py '--version'
    $txt = ''
    if ($r) { $txt = "$($r.Out) $($r.Err)" }
    if ($r -and $r.Code -eq 0 -and $txt -match 'Python (\d+)\.(\d+)') {
        $maj = [int]$Matches[1]; $min = [int]$Matches[2]
        if ($maj -gt 3 -or ($maj -eq 3 -and $min -ge 14)) {
            return New-Row python 'Python' ok "Python $maj.$min. Runs Claude's save tools and picture tools."
        }
        return New-Row python 'Python' warn "Python $maj.$min found, but the save tools need 3.14 or newer (older versions can't read Studio's files). Install 3.14 as well; the old one can stay." @(
            (Get-WingetAct 'Python 3.14' 'Python.Python.3.14'), (Act 'Download page' url $Links.Python))
    }
    New-Row python 'Python' bad "Not installed. Claude's save tools and picture tools need Python 3.14 or newer." @(
        (Get-WingetAct 'Python 3.14' 'Python.Python.3.14'), (Act 'Download page' url $Links.Python))
}

function Test-Studio {
    if (Find-Studio) {
        return New-Row studio 'Roblox Studio' ok 'Installed. Sign in with your Roblox account the first time you open it.' @((Act 'Open Studio' 'open-studio'))
    }
    New-Row studio 'Roblox Studio' bad 'Not installed. Get it from Roblox, sign in with your Roblox account, then press Check again.' @((Act 'Download page' url $Links.Studio))
}

function Test-Mcp {
    $name = 'Studio link (MCP server)'
    if (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Roblox\mcp.bat')) {
        $test = Act 'Test connection' 'mcp-test'
        $last = $script:McpTest
        if (-not $last) {
            return New-Row mcp $name ok 'Turned on. This is the link that lets Claude build and test in Studio. Open Studio with a place, then press Test connection to check Claude can reach it.' @($test)
        }
        if ($last.State -eq 'ok') { return New-Row mcp $name ok "Turned on and connected: $($last.Short)" @($test) }
        return New-Row mcp $name warn "Turned on, but the last test found a problem: $($last.Short)" @($test, (Act 'Show me how' 'mcp-help'))
    }
    if (-not (Find-Studio)) { return New-Row mcp $name off 'Install Roblox Studio first.' }
    New-Row mcp $name bad 'Not turned on yet. It is the link that lets Claude build and test in Studio, and it is a setting inside Studio.' @(
        (Act 'Show me how' 'mcp-help'), (Act 'Open Studio' 'open-studio'))
}

function Test-McpConnection {
    # Starts Studio's MCP server the same way the template's .mcp.json does, asks it which Studio windows are
    # connected (list_roblox_studios), then closes it. Nothing is sent anywhere else: the server only talks to
    # Studio on this PC. Returns State (ok / none / fail), Short (one line for page 1) and Text (the full answer).
    $bat = Join-Path $env:LOCALAPPDATA 'Roblox\mcp.bat'
    $fail = { param($s, $t) [pscustomobject]@{ State = 'fail'; Short = $s; Text = $t } }
    if (-not (Test-Path -LiteralPath $bat)) { return & $fail 'mcp.bat is missing.' "Studio's MCP server isn't turned on yet." }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $env:WINDIR 'System32\cmd.exe'
    $psi.Arguments = "/d /c `"cd /d `"$(Split-Path -Parent $bat)`" && .\mcp.bat`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $null = $p.StandardError.ReadToEndAsync()
    $send = {
        param($o)
        $p.StandardInput.WriteLine(($o | ConvertTo-Json -Compress -Depth 10))
        $p.StandardInput.Flush()
    }
    $reply = {
        param([int]$Id, [int]$Sec)
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $Sec) {
            $t = $p.StandardOutput.ReadLineAsync()
            while (-not $t.Wait(150)) {
                if ($script:Form) { [System.Windows.Forms.Application]::DoEvents() }
                if ($sw.Elapsed.TotalSeconds -gt $Sec) { return $null }
            }
            if ($null -eq $t.Result) { return $null }   # the server stopped
            try { $m = $t.Result | ConvertFrom-Json } catch { continue }
            if ($m.id -eq $Id) { return $m }
        }
        $null
    }
    try {
        & $send @{ jsonrpc = '2.0'; id = 1; method = 'initialize'
            params = @{ protocolVersion = '2025-06-18'; capabilities = @{}; clientInfo = @{ name = 'roblox-game-maker'; version = '1.0' } } }
        $r1 = & $reply 1 30
        if (-not $r1 -or -not $r1.result) {
            return & $fail "the MCP server didn't answer." ("Studio's MCP server didn't start or didn't answer.`n`n" +
                'Open Roblox Studio, check Enable Studio as MCP server is still on (Assistant > ... > Settings > MCP Servers), then test again. If Studio was just updated, opening it once usually fixes this.')
        }
        & $send @{ jsonrpc = '2.0'; method = 'notifications/initialized' }
        & $send @{ jsonrpc = '2.0'; id = 2; method = 'tools/call'; params = @{ name = 'list_roblox_studios'; arguments = @{} } }
        $r2 = & $reply 2 30
        if (-not $r2 -or -not $r2.result -or $r2.result.isError) {
            $why = ''
            if ($r2 -and $r2.result) { $why = (@($r2.result.content) | ForEach-Object { $_.text }) -join ' ' }
            if ($r2 -and $r2.error) { $why = "$($r2.error.message)" }
            return & $fail "the server answered but couldn't list Studio's windows." "Studio's MCP server started, but couldn't list Studio's windows. $why"
        }
        $text = (@($r2.result.content) | ForEach-Object { $_.text }) -join ''
        $studios = @()
        try { $studios = @((ConvertFrom-Json $text).studios) } catch {}
        if ($studios.Count -eq 0) {
            return [pscustomobject]@{ State = 'none'; Short = 'no Studio window is connected.'
                Text = ("Studio's MCP server works, but no Studio window is connected to it.`n`n" +
                    'Open Roblox Studio with a place (for example File > New > Baseplate), wait about 30 seconds, then test again. ' +
                    "If it still finds none, check Enable Studio as MCP server is still on (Assistant > ... > Settings > MCP Servers).") }
        }
        # Studio's start page is listed too, with no name and the state "Place is not open"
        $places = @($studios | Where-Object { $_.name -and "$($_.mode)" -ne 'Unavailable' })
        if ($places.Count -eq 0) {
            return [pscustomobject]@{ State = 'ok'; Short = 'Studio answers, but no place is open in it yet.'
                Text = ("Connected. Claude can reach Roblox Studio.`n`n" +
                    'No place is open in Studio yet, so there is nothing to build in. Before you start a game, open a new Baseplate in Studio (File > New > Baseplate).') }
        }
        $names = @($places | ForEach-Object { "$($_.name) ($($_.mode))" })
        [pscustomobject]@{ State = 'ok'; Short = "Studio is open with $($places.Count) place(s) and answering."
            Text = "Connected. Claude can reach Roblox Studio.`n`nOpen in Studio:`n- " + ($names -join "`n- ") }
    } catch {
        return & $fail "the test failed ($($_.Exception.Message))." "The test failed: $($_.Exception.Message)"
    } finally {
        try { $p.StandardInput.Close() } catch {}
        if (-not $p.WaitForExit(5000)) {
            # closing its input normally stops the server; if not, stop it and anything it started
            $tk = Join-Path $env:WINDIR 'System32\taskkill.exe'
            try { Start-Process -FilePath $tk -ArgumentList "/T /F /PID $($p.Id)" -WindowStyle Hidden -Wait } catch {}
        }
    }
}

function Test-Pillow {
    $name = 'Picture add-ons (Pillow and NumPy)'
    $py = Get-Result python
    if (-not $py -or $py.State -ne 'ok') { return New-Row pillow $name off 'Install Python 3.14 first. These add-ons are for making icons and store pictures later on.' -Optional }
    $r = Invoke-Quiet py '-I -c "import PIL, numpy"'
    if ($r -and $r.Code -eq 0) { return New-Row pillow $name ok 'Installed. Used for icons and store pictures.' -Optional }
    New-Row pillow $name off 'Not installed. Python add-ons for making icons and store pictures later on.' @(
        (Act 'Install' 'pip'), (Act 'About them' url $Links.Pillow)) -Optional
}

function Test-GitHub {
    $name = 'GitHub backup'
    if (-not (Find-Exe gh)) {
        return New-Row github $name off 'Not set up. Keeps a private copy of your game online. Needs a free GitHub account and the GitHub CLI.' @(
            (Get-WingetAct 'GitHub CLI' 'GitHub.cli'), (Act 'Download page' url $Links.Gh)) -Optional
    }
    $r = Invoke-Quiet gh 'auth status --hostname github.com' 30
    if ($r -and $r.Code -eq 0) { return New-Row github $name ok 'GitHub CLI signed in. Claude can make a private backup repo for each game.' -Optional }
    New-Row github $name off 'GitHub CLI installed but not signed in.' @((Act 'Sign in' 'gh-login')) -Optional
}

function Get-Result([string]$Key) { $script:Results | Where-Object { $_.Key -eq $Key } | Select-Object -First 1 }

function Get-CheckList {
    # page 1's checks in order, with the names their rows show while they run (the same names the Test- functions use)
    $list = @([pscustomobject]@{ Test = 'Test-Git'; Name = 'Git'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-Template'; Name = 'Game template'; Optional = $false })
    if ($AppExe) { $list += [pscustomobject]@{ Test = 'Test-App'; Name = $AppName; Optional = $false } }
    $list += @([pscustomobject]@{ Test = 'Test-Claude'; Name = 'Claude Code'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-SignIn'; Name = 'Claude sign-in'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-KeySettings'; Name = 'Sign-in safety'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-Python'; Name = 'Python'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-Studio'; Name = 'Roblox Studio'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-Mcp'; Name = 'Studio link (MCP server)'; Optional = $false },
        [pscustomobject]@{ Test = 'Test-Pillow'; Name = 'Picture add-ons (Pillow and NumPy)'; Optional = $true },
        [pscustomobject]@{ Test = 'Test-GitHub'; Name = 'GitHub backup'; Optional = $true })
    $list
}

function Get-AllChecks([scriptblock]$OnEach) {
    # one at a time: Test-Pillow reads the Python result. $OnEach gets each result as soon as it is ready.
    $script:Results = @()
    $k = 0
    foreach ($c in Get-CheckList) {
        $r = & $c.Test
        $script:Results += $r
        if ($OnEach) { & $OnEach $k $r }
        $k++
    }
    $script:Results
}

# ---------------------------------------------------------------- actions

function Confirm-Box([string]$Title, [string]$Text) {
    [System.Windows.Forms.MessageBox]::Show($script:Form, $Text, $Title, 'YesNo', 'Question') -eq 'Yes'
}
function Show-Info([string]$Text, [string]$Title = $AppName) {
    [void][System.Windows.Forms.MessageBox]::Show($script:Form, $Text, $Title, 'OK', 'Information')
}

function Set-Busy([bool]$On, [string]$Text, [switch]$Light) {
    # -Light (the checks): pages can still be read and changed, only the buttons that do something wait
    $script:Busy = $On
    $script:Checking = $On -and $Light
    if (-not $script:Form) { return }
    $script:Body.Enabled = (-not $On) -or $Light
    $script:NavBar.Enabled = (-not $On) -or $Light
    if (-not $On) { $script:Form.Cursor = 'Default' } elseif ($Light) { $script:Form.Cursor = 'AppStarting' } else { $script:Form.Cursor = 'WaitCursor' }
    $script:StatusLabel.Text = $Text
    [System.Windows.Forms.Application]::DoEvents()
}

function Get-Quoted([string]$Name) {
    # full path of a program, quoted for cmd.exe (cmd looks in the current folder before PATH, so never a bare name)
    $p = Find-Exe $Name
    if (-not $p) { throw "$Name was not found. Press Check again." }
    "`"$p`""
}

function Start-InWindow([string]$Title, [string]$CommandLine) {
    # runs a command in its own visible window and waits for it to close
    $cmd = Join-Path $env:WINDIR 'System32\cmd.exe'
    $argLine = "/s /c `"title $Title && $CommandLine & echo. & echo Read any messages above, then press a key to close this window. & pause >nul`""
    $p = Start-Process -FilePath $cmd -ArgumentList $argLine -WorkingDirectory $env:USERPROFILE -PassThru
    Set-Busy $true "Waiting for the '$Title' window. Close it when it has finished."
    try {
        while (-not $p.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 150 }
    } finally { Set-Busy $false '' }
    Update-Path
}

function New-AppBitmap([int]$Size) {
    # the app's icon: a chunky toy block (yellow top, blue and green sides, dark outline), drawn on a 256 grid
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $k = $Size / 256.0
    $pt = { param($x, $y) New-Object System.Drawing.PointF(([float]($x * $k)), ([float]($y * $k))) }
    $top   = @((& $pt 128 18), (& $pt 230 76), (& $pt 128 134), (& $pt 26 76))
    $left  = @((& $pt 26 76), (& $pt 128 134), (& $pt 128 240), (& $pt 26 182))
    $right = @((& $pt 128 134), (& $pt 230 76), (& $pt 230 182), (& $pt 128 240))
    $shine = @((& $pt 128 40), (& $pt 190 76), (& $pt 128 112), (& $pt 66 76))
    $fill = {
        param($pts, $r, $gr, $b)
        $br = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($r, $gr, $b))
        $g.FillPolygon($br, [System.Drawing.PointF[]]$pts)
        $br.Dispose()
    }
    & $fill $top 255 210 63
    & $fill $left 58 150 255
    & $fill $right 46 196 107
    if ($Size -ge 48) { & $fill $shine 255 228 130 }   # a softer patch on top; too small to see below 48 px
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(30, 42, 64), ([float][Math]::Max(1.0, 12 * $k)))
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $outline = @((& $pt 128 18), (& $pt 230 76), (& $pt 230 182), (& $pt 128 240), (& $pt 26 182), (& $pt 26 76))
    $g.DrawPolygon($pen, [System.Drawing.PointF[]]$outline)
    $g.DrawLines($pen, [System.Drawing.PointF[]]@((& $pt 26 76), (& $pt 128 134), (& $pt 230 76)))
    $g.DrawLine($pen, (& $pt 128 134), (& $pt 128 240))
    $pen.Dispose()
    $g.Dispose()
    $bmp
}

function Save-AppIcon([string]$Path) {
    # writes a Windows .ico with one PNG picture per size (Windows Vista and newer read these)
    $sizes = @(16, 20, 24, 32, 40, 48, 64, 128, 256)
    $pngs = New-Object System.Collections.Generic.List[byte[]]
    foreach ($z in $sizes) {
        $b = New-AppBitmap $z
        $ms = New-Object System.IO.MemoryStream
        $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $b.Dispose()
        $pngs.Add($ms.ToArray())
    }
    $out = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter($out)
    $w.Write([UInt16]0); $w.Write([UInt16]1); $w.Write([UInt16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    for ($i = 0; $i -lt $sizes.Count; $i++) {
        $z = $sizes[$i] % 256   # 256 is written as 0
        $w.Write([byte]$z); $w.Write([byte]$z); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([UInt16]1); $w.Write([UInt16]32)
        $w.Write([UInt32]$pngs[$i].Length); $w.Write([UInt32]$offset)
        $offset += $pngs[$i].Length
    }
    foreach ($p in $pngs) { $w.Write($p) }
    $w.Flush()
    [IO.File]::WriteAllBytes($Path, $out.ToArray())
}

function Install-AppExe {
    # makes sure the installed copy exists, so the shortcut doesn't depend on the file in Downloads
    # (Invoke-Installer normally put it there already). Never swaps a newer installed copy for an older one.
    if (-not $AppExe -or -not (Test-Path -LiteralPath $AppExe)) { return $false }
    if (Test-Inside $AppExe $InstalledExe) { return $true }
    try {
        New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
        $copy = $true
        if (Test-Path -LiteralPath $InstalledExe) {
            $mine = [Version]([Diagnostics.FileVersionInfo]::GetVersionInfo($AppExe).FileVersion)
            $theirs = [Version]([Diagnostics.FileVersionInfo]::GetVersionInfo($InstalledExe).FileVersion)
            $sameFile = (Get-FileHash -LiteralPath $AppExe).Hash -eq (Get-FileHash -LiteralPath $InstalledExe).Hash
            # never swap a newer installed copy for an older download
            $copy = (-not $sameFile) -and ($mine -ge $theirs)
        }
        if ($copy) { Copy-Item -LiteralPath $AppExe -Destination $InstalledExe -Force }
        return $true
    } catch { return (Test-Path -LiteralPath $InstalledExe) }
}

function Initialize-Ui {
    [void][RGT.Native]::SetProcessDPIAware()
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $gr = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
    $script:Scale = $gr.DpiX / 96.0
    $gr.Dispose()
    Update-TextScale
    $script:BaseFont = New-Object System.Drawing.Font('Segoe UI', (F 10))
    Update-ThemeChoice
}

function F([double]$Points) {
    # a font size in points, made bigger when Text size is Large
    [float]($Points * $script:TextScale)
}

function Update-TextScale {
    $script:TextScale = 1.0
    try { if ((Get-Settings).TextSize -eq 'large') { $script:TextScale = 1.25 } } catch {}
}

function Set-TextSize([string]$Choice) {
    # changes every font in the open window at once. Controls that set their own font (bold, headings) are found
    # first, since the others take theirs from the window.
    $s = Get-Settings
    $s.TextSize = $Choice
    try { Save-Settings $s } catch {}
    $old = $script:TextScale
    Update-TextScale
    $k = $script:TextScale / $old
    if ($k -eq 1 -or -not $script:Form) { return }
    $own = New-Object System.Collections.ArrayList
    $stack = New-Object System.Collections.Stack
    foreach ($c in $script:Form.Controls) { $stack.Push($c) }
    while ($stack.Count) {
        $c = $stack.Pop()
        if (-not $c.Font.Equals($c.Parent.Font)) { [void]$own.Add($c) }
        foreach ($k2 in $c.Controls) { $stack.Push($k2) }
    }
    $script:BaseFont = New-Object System.Drawing.Font('Segoe UI', (F 10))
    $script:Form.SuspendLayout()
    $script:Form.Font = $script:BaseFont
    foreach ($c in $own) { $c.Font = New-Object System.Drawing.Font($c.Font.FontFamily, [float]($c.Font.Size * $k), $c.Font.Style) }
    $script:Form.ResumeLayout()
    Update-WrapWidths
}

function Invoke-Installer {
    # Started from anywhere other than the installed copy (usually Downloads), the exe is only the installer. It
    # always shows its window and never just opens the installed copy:
    #   - nothing installed: Install copies it to %LOCALAPPDATA%\Roblox Game Maker and puts the shortcut on the desktop;
    #   - an older version installed: Update replaces it;
    #   - the same version installed: Reinstall copies it again and puts the desktop shortcut back;
    #   - a newer version installed: it only says so, so a newer copy is never swapped for an older one.
    # After Install, Update or Reinstall it opens the installed copy if "Open ... now" is ticked.
    # So the app always runs from one place, and the update check reads the version that is in use.
    # $true when this copy is done and should close.
    if (-not $AppExe -or (Test-Inside $AppExe $InstalledExe)) { return $false }
    $mv = Get-ExeVersion $AppExe
    $iv = Get-ExeVersion $InstalledExe
    $mode = 'install'
    if ($iv) {
        if (-not $mv -or $iv -gt $mv) { $mode = 'newer' }
        elseif ($iv -eq $mv) { $mode = 'reinstall' }
        else { $mode = 'update' }
    }
    Initialize-Ui
    $verb = @{ install = 'Install'; update = 'Update'; reinstall = 'Reinstall'; newer = '' }[$mode]
    $W = S 460

    $form = New-Object System.Windows.Forms.Form
    $form.Text = $AppName
    if ($mode -eq 'install' -or $mode -eq 'update') { $form.Text = "$verb $AppName" }
    $form.Font = $script:BaseFont
    try { $form.Icon = [System.Drawing.Icon]::FromHandle((New-AppBitmap (S 32)).GetHicon()) } catch {}
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.AutoSize = $true
    $form.AutoSizeMode = 'GrowAndShrink'
    $form.Padding = New-Object System.Windows.Forms.Padding((S 14))

    $row = New-Flow 'LeftToRight'
    $pic = New-Object System.Windows.Forms.PictureBox
    $pic.Image = New-AppBitmap (S 64)
    $pic.SizeMode = 'AutoSize'
    $pic.Margin = New-Object System.Windows.Forms.Padding(0, (S 3), (S 12), 0)
    $row.Controls.Add($pic)
    $col = New-Flow 'TopDown'
    $useShortcut = "Open it with the '$AppName' shortcut on your desktop."
    switch ($mode) {
        'install' {
            $col.Controls.Add((New-Label "Install $AppName $(Format-AppVersion $mv)" $W -Bold -Size 12))
            $col.Controls.Add((New-Label "This puts $AppName in your Windows user folder (no administrator needed):`n$AppHome`n`nIt also puts a '$AppName' shortcut on your desktop and in the Start menu. Open it from there from now on. To remove it later, use Settings > Apps." $W))
        }
        'update' {
            $col.Controls.Add((New-Label "Update $AppName to version $(Format-AppVersion $mv)" $W -Bold -Size 12))
            $col.Controls.Add((New-Label "Version $(Format-AppVersion $iv) is installed on this PC. This replaces it with the new version. Your games, your settings and the game template stay as they are." $W))
        }
        'reinstall' {
            $col.Controls.Add((New-Label "$AppName $(Format-AppVersion $iv) is already installed" $W -Bold -Size 12))
            $col.Controls.Add((New-Label "$useShortcut`n`nIf a shortcut is missing or the app won't open, press Reinstall. It copies the app again and puts the shortcuts back. Your games, your settings and the game template stay as they are." $W))
        }
        'newer' {
            $col.Controls.Add((New-Label "A newer $AppName is already installed" $W -Bold -Size 12))
            $mine = ''
            if ($mv) { $mine = " (version $(Format-AppVersion $mv))" }
            $col.Controls.Add((New-Label "Version $(Format-AppVersion $iv) is on this PC, which is newer than this download$mine, so there is nothing to install. $useShortcut" $W))
        }
    }
    if ($mode -eq 'newer') {
        $col.Controls.Add((New-Label 'You can delete this downloaded file.' $W))
    } else {
        $col.Controls.Add((New-Label 'When it has finished, you can delete this downloaded file.' $W))
    }
    $open = $null
    if ($verb) {
        $open = New-Object System.Windows.Forms.CheckBox
        $open.Text = "Open $AppName when it has finished"
        $open.AutoSize = $true
        $open.Checked = $true
        $open.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 8), (S 3), 0)
        $col.Controls.Add($open)
    }
    $note = New-Label '' $W
    $note.Visible = $false
    $col.Controls.Add($note)
    $buttons = New-Flow 'LeftToRight'
    $buttons.Margin = New-Object System.Windows.Forms.Padding(0, (S 10), 0, 0)
    $close = New-Button 'Close'
    $close.DialogResult = 'Cancel'
    if ($verb) {
        $close.Text = 'Cancel'
        $go = New-Button $verb
        $go.Font = New-Object System.Drawing.Font($script:BaseFont.FontFamily, (F 10), [System.Drawing.FontStyle]::Bold)
        $buttons.Controls.Add($go)
        $form.AcceptButton = $go
    } else {
        $form.AcceptButton = $close
    }
    $buttons.Controls.Add($close)
    $col.Controls.Add($buttons)
    $row.Controls.Add($col)
    $form.Controls.Add($row)
    $form.CancelButton = $close

    $script:InstallDone = $false
    $script:InstallForm = $form
    $script:InstallNote = $note
    $script:InstallVerb = $verb
    # Install and Reinstall make the desktop shortcut; Update leaves the one that is there (or that was removed)
    $script:InstallShortcut = $mode -ne 'update'
    if ($verb) {
        $go.Add_Click({
            # the installed copy can't be replaced while it is open
            $lock = New-Object System.Threading.Mutex($false, 'Local\RobloxGameMaker')
            $free = $false
            try { $free = $lock.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $free = $true }
            if (-not $free) {
                $lock.Dispose()
                $script:InstallNote.Text = "$AppName is open. Close its window, then press $($script:InstallVerb) again."
                $script:InstallNote.Visible = $true
                return
            }
            try {
                New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
                Copy-Item -LiteralPath $AppExe -Destination $InstalledExe -Force
                if ($script:InstallShortcut) { [void](New-AppShortcut) }
                Register-App
                $script:InstallDone = $true
                $script:InstallForm.Close()
            } catch {
                $script:InstallNote.Text = "That didn't work: $($_.Exception.Message)`nClose any $AppName window and try again."
                $script:InstallNote.Visible = $true
            } finally {
                $lock.ReleaseMutex()
                $lock.Dispose()
            }
        })
    }
    Set-FormTheme $form
    $con = [RGT.Native]::GetConsoleWindow()
    if ($con -ne [IntPtr]::Zero) { [void][RGT.Native]::ShowWindow($con, 0) }
    [void]$form.ShowDialog()
    if ($script:InstallDone -and $open.Checked) {
        try { Start-Process -FilePath $InstalledExe -WorkingDirectory $AppHome } catch {
            [void][System.Windows.Forms.MessageBox]::Show("$AppName is installed, but it didn't open. Open it with the '$AppName' shortcut on your desktop.", $AppName, 'OK', 'Information')
        }
    }
    $true
}

function Register-App {
    # the Start menu shortcut and the entry in Settings > Apps, so the app can be found from Start and uninstalled
    # like any other. Per user, no administrator. Only for the installed exe: run with powershell -File, nothing is
    # installed.
    if (-not $AppExe -or -not (Test-Path -LiteralPath $InstalledExe)) { return }
    try { [void](New-AppShortcut $StartMenuLnk) } catch {}
    New-Item -Path $UninstallKey -Force | Out-Null
    $vals = [ordered]@{
        DisplayName     = $AppName
        DisplayIcon     = $InstalledExe
        InstallLocation = $AppHome
        UninstallString = "`"$InstalledExe`" --uninstall"
        URLInfoAbout    = $RepoUrl
    }
    $v = Get-ExeVersion $InstalledExe
    if ($v) { $vals.DisplayVersion = Format-AppVersion $v }
    foreach ($k in $vals.Keys) { New-ItemProperty -Path $UninstallKey -Name $k -Value $vals[$k] -PropertyType String -Force | Out-Null }
    foreach ($k in 'NoModify', 'NoRepair') { New-ItemProperty -Path $UninstallKey -Name $k -Value 1 -PropertyType DWord -Force | Out-Null }
}

function Test-AppShortcut([string]$File) {
    # $true for a shortcut this app made: it opens the installed exe, or the app's script in the installed template
    if (-not (Test-Path -LiteralPath $File)) { return $false }
    try { $l = (New-Object -ComObject WScript.Shell).CreateShortcut($File) } catch { return $false }
    (Test-Inside $l.TargetPath $AppHome) -or ($l.Arguments -and $l.Arguments.ToLower().Contains($AppHome.ToLower() + '\'))
}

function Invoke-Uninstall {
    # Settings > Apps > Uninstall runs the installed exe with --uninstall. This removes the app, its desktop and
    # Start menu shortcuts, the game template, the games' cached icons and the Settings > Apps entry. The games
    # stay in their own folders, and settings.json (the My games list and the choices made in the window) stays,
    # so installing again brings the list back.
    # A running exe can't delete itself, so cmd deletes it a few seconds after this closes.
    Initialize-Ui
    $lock = New-Object System.Threading.Mutex($false, 'Local\RobloxGameMaker')
    $free = $false
    try { $free = $lock.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $free = $true }
    if (-not $free) {
        $lock.Dispose()
        [void][System.Windows.Forms.MessageBox]::Show("$AppName is open. Close its window, then uninstall it again.", "Uninstall $AppName", 'OK', 'Information')
        return
    }
    try {
        $msg = "This removes $AppName from this PC: the app, its desktop and Start menu shortcuts, and the game template it downloaded.`n`n" +
            "Your games stay in their folders, and the list of them is kept, so if you install $AppName again they show up on My games.`n`nUninstall $AppName now?"
        if ([System.Windows.Forms.MessageBox]::Show($msg, "Uninstall $AppName", 'YesNo', 'Question') -ne 'Yes') { return }
        $failed = @()
        foreach ($f in @($DesktopLnk, $StartMenuLnk)) {
            if (Test-AppShortcut $f) { try { Remove-Item -LiteralPath $f -Force } catch { $failed += $f } }
        }
        $dirs = @($InstallDir, (Join-Path $AppHome 'icons'))
        $dirs += @(Get-ChildItem -LiteralPath $AppHome -Directory -Filter 'template-old-*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        foreach ($d in $dirs) {
            if (Test-Path -LiteralPath $d) { try { Remove-Item -LiteralPath $d -Recurse -Force } catch { $failed += $d } }
        }
        $ico = Join-Path $AppHome "$AppName.ico"
        if (Test-Path -LiteralPath $ico) { try { Remove-Item -LiteralPath $ico -Force } catch { $failed += $ico } }
        if (Test-Path -LiteralPath $UninstallKey) { try { Remove-Item -LiteralPath $UninstallKey -Recurse -Force } catch { $failed += 'the entry in Settings > Apps' } }
        if (Test-Path -LiteralPath $InstalledExe) {
            if (Test-Inside $AppExe $InstalledExe) {
                $sys = Join-Path $env:WINDIR 'System32'
                # /s with quotes round the whole command: cmd then takes off only those outer quotes
                $cmdArgs = "/d /s /c `"`"$(Join-Path $sys 'PING.EXE')`" -n 4 127.0.0.1 >nul & del /f /q `"$InstalledExe`"`""
                Start-Process -FilePath (Join-Path $sys 'cmd.exe') -ArgumentList $cmdArgs -WorkingDirectory $sys -WindowStyle Hidden
            } else {
                try { Remove-Item -LiteralPath $InstalledExe -Force } catch { $failed += $InstalledExe }
            }
        }
        if ($failed) {
            $t = "$AppName is uninstalled, but these couldn't be removed (something may still be using them). You can delete them yourself:`n`n" + ($failed -join "`n")
            [void][System.Windows.Forms.MessageBox]::Show($t, "Uninstall $AppName", 'OK', 'Warning')
        } else {
            [void][System.Windows.Forms.MessageBox]::Show("$AppName is uninstalled. Your games are still in their folders.", "Uninstall $AppName", 'OK', 'Information')
        }
    } finally {
        $lock.ReleaseMutex()
        $lock.Dispose()
    }
}

function New-AppShortcut([string]$File = $DesktopLnk) {
    $file = $File
    $sh = New-Object -ComObject WScript.Shell
    $l = $sh.CreateShortcut($file)
    $l.Description = 'Checks your PC and starts a new Roblox game with Claude'
    if (Install-AppExe) {
        $l.TargetPath = $InstalledExe
        $l.WorkingDirectory = $AppHome
    } else {
        # run without the exe (powershell -File): the shortcut starts this script, with the icon saved beside the
        # template rather than in it, so the template folder stays as git downloaded it
        $script1 = Join-Path $script:Template 'app\RobloxGameMaker.ps1'
        if (-not (Test-Path -LiteralPath $script1)) { return $null }
        $l.TargetPath = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $l.Arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$script1`""
        $l.WorkingDirectory = $script:Template
        $ico = Join-Path $AppHome "$AppName.ico"
        try {
            New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
            Save-AppIcon $ico
            $l.IconLocation = "$ico,0"
        } catch {}
    }
    $l.Save()
    $file
}

function Get-Template {
    if ($InstallDir.Contains('%')) { Show-Info "Your Windows user folder has a % in its name, so the template can't be put in $InstallDir."; return }
    $msg = "This downloads the game template from the official page:`n$RepoUrl`n`n" +
        "It holds Claude's rules (CLAUDE.md), its skills, SETUP.md and the build plan templates. It goes in:`n$InstallDir`n`n" +
        "You don't need to open that folder. Each new game gets its own copy in the folder you pick on page 2.`n`n" +
        "It also puts a '$AppName' shortcut on your desktop, which opens this window.`n`nDownload it now?"
    if (-not (Confirm-Box 'Download the game template' $msg)) { return }
    if ((Test-Path -LiteralPath $InstallDir) -and -not (Test-TemplateDir $InstallDir)) {
        # a half-finished download from before: keep it to one side rather than deleting it
        $old = 'template-old-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
        Rename-Item -LiteralPath $InstallDir -NewName $old
    }
    if (-not (Test-Path -LiteralPath $InstallDir)) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $InstallDir) | Out-Null
        Start-InWindow 'Downloading the game template' "$(Get-Quoted git) clone $CloneUrl `"$InstallDir`""
    }
    if (Test-TemplateDir $InstallDir) {
        $script:Template = $InstallDir
        Read-Genres
        $lnk = New-AppShortcut
        $t = 'The template is downloaded.'
        if ($lnk) { $t += "`n`nFrom now on, open this window with the '$AppName' shortcut on your desktop." }
        Show-Info $t
    } else {
        Show-Info "The download didn't finish. Check the internet connection, then press Download again."
    }
}

function Get-TemplateUpdate {
    # how far the template is behind the official page: State is none, behind, changed (files in it were edited, so
    # it can't be updated) or offline, with Count changes. $null when there is no official git copy to update.
    $r = Get-Result 'template'
    if (-not $script:Template -or -not $r -or $r.State -ne 'ok') { return $null }
    $T = $script:Template
    $f = Invoke-Quiet git "-C `"$T`" fetch --quiet origin" 120
    if (-not $f -or $f.Code -ne 0) { return [pscustomobject]@{ State = 'offline'; Count = 0 } }
    $n = Invoke-Quiet git "-C `"$T`" rev-list --count HEAD..@{u}"
    $count = 0
    if ($n -and $n.Code -eq 0) { [void][int]::TryParse($n.Out.Trim(), [ref]$count) }
    if ($count -eq 0) { return [pscustomobject]@{ State = 'none'; Count = 0 } }
    $st = Invoke-Quiet git "-C `"$T`" status --porcelain"
    if ($st -and $st.Out.Trim()) { return [pscustomobject]@{ State = 'changed'; Count = $count } }
    [pscustomobject]@{ State = 'behind'; Count = $count }
}

function Get-LatestAppVersion {
    # the newest release on the official Releases page: Version, or $null with State busy (GitHub turned the check
    # away for now) or offline. It reads where releases/latest redirects to (.../releases/tag/v1.2.3) rather than
    # asking api.github.com, which allows only 60 checks an hour from one internet connection.
    $s = Get-WebStatus "$RepoUrl/releases/latest" 15
    $v = $null
    $tag = ''
    if ($s.Location -match '/releases/tag/([^/?#]+)') {
        $tag = [Uri]::UnescapeDataString($Matches[1])
        $v = ConvertTo-AppVersion $tag
    }
    $state = 'offline'
    if ($v) { $state = 'ok' } elseif ($s.Status -in 403, 429) { $state = 'busy' }
    [pscustomobject]@{ State = $state; Version = $v; Tag = $tag }
}

function Get-SumFromList([string]$Text) {
    # RobloxGameMaker.exe's SHA-256 from a release's SHA256SUMS.txt, or $null
    $want = $null
    foreach ($line in ($Text -split "`n")) {
        if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?RobloxGameMaker\.exe\s*$') { $want = $Matches[1].ToLower() }
    }
    $want
}

function Get-AppUpdate($Latest) {
    # Downloads the newer exe from its release on the official Releases page and checks it: its SHA-256 must match
    # the release's SHA256SUMS.txt and its version must be the release's. The path of the checked file in
    # %TEMP%\Roblox Game Maker update, or $null if anything is wrong (Update-All then opens the Releases page).
    if (-not $Latest -or -not $Latest.Version -or $Latest.Tag -notmatch '^[A-Za-z0-9._-]{1,40}$') { return $null }
    $base = "$($script:ReleaseBase)/$($Latest.Tag)"
    $sums = Get-WebBytes "$base/SHA256SUMS.txt" 30 65536
    if (-not $sums) { return $null }
    $want = Get-SumFromList ([Text.Encoding]::UTF8.GetString($sums))
    if (-not $want) { return $null }
    $exe = Get-WebBytes "$base/RobloxGameMaker.exe" 180 33554432
    if (-not $exe) { return $null }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $got = -join ($sha.ComputeHash($exe) | ForEach-Object { $_.ToString('x2') })
    $sha.Dispose()
    if ($got -ne $want) { return $null }
    try {
        New-Item -ItemType Directory -Force -Path $script:UpdateDir | Out-Null
        $file = Join-Path $script:UpdateDir 'RobloxGameMaker.exe'
        [IO.File]::WriteAllBytes($file, $exe)
    } catch { return $null }
    $v = Get-ExeVersion $file
    if (-not $v -or (Format-AppVersion $v) -ne (Format-AppVersion $Latest.Version)) {
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        return $null
    }
    $file
}

function Update-All([switch]$Auto) {
    # One check for both parts of the app, with one question:
    # - the game template (CLAUDE.md, the skills and this window's script) is updated straight away with git;
    # - a newer exe on the Releases page is downloaded and checked (Get-AppUpdate), then it runs as the installer
    #   (Invoke-Installer: press Update) and this window closes so its file can be replaced. If the download or
    #   the check fails, the Releases page opens with the steps instead.
    # With -Auto (the daily check) it says nothing unless something is new.
    $script:TemplateUpdated = $false
    Set-Busy $true 'Checking for updates...'
    try {
        $tu = Get-TemplateUpdate
        $have = $null
        $new = $null
        $latest = $null
        $appNew = $false
        if ($AppExe) {
            $have = Get-ExeVersion $InstalledExe
            if (-not $have) { $have = Get-ExeVersion $AppExe }
            $latest = Get-LatestAppVersion
            $new = $latest.Version
            $appNew = $new -and (-not $have -or $new -gt $have)
        }
        $tplNew = $tu -and $tu.State -eq 'behind'
        $busy = $AppExe -and $latest.State -eq 'busy'
        $offline = ($tu -and $tu.State -eq 'offline') -or ($AppExe -and $latest.State -eq 'offline')
        $blocked = ''
        if ($tu -and $tu.State -eq 'changed') {
            $blocked = "A newer game template is on GitHub, but files in the template folder were changed, so it can't be updated (that would overwrite them).`nFolder: $($script:Template)"
        }

        if (-not $tplNew -and -not $appNew) {
            if ($Auto) { return }
            if ($blocked) { Show-Info $blocked; return }
            if ($busy -and -not $offline) { Show-Info "GitHub is busy and didn't answer the update check. Try again in an hour."; return }
            if ($offline) { Show-Info "Couldn't reach GitHub to check for updates. Check the internet connection and try again."; return }
            $t = 'Everything is up to date.'
            if ($have) { $t += " $AppName is version $(Format-AppVersion $have)." }
            Show-Info $t
            return
        }

        $t = "Updates are ready:`n"
        $changes = "$($tu.Count) changes"
        if ($tu -and $tu.Count -eq 1) { $changes = '1 change' }
        if ($tplNew) { $t += "`n- The game template: $changes. Games you already made don't change; new games use the new template." }
        if ($appNew) {
            $from = ''
            if ($have) { $from = " (you have $(Format-AppVersion $have))" }
            $t += "`n- $AppName version $(Format-AppVersion $new)$from. It is downloaded from the official Releases page and checked, then its installer opens."
        }
        if ($blocked) { $t += "`n`n$blocked" }
        $t += "`n`nUpdate now?"
        if (-not (Confirm-Box 'Updates' $t)) { return }

        $done = @()
        if ($tplNew) {
            Set-Busy $true 'Updating the game template...'
            $p = Invoke-Quiet git "-C `"$($script:Template)`" pull --ff-only --quiet" 180
            if ($p -and $p.Code -eq 0) {
                Read-Genres
                $script:TemplateUpdated = $true
                $done += 'The game template is updated.'
            } else {
                $why = ''
                if ($p) { $why = $p.Err.Trim() }
                $done += "The game template update failed. $why"
            }
        }
        $script:UpdateFile = $null
        if ($appNew) {
            Set-Busy $true "Downloading $AppName $(Format-AppVersion $new)..."
            $script:UpdateFile = Get-AppUpdate $latest
        }
        if ($script:UpdateFile) {
            $done += "$AppName $(Format-AppVersion $new) is downloaded and checked. This window closes now and the installer opens: press Update. $AppName opens again when it has finished."
        } elseif ($appNew) {
            Start-Process "$RepoUrl/releases/latest"
            $done += "The download didn't work, so the Releases page is open instead. To finish updating ${AppName}:`n" +
                "1. Download RobloxGameMaker.exe.`n" +
                "2. Close this window.`n" +
                "3. Double-click the file you downloaded. If Windows shows 'Windows protected your PC', click More info, then Run anyway.`n" +
                "4. Press Update.`n`n" +
                "It replaces the old version and opens it. Your games and settings stay as they are."
        } elseif ($tplNew) {
            $done += 'Close this window and open it again from the desktop shortcut, so this window updates too.'
        }
        Show-Info ($done -join "`n`n")
    } finally { Set-Busy $false '' }
    # after Set-Busy, or the window refuses to close
    if ($script:UpdateFile) {
        try {
            Start-Process -FilePath $script:UpdateFile -WorkingDirectory $script:UpdateDir
            $script:Form.Close()
        } catch { Show-Info "The installer didn't open: $($_.Exception.Message)`n`nIt is here, ready to run: $($script:UpdateFile)" }
    }
}

function Invoke-DailyUpdateCheck {
    # at most once a day, when the window opens
    $s = Get-Settings
    $today = (Get-Date).ToString('yyyy-MM-dd')
    if ($s.LastAppCheck -eq $today) { return }
    $s.LastAppCheck = $today
    Save-Settings $s
    Update-All -Auto
    if ($script:TemplateUpdated) { Invoke-Checks }
}

function Show-SignInTips([switch]$AskToGo) {
    $t = "Signing in to Claude safely`n`n" +
        "- A black window opens, then your web browser. Check the address bar shows claude.ai or claude.com before you sign in.`n" +
        "- Choose your Claude account (the one with the paid plan). Anthropic Console is a different, pay-per-use account.`n" +
        "- Nobody needs your password or sign-in codes: not this window, not Claude, not the template. If anything else asks for them, don't give them.`n" +
        "- If the black window asks you to paste a code from the browser, paste it only there. Anyone who gets that code can use your Claude account.`n" +
        "- Your sign-in is saved in your Windows user folder, not in a game folder, so it never goes into git or onto GitHub.`n" +
        "- On a shared PC, press Sign out on page 1 when you're done."
    if ($AskToGo) { return Confirm-Box 'Sign in to Claude' ($t + "`n`nStart the sign-in now?") }
    Show-Info $t 'Signing in safely'
}

function Invoke-Action($a) {
    switch ($a.Kind) {
        'url' { Start-Process $a.Arg }
        'winget' {
            $w = $a.Arg
            $msg = "This installs $($w.What) with winget, Windows' own app installer, from its official package ($($w.Id)).`n`n" +
                "A new window shows the install. Windows may ask for permission: say Yes.`n`nInstall it now?"
            if (Confirm-Box "Install $($w.What)" $msg) {
                Start-InWindow "Installing $($w.What)" "$(Get-Quoted winget) install --id $($w.Id) -e --source winget"
                Invoke-Checks
            }
        }
        'claude-install' {
            $msg = "This runs Claude Code's official installer from claude.ai, the same command as Anthropic's install guide:`n`n" +
                "irm https://claude.ai/install.ps1 | iex`n`nA new window shows the install. Install Claude Code now?"
            if (Confirm-Box 'Install Claude Code' $msg) {
                Start-InWindow 'Installing Claude Code' "`"$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy Bypass -Command `"irm https://claude.ai/install.ps1 | iex`""
                Invoke-Checks
            }
        }
        'claude-login' {
            if (Show-SignInTips -AskToGo) {
                Start-InWindow 'Claude sign-in' "$(Get-Quoted claude) auth login --claudeai"
                Invoke-Checks
            }
        }
        'claude-logout' {
            if (Confirm-Box 'Sign out of Claude' "Sign out of Claude Code on this PC?`n`nYou need to sign in again before Claude can build anything.") {
                Start-InWindow 'Claude sign-out' "$(Get-Quoted claude) auth logout"
                Invoke-Checks
            }
        }
        'tips' { Show-SignInTips }
        'pip' {
            $msg = "This installs the Python add-ons Pillow and NumPy from PyPI, Python's official package site, with pip.`n`nA new window shows the install. Install them now?"
            if (Confirm-Box 'Install Pillow and NumPy' $msg) {
                Start-InWindow 'Installing Pillow and NumPy' "$(Get-Quoted py) -m pip install --upgrade pillow numpy"
                Invoke-Checks
            }
        }
        'gh-login' {
            $msg = "This signs the GitHub CLI in to your GitHub account. A black window shows a one-time code, then your browser opens github.com/login/device.`n`n" +
                "- Check the address bar shows github.com, then type the code there.`n- Never give that code to anyone else.`n`nStart the sign-in now?"
            if (Confirm-Box 'Sign in to GitHub' $msg) {
                Start-InWindow 'GitHub sign-in' "$(Get-Quoted gh) auth login --hostname github.com --git-protocol https --web"
                Invoke-Checks
            }
        }
        'mcp-help' {
            $t = "Turning on Studio's MCP server (once per PC)`n`n" +
                "1. Open Roblox Studio and open any place, for example File > New > Baseplate.`n" +
                "2. Open the Assistant window: the Assistant button in Studio's toolbar (near the top right), or Assistant in the Window or View menu.`n" +
                "3. In the Assistant window, click the ... button (top right), then Settings (some versions call it Manage MCP Servers).`n" +
                "4. Click MCP Servers on the left.`n" +
                "5. Turn on Enable Studio as MCP server, then close that window. Skip the Quick connect dropdown: the template already connects Claude to Studio.`n" +
                "6. Come back here and press Check again.`n`n" +
                "Roblox sometimes moves these menus. Press Yes to open Roblox's own guide in your browser, or No to close this."
            if (Confirm-Box "Studio's MCP server" $t) { Start-Process $Links.Mcp }
        }
        'mcp-test' {
            Set-Busy $true "Testing the connection to Studio..."
            try { $script:McpTest = Test-McpConnection } finally { Set-Busy $false '' }
            Show-Info $script:McpTest.Text 'Test connection'
            Invoke-Checks
        }
        'open-studio' {
            $s = Find-Studio
            if ($s) { Start-Process -FilePath $s.FullName } else { Show-Info 'Roblox Studio is not installed.' }
        }
        'env-remove' {
            $names = @($a.Arg)
            $msg = "Remove $($names -join ', ') from your Windows account settings?`n`nPrograms you start after this won't see it. If you set it up on purpose for something else, choose No."
            if (Confirm-Box 'Remove the setting' $msg) {
                foreach ($n in $names) {
                    [Environment]::SetEnvironmentVariable($n, $null, 'User')
                    Remove-Item -LiteralPath "env:$n" -ErrorAction SilentlyContinue
                }
                Show-Info 'Removed. Close any Claude windows that are already open and start them again.'
                Invoke-Checks
            }
        }
        'env-help' {
            Show-Info ("How to remove these settings`n`n" +
                "- In the settings for every user of this PC: press Start, type environment variables, open 'Edit the system environment variables', click Environment Variables, select it under System variables and click Delete. This needs an administrator.`n" +
                "- In Claude's settings file: open the .claude folder in your Windows user folder, open settings.json in Notepad and delete that line (or the apiKeyHelper line).`n" +
                "- In the window that opened this one: close this window and open it again with the desktop shortcut.`n`nThen press Check again.") 'Removing a setting'
        }
        'game-build' { Start-Building $a.Arg; Show-Games }
        'game-folder' { Start-Process -FilePath (Join-Path $env:WINDIR 'explorer.exe') -ArgumentList "`"$($a.Arg)`"" }
        'copy-details' {
            [System.Windows.Forms.Clipboard]::SetText((Get-Diagnostics))
            Show-Info "The results of page 1 are copied, ready to paste into a bug report or a message asking for help.`n`nThey leave out email addresses and your Windows user name, and never hold passwords or keys."
        }
        'game-github' { Start-Process $a.Arg }
        'game-studio' { Open-GameInStudio $a.Arg }
        'game-zip' { Save-GameZip $a.Arg.Path $a.Arg.Name }
        'game-store' {
            # the store page folder, with the description picked out. Claude writes them as the game grows; they
            # go on the game's Roblox page when it is published.
            $d = Join-Path $a.Arg 'store_page'
            $f = Join-Path $d 'description.txt'
            $explorer = Join-Path $env:WINDIR 'explorer.exe'
            if (Test-Path -LiteralPath $f) { Start-Process -FilePath $explorer -ArgumentList "/select,`"$f`"" }
            else { Start-Process -FilePath $explorer -ArgumentList "`"$d`"" }
        }
        'game-shortcut' { New-GameShortcut $a.Arg; Show-Games }
        'game-remove' {
            if (Confirm-Box 'Remove from the list' "Remove this game from the list?`n`n$($a.Arg)`n`nIts folder and files stay exactly as they are. You can add it back with Add a game folder.") {
                Set-GameSetting $a.Arg 'Hidden' $true
                Show-Games
            }
        }
        'games-add' { Add-GameFolder; Show-Games }
        'games-refresh' { $script:IconsFresh = $true; try { Show-Games } finally { $script:IconsFresh = $false } }
        'game-move' { Move-Game $a.Arg; Show-Games }
        'template-get' { Get-Template; Invoke-Checks }
        'update-all' { Update-All; Invoke-Checks }
    }
}

function Get-Diagnostics {
    # page 1's results as plain text for a bug report, without email addresses or the Windows user name
    $v = $null
    if ($AppExe) { $v = Get-ExeVersion $InstalledExe; if (-not $v) { $v = Get-ExeVersion $AppExe } }
    $ver = '(run from the script, not the exe)'
    if ($v) { $ver = "version $(Format-AppVersion $v)" }
    $os = [Environment]::OSVersion.Version
    $lines = @("$AppName $ver", "Windows $($os.Major).$($os.Minor) build $($os.Build), PowerShell $($PSVersionTable.PSVersion)", '')
    foreach ($r in $script:Results) {
        $t = "[$($r.State)] $($r.Name): $($r.Detail)"
        if ($r.Optional) { $t = "[$($r.State)] $($r.Name) (optional): $($r.Detail)" }
        $lines += $t
    }
    $text = $lines -join "`r`n"
    $text = [regex]::Replace($text, '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '<email>')
    foreach ($p in @($env:USERPROFILE, $env:LOCALAPPDATA, $env:APPDATA) | Sort-Object Length -Descending) {
        if ($p) { $text = $text.Replace($p, '%' + @{ $env:USERPROFILE = 'USERPROFILE'; $env:LOCALAPPDATA = 'LOCALAPPDATA'; $env:APPDATA = 'APPDATA' }[$p] + '%') }
    }
    if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $text = [regex]::Replace($text, [regex]::Escape($env:USERNAME), '<user>', 'IgnoreCase') }
    $text
}

function Invoke-ActionSafe($a) {
    if ($script:Checking) { $script:StatusLabel.Text = 'Checking this PC... the buttons work again when it has finished.'; return }
    if ($script:Busy) { return }
    try { Invoke-Action $a }
    catch {
        Set-Busy $false ''
        Show-Info "Something went wrong: $($_.Exception.Message)" 'Error'
    }
}

function Invoke-Checks {
    if ($script:Busy) { return }
    Set-Busy $true 'Checking this PC...' -Light
    try {
        $each = $null
        if ($script:Form) {
            # every row shows at once as "Checking...", then fills in as its check finishes
            Show-CheckPlaceholders
            [System.Windows.Forms.Application]::DoEvents()
            $each = { param($k, $r) Set-CheckRow $k $r; [System.Windows.Forms.Application]::DoEvents() }
        }
        [void](Get-AllChecks $each)
    } finally { Set-Busy $false '' }
    if ($script:Form) {
        Update-CheckSummary
        Update-StartPage
        if ($script:PageIndex -eq 2) { Show-Games }
    }
}

# ---------------------------------------------------------------- window

# ---------------------------------------------------------------- my games

# The app's own list of games and choices. Only folder paths, yes/no choices and times: nothing secret.
$SettingsFile = Join-Path $AppHome 'settings.json'
$script:Launched = @{}   # game folder -> the Claude window this app opened for it
$script:IconsFresh = $false   # Refresh downloads the games' icons again

function Get-Settings {
    $s = $null
    if (Test-Path -LiteralPath $SettingsFile) { try { $s = [IO.File]::ReadAllText($SettingsFile) | ConvertFrom-Json } catch {} }
    $parents = @()
    $games = @()
    $pending = @()
    $remote = $false
    $lastCheck = ''
    $theme = 'system'
    $textSize = 'normal'
    if ($s) {
        if ("$($s.TextSize)" -eq 'large') { $textSize = 'large' }
        if ("$($s.Theme)" -in 'light', 'dark') { $theme = "$($s.Theme)" }
        if ($s.LastAppCheck) { $lastCheck = "$($s.LastAppCheck)" }
        if ($s.Parents) { $parents = @($s.Parents | ForEach-Object { "$_" }) }
        if ($s.Games) {
            $games = @($s.Games | ForEach-Object {
                [pscustomobject]@{ Path = "$($_.Path)"; Remote = [bool]$_.Remote; Hidden = [bool]$_.Hidden; Trusted = [bool]$_.Trusted } })
        }
        if ($s.Pending) { $pending = @($s.Pending | ForEach-Object { [pscustomobject]@{ Parent = "$($_.Parent)"; Started = "$($_.Started)" } }) }
        if ($null -ne $s.RemoteDefault) { $remote = [bool]$s.RemoteDefault }
    }
    [pscustomobject]@{ Parents = $parents; Games = $games; Pending = $pending; RemoteDefault = $remote; LastAppCheck = $lastCheck; Theme = $theme; TextSize = $textSize }
}

function Save-Settings($s) {
    New-Item -ItemType Directory -Force -Path $AppHome | Out-Null
    $o = [ordered]@{
        Parents = @($s.Parents)
        Games = @($s.Games | ForEach-Object { [ordered]@{ Path = $_.Path; Remote = $_.Remote; Hidden = $_.Hidden; Trusted = [bool]$_.Trusted } })
        Pending = @($s.Pending | ForEach-Object { [ordered]@{ Parent = $_.Parent; Started = $_.Started } })
        RemoteDefault = $s.RemoteDefault
        LastAppCheck = "$($s.LastAppCheck)"
        Theme = "$($s.Theme)"
        TextSize = "$($s.TextSize)"
    }
    [IO.File]::WriteAllText($SettingsFile, ($o | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
}

function Get-GameKind([string]$Dir) {
    # 'game' once setup has finished, 'unfinished' while SETUP.md is still there, otherwise $null
    if (-not (Test-Path -LiteralPath (Join-Path $Dir 'CLAUDE.md'))) { return $null }
    if (-not (Test-Path -LiteralPath (Join-Path $Dir '.claude\skills'))) { return $null }
    if (Test-Path -LiteralPath (Join-Path $Dir 'TEMPLATE_MASTER.txt')) { return $null }
    if ($script:Template -and (Test-Inside $Dir $script:Template)) { return $null }
    if (Test-Path -LiteralPath (Join-Path $Dir 'SETUP.md')) { return 'unfinished' }
    if (Test-Path -LiteralPath (Join-Path $Dir 'instructions.md')) { return 'game' }
    $null
}

function ConvertFrom-Stamp([string]$Text) {
    # a time saved with ToString('o'), as UTC; $null if it can't be read
    $t = [datetime]::MinValue
    if ([datetime]::TryParse($Text, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind, [ref]$t)) { return $t.ToUniversalTime() }
    $null
}

function Find-Games {
    # Adds any new game folders found in the games folders; games removed from the list stay removed.
    # A game is Trusted only if this window started its setup (a Pending entry for its games folder from before the
    # folder was made). Any other folder could have come from someone else, so Confirm-GameTrusted asks first.
    $s = Get-Settings
    $known = @{}
    foreach ($g in $s.Games) { $known[$g.Path.TrimEnd('\').ToLower()] = $g }
    $changed = $false
    # setups started more than 2 days ago have finished or stopped
    $fresh = @($s.Pending | Where-Object { $t = ConvertFrom-Stamp $_.Started; $t -and ([datetime]::UtcNow - $t).TotalDays -lt 2 })
    if ($fresh.Count -ne @($s.Pending).Count) { $s.Pending = $fresh; $changed = $true }
    $parents = @($s.Parents) + @(Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Roblox Games')
    foreach ($p in ($parents | Select-Object -Unique)) {
        if (-not $p -or -not (Test-Path -LiteralPath $p -PathType Container)) { continue }
        # oldest first, so a setup's game is matched before any folder that turns up after it
        foreach ($d in @(Get-ChildItem -LiteralPath $p -Directory -ErrorAction SilentlyContinue | Sort-Object CreationTimeUtc)) {
            $key = $d.FullName.TrimEnd('\').ToLower()
            if ($known.ContainsKey($key) -or -not (Get-GameKind $d.FullName)) { continue }
            $trusted = $false
            $parentKey = $d.Parent.FullName.TrimEnd('\').ToLower()
            foreach ($pe in @($s.Pending)) {
                $t = ConvertFrom-Stamp $pe.Started
                # only a folder made after the setup started
                if ($t -and $pe.Parent.TrimEnd('\').ToLower() -eq $parentKey -and $d.CreationTimeUtc -ge $t) {
                    $trusted = $true
                    $s.Pending = @($s.Pending | Where-Object { $_ -ne $pe })   # one game per setup
                    break
                }
            }
            $g = [pscustomobject]@{ Path = $d.FullName.TrimEnd('\'); Remote = $s.RemoteDefault; Hidden = $false; Trusted = $trusted }
            $s.Games += $g
            $known[$key] = $g
            $changed = $true
        }
    }
    if ($changed) { Save-Settings $s }
    $s
}

function Confirm-GameTrusted([string]$Dir, [string]$Name) {
    # Claude follows the rules and settings in a game's folder (CLAUDE.md, .claude\settings.json with its pre-approved
    # commands and hooks), and git reads the folder's .git\config. So before this window starts Claude, makes a
    # shortcut or runs git there, a game it didn't see being made needs a yes, once.
    foreach ($g in (Get-Settings).Games) { if ($g.Path.ToLower() -eq $Dir.ToLower() -and $g.Trusted) { return $true } }
    $msg = "Where did this game folder come from?`n`n$Name`n$Dir`n`n" +
        "Claude follows the settings inside a game's folder, and they can run programs on your PC without asking. " +
        "That doesn't depend on who made the game or whether it's published: a folder from someone else could steal your Claude or Roblox sign-in, or install something harmful.`n`n" +
        "Did you make this game yourself, on this PC or another PC of yours?`n`n" +
        "- Yes: it's yours. You won't be asked again for this game.`n" +
        "- No: it came from someone else (a download, a ZIP, a friend's copy, or a link from a video or Discord). Don't use it, even if someone told you to press Yes."
    if (-not (Confirm-Box 'Where did this game come from?' $msg)) { return $false }
    Set-GameSetting $Dir 'Trusted' $true
    $true
}

function Get-GameRemote([string]$Dir) {
    $s = Get-Settings
    foreach ($g in $s.Games) { if ($g.Path.ToLower() -eq $Dir.ToLower()) { return [bool]$g.Remote } }
    [bool]$s.RemoteDefault
}

function Get-GameInfo([string]$Dir, [switch]$NoGit) {
    # -NoGit for a game that isn't trusted yet: a folder's .git\config can make git run programs
    $kind = $null
    if (Test-Path -LiteralPath $Dir -PathType Container) { $kind = Get-GameKind $Dir }
    $name = Split-Path -Leaf $Dir
    $cm = Join-Path $Dir 'CLAUDE.md'
    if ($kind -and (Test-Path -LiteralPath $cm)) {
        $title = '^# (.+?) ' + [char]0x2014 + ' rules for Claude'
        foreach ($line in [IO.File]::ReadAllLines($cm)) {
            if ($line -match $title) {
                if ($Matches[1] -notmatch '\{\{') { $name = $Matches[1].Trim() }
                break
            }
        }
    }
    $done = 0; $todo = 0; $next = ''
    if ($kind -eq 'game') {
        $files = @(Get-ChildItem -LiteralPath $Dir -File -Filter '*.md' | Where-Object { $_.Name -match '^\d\d_.+\.md$' } | Sort-Object Name)
        foreach ($f in $files) {
            foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
                if ($line -match '^\s*- \[[xX]\]') { $done++ }
                elseif ($line -match '^\s*- \[ \]\s*(.+)$') {
                    $todo++
                    if (-not $next) { $next = ($Matches[1] -replace '[*`]', '').Trim() }
                }
            }
        }
        if ($next.Length -gt 160) { $next = $next.Substring(0, 157) + '...' }
    }
    $handoff = $false; $saved = ''; $gh = ''
    if ($kind -and -not $NoGit -and (Find-Exe git) -and (Test-Path -LiteralPath (Join-Path $Dir '.git'))) {
        $r = Invoke-Quiet git "-C `"$Dir`" log -30 --format=%B%x1e"
        if ($r -and $r.Code -eq 0) {
            # the newest commit that mentions HANDOFF decides (handoff skill): open unless it says HANDOFF CLOSED
            foreach ($msg in $r.Out.Split([char]0x1e)) {
                if ($msg -match 'HANDOFF') { $handoff = ($msg -notmatch 'HANDOFF CLOSED'); break }
            }
        }
        $l = Invoke-Quiet git "-C `"$Dir`" log -1 --format=%cr"
        if ($l -and $l.Code -eq 0) { $saved = $l.Out.Trim() }
        $o = Invoke-Quiet git "-C `"$Dir`" remote get-url origin"
        if ($o -and $o.Code -eq 0) {
            $u = $o.Out.Trim()
            if ($u -match '^https://github\.com/([^/\s]+)/([^/\s]+?)(\.git)?/?$') { $gh = "https://github.com/$($Matches[1])/$($Matches[2])" }
            elseif ($u -match '^git@github\.com:([^/\s]+)/([^/\s]+?)(\.git)?$') { $gh = "https://github.com/$($Matches[1])/$($Matches[2])" }
        }
    }
    [pscustomobject]@{
        Path = $Dir; Kind = $kind; Name = $name; Done = $done; Todo = $todo; Next = $next
        Waiting = ($next -match 'HUMAN CHECK'); Handoff = $handoff; Saved = $saved; GitHub = $gh
    }
}

function Set-GameSetting([string]$Dir, [string]$Field, $Value) {
    $s = Get-Settings
    $hit = $false
    foreach ($g in $s.Games) { if ($g.Path.ToLower() -eq $Dir.ToLower()) { $g.$Field = $Value; $hit = $true } }
    if (-not $hit) {
        $g = [pscustomobject]@{ Path = $Dir; Remote = $s.RemoteDefault; Hidden = $false; Trusted = $false }
        $g.$Field = $Value
        $s.Games += $g
    }
    Save-Settings $s
}

function Get-GamePlaceId([string]$Dir) {
    # the place id is written into the game's save-game skill at its first Save to Roblox
    $f = Join-Path $Dir '.claude\skills\save-game\SKILL.md'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    foreach ($line in [IO.File]::ReadAllLines($f)) {
        if ($line -match '^Place id: `(\d{1,20})`') { return $Matches[1] }
    }
    $null
}

function Get-UniverseId([string]$PlaceId) {
    # the game's universe (experience) id, which Studio needs with the place id. From Roblox's public API, sending
    # only the place id (the same lookup as the template's open-studio skill). $null when offline or unknown.
    if ($PlaceId -notmatch '^\d{1,20}$') { return $null }
    $json = Get-WebBytes "https://apis.roblox.com/universes/v1/places/$PlaceId/universe" 15 4096
    if (-not $json) { return $null }
    try { $u = "$(([Text.Encoding]::UTF8.GetString($json) | ConvertFrom-Json).universeId)" } catch { return $null }
    if ($u -match '^\d{1,20}$') { return $u }
    $null
}

function Initialize-ZipType {
    if ('RGT.Zip' -as [type]) { return }
    Add-Type -ReferencedAssemblies System.IO.Compression, System.IO.Compression.FileSystem -TypeDefinition @'
using System.IO.Compression;
using System.Threading.Tasks;
namespace RGT {
    public static class Zip {
        public static Task Make(string dir, string file) {
            return Task.Run(() => ZipFile.CreateFromDirectory(dir, file, CompressionLevel.Optimal, true));
        }
    }
}
'@
}

function Save-GameZip([string]$Dir, [string]$Name, [string]$To = '') {
    # a dated ZIP of the whole game folder (its git history and the Studio backup file included), for people
    # without the GitHub backup. The zipping runs on another thread so the window keeps drawing.
    # -To skips the save dialog (the tests use it).
    $zip = $To
    if (-not $zip) {
        $d = New-Object System.Windows.Forms.SaveFileDialog
        $d.Title = "Back up $Name"
        $d.Filter = 'ZIP file (*.zip)|*.zip'
        $d.FileName = (Get-CleanFileName $Name) + ' backup ' + (Get-Date -Format 'yyyy-MM-dd') + '.zip'
        $d.InitialDirectory = [Environment]::GetFolderPath('MyDocuments')
        $d.OverwritePrompt = $true
        if ($d.ShowDialog($script:Form) -ne 'OK') { return }
        $zip = $d.FileName
    }
    if (Test-Inside $zip $Dir) { Show-Info 'Save the backup outside the game folder, for example in Documents.'; return }
    Initialize-ZipType
    Set-Busy $true "Backing up $Name... a big game can take a minute."
    $err = $null
    try {
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
        $task = [RGT.Zip]::Make($Dir, $zip)
        while (-not $task.IsCompleted) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
        if ($task.IsFaulted) { $err = $task.Exception.InnerException.Message }
    } catch { $err = $_.Exception.Message } finally { Set-Busy $false '' }
    if ($err) {
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue }
        Show-Info "The backup didn't finish: $err`n`nClose Roblox Studio and any Claude window for this game, then try again."
        return
    }
    $mb = [Math]::Round((Get-Item -LiteralPath $zip).Length / 1MB, 1)
    Show-Info "$Name is backed up ($mb MB):`n$zip`n`nTo use it, unzip it and press Add a game folder on My games. Keep it somewhere safe, like a USB stick or a cloud drive, and don't share it: it holds your game's server scripts."
}

function Get-CleanFileName([string]$Name) {
    # a game name made safe to use in a file name
    $n = ($Name -replace '[\/:*?"<>|]', '').Trim()
    if (-not $n) { $n = 'Game' }
    $n
}

function Open-GameInStudio([string]$Dir) {
    # opens the game's cloud save in Roblox Studio, like the template's open-studio skill
    $placeId = Get-GamePlaceId $Dir
    if (-not $placeId) { Show-Info "This game hasn't been saved to Roblox yet, so Studio can't open it from there. Claude saves it during setup."; return }
    $exe = Find-Studio
    if (-not $exe) { Show-Info 'Roblox Studio is not installed. Install it from page 1.'; return }
    if (Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue) {
        if (-not (Confirm-Box 'Open in Studio' "Roblox Studio is already open. If this game is open in it, use that window.`n`nOpen the game in another Studio window?")) { return }
    }
    Set-Busy $true 'Opening the game in Roblox Studio...'
    try { $universeId = Get-UniverseId $placeId } finally { Set-Busy $false '' }
    if (-not $universeId) { Show-Info "Couldn't get the game's details from Roblox. Check the internet connection and try again."; return }
    Start-Process -FilePath $exe.FullName -ArgumentList '-task', 'EditPlace', '-placeId', $placeId, '-universeId', $universeId
    $script:StatusLabel.Text = 'Roblox Studio is opening the game. Sign in to Studio if it asks.'
}

function Get-WebBytes([string]$Url, [int]$TimeoutSec = 15, [int]$MaxBytes = 2097152) {
    # downloads a small file without freezing the window; $null on any failure
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $wc = New-Object System.Net.WebClient
        $wc.Headers['User-Agent'] = 'RobloxGameMaker'
        $task = $wc.DownloadDataTaskAsync($Url)
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        # keeps the window's messages moving while it waits. Always, not only with the main window open: once any
        # window part exists, the download finishes through those messages, so waiting without them never ends.
        while (-not $task.Wait(100)) {
            [System.Windows.Forms.Application]::DoEvents()
            if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { $wc.CancelAsync(); return $null }
        }
        $b = $task.Result
        if (-not $b -or $b.Length -gt $MaxBytes) { return $null }
        return ,$b
    } catch { return $null }
}

function Get-WebStatus([string]$Url, [int]$TimeoutSec = 15) {
    # asks for a page without following a redirect and without freezing the window: Status (the HTTP code, 0 when
    # nothing answered) and Location (where a redirect points, or '')
    $out = [pscustomobject]@{ Status = 0; Location = '' }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $q = [Net.HttpWebRequest]::Create($Url)
        $q.Method = 'HEAD'
        $q.AllowAutoRedirect = $false
        $q.UserAgent = 'RobloxGameMaker'
        $task = $q.GetResponseAsync()
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $task.IsCompleted) {
            if ($script:Form) { [System.Windows.Forms.Application]::DoEvents() }
            if ($sw.Elapsed.TotalSeconds -gt $TimeoutSec) { $q.Abort(); return $out }
            Start-Sleep -Milliseconds 100
        }
        $r = $null
        if ($task.IsFaulted) {
            $e = $task.Exception.InnerException
            if ($e -is [Net.WebException] -and $e.Response) { $r = $e.Response }
        } else { $r = $task.Result }
        if ($r) {
            $out.Status = [int]$r.StatusCode
            $out.Location = "$($r.Headers['Location'])"
            $r.Close()
        }
    } catch {}
    $out
}

function Read-ImageFile([string]$Path) {
    # loads a picture without keeping the file locked
    try {
        $ms = New-Object System.IO.MemoryStream(, [IO.File]::ReadAllBytes($Path))
        $img = [System.Drawing.Image]::FromStream($ms)
        $copy = New-Object System.Drawing.Bitmap($img)
        $img.Dispose(); $ms.Dispose()
        return $copy
    } catch { return $null }
}

function Test-GameIconOld([string]$PlaceId) {
    # $true when the saved icon is missing or more than a day old
    $file = Join-Path (Join-Path $AppHome 'icons') "$PlaceId.png"
    -not (Test-Path -LiteralPath $file) -or ((Get-Date) - (Get-Item -LiteralPath $file).LastWriteTime).TotalHours -ge 24
}

function Get-GameIcon([string]$PlaceId, [switch]$Fresh, [switch]$SavedOnly) {
    # The game's icon from Roblox's public thumbnails service. Sends only the place id. The picture is cached
    # for a day in %LOCALAPPDATA%\Roblox Game Maker\icons. $null when there is no icon yet (or no internet).
    # -SavedOnly: the saved picture, however old, without going online.
    if (-not $PlaceId) { return $null }
    $dir = Join-Path $AppHome 'icons'
    $file = Join-Path $dir "$PlaceId.png"
    $cached = Test-Path -LiteralPath $file
    if ($SavedOnly) { if ($cached) { return Read-ImageFile $file }; return $null }
    if ($cached -and -not $Fresh -and ((Get-Date) - (Get-Item -LiteralPath $file).LastWriteTime).TotalHours -lt 24) { return Read-ImageFile $file }
    $json = Get-WebBytes "https://thumbnails.roblox.com/v1/places/gameicons?placeIds=$PlaceId&size=150x150&format=Png&isCircular=false" 15 65536
    $url = $null
    if ($json) {
        try {
            $d = ([Text.Encoding]::UTF8.GetString($json) | ConvertFrom-Json).data | Select-Object -First 1
            if ($d -and $d.state -eq 'Completed') { $url = "$($d.imageUrl)" }
        } catch {}
    }
    # only pictures from Roblox's own image servers
    if ($url -and $url -match '^https://[a-z0-9-]+\.rbxcdn\.com/') {
        $png = Get-WebBytes $url 15
        if ($png) {
            try {
                $ms = New-Object System.IO.MemoryStream(, $png)
                $img = [System.Drawing.Image]::FromStream($ms)   # throws if it isn't a picture
                New-Item -ItemType Directory -Force -Path $dir | Out-Null
                $img.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
                $img.Dispose(); $ms.Dispose()
                return Read-ImageFile $file
            } catch {}
        }
    }
    if ($cached) { return Read-ImageFile $file }
    $null
}

function Update-MovedPaths([string]$Old, [string]$New) {
    # Setup wrote the game's folder path into some of its files (fill-placeholders.ps1). Swap it for the new one,
    # in the same kinds of text files, written the three ways a path appears: C:\x, C:/x and C:\\x (in JSON).
    $exts = '.md', '.txt', '.json', '.luau', '.lua', '.ps1', '.py'
    $forms = @(
        @($Old, $New),
        @($Old.Replace('\', '/'), $New.Replace('\', '/')),
        @($Old.Replace('\', '\\'), $New.Replace('\', '\\'))
    )
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $changed = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $New -Recurse -File -ErrorAction SilentlyContinue)) {
        if ($exts -notcontains $f.Extension.ToLower()) { continue }
        if ($f.FullName -match '\\\.git\\') { continue }
        $text = [IO.File]::ReadAllText($f.FullName)
        $out = $text
        # the JSON form first, so its double backslashes aren't half-replaced by the plain form
        foreach ($p in @($forms[2], $forms[0], $forms[1])) {
            # only the whole folder name: C:\Games\Kart must not also change C:\Games\Karts
            $out = [regex]::Replace($out, [regex]::Escape($p[0]) + '(?![A-Za-z0-9_.-])', $p[1].Replace('$', '$$'), 'IgnoreCase')
        }
        if ($out -ne $text) {
            [IO.File]::WriteAllText($f.FullName, $out, $utf8)
            $changed += $f.FullName.Substring($New.Length + 1)
        }
    }
    $changed
}

function Update-MovedShortcuts([string]$Old, [string]$New, [string]$Desk = [Environment]::GetFolderPath('Desktop')) {
    # desktop "Keep Building" shortcuts that point at the old folder
    $n = 0
    $desk = $Desk
    $sh = New-Object -ComObject WScript.Shell
    foreach ($f in @(Get-ChildItem -LiteralPath $desk -Filter '*.lnk' -ErrorAction SilentlyContinue)) {
        try {
            $l = $sh.CreateShortcut($f.FullName)
            $hit = $false
            foreach ($prop in 'TargetPath', 'Arguments', 'WorkingDirectory') {
                $v = "$($l.$prop)"
                if ($v.IndexOf($Old, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    $l.$prop = [regex]::Replace($v, [regex]::Escape($Old), $New.Replace('$', '$$'), 'IgnoreCase')
                    $hit = $true
                }
            }
            if ($hit) { $l.Save(); $n++ }
        } catch {}
    }
    $n
}

function Move-Game([string]$Dir) {
    $info = Get-GameInfo $Dir -NoGit
    if ($info.Kind -ne 'game') { Show-Info "Only a finished game folder can be moved here: $Dir"; return }
    # the move runs git in the folder
    if (-not (Confirm-GameTrusted $Dir $info.Name)) { return }
    $open = $script:Launched[$Dir.ToLower()]
    if ($open -and -not $open.HasExited) { Show-Info "Close the Claude window for $($info.Name) first (type /exit in it), then move the folder."; return }
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = "Choose where to move $($info.Name). Its folder ($(Split-Path -Leaf $Dir)) goes inside the folder you pick."
    $d.ShowNewFolderButton = $true
    if ($d.ShowDialog($script:Form) -ne 'OK') { return }
    $parent = $d.SelectedPath.TrimEnd('\')
    $dest = Join-Path $parent (Split-Path -Leaf $Dir)
    if ($dest.Contains('%') -or $dest.Contains(';')) { Show-Info 'Pick a folder whose path has no % or ; in it.'; return }
    if ($dest -notmatch '^[A-Za-z]:\\') { Show-Info 'Pick a folder on this PC, for example in Documents.'; return }
    if (Test-Inside $dest $Dir) { Show-Info "That folder is inside the game's own folder. Pick a folder outside it."; return }
    if ((Test-Inside $dest $AppHome) -or ($script:Template -and (Test-Inside $dest $script:Template))) { Show-Info 'Pick a folder outside the template, for example in Documents.'; return }
    if (Test-Inside $dest (Join-Path $env:USERPROFILE '.claude')) { Show-Info "That folder holds Claude's own settings and sign-in. Pick another one, for example in Documents."; return }
    if (Test-Path -LiteralPath $dest) { Show-Info "There is already a folder called $(Split-Path -Leaf $Dir) there:`n$dest`n`nPick another place."; return }
    $msg = "Move $($info.Name)?`n`nFrom: $Dir`nTo:   $dest`n`n" +
        "Close Roblox Studio and any Claude or File Explorer window using this folder first.`n`n" +
        "The game's files, progress and git history all move with it. The app then updates the folder path written in the game's files, its desktop shortcut (if it has one) and this list. " +
        "The next time Claude starts there, it asks whether you trust the folder again: choose Yes."
    if (-not (Confirm-Box 'Move the game folder' $msg)) { return }

    Set-Busy $true "Moving $($info.Name)..."
    try { $r = Invoke-GameMove $Dir $dest $parent } finally { Set-Busy $false '' }
    if ($r.Ok) { Show-Info $r.Text 'Game moved' } else { Show-Info $r.Text 'The game was not moved' }
}

function Invoke-GameMove([string]$Dir, [string]$dest, [string]$parent) {
    # the move itself, with no dialogs (Move-Game asks first). Returns Ok and the Text to show.
    $info = Get-GameInfo $Dir
    $fail = { param($m) [pscustomobject]@{ Ok = $false; Text = $m } }
    try {
        $sameDrive = ([IO.Path]::GetPathRoot($Dir)).ToLower() -eq ([IO.Path]::GetPathRoot($dest)).ToLower()
        if ($sameDrive) {
            try { [IO.Directory]::Move($Dir, $dest) }
            catch {
                return & $fail "It couldn't be moved, and nothing was changed.`n`n$($_.Exception.Message)`n`nClose Roblox Studio and any Claude or File Explorer window using the folder, then try again."
            }
        } else {
            # another drive: copy, check every file arrived, and only then delete the old folder
            $r = Invoke-Quiet robocopy "`"$Dir`" `"$dest`" /E /COPY:DAT /DCOPY:T /R:1 /W:1 /NFL /NDL /NJH /NJS /NP" 3600
            $srcFiles = @(Get-ChildItem -LiteralPath $Dir -Recurse -File -Force -ErrorAction SilentlyContinue)
            $dstFiles = @(Get-ChildItem -LiteralPath $dest -Recurse -File -Force -ErrorAction SilentlyContinue)
            $srcSize = ($srcFiles | Measure-Object Length -Sum).Sum
            $dstSize = ($dstFiles | Measure-Object Length -Sum).Sum
            if (-not $r -or $r.Code -ge 8 -or $srcFiles.Count -ne $dstFiles.Count -or $srcSize -ne $dstSize) {
                return & $fail "The copy to the new place didn't finish, so the game stays where it was:`n$Dir`n`nThe half-made copy is in:`n$dest`n`nYou can delete that copy, then try again."
            }
            $leftover = $false
            try { Remove-Item -LiteralPath $Dir -Recurse -Force } catch { $leftover = $true }
        }
        $changed = @(Update-MovedPaths $Dir $dest)
        $committed = $false
        if ($changed.Count -and (Find-Exe git) -and (Test-Path -LiteralPath (Join-Path $dest '.git'))) {
            $tracked = @()
            foreach ($c in $changed) {
                $t = Invoke-Quiet git "-C `"$dest`" ls-files --error-unmatch -- `"$c`""
                if ($t -and $t.Code -eq 0) { $tracked += $c }
            }
            if ($tracked.Count) {
                $list = ($tracked | ForEach-Object { "`"$_`"" }) -join ' '
                $cm = Invoke-Quiet git "-C `"$dest`" commit -q -m `"moved the game folder`" -m `"new folder: $dest`" -- $list" 60
                $committed = ($cm -and $cm.Code -eq 0)
            }
        }
        $links = Update-MovedShortcuts $Dir $dest
        $s = Get-Settings
        foreach ($g in $s.Games) { if ($g.Path.ToLower() -eq $Dir.ToLower()) { $g.Path = $dest; $g.Hidden = $false } }
        if (-not ($s.Parents | Where-Object { $_.ToLower() -eq $parent.ToLower() })) { $s.Parents += $parent }
        Save-Settings $s
        $t = "$($info.Name) is now in:`n$dest"
        if ($changed.Count) {
            $t += "`n`nThe folder path was updated in $($changed.Count) of its files"
            if ($committed) { $t += ' (saved in its git history as "moved the game folder").' } else { $t += '. Claude saves that change in git with its next commit.' }
        }
        if ($links) { $t += "`n`nUpdated $links desktop shortcut(s)." }
        if ($leftover) { $t += "`n`nThe old folder couldn't be deleted completely. Delete it yourself once nothing is using it:`n$Dir" }
        $t += "`n`nThe next time Claude starts there, it asks whether you trust the folder: choose Yes."
        return [pscustomobject]@{ Ok = $true; Text = $t }
    } catch {
        return & $fail "Something went wrong while moving: $($_.Exception.Message)"
    }
}

function Get-SafeName([string]$Name) { ($Name -replace '[\\/:*?"<>|&^%]', '').Trim() }

function Start-Building([string]$Dir) {
    $claude = Find-Exe claude
    if (-not $claude) { Show-Info 'Claude Code was not found. Check page 1.'; return }
    if ($Dir.Contains('%')) { Show-Info "This game's folder has a % in its path, so Claude can't be started there. Move the folder somewhere without one: $Dir"; return }
    $info = Get-GameInfo $Dir -NoGit
    if ($info.Kind -ne 'game') { Show-Info "This folder isn't a finished game project: $Dir"; return }
    if (-not (Confirm-GameTrusted $Dir $info.Name)) { return }
    $old = $script:Launched[$Dir.ToLower()]
    if ($old -and -not $old.HasExited) {
        $msg = "A Claude window for $($info.Name) is already open (opened from here).`n`nTwo Claude windows on one game would both use Studio and get in each other's way. Open another one anyway?"
        if (-not (Confirm-Box 'Already building' $msg)) { return }
    }
    $line = Get-BuildCommand $Dir $info.Name (Get-GameRemote $Dir) $claude
    $script:Launched[$Dir.ToLower()] = Start-Process -FilePath (Join-Path $env:WINDIR 'System32\cmd.exe') -ArgumentList $line -WorkingDirectory $Dir -PassThru
}

function Get-BuildCommand([string]$Dir, [string]$Name, [bool]$Remote, [string]$Claude) {
    # cmd.exe's arguments for Keep building, and for the game's Keep Building shortcut. Claude by its full path:
    # cmd looks in the current folder (the game folder) before PATH, so a bare "claude" could run a file from there.
    $safe = Get-SafeName $Name
    $rc = ''
    if ($Remote) { $rc = " --remote-control `"$safe`"" }
    "/s /k `"title Claude - $safe && cd /d `"$Dir`" && `"$Claude`"$rc `"read instructions.md and continue`"`""
}

function New-GameShortcut([string]$Dir) {
    # made here rather than by the game's tools\make-shortcuts.ps1, so this button never runs a script from a game folder
    $info = Get-GameInfo $Dir -NoGit
    if ($info.Kind -ne 'game') { Show-Info "This folder isn't a finished game project: $Dir"; return }
    if (-not (Confirm-GameTrusted $Dir $info.Name)) { return }
    if ($Dir.Contains('%')) { Show-Info "This game's folder has a % in its path, so a shortcut can't start Claude there. Move the folder somewhere without one: $Dir"; return }
    $claude = Find-Exe claude
    if (-not $claude) { Show-Info 'Claude Code was not found. Check page 1.'; return }
    $safe = Get-SafeName $info.Name
    try {
        $file = Join-Path ([Environment]::GetFolderPath('Desktop')) "$safe - Keep Building.lnk"
        $sh = New-Object -ComObject WScript.Shell
        $l = $sh.CreateShortcut($file)
        $l.TargetPath = Join-Path $env:WINDIR 'System32\cmd.exe'
        $l.Arguments = Get-BuildCommand $Dir $info.Name (Get-GameRemote $Dir) $claude
        $l.WorkingDirectory = $Dir
        $l.IconLocation = "$claude,0"
        $l.Description = "Claude Code for $safe (continues the next task)"
        $l.Save()
        Show-Info "Made a desktop shortcut:`n$file"
    } catch {
        Show-Info "The shortcut couldn't be made. $($_.Exception.Message)"
    }
}

function Add-GameFolder {
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = 'Choose a game folder made from the template (it has instructions.md and CLAUDE.md in it)'
    $d.ShowNewFolderButton = $false
    if ($d.ShowDialog($script:Form) -ne 'OK') { return }
    $p = $d.SelectedPath.TrimEnd('\')
    if (-not (Get-GameKind $p)) { Show-Info "That folder isn't a game made from the template. A game folder has instructions.md and CLAUDE.md in it.`n`n$p"; return }
    Set-GameSetting $p 'Hidden' $false
}

function S([double]$n) { [int][Math]::Round($n * $script:Scale) }

function New-Label([string]$Text, [int]$Width = 0, [switch]$Bold, [float]$Size = 0) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $Text
    $l.AutoSize = $true
    if ($Width -gt 0) { $l.MaximumSize = New-Object System.Drawing.Size($Width, 0) }
    if ($Bold -or $Size -gt 0) {
        $style = [System.Drawing.FontStyle]::Regular
        if ($Bold) { $style = [System.Drawing.FontStyle]::Bold }
        $sz = $script:BaseFont.Size
        if ($Size -gt 0) { $sz = F $Size }
        $l.Font = New-Object System.Drawing.Font($script:BaseFont.FontFamily, $sz, $style)
    }
    $l.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 3), (S 3), (S 3))
    $l
}

function New-Button([string]$Text, $Tag = $null) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.AutoSize = $true
    $b.AutoSizeMode = 'GrowAndShrink'
    $b.Padding = New-Object System.Windows.Forms.Padding((S 6), (S 2), (S 6), (S 2))
    $b.UseVisualStyleBackColor = $true
    if ($Tag) {
        $b.Tag = $Tag
        $b.Add_Click({ param($s, $e) Invoke-ActionSafe $s.Tag })
    }
    $b
}

function New-MainButton([string]$Text, $Tag = $null) {
    # the one button a page is for (Start making my game, Keep building): bigger, bold and filled with blue in both
    # modes, so it stands out from the other buttons (Update-MainButton)
    $b = New-Button $Text $Tag
    $b.Name = 'rgt-main'
    $b.Font = New-Object System.Drawing.Font($script:BaseFont.FontFamily, (F 11), [System.Drawing.FontStyle]::Bold)
    $b.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 4), (S 12), (S 4))
    $b.Add_EnabledChanged({ param($sender, $e) Update-MainButton $sender })
    $b
}

function Update-MainButton($b) {
    # blue while it can be pressed; while it can't, the theme's plain button colours, so it looks switched off
    $blue = [System.Drawing.Color]::FromArgb(0, 95, 184)
    $b.FlatStyle = 'Flat'
    $b.UseVisualStyleBackColor = $false
    if ($b.Enabled) {
        $b.BackColor = $blue
        $b.ForeColor = [System.Drawing.Color]::White
        $b.FlatAppearance.BorderColor = $blue
        $b.FlatAppearance.MouseOverBackColor = [System.Drawing.Color]::FromArgb(0, 112, 214)
        $b.FlatAppearance.MouseDownBackColor = [System.Drawing.Color]::FromArgb(0, 78, 152)
    } else {
        $b.BackColor = $script:Palette.Surface
        $b.ForeColor = $script:Palette.Text
        $b.FlatAppearance.BorderColor = $script:Palette.Border
    }
}

function Show-MoreMenu($Button, $Items) {
    # a small menu under a "More" button. $Items holds Act entries, and $null for a dividing line. It is made
    # each time it opens, so it has the current text size and theme.
    $m = New-Object System.Windows.Forms.ContextMenuStrip
    $m.ShowImageMargin = $false
    $m.Font = $script:BaseFont
    if ($script:Dark) {
        try {
            if (-not ('RGT.MenuColours' -as [type])) {
                Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System.Drawing;
using System.Windows.Forms;
namespace RGT {
    public class MenuColours : ProfessionalColorTable {
        Color back, hover, border;
        public MenuColours(Color b, Color h, Color e) { back = b; hover = h; border = e; UseSystemColors = false; }
        public override Color ButtonSelectedHighlight { get { return hover; } }
        public override Color ButtonSelectedBorder { get { return hover; } }
        public override Color ButtonSelectedGradientBegin { get { return hover; } }
        public override Color ButtonSelectedGradientMiddle { get { return hover; } }
        public override Color ButtonSelectedGradientEnd { get { return hover; } }
        public override Color MenuItemPressedGradientBegin { get { return border; } }
        public override Color MenuItemPressedGradientEnd { get { return border; } }
        public override Color ToolStripDropDownBackground { get { return back; } }
        public override Color MenuBorder { get { return border; } }
        public override Color MenuItemBorder { get { return hover; } }
        public override Color MenuItemSelected { get { return hover; } }
        public override Color MenuItemSelectedGradientBegin { get { return hover; } }
        public override Color MenuItemSelectedGradientEnd { get { return hover; } }
        public override Color ImageMarginGradientBegin { get { return back; } }
        public override Color ImageMarginGradientMiddle { get { return back; } }
        public override Color ImageMarginGradientEnd { get { return back; } }
        public override Color SeparatorDark { get { return border; } }
        public override Color SeparatorLight { get { return back; } }
    }
}
'@
            }
            $P = $script:Palette
            $m.Renderer = New-Object System.Windows.Forms.ToolStripProfessionalRenderer((New-Object RGT.MenuColours($P.Surface, $P.Hover, $P.Border)))
            $m.BackColor = $P.Surface
            $m.ForeColor = $P.Text
        } catch {}
    }
    foreach ($a in $Items) {
        if ($null -eq $a) { [void]$m.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)); continue }
        $it = New-Object System.Windows.Forms.ToolStripMenuItem($a.Text)
        $it.Tag = $a
        if ($script:Dark) { $it.ForeColor = $script:Palette.Text }
        $it.Add_Click({ param($sender, $e) Invoke-ActionSafe $sender.Tag })
        [void]$m.Items.Add($it)
    }
    $m.Show($Button, (New-Object System.Drawing.Point(0, $Button.Height)))
}

function Set-RowCentred($Flow) {
    # A side-by-side row lines its controls up by their top edges, and boxes, buttons, tick boxes and text are
    # different heights. This moves each one down so they share the row's middle line, again whenever the row is
    # laid out (the heights change with the screen scale and the theme).
    $Flow.Add_Layout({ param($sender, $e) Update-RowCentre $sender })
    Update-RowCentre $Flow
}

function Update-RowCentre($Flow) {
    $h = 0
    foreach ($c in $Flow.Controls) { $h = [Math]::Max($h, $c.Height) }
    $base = S 3
    foreach ($c in $Flow.Controls) {
        $gap = $h - $c.Height
        $top = $base + [Math]::Floor($gap / 2)
        $bottom = $base + $gap - [Math]::Floor($gap / 2)
        if ($c.Margin.Top -ne $top -or $c.Margin.Bottom -ne $bottom) {
            $c.Margin = New-Object System.Windows.Forms.Padding($c.Margin.Left, $top, $c.Margin.Right, $bottom)
        }
    }
}

function New-Flow([string]$Direction = 'TopDown') {
    $f = New-Object System.Windows.Forms.FlowLayoutPanel
    $f.FlowDirection = $Direction
    $f.WrapContents = $false
    $f.AutoSize = $true
    $f.AutoSizeMode = 'GrowAndShrink'
    $f.Margin = New-Object System.Windows.Forms.Padding(0)
    $f
}

function Get-Glyph([string]$State) {
    switch ($State) {
        'ok'   { return [string][char]0x2714 }
        'bad'  { return [string][char]0x2716 }
        'warn' { return '!' }
        default { return [string][char]0x25CB }
    }
}
function Get-StateColour([string]$State, $Dark = $script:Dark) {
    # brighter versions in dark mode, so they stay easy to read on the dark background
    if ($Dark) {
        switch ($State) {
            'ok'   { return [System.Drawing.Color]::FromArgb(90, 205, 125) }
            'bad'  { return [System.Drawing.Color]::FromArgb(255, 115, 115) }
            'warn' { return [System.Drawing.Color]::FromArgb(255, 175, 70) }
            default { return [System.Drawing.Color]::FromArgb(115, 175, 255) }
        }
    }
    switch ($State) {
        'ok'   { return [System.Drawing.Color]::FromArgb(0, 135, 60) }
        'bad'  { return [System.Drawing.Color]::FromArgb(200, 30, 30) }
        'warn' { return [System.Drawing.Color]::FromArgb(200, 110, 0) }
        default { return [System.Drawing.Color]::FromArgb(40, 100, 200) }
    }
}

# ---------------------------------------------------------------- light and dark mode
# The Theme box (bottom right of the window) picks Match Windows, Light or Dark; it is kept in settings.json, like
# the Text size box next to it (Normal or Large: Set-TextSize).
# Light mode is Windows' own colours. Message boxes, the folder picker and scroll bars are drawn by Windows and stay
# light (Windows has no supported way to make them dark in a program like this).

function Test-WindowsDark {
    # Windows' choice for apps: Settings > Personalisation > Colours > Choose your mode
    try { (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme -eq 0 } catch { $false }
}

function Update-ThemeChoice {
    $script:ThemeChoice = 'system'
    try { $script:ThemeChoice = (Get-Settings).Theme } catch {}
    $script:Dark = ($script:ThemeChoice -eq 'dark') -or ($script:ThemeChoice -eq 'system' -and (Test-WindowsDark))
    $c = { param($r, $g, $b) [System.Drawing.Color]::FromArgb($r, $g, $b) }
    if ($script:Dark) {
        $script:Palette = @{ Back = (& $c 32 32 32); Page = (& $c 43 43 43); Surface = (& $c 58 58 58); Hover = (& $c 74 74 74)
            Text = (& $c 240 240 240); Border = (& $c 95 95 95); Accent = (& $c 115 175 255); Dim = (& $c 155 155 155) }
    } else {
        $script:Palette = @{ Back = [System.Drawing.SystemColors]::Control; Page = [System.Drawing.SystemColors]::Window
            Surface = [System.Drawing.SystemColors]::Window; Hover = (& $c 229 241 251); Text = [System.Drawing.SystemColors]::ControlText
            Border = (& $c 204 204 204); Accent = (& $c 0 95 184); Dim = (& $c 115 115 115) }
    }
}

function Set-ThemeChoice([string]$Choice) {
    $s = Get-Settings
    $s.Theme = $Choice
    try { Save-Settings $s } catch {}
    Update-ThemeChoice
    if ($script:Form) { Set-FormTheme $script:Form }
}

function Set-ComboDraw($c) {
    # a drop-down list draws its own items in dark mode: Windows would draw them white
    if ($script:Dark) { $c.DrawMode = 'OwnerDrawFixed' } else { $c.DrawMode = 'Normal' }
    if (-not $script:DrawHooked.Add($c)) { return }
    $c.Add_DrawItem({
        param($sender, $e)
        if ($e.Index -lt 0) { return }
        $back = $sender.BackColor
        if (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) { $back = $script:Palette.Hover }
        $br = New-Object System.Drawing.SolidBrush($back)
        $e.Graphics.FillRectangle($br, $e.Bounds)
        $br.Dispose()
        $flags = [System.Windows.Forms.TextFormatFlags]'VerticalCenter, Left, EndEllipsis'
        [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$sender.Items[$e.Index], $e.Font, $e.Bounds, $sender.ForeColor, $flags)
    })
}

function Set-ControlTheme($c) {
    # colours one control and everything in it. Back and text colours pass down to the controls inside, so mostly
    # only the controls that don't take them from their parent (buttons, boxes, lines) need their own.
    $P = $script:Palette
    $dark = $script:Dark
    # a green, red, orange or blue text switches to this mode's version
    foreach ($st in 'ok', 'bad', 'warn', 'info') {
        if ($c.ForeColor.ToArgb() -eq (Get-StateColour $st (-not $dark)).ToArgb()) { $c.ForeColor = Get-StateColour $st; break }
    }
    if ($c.Name -eq 'rgt-line' -or $c.Name -eq 'rgt-track') {
        $c.BackColor = $P.Border
    } elseif ($c.Name -eq 'rgt-fill') {
        $c.BackColor = Get-StateColour 'ok'
    } elseif ($c.Name -eq 'rgt-page') {
        $c.BackColor = $P.Page
    } elseif ($c.Name -eq 'rgt-nav') {
        # the page buttons: Update-Nav
    } elseif ($c.Name -eq 'rgt-main') {
        Update-MainButton $c
    } elseif ($c -is [System.Windows.Forms.Button]) {
        if ($dark) {
            $c.FlatStyle = 'Flat'
            $c.UseVisualStyleBackColor = $false
            $c.BackColor = $P.Surface
            $c.ForeColor = $P.Text
            $c.FlatAppearance.BorderColor = $P.Border
            $c.FlatAppearance.MouseOverBackColor = $P.Hover
            $c.FlatAppearance.MouseDownBackColor = $P.Border
        } else {
            $c.FlatStyle = 'Standard'
            $c.ResetBackColor()
            $c.ResetForeColor()
            $c.UseVisualStyleBackColor = $true
        }
    } elseif ($c -is [System.Windows.Forms.CheckBox]) {
        if (-not $c.AutoCheck) { $c.ForeColor = $P.Dim }
        # flat in dark mode, so the box itself is dark too
        if ($dark) {
            $c.FlatStyle = 'Flat'
            $c.FlatAppearance.BorderColor = $P.Border
            $c.FlatAppearance.CheckedBackColor = $P.Surface
            $c.FlatAppearance.MouseOverBackColor = $P.Hover
        } else {
            $c.FlatStyle = 'Standard'
        }
    } elseif ($c -is [System.Windows.Forms.TextBox] -or $c -is [System.Windows.Forms.ComboBox]) {
        if ($dark) { $c.BackColor = $P.Surface; $c.ForeColor = $P.Text } else { $c.ResetBackColor(); $c.ResetForeColor() }
        if ($c -is [System.Windows.Forms.ComboBox]) {
            if ($dark) { $c.FlatStyle = 'Flat' } else { $c.FlatStyle = 'Standard' }
            Set-ComboDraw $c
        } else {
            if ($dark) { $c.BorderStyle = 'FixedSingle' } else { $c.BorderStyle = 'Fixed3D' }
        }
    }
    foreach ($k in $c.Controls) { Set-ControlTheme $k }
}

function Set-TitleBarTheme($Form) {
    $on = [int]$script:Dark
    # 20 is the dark title bar on Windows 11 and Windows 10 20H1 or newer, 19 on older Windows 10
    if ([RGT.Native]::DwmSetWindowAttribute($Form.Handle, 20, [ref]$on, 4) -ne 0) {
        [void][RGT.Native]::DwmSetWindowAttribute($Form.Handle, 19, [ref]$on, 4)
    }
}

function Set-FormTheme($Form) {
    $P = $script:Palette
    if ($script:Dark) { $Form.BackColor = $P.Back; $Form.ForeColor = $P.Text } else { $Form.ResetBackColor(); $Form.ResetForeColor() }
    Set-ControlTheme $Form
    if ($Form -eq $script:Form) { Update-Nav }
    if ($Form.IsHandleCreated) {
        Set-TitleBarTheme $Form
        # the title bar only repaints when the window changes size
        if ($Form.WindowState -eq 'Normal') { $w = $Form.Width; $Form.Width = $w + 1; $Form.Width = $w }
    } else {
        $Form.Add_HandleCreated({ param($sender, $e) Set-TitleBarTheme $sender })
    }
}

function Update-Nav {
    # the page names along the top: the open page has the page's colour, so it joins the page like a tab
    $P = $script:Palette
    for ($i = 0; $i -lt $script:NavButtons.Count; $i++) {
        $b = $script:NavButtons[$i]
        if ($i -eq $script:PageIndex) {
            $b.BackColor = $P.Page
            $b.ForeColor = $P.Accent
        } else {
            $b.BackColor = $P.Back
            $b.ForeColor = $P.Text
        }
    }
}

function Update-WrapWidths {
    # Text, lines and button rows are made for a full-size window. In a narrower one each is narrowed to fit (never
    # widened past the width it was made with), so nothing is cut off or needs scrolling sideways. The width it was
    # made with is kept in its Tag.
    if (-not $script:Pages -or $script:PageIndex -ge $script:Pages.Count) { return }
    $page = $script:Pages[$script:PageIndex]
    $right = $page.ClientSize.Width - $page.Padding.Right - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth - (S 8)
    # page 1's text keeps room for the widest set of buttons beside it (a Reserve of 'grid')
    $gridRes = 0
    if ($script:Grid) {
        foreach ($k in $script:Grid.Controls) {
            # the width the buttons need, not the width they have (a too-narrow column cuts them off)
            if ($script:Grid.GetColumn($k) -eq 2) { $gridRes = [Math]::Max($gridRes, $k.PreferredSize.Width + $k.Margin.Horizontal) }
        }
    }
    $stack = New-Object System.Collections.Stack
    foreach ($k in $page.Controls) { $stack.Push($k) }
    while ($stack.Count) {
        $c = $stack.Pop()
        foreach ($k in $c.Controls) { $stack.Push($k) }
        $line = ($c.Name -eq 'rgt-line')
        $fit = ($c.Tag -is [hashtable] -and $c.Tag.ContainsKey('Reserve'))
        if (-not $line -and -not $fit -and $c.MaximumSize.Width -le 0) { continue }
        if ($null -eq $c.Tag) {
            $base = $c.MaximumSize.Width
            if ($line) { $base = $c.Width }
            $c.Tag = @{ Wrap = $base }
        } elseif (-not ($c.Tag -is [hashtable] -and $c.Tag.ContainsKey('Wrap'))) { continue }
        $x = $c.Left
        $p = $c.Parent
        while ($p -and $p -ne $page) { $x += $p.Left; $p = $p.Parent }
        $w = [int][Math]::Max((S 200), [Math]::Min($c.Tag.Wrap, $right - $x))
        if ($fit) {
            $res = $c.Tag.Reserve
            if ($res -eq 'grid') { $res = $gridRes }
            $w = [int][Math]::Max((S 200), [Math]::Min($c.Tag.Wrap, $right - $x - $res))
        }
        if ($fit -and $c -is [System.Windows.Forms.Label]) {
            if ($c.MaximumSize.Width -ne $w) { $c.MaximumSize = New-Object System.Drawing.Size($w, $c.MaximumSize.Height) }
        }
        elseif ($line -or $fit) { if ($c.Width -ne $w) { $c.Width = $w } }
        elseif ($c.MaximumSize.Width -ne $w) { $c.MaximumSize = New-Object System.Drawing.Size($w, $c.MaximumSize.Height) }
    }
}

function Select-Page([int]$Index) {
    # A page that was hidden is laid out again when it is shown: about 20 passes for page 1's rows, each moving
    # controls that are already on screen, which shows as a flicker. So the pages stop drawing (WM_SETREDRAW)
    # until the new page is ready, and it is then drawn once.
    $body = $script:Body
    $pause = $body -and $body.IsHandleCreated
    if ($pause) { [void][RGT.Native]::SendMessage($body.Handle, 0x000B, [IntPtr]::Zero, [IntPtr]::Zero) }
    try {
        $script:PageIndex = $Index
        # the old page goes first, so the two are never shown together
        for ($i = 0; $i -lt $script:Pages.Count; $i++) { if ($i -ne $Index) { $script:Pages[$i].Visible = $false } }
        $script:Pages[$Index].Visible = $true
        Update-Nav
        Update-WrapWidths
    } finally {
        if ($pause) {
            [void][RGT.Native]::SendMessage($body.Handle, 0x000B, [IntPtr]1, [IntPtr]::Zero)
            $body.Refresh()
        }
    }
    if ($Index -eq 1) { Update-StudioLabel }
    if ($Index -eq 2 -and -not $script:Busy) { Show-Games }
}

function Set-CheckUsable($Box, [bool]$On) {
    # A tick box that can't be used yet stays enabled but won't tick, with its text in the theme's dim colour:
    # Windows draws a disabled one's text engraved or dark grey, which can't be read in dark mode.
    $Box.AutoCheck = $On
    $Box.TabStop = $On
    if ($On) { $Box.ResetForeColor() } else { $Box.ForeColor = $script:Palette.Dim }
}

function New-ProgressBar([int]$Done, [int]$Total, [int]$Width) {
    # a thin bar showing how much of a game's checklist is done
    $track = New-Object System.Windows.Forms.Panel
    $track.Name = 'rgt-track'
    $track.Size = New-Object System.Drawing.Size($Width, (S 8))
    $track.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 6), (S 3), (S 3))
    $track.BackColor = $script:Palette.Border
    $fill = New-Object System.Windows.Forms.Panel
    $fill.Name = 'rgt-fill'
    $w = 0
    if ($Total -gt 0) { $w = [int][Math]::Round($Width * [Math]::Min(1.0, $Done / $Total)) }
    $fill.Size = New-Object System.Drawing.Size($w, (S 8))
    $fill.BackColor = Get-StateColour 'ok'
    $track.Controls.Add($fill)
    $track
}

function New-Line([int]$Width) {
    # a thin dividing line in the mode's border colour
    $l = New-Object System.Windows.Forms.Label
    $l.Name = 'rgt-line'
    $l.AutoSize = $false
    $l.Height = [Math]::Max(1, (S 1))
    $l.Width = $Width
    $l.BackColor = $script:Palette.Border
    $l
}

function Show-CheckPlaceholders {
    # one row per check, each saying "Checking..." until Set-CheckRow fills it in
    $g = $script:Grid
    $list = @(Get-CheckList)
    $g.SuspendLayout()
    foreach ($c in @($g.Controls)) { $c.Dispose() }
    $g.Controls.Clear()
    $g.RowStyles.Clear()
    $g.RowCount = $list.Count
    for ($i = 0; $i -lt $list.Count; $i++) {
        [void]$g.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
        Set-CheckRow $i (New-Row $list[$i].Test $list[$i].Name 'checking' 'Checking...' @() -Optional:$list[$i].Optional)
    }
    $g.ResumeLayout()
    $script:Summary.Text = ''
}

function Set-CheckRow([int]$i, $r) {
    # puts one check's row in line $i of page 1, in place of what was there
    $g = $script:Grid
    $g.SuspendLayout()
    foreach ($col in 0, 1, 2) {
        $old = $g.GetControlFromPosition($col, $i)
        if ($old) { $g.Controls.Remove($old); $old.Dispose() }
    }
    $glyph = New-Label (Get-Glyph $r.State)
    $glyph.Font = New-Object System.Drawing.Font('Segoe UI Symbol', (F 13), [System.Drawing.FontStyle]::Bold)
    $glyph.ForeColor = Get-StateColour $r.State
    $text = New-Flow
    $title = $r.Name
    if ($r.Optional) { $title += '   (optional)' }
    # the text column is only as wide as its text, so the buttons sit right beside it
    $tl = New-Label $title (S 620) -Bold
    $dl = New-Label $r.Detail (S 620)
    $dl.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, (S 3), (S 3))
    foreach ($l in $tl, $dl) { $l.Tag = @{ Wrap = (S 620); Reserve = 'grid' } }
    $text.Controls.Add($tl)
    $text.Controls.Add($dl)
    $text.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (S 8))
    $btns = New-Flow 'LeftToRight'
    foreach ($a in $r.Actions) { $btns.Controls.Add((New-Button $a.Text $a)) }
    $g.Controls.Add($glyph, 0, $i)
    $g.Controls.Add($text, 1, $i)
    $g.Controls.Add($btns, 2, $i)
    $g.ResumeLayout()
    Update-WrapWidths
}

function Update-CheckSummary {
    $need = @($script:Results | Where-Object { -not $_.Optional -and $_.State -ne 'ok' }).Count
    if ($need -eq 0) { $script:Summary.Text = 'All set. Go to page 2 to start a new game.' }
    else { $script:Summary.Text = "$need thing(s) still to sort out. Work from the top down: some need the one above them." }
}

function Update-StudioLabel {
    if (Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue) {
        $script:StudioLabel.Text = 'Roblox Studio is open.'
        $script:StudioLabel.ForeColor = Get-StateColour 'ok'
    } else {
        $script:StudioLabel.Text = "Roblox Studio isn't open yet."
        $script:StudioLabel.ForeColor = Get-StateColour 'warn'
    }
}

function Get-GenreIndex {
    # the genre box's first line is "Choose a genre...", so genre k is line k + 1. -1: none chosen yet;
    # $script:Genres.Count: My own idea.
    $script:GenreBox.SelectedIndex - 1
}

function Update-GenreText {
    $i = Get-GenreIndex
    $own = ($i -ge $script:Genres.Count)
    $script:OwnLabel.Visible = $own
    $script:OwnBox.Visible = $own
    if ($i -ge 0 -and -not $own) { $script:GenreDesc.Text = $script:Genres[$i].Desc } else { $script:GenreDesc.Text = '' }
}

function Select-RandomGenre {
    $n = $script:Genres.Count
    if ($n -eq 0) { return }
    $cur = Get-GenreIndex
    do { $pick = Get-Random -Maximum $n } while ($n -gt 1 -and $pick -eq $cur)
    $script:GenreBox.SelectedIndex = $pick + 1
}

function Show-CheckRow([string]$Key) {
    # opens page 1 and scrolls to one check's row (the GitHub note on page 2 uses it)
    Select-Page 0
    $all = @($script:Results)   # in the same order as page 1's rows
    for ($k = 0; $k -lt $all.Count; $k++) {
        if ($all[$k].Key -eq $Key) {
            $c = $script:Grid.GetControlFromPosition(1, $k)
            if ($c) { $script:GridScroll.ScrollControlIntoView($c) }
            return
        }
    }
}

function Update-StartPage {
    if ($script:GenreBox.Items.Count -eq 0 -and $script:Genres.Count -gt 0) {
        [void]$script:GenreBox.Items.Add('Choose a genre...')
        foreach ($x in $script:Genres) { [void]$script:GenreBox.Items.Add($x.Name) }
        [void]$script:GenreBox.Items.Add('My own idea (type it below)')
        $script:GenreBox.SelectedIndex = 0
    }
    # a template the window downloads is always the master copy (it has TEMPLATE_MASTER.txt)
    $script:IsMaster = $true
    if ($script:Template) { $script:IsMaster = Test-Path -LiteralPath (Join-Path $script:Template 'TEMPLATE_MASTER.txt') }
    $script:FolderPanel.Visible = $script:IsMaster
    $script:InPlaceLabel.Visible = ($script:Template -and -not $script:IsMaster)

    $blockers = @()
    foreach ($k in 'git', 'template', 'claude', 'signin') {
        $r = Get-Result $k
        if ($r -and ($r.State -eq 'bad' -or $r.State -eq 'off')) { $blockers += $r.Name }
    }
    $script:StartButton.Enabled = ($blockers.Count -eq 0)
    if ($blockers.Count) { $script:StartNote.Text = 'Finish these on page 1 first: ' + ($blockers -join ', ') + '.' }
    else { $script:StartNote.Text = '' }

    $gh = Get-Result github
    $ghOk = ($gh -and $gh.State -eq 'ok')
    Set-CheckUsable $script:GhCheck $ghOk
    $script:GhGo.Visible = -not $ghOk
    if (-not $ghOk) {
        $script:GhCheck.Checked = $false
        $script:GhNote.Text = 'Needs the GitHub backup from page 1. Without it, the game folder is only on this PC.'
    } else {
        $script:GhNote.Text = 'Keep it private: cheaters could study your game''s server scripts.'
    }
    Update-StudioLabel
}

function Show-Games {
    if (-not $script:Form) { return }
    $flow = $script:GamesFlow
    $W = S 800
    $s = Find-Games
    $games = @($s.Games | Where-Object { -not $_.Hidden })
    $blocked = @()
    foreach ($k in 'git', 'claude', 'signin') {
        $r = Get-Result $k
        if ($r -and ($r.State -eq 'bad' -or $r.State -eq 'off')) { $blocked += $r.Name }
    }
    $later = @()
    $flow.SuspendLayout()
    foreach ($c in @($flow.Controls)) { $c.Dispose() }
    $flow.Controls.Clear()
    if ($blocked) {
        $brow = New-Flow 'LeftToRight'
        $n = New-Label ('Finish these on page 1 before building: ' + ($blocked -join ', ') + '.') ($W - (S 160)) -Bold
        $n.ForeColor = Get-StateColour 'bad'
        $go = New-Button 'Go to page 1'
        $go.Add_Click({ Select-Page 0 })
        $brow.Controls.Add($n)
        $brow.Controls.Add($go)
        Set-RowCentred $brow
        $flow.Controls.Add($brow)
    }
    if (-not $games) {
        $flow.Controls.Add((New-Label 'No games yet. Games you made before can be added with Add a game folder (above).' $W))
        $new = New-MainButton 'Start a new game'
        $new.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 10), (S 3), (S 3))
        $new.Add_Click({ Select-Page 1 })
        $flow.Controls.Add($new)
    }
    # games waiting for you first, then the others by name; unfinished and missing folders last
    $items = @(foreach ($g in $games) {
        $info = Get-GameInfo $g.Path -NoGit:(-not $g.Trusted)
        $rank = 3
        if ($info.Kind -eq 'unfinished') { $rank = 2 }
        if ($info.Kind -eq 'game') { $rank = 1 }
        if ($info.Waiting) { $rank = 0 }
        [pscustomobject]@{ G = $g; I = $info; Rank = $rank; Name = $info.Name }
    }) | Sort-Object Rank, Name
    foreach ($it in $items) {
        $g = $it.G
        $i = $it.I
        # the game's icon from Roblox, or the app's block icon until the game is saved to Roblox and has one
        $head = New-Flow 'LeftToRight'
        $pic = New-Object System.Windows.Forms.PictureBox
        $pic.Size = New-Object System.Drawing.Size((S 64), (S 64))
        $pic.SizeMode = 'Zoom'
        $pic.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 3), (S 10), (S 3))
        $placeId = $null
        $img = $null
        if ($i.Kind -eq 'game') {
            $placeId = Get-GamePlaceId $i.Path
            $img = Get-GameIcon $placeId -SavedOnly
            if ($placeId -and ($script:IconsFresh -or (Test-GameIconOld $placeId))) { $later += [pscustomobject]@{ Pic = $pic; Id = $placeId } }
        }
        if (-not $img) { $img = New-AppBitmap (S 64) }
        $pic.Image = $img
        $names = New-Flow
        $names.Controls.Add((New-Label $i.Name ($W - (S 80)) -Bold -Size 12.5))
        $names.Controls.Add((New-Label $i.Path ($W - (S 80))))
        if ($i.Kind -eq 'game' -and -not $placeId) { $names.Controls.Add((New-Label 'Not saved to Roblox yet: its icon appears here after the first save.' ($W - (S 80)))) }
        if ($i.Kind -and -not $g.Trusted) {
            $u = New-Label "This window didn't see this game being made, so it asks where the folder came from before Claude or a shortcut runs anything in it." ($W - (S 80))
            $u.ForeColor = Get-StateColour 'warn'
            $names.Controls.Add($u)
        }
        $head.Controls.Add($pic)
        $head.Controls.Add($names)
        $flow.Controls.Add($head)
        if (-not $i.Kind) {
            $l = New-Label "The folder isn't there any more, or isn't a game folder. If you moved it, use Add a game folder." $W
            $l.ForeColor = Get-StateColour 'warn'
            $flow.Controls.Add($l)
        } elseif ($i.Kind -eq 'unfinished') {
            $l = New-Label "Setup isn't finished yet. If Claude is still setting it up, let it finish. If setup stopped, delete this folder and start the game again on page 2." $W
            $l.ForeColor = Get-StateColour 'warn'
            $flow.Controls.Add($l)
        } else {
            if ($i.Waiting) {
                $l = New-Label "Waiting for you: $($i.Next)" $W -Bold
                $l.ForeColor = Get-StateColour 'warn'
                $flow.Controls.Add($l)
                $flow.Controls.Add((New-Label 'Press Keep building: Claude tells you what to do for this check.' $W))
            } elseif ($i.Todo -eq 0 -and $i.Done -gt 0) {
                $flow.Controls.Add((New-Label 'Every checklist item is done.' $W -Bold))
            } elseif ($i.Next) {
                $flow.Controls.Add((New-Label "Next: $($i.Next)" $W))
            }
            if ($i.Done + $i.Todo -gt 0) { $flow.Controls.Add((New-ProgressBar $i.Done ($i.Done + $i.Todo) (S 360))) }
            $bits = @()
            if ($i.Done + $i.Todo -gt 0) { $bits += "$($i.Done) of $($i.Done + $i.Todo) checklist items done" }
            if ($i.Saved) { $bits += "last saved $($i.Saved)" }
            if ($bits) { $flow.Controls.Add((New-Label (($bits -join ', ') + '.') $W)) }
            if ($i.Handoff) {
                $flow.Controls.Add((New-Label 'The last session left unfinished work. Claude picks it up first when you press Keep building.' $W))
            }
        }
        # Keep building first and in blue, then the two everyday buttons; the rest are in the More menu
        $row = New-Flow 'LeftToRight'
        $row.WrapContents = $true
        $row.MaximumSize = New-Object System.Drawing.Size($W, 0)
        $more = @()
        if ($i.Kind -eq 'game') {
            $b = New-MainButton 'Keep building' (Act 'Keep building' 'game-build' $i.Path)
            $b.Enabled = (-not $blocked)
            $row.Controls.Add($b)
        }
        if ($placeId) { $row.Controls.Add((New-Button 'Open in Studio' (Act 'Open in Studio' 'game-studio' $i.Path))) }
        if ($i.Kind) { $row.Controls.Add((New-Button 'Open folder' (Act 'Open folder' 'game-folder' $i.Path))) }
        if ($i.Kind -eq 'game' -and (Test-Path -LiteralPath (Join-Path $i.Path 'store_page'))) { $more += Act 'Store page' 'game-store' $i.Path }
        if ($i.GitHub) { $more += Act 'GitHub page' 'game-github' $i.GitHub }
        if ($i.Kind -eq 'game') {
            $more += Act 'Make desktop shortcut' 'game-shortcut' $i.Path
            $more += Act 'Back up to ZIP...' 'game-zip' @{ Path = $i.Path; Name = $i.Name }
            $more += Act 'Move folder...' 'game-move' $i.Path
        }
        if ($more) { $more += $null }
        $more += Act 'Remove from list' 'game-remove' $i.Path
        $mb = New-Button ('More ' + [char]0x25BE)
        $mb.Tag = @{ Items = $more }
        $mb.Add_Click({ param($sender, $e) if (-not $script:Busy) { Show-MoreMenu $sender $sender.Tag.Items } })
        $row.Controls.Add($mb)
        if ($i.Kind -eq 'game') {
            $rc = New-Object System.Windows.Forms.CheckBox
            $rc.Text = 'Remote Control'
            $rc.AutoSize = $true
            $rc.Checked = $g.Remote
            $rc.Tag = $i.Path
            $rc.Margin = New-Object System.Windows.Forms.Padding((S 14), 0, (S 6), 0)
            $rc.Add_CheckedChanged({ param($sender, $e) Set-GameSetting $sender.Tag 'Remote' $sender.Checked })
            $row.Controls.Add($rc)
        }
        Set-RowCentred $row
        $flow.Controls.Add($row)
        $line = New-Line $W
        $line.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 10), (S 3), (S 10))
        $flow.Controls.Add($line)
    }
    $flow.ResumeLayout()
    Update-WrapWidths
    # new icons are fetched after the page is on screen, so a slow connection doesn't hold the page up. A newer
    # Show-Games (Refresh, Remove from list) starts a new round and this one stops.
    if ($later) {
        $round = ++$script:IconRound
        $fresh = [bool]$script:IconsFresh
        [System.Windows.Forms.Application]::DoEvents()
        foreach ($x in $later) {
            if ($round -ne $script:IconRound -or $x.Pic.IsDisposed) { return }
            $new = Get-GameIcon $x.Id -Fresh:$fresh
            if ($new -and -not $x.Pic.IsDisposed) { $x.Pic.Image = $new }
            [System.Windows.Forms.Application]::DoEvents()
        }
    }
}

function Test-GameFolder([string]$Text) {
    $t = "$Text".Trim().Trim('"')
    if (-not $t) { Show-Info 'Choose a folder for the game first.'; return $null }
    if ($t.Contains('%') -or $t.Contains(';')) { Show-Info 'Pick a folder whose path has no % or ; in it.'; return $null }
    if ($t -notmatch '^[A-Za-z]:\\') { Show-Info 'Pick a folder on this PC, for example in Documents.'; return $null }
    try { $full = [IO.Path]::GetFullPath($t).TrimEnd('\') } catch { Show-Info "That isn't a folder path: $t"; return $null }
    if ((Test-Inside $full $script:Template) -or (Test-Inside $full (Split-Path -Parent $InstallDir))) {
        Show-Info 'Pick a folder outside the template, for example in Documents.'; return $null
    }
    if (Test-Inside $full (Join-Path $env:USERPROFILE '.claude')) {
        Show-Info "That folder holds Claude's own settings and sign-in. Pick another one, for example in Documents."; return $null
    }
    if ((Test-Path -LiteralPath $full) -and -not (Test-Path -LiteralPath $full -PathType Container)) {
        Show-Info "That's a file, not a folder."; return $null
    }
    $full
}

function Start-Setup {
    $i = Get-GenreIndex
    if ($i -lt 0) { Show-Info 'Pick a genre first, or press "Pick a random one".'; return }
    if ($i -lt $script:Genres.Count) { $genre = $script:Genres[$i].Name; $src = 'list' }
    else {
        $genre = Get-CleanText $script:OwnBox.Text
        $src = 'typed'
        if (-not $genre) { Show-Info 'Type your game idea in the box first (letters, numbers and simple punctuation).'; return }
    }
    $folder = ''
    if ($script:IsMaster) {
        $folder = Test-GameFolder $script:FolderBox.Text
        if (-not $folder) { return }
    }
    $T = $script:Template
    if ($T.Contains('%')) { Show-Info "The template folder's path has a % in it, so Claude can't be started there: $T"; return }
    $claude = Find-Exe claude
    if (-not $claude) { Show-Info 'Claude Code was not found. Press Check again on page 1.'; return }

    $warn = @()
    foreach ($k in 'signin', 'keys', 'python', 'studio', 'mcp') {
        $r = Get-Result $k
        if ($r -and $r.State -ne 'ok') { $warn += "- $($r.Name): $($r.Detail)" }
    }
    if (-not (Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue)) {
        $warn += "- Roblox Studio isn't open. Claude can still do the setup, but can't check the connection to Studio."
    }
    $yn = @{ $true = 'yes'; $false = 'no' }
    $msg = "Claude will start in a new window and set up your game.`n`nGenre: $genre`n"
    if ($folder) { $msg += "Game folder: inside $folder`n" }
    $msg += "GitHub backup: $($yn[$script:GhCheck.Checked])`nDesktop shortcut: $($yn[$script:ScCheck.Checked])"
    $msg += "`nRemote Control: $($yn[$script:RcCheck.Checked])"
    if ($warn) { $msg += "`n`nNot ready yet:`n" + ($warn -join "`n") + "`n`nYou can still start. These are needed before the first build session." }
    $msg += "`n`nStart now?"
    if (-not (Confirm-Box 'Start making my game' $msg)) { return }

    $prompt = Get-SetupPrompt $genre $src $folder $script:GhCheck.Checked $script:ScCheck.Checked $script:RcCheck.Checked
    # remember the games folder, so the new game shows up on the My games page, and the Remote Control choice
    try {
        $st = Get-Settings
        if ($folder -and -not ($st.Parents | Where-Object { $_.ToLower() -eq $folder.ToLower() })) { $st.Parents += $folder }
        # the game folder setup makes in there counts as yours (Find-Games); the 5 newest setups are kept
        if ($folder) { $st.Pending = @(@($st.Pending) + [pscustomobject]@{ Parent = $folder; Started = [datetime]::UtcNow.ToString('o') } | Select-Object -Last 5) }
        $st.RemoteDefault = [bool]$script:RcCheck.Checked
        Save-Settings $st
    } catch {}
    $line = "/s /k `"title Claude - new Roblox game && cd /d `"$T`" && `"$claude`" `"$prompt`"`""
    Start-Process -FilePath (Join-Path $env:WINDIR 'System32\cmd.exe') -ArgumentList $line -WorkingDirectory $T
    Show-Info "Claude is starting in a new window. Answer its questions there, and leave the window open until Claude says setup is finished.`n`nThe first time, it asks whether you trust the folder (choose Yes) and whether to use the Roblox_Studio MCP server (choose Yes, not the option for all future servers).`n`nWhen setup is done, the game appears on the My games page: press Keep building there to start building it."
}

function Show-Main {
    Initialize-Ui
    $W = S 820

    $form = New-Object System.Windows.Forms.Form
    $form.Text = $AppName
    $form.Font = $script:BaseFont
    try { $form.Icon = [System.Drawing.Icon]::FromHandle((New-AppBitmap (S 32)).GetHicon()) } catch {}
    $form.StartPosition = 'CenterScreen'
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    # tall enough for every row of page 1 on most screens
    $form.Size = New-Object System.Drawing.Size([Math]::Min((S 960), $wa.Width), [Math]::Min((S 880), $wa.Height))
    $form.MinimumSize = New-Object System.Drawing.Size([Math]::Min((S 720), $wa.Width), [Math]::Min((S 500), $wa.Height))

    # the bar along the bottom: what the window is doing on the left (a plain label rather than a StatusStrip,
    # which dark mode can't colour), and the Text size and Theme boxes on the right
    $status = New-Object System.Windows.Forms.TableLayoutPanel
    $status.Dock = 'Bottom'
    $status.AutoSize = $true
    $status.AutoSizeMode = 'GrowAndShrink'
    $status.ColumnCount = 2
    $status.RowCount = 1
    [void]$status.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
    [void]$status.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('AutoSize')))
    $status.Padding = New-Object System.Windows.Forms.Padding((S 8), (S 2), (S 8), (S 2))
    $script:StatusLabel = New-Label ''
    $script:StatusLabel.Anchor = 'Left'
    $status.Controls.Add($script:StatusLabel, 0, 0)

    # page 1: check this PC
    $p1 = New-Object System.Windows.Forms.Panel
    $p1.Text = '1. Check this PC'
    $p1.Padding = New-Object System.Windows.Forms.Padding((S 10))
    $l1 = New-Object System.Windows.Forms.TableLayoutPanel
    $l1.Dock = 'Fill'
    $l1.ColumnCount = 1
    $l1.RowCount = 3
    [void]$l1.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
    [void]$l1.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Percent', 100)))
    [void]$l1.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
    $intro = New-Label ('These are the things the template needs. Green ones are ready. For anything else, use the button next to it, ' +
        'then come back here. Installs ask you first and open their own window, so you can watch them. ' +
        'Roblox Game Maker is not made by or affiliated with Roblox Corporation.') $W
    $intro.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 3), (S 3), (S 12))
    $l1.Controls.Add($intro, 0, 0)
    $gscroll = New-Object System.Windows.Forms.Panel
    $gscroll.Dock = 'Fill'
    $gscroll.AutoScroll = $true
    $grid = New-Object System.Windows.Forms.TableLayoutPanel
    $grid.Dock = 'Top'
    $grid.AutoSize = $true
    $grid.AutoSizeMode = 'GrowAndShrink'
    $grid.ColumnCount = 3
    # the text column is as wide as its text and the buttons come straight after it, with no gap between them
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', (S 36))))
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('AutoSize')))
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
    $script:Grid = $grid
    $script:GridScroll = $gscroll
    $gscroll.Controls.Add($grid)
    $l1.Controls.Add($gscroll, 0, 1)
    $bar = New-Flow 'LeftToRight'
    $again = New-Button 'Check again'
    $again.Add_Click({ Invoke-Checks })
    $script:Summary = New-Label '' (S 640) -Bold
    $script:Summary.Margin = New-Object System.Windows.Forms.Padding((S 10), 0, 0, 0)
    $bar.Controls.Add($again)
    $bar.Controls.Add((New-Button 'Copy details' (Act 'Copy details' 'copy-details')))
    $bar.Controls.Add($script:Summary)
    Set-RowCentred $bar
    $l1.Controls.Add($bar, 0, 2)
    $p1.Controls.Add($l1)

    # page 2: start a new game
    $p2 = New-Object System.Windows.Forms.Panel
    $p2.Text = '2. Start a new game'
    $p2.Padding = New-Object System.Windows.Forms.Padding((S 10))
    # the choices scroll; the Start button stays in view at the bottom
    $l2 = New-Object System.Windows.Forms.TableLayoutPanel
    $l2.Dock = 'Fill'
    $l2.ColumnCount = 1
    $l2.RowCount = 2
    [void]$l2.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Percent', 100)))
    [void]$l2.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
    $scroll = New-Object System.Windows.Forms.Panel
    $scroll.Dock = 'Fill'
    $scroll.AutoScroll = $true
    $flow = New-Flow
    $scroll.Controls.Add($flow)
    $l2.Controls.Add($scroll, 0, 0)
    $p2.Controls.Add($l2)
    $H = 11.5

    $flow.Controls.Add((New-Label '1. What kind of game?' $W -Bold -Size $H))
    $flow.Controls.Add((New-Label 'Pick a genre or type your own idea. Claude invents an original game for it and shows you the idea before it builds anything.' $W))
    $row = New-Flow 'LeftToRight'
    $script:GenreBox = New-Object System.Windows.Forms.ComboBox
    $script:GenreBox.DropDownStyle = 'DropDownList'
    $script:GenreBox.Width = S 360
    $script:GenreBox.MaxDropDownItems = 20
    $script:GenreBox.Add_SelectedIndexChanged({ Update-GenreText })
    $rand = New-Button 'Pick a random one'
    $rand.Add_Click({ Select-RandomGenre })
    $row.Controls.Add($script:GenreBox)
    $row.Controls.Add($rand)
    Set-RowCentred $row
    $flow.Controls.Add($row)
    $script:GenreDesc = New-Label '' $W
    $script:GenreDesc.ForeColor = Get-StateColour 'info'
    $flow.Controls.Add($script:GenreDesc)
    $script:OwnLabel = New-Label 'Your idea, for example "cosy fishing + farming":' $W
    $script:OwnBox = New-Object System.Windows.Forms.TextBox
    $script:OwnBox.Width = S 520
    $script:OwnBox.MaxLength = 80
    $flow.Controls.Add($script:OwnLabel)
    $flow.Controls.Add($script:OwnBox)
    $script:OwnLabel.Visible = $false
    $script:OwnBox.Visible = $false

    $script:FolderPanel = New-Flow
    $script:FolderPanel.Controls.Add((New-Label '2. Where should the game go?' $W -Bold -Size $H))
    $script:FolderPanel.Controls.Add((New-Label 'Your game gets its own folder in here, named after the game.' $W))
    $frow = New-Flow 'LeftToRight'
    $script:FolderBox = New-Object System.Windows.Forms.TextBox
    $script:FolderBox.Width = S 560
    # narrows in a small window, leaving room for the Browse button beside it
    $script:FolderBox.Tag = @{ Wrap = (S 560); Reserve = (S 110) }
    $script:FolderBox.Text = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Roblox Games'
    $browse = New-Button 'Browse...'
    $browse.Add_Click({
        $d = New-Object System.Windows.Forms.FolderBrowserDialog
        $d.Description = 'Choose the folder your games go in'
        $d.ShowNewFolderButton = $true
        if (Test-Path -LiteralPath $script:FolderBox.Text) { $d.SelectedPath = $script:FolderBox.Text }
        if ($d.ShowDialog($script:Form) -eq 'OK') { $script:FolderBox.Text = $d.SelectedPath }
    })
    $frow.Controls.Add($script:FolderBox)
    $frow.Controls.Add($browse)
    Set-RowCentred $frow
    $script:FolderPanel.Controls.Add($frow)
    $flow.Controls.Add($script:FolderPanel)
    $script:InPlaceLabel = New-Label 'This template folder is a copy (it has no TEMPLATE_MASTER.txt), so setup turns this folder itself into the game.' $W
    $flow.Controls.Add($script:InPlaceLabel)

    $flow.Controls.Add((New-Label '3. Options' $W -Bold -Size $H))
    $script:GhCheck = New-Object System.Windows.Forms.CheckBox
    $script:GhCheck.Text = 'Back up the game to a private GitHub repo'
    $script:GhCheck.AutoSize = $true
    $script:GhCheck.Checked = $true
    $flow.Controls.Add($script:GhCheck)
    $ghRow = New-Flow 'LeftToRight'
    $script:GhNote = New-Label '' ($W - (S 220))
    $script:GhGo = New-Button 'Set up GitHub backup'
    $script:GhGo.Add_Click({ Show-CheckRow 'github' })
    $ghRow.Controls.Add($script:GhNote)
    $ghRow.Controls.Add($script:GhGo)
    Set-RowCentred $ghRow
    $flow.Controls.Add($ghRow)
    $script:RcCheck = New-Object System.Windows.Forms.CheckBox
    $script:RcCheck.Text = 'Turn on Remote Control when Claude builds this game'
    $script:RcCheck.AutoSize = $true
    $script:RcCheck.Checked = (Get-Settings).RemoteDefault
    $flow.Controls.Add($script:RcCheck)
    $flow.Controls.Add((New-Label ('Answer Claude from the Claude app on your phone while it builds (your PC stays on). ' +
        'Anyone signed in to your Claude account can steer it, so keep that account safe.') $W))
    $script:ScCheck = New-Object System.Windows.Forms.CheckBox
    $script:ScCheck.Text = 'Also put a "Keep Building" shortcut for the game on my desktop'
    $script:ScCheck.AutoSize = $true
    $script:ScCheck.Checked = $false
    $flow.Controls.Add($script:ScCheck)
    $flow.Controls.Add((New-Label 'A double-click carries on building the game, without opening this app first.' $W))

    $flow.Controls.Add((New-Label '4. Before you start' $W -Bold -Size $H))
    $srow = New-Flow 'LeftToRight'
    $script:StudioLabel = New-Label '' (S 400) -Bold
    $openStudio = New-Button 'Open Roblox Studio' (Act 'Open Studio' 'open-studio')
    $srow.Controls.Add($script:StudioLabel)
    $srow.Controls.Add($openStudio)
    Set-RowCentred $srow
    $flow.Controls.Add($srow)
    $ask = New-Label ('Open a new Baseplate in Studio (File > New > Baseplate), so Claude can connect to it.' + "`n`n" +
        'A Claude window opens. The first time, it may ask:' + "`n" +
        '   - Do you trust the files in this folder? Choose Yes.') $W
    $ask.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 3), (S 3), 0)
    $flow.Controls.Add($ask)
    # the one answer where the wrong choice matters, so it stands out (it reads as the next line of the list above)
    $mcpWarn = New-Label '   - Use the Roblox_Studio MCP server? Choose Yes, not the option for all future MCP servers.' $W -Bold
    $mcpWarn.ForeColor = Get-StateColour 'warn'
    $mcpWarn.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, (S 3), (S 3))
    $flow.Controls.Add($mcpWarn)
    $flow.Controls.Add((New-Label ('Answer Claude with the arrow keys and Enter. If it asks "Do you want to proceed?", the Staying safe page says when to choose Yes.' + "`n`n" +
        'Claude uses Opus unless someone changed it. Anthropic recommends Opus for coding and other complex work: type /model in Claude to check.' + "`n`n" +
        'Leave the Claude window open until it says it has finished.') $W))

    # the bottom of page 2, always in view
    $foot = New-Flow 'LeftToRight'
    $foot.Margin = New-Object System.Windows.Forms.Padding(0, (S 8), 0, 0)
    $script:StartButton = New-MainButton 'Start making my game'
    $script:StartButton.Font = New-Object System.Drawing.Font($script:BaseFont.FontFamily, (F 12), [System.Drawing.FontStyle]::Bold)
    $script:StartButton.Enabled = $false   # until the checks have run (Update-StartPage)
    $script:StartButton.Add_Click({ if ($script:Busy) { return }; try { Start-Setup } catch { Show-Info "Something went wrong: $($_.Exception.Message)" 'Error' } })
    $script:StartNote = New-Label '' ($W - (S 260)) -Bold
    $script:StartNote.ForeColor = Get-StateColour 'bad'
    $script:StartNote.Margin = New-Object System.Windows.Forms.Padding((S 10), (S 3), (S 3), (S 3))
    $foot.Controls.Add($script:StartButton)
    $foot.Controls.Add($script:StartNote)
    Set-RowCentred $foot
    $l2.Controls.Add($foot, 0, 1)

    # page 3: my games
    $pg = New-Object System.Windows.Forms.Panel
    $pg.Text = 'My games'
    $pg.Padding = New-Object System.Windows.Forms.Padding((S 10))
    $lg = New-Object System.Windows.Forms.TableLayoutPanel
    $lg.Dock = 'Fill'
    $lg.ColumnCount = 1
    $lg.RowCount = 2
    [void]$lg.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
    [void]$lg.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('Percent', 100)))
    $top = New-Flow
    $top.Controls.Add((New-Label ('Keep building opens Claude and carries on with the next task. "Waiting for you" means the next task is yours, such as playing the game to check it is fun.' + "`n" +
        'Leave the Claude window open while it works. If you close it by mistake, press Keep building again.') $W))
    $gbar = New-Flow 'LeftToRight'
    $gbar.Controls.Add((New-Button 'Refresh' (Act 'Refresh' 'games-refresh')))
    $gbar.Controls.Add((New-Button 'Add a game folder...' (Act 'Add a game folder' 'games-add')))
    $gbar.Controls.Add((New-Button 'Claude commands' (Act 'Claude commands' url $Links.Commands)))
    $top.Controls.Add($gbar)
    $top.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (S 10))
    $lg.Controls.Add($top, 0, 0)
    $gscroll2 = New-Object System.Windows.Forms.Panel
    $gscroll2.Dock = 'Fill'
    $gscroll2.AutoScroll = $true
    $script:GamesFlow = New-Flow
    $gscroll2.Controls.Add($script:GamesFlow)
    $lg.Controls.Add($gscroll2, 0, 1)
    $pg.Controls.Add($lg)

    # page 4: safety
    $p3 = New-Object System.Windows.Forms.Panel
    $p3.Text = 'Staying safe'
    $p3.Padding = New-Object System.Windows.Forms.Padding((S 10))
    $scroll3 = New-Object System.Windows.Forms.Panel
    $scroll3.Dock = 'Fill'
    $scroll3.AutoScroll = $true
    $f3 = New-Flow
    $scroll3.Controls.Add($f3)
    $p3.Controls.Add($scroll3)
    $safety = @(
        @('Signing in to Claude', @(
            'Sign in only with the Sign in button on page 1, or by typing /login in Claude. Both open Claude''s own sign-in page in your web browser. Check the address bar shows claude.ai or claude.com before you sign in.',
            'Choose your Claude account (the one with the paid plan). Anthropic Console is a different account that is billed for each use.',
            'Nobody needs your password or sign-in codes: not this window, not Claude, not the template. If a message, website, video or person asks for them, don''t give them.',
            'If the sign-in window asks you to paste a code from the browser, paste it only into that window. Anyone who gets that code can use your Claude account.',
            'Your sign-in is saved in the .claude folder in your Windows user folder, not in a game folder, so it never goes into git or onto GitHub. Never copy that folder into a game folder or send it to anyone.',
            'Your Claude account is only as safe as the email account (or Google or Apple account) you sign in with. Give that account a strong password and turn on 2-step verification.',
            'On a shared PC, press Sign out on page 1 when you are done.')),
        @('API keys', @(
            'The template uses your Claude plan, not an API key. Page 1 warns you if an API key, or a setting that sends Claude''s traffic to another server, is set on this PC.',
            'An API key works like a password for a pay-per-use account. Never paste one into Claude, a game script, the game folder or a chat.')),
        @('Remote Control', @(
            'With Remote Control on, anyone signed in to your Claude account can watch and steer the Claude session on this PC, and Claude can change files there. Keep the account safe (above). For extra safety, turn on Require trusted devices in your Claude account settings.')),
        @('Roblox', @(
            'Claude never needs your Roblox password, your login cookie (.ROBLOSECURITY) or your 2-step codes. Sign in to Roblox Studio yourself. Anyone who asks for the cookie is trying to take your account.')),
        @('"Do you want to proceed?"', @(
            'Claude asks this before running a command or changing a file the template hasn''t already approved. Choose Yes for things that belong to the game. Choose No (then ask Claude what it is for) when the command installs something, deletes files outside the game folder, or is one you don''t recognise.')),
        @('Where the files come from', @(
            "This window downloads the template with git from the official page only: $RepoUrl. Get Roblox Game Maker itself only from that page too. The template lets Claude run some commands and use Studio without asking each time, so a changed copy from somewhere else (a video, a Discord link, a ""fixed"" version) could run things on your PC that you never agreed to.",
            'Only build games you made yourself. Claude follows the rules and settings inside a game''s folder, and they can run programs on your PC, so a game folder from someone else (a download, a ZIP or a friend''s copy) could do harm. The My games page asks where a game folder came from if it didn''t see the game being made: choose No for a folder from someone else, even if they told you to choose Yes.',
            'Claude sometimes takes pictures of the whole screen to check Studio. Close or minimise private things (emails, bank pages, chats) while it works.',
            'Keep a GitHub backup private: it holds your game''s server scripts, which cheaters could study.',
            'The My games page gets each game''s icon from Roblox''s public picture service. It sends only the game''s place id, and accepts pictures only from Roblox''s own image servers.'))
    )
    foreach ($sec in $safety) {
        $f3.Controls.Add((New-Label $sec[0] $W -Bold -Size $H))
        foreach ($line in $sec[1]) { $f3.Controls.Add((New-Label ('- ' + $line) $W)) }
    }

    # the pages, with a row of page buttons along the top instead of tabs (a TabControl's tabs can't be coloured
    # for dark mode). Select-Page shows one page.
    $script:Pages = @($p1, $p2, $pg, $p3)
    $script:Body = New-Object System.Windows.Forms.Panel
    $script:Body.Name = 'rgt-page'
    $script:Body.Dock = 'Fill'
    foreach ($p in $script:Pages) { $p.Dock = 'Fill'; $p.Visible = $false; $script:Body.Controls.Add($p) }
    $script:Body.Add_Resize({ Update-WrapWidths })
    $nav = New-Object System.Windows.Forms.TableLayoutPanel
    $nav.Dock = 'Top'
    $nav.AutoSize = $true
    $nav.AutoSizeMode = 'GrowAndShrink'
    $nav.ColumnCount = 1
    $nav.RowCount = 1
    $nav.Padding = New-Object System.Windows.Forms.Padding((S 8), (S 6), (S 8), 0)
    $script:NavBar = $nav
    $navRow = New-Flow 'LeftToRight'
    $tips = New-Object System.Windows.Forms.ToolTip
    $script:NavButtons = @()
    for ($i = 0; $i -lt $script:Pages.Count; $i++) {
        # labels rather than buttons, so the open page has no focus outline. Alt+1 to Alt+4, Ctrl+PageDown and
        # Ctrl+PageUp change page from the keyboard (the window's KeyDown below); the tooltip says so.
        $b = New-Object System.Windows.Forms.Label
        $b.Name = 'rgt-nav'
        $b.Text = $script:Pages[$i].Text
        $b.UseMnemonic = $false
        $b.AutoSize = $true
        $b.Padding = New-Object System.Windows.Forms.Padding((S 12), (S 7), (S 12), (S 7))
        $b.Margin = New-Object System.Windows.Forms.Padding(0, 0, (S 2), 0)
        $b.Cursor = 'Hand'
        $b.Tag = $i
        $b.Add_Click({ param($sender, $e) if (-not $script:Busy -or $script:Checking) { Select-Page ([int]$sender.Tag) } })
        $b.Add_MouseEnter({ param($sender, $e) if ([int]$sender.Tag -ne $script:PageIndex) { $sender.BackColor = $script:Palette.Hover } })
        $b.Add_MouseLeave({ Update-Nav })
        $tips.SetToolTip($b, "Keyboard: Alt+$($i + 1), or Ctrl+PageDown and Ctrl+PageUp")
        $navRow.Controls.Add($b)
        $script:NavButtons += $b
    }
    $nav.Controls.Add($navRow, 0, 0)
    $themeRow = New-Flow 'LeftToRight'
    $sizeLabel = New-Label 'Text size'
    $sizeLabel.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, (S 3), 0)
    $script:SizeBox = New-Object System.Windows.Forms.ComboBox
    $script:SizeBox.DropDownStyle = 'DropDownList'
    $script:SizeBox.Width = S 110
    $script:SizeBox.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, (S 14), 0)
    foreach ($t in 'Normal', 'Large') { [void]$script:SizeBox.Items.Add($t) }
    $script:SizeBox.SelectedIndex = [int]($script:TextScale -gt 1)
    $script:SizeBox.Add_SelectedIndexChanged({ Set-TextSize (@('normal', 'large')[$script:SizeBox.SelectedIndex]) })
    $themeRow.Controls.Add($sizeLabel)
    $themeRow.Controls.Add($script:SizeBox)
    $themeLabel = New-Label 'Theme'
    $themeLabel.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, (S 3), 0)
    $script:ThemeBox = New-Object System.Windows.Forms.ComboBox
    $script:ThemeBox.DropDownStyle = 'DropDownList'
    $script:ThemeBox.Width = S 160
    $script:ThemeBox.Margin = New-Object System.Windows.Forms.Padding((S 3), 0, 0, 0)
    foreach ($t in 'Match Windows', 'Light', 'Dark') { [void]$script:ThemeBox.Items.Add($t) }
    $script:ThemeBox.SelectedIndex = [Math]::Max(0, [array]::IndexOf(@('system', 'light', 'dark'), $script:ThemeChoice))
    $script:ThemeBox.Add_SelectedIndexChanged({ Set-ThemeChoice (@('system', 'light', 'dark')[$script:ThemeBox.SelectedIndex]) })
    $themeRow.Controls.Add($themeLabel)
    $themeRow.Controls.Add($script:ThemeBox)
    $themeRow.Anchor = 'Right'
    Set-RowCentred $themeRow
    $status.Controls.Add($themeRow, 1, 0)
    # docking goes from the last one added: the status line and the page buttons first, then the pages fill the rest
    $form.Controls.Add($script:Body)
    $form.Controls.Add($nav)
    $form.Controls.Add($status)
    $form.KeyPreview = $true
    $form.Add_KeyDown({
        param($sender, $e)
        if ($script:Busy -and -not $script:Checking) { return }
        $n = $script:Pages.Count
        if ($e.Alt -and -not $e.Control) {
            # Alt+1 to Alt+4 (top row or number pad)
            $k = [int]$e.KeyCode
            $to = -1
            if ($k -ge 49 -and $k -le 57) { $to = $k - 49 }
            if ($k -ge 97 -and $k -le 105) { $to = $k - 97 }
            if ($to -ge 0 -and $to -lt $n) {
                Select-Page $to
                $e.Handled = $true
                $e.SuppressKeyPress = $true
            }
            return
        }
        if (-not $e.Control) { return }
        $d = 0
        if ($e.KeyCode -eq 'Next') { $d = 1 }
        if ($e.KeyCode -eq 'Prior') { $d = -1 }
        if ($d) {
            Select-Page (($script:PageIndex + $d + $n) % $n)
            $e.Handled = $true
            $e.SuppressKeyPress = $true
        }
    })
    Select-Page 0
    Set-FormTheme $form
    # rows made later (page 1's checks, My games) get their colours as they are added
    foreach ($box in @($script:Grid, $script:GamesFlow)) { $box.Add_ControlAdded({ param($sender, $e) Set-ControlTheme $e.Control }) }
    $script:Form = $form
    $form.Add_Shown({
        Invoke-Checks
        Show-Games
        # with games already made and nothing to fix, open on My games
        $any = @((Get-Settings).Games | Where-Object { -not $_.Hidden }).Count
        $need = @($script:Results | Where-Object { -not $_.Optional -and ($_.State -eq 'bad' -or $_.State -eq 'off') }).Count
        if ($any -gt 0 -and $need -eq 0) { Select-Page 2 }
        try { Invoke-DailyUpdateCheck } catch { Set-Busy $false '' }
    })
    $form.Add_FormClosing({
        param($s, $e)
        if ($script:Busy) { $e.Cancel = $true; $script:StatusLabel.Text = 'Please wait: something is still running (close its window first).' }
    })
    $con = [RGT.Native]::GetConsoleWindow()
    if ($con -ne [IntPtr]::Zero) { [void][RGT.Native]::ShowWindow($con, 0) }
    [void]$form.ShowDialog()
}

function Invoke-SelfTest {
    $mask = { param($t) "$t" -replace '[\w.+-]+@[\w-]+(\.[\w-]+)+', '<email>' }
    "Template: $(if ($script:Template) { $script:Template } else { '(none)' })"
    "Install folder: $InstallDir"
    Read-Genres
    "Genres: $($script:Genres.Count)"
    foreach ($r in (Get-AllChecks)) {
        $acts = ($r.Actions | ForEach-Object { $_.Text }) -join ', '
        "[{0}] {1}: {2}{3}" -f $r.State, $r.Name, (& $mask $r.Detail), $(if ($acts) { "  {$acts}" } else { '' })
    }
    $m = Test-McpConnection
    "MCP test: [$($m.State)] $($m.Short)"
    "Clean: " + (Get-CleanText 'cosy "fishing" & farming; 100% fun! <b>')
    "Prompt: " + (Get-SetupPrompt 'Tycoon' 'list' 'C:\Users\x\Documents\Roblox Games' $false $true $false)
    # Offline checks of things the window and updater rely on. The release workflow refuses to publish if a line
    # says FAILED.
    $say = { param($Name, $Ok, $Why) if ($Ok) { "Self-check ${Name}: ok" } else { "Self-check ${Name}: FAILED $Why" } }
    # Copy details removes email addresses, the user folder and the user name
    $keep = $script:Results
    $script:Results = @([pscustomobject]@{ State = 'bad'; Name = 'Test'; Optional = $false
            Detail = "Signed in as someone@example.com. Folder: $env:USERPROFILE\Documents\Roblox Games. User: $env:USERNAME" })
    $d = Get-Diagnostics
    $script:Results = $keep
    $leak = ($d -match 'someone@') -or ($env:USERPROFILE -and $d.Contains($env:USERPROFILE)) -or
        ($env:USERNAME.Length -ge 3 -and $d -match [regex]::Escape($env:USERNAME))
    & $say 'Copy details hides private details' (-not $leak -and $d -match '<email>') 'a private detail was left in'
    # one-click updates read SHA256SUMS.txt like this, and check the exe's version against the release's tag
    $sums = $null
    if ($AppExe) { $sums = Join-Path (Split-Path -Parent $AppExe) 'SHA256SUMS.txt' }
    if ($sums -and (Test-Path -LiteralPath $sums)) {
        $want = Get-SumFromList ([IO.File]::ReadAllText($sums))
        $own = (Get-FileHash -LiteralPath $AppExe -Algorithm SHA256).Hash.ToLower()
        & $say 'SHA256SUMS.txt matches this exe' ($want -and $want -eq $own) "it lists [$want], the exe is $own"
    } else { 'Self-check SHA256SUMS.txt matches this exe: skipped (no SHA256SUMS.txt beside the exe)' }
    if ($env:RGT_RELEASE_TAG -and $AppExe) {
        $tag = ConvertTo-AppVersion $env:RGT_RELEASE_TAG
        $mine = Get-ExeVersion $AppExe
        & $say 'exe version matches the tag' ($tag -and $mine -and (Format-AppVersion $tag) -eq (Format-AppVersion $mine)) "tag $env:RGT_RELEASE_TAG, exe $mine"
    }
    # Back up to ZIP
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('rgt-selftest-' + [guid]::NewGuid().ToString('N'))
    try {
        $src = Join-Path $tmp 'My Game'
        New-Item -ItemType Directory -Force -Path (Join-Path $src 'empty') | Out-Null
        [IO.File]::WriteAllText((Join-Path $src 'CLAUDE.md'), 'test')
        Initialize-ZipType
        $zip = Join-Path $tmp 'backup.zip'
        [RGT.Zip]::Make($src, $zip).Wait()
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($zip)
        $names = @($z.Entries | ForEach-Object { $_.FullName -replace '\\', '/' })
        $z.Dispose()
        & $say 'ZIP backup' (($names -contains 'My Game/CLAUDE.md') -and ($names -contains 'My Game/empty/')) "entries: $($names -join ', ')"
    } catch { & $say 'ZIP backup' $false $_.Exception.Message }
    finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

$script:Template = Find-Template
if ($WriteIcon) { Save-AppIcon $WriteIcon; return }
if ($SelfTest) { Invoke-SelfTest; return }
# Settings > Apps > Uninstall starts the installed exe with --uninstall (read from the exe's own command line, so the
# launcher needs no code for it)
if ($AppExe -and ([Environment]::GetCommandLineArgs() -contains '--uninstall')) { Invoke-Uninstall; return }
# the exe in Downloads (or anywhere but its installed place) is only the installer
if (Invoke-Installer) { return }
# the installer a one-click update downloaded isn't needed once the installed copy runs (it may still be closing:
# then it goes next time)
if ($AppExe -and (Test-Inside $AppExe $InstalledExe) -and (Test-Path -LiteralPath $script:UpdateDir)) {
    try { Remove-Item -LiteralPath $script:UpdateDir -Recurse -Force -ErrorAction Stop } catch {}
}
# an install from before the Start menu shortcut and the Settings > Apps entry gets them once
if ($AppExe -and (Test-Inside $AppExe $InstalledExe) -and -not (Test-Path -LiteralPath $UninstallKey)) { try { Register-App } catch {} }
# Only one window at a time: two could start two downloads into the same template folder, or two installs at once.
# You can still make as many games as you like, one after another, from the one window.
$script:OneWindow = New-Object System.Threading.Mutex($false, 'Local\RobloxGameMaker')
$mine = $false
try { $mine = $script:OneWindow.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) {
    $other = Get-Process | Where-Object { $_.Id -ne $PID -and $_.MainWindowTitle -eq $AppName } | Select-Object -First 1
    if ($other) {
        [void][RGT.Native]::ShowWindow($other.MainWindowHandle, 9)
        [void][RGT.Native]::SetForegroundWindow($other.MainWindowHandle)
    } else {
        [void][System.Windows.Forms.MessageBox]::Show("$AppName is already open.", $AppName, 'OK', 'Information')
    }
    return
}
Read-Genres
try { Show-Main }
catch {
    $con = [RGT.Native]::GetConsoleWindow()
    if ($con -ne [IntPtr]::Zero) { [void][RGT.Native]::ShowWindow($con, 5) }
    $msg = "$AppName stopped because of an error:`n`n$($_.Exception.Message)`n`nLine $($_.InvocationInfo.ScriptLineNumber)"
    [void][System.Windows.Forms.MessageBox]::Show($msg, $AppName, 'OK', 'Error')
    if (-not $AppExe) { Write-Host $msg; exit 1 }
}
