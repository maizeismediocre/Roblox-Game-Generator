# Roblox Game Maker: the setup window for the Roblox game template.
# This is the whole app. RobloxGameMaker.exe (from the GitHub Releases page) is a small launcher
# (app/Launcher.cs) that runs this script inside itself; app/build.ps1 builds it, and the GitHub Actions
# workflow .github/workflows/release.yml builds it from this repo for every release.
# Once the template is downloaded, the exe runs the copy of this script inside the template, so updating the
# template (page 1, Check for updates) updates the app as well. Before that it runs the copy built into it.
#
#   Page 1 checks this PC: Git, the game template, Claude Code and its sign-in, Python, Roblox Studio and its
#          MCP server, and the optional extras. Anything missing gets a button. Every install asks first and runs
#          in its own window, so you can see what it does.
#   Page 2 starts Claude in the template with your choices for SETUP.md (genre, folder, GitHub, shortcut).
#   Page 3 is about staying safe (signing in, keys, Remote Control).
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
'@

$AppName    = 'Roblox Game Maker'
$RepoUrl   = 'https://github.com/maizeismediocre/Roblox-Game-Generator'
$CloneUrl   = 'https://github.com/maizeismediocre/Roblox-Game-Generator.git'
$RepoMatch  = '(?i)^(https://github\.com/|git@github\.com:)maizeismediocre/Roblox-Game-Generator(\.git)?/?$'
$InstallDir = Join-Path $env:LOCALAPPDATA 'Roblox Game Maker\template'
$AppHome    = Split-Path -Parent $InstallDir                 # %LOCALAPPDATA%\Roblox Game Maker
$InstalledExe = Join-Path $AppHome 'Roblox Game Maker.exe'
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
}
$script:Form = $null
$script:Busy = $false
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
    Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Roblox\Versions') -Recurse -Filter RobloxStudioBeta.exe -ErrorAction SilentlyContinue |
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
    $parts += "remote=$($yn[$Shortcut -and $Remote])"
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
    New-Row template 'Game template' ok "Official copy, with CLAUDE.md and the skills.$ver" @((Act 'Check for updates' 'template-update'))
}

function Test-Claude {
    $r = Invoke-Quiet claude '--version'
    if ($r -and $r.Code -eq 0) {
        $ver = ($r.Out.Trim() -replace '\s*\(Claude Code\)', '')
        return New-Row claude 'Claude Code' ok "Version $ver. The part of Claude that builds the game."
    }
    $acts = @()
    $d = 'Not installed. It needs a Claude Pro or Max plan.'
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
        return New-Row signin $name bad 'Not signed in. Sign in with the Claude account that has your Pro or Max plan. Read the safety tips first if this is your first time.' @(
            (Act 'Sign in' 'claude-login'), (Act 'Safety tips' 'tips'))
    }
    $who = 'Signed in'
    if ($s.email) { $who = "Signed in as $($s.email)" }
    if ("$($s.authMethod)" -ne 'claude.ai') {
        return New-Row signin $name warn "$who, but Claude Code is using '$($s.authMethod)' instead of a Claude plan. That is an Anthropic Console (API) account or key, billed for each use and separate from Pro or Max. To use your plan, sign out and then sign in with your Claude account." @(
            (Act 'Sign out' 'claude-logout'), (Act 'Sign in' 'claude-login'))
    }
    $plan = "$($s.subscriptionType)".ToLower()
    if ($GoodPlans -notcontains $plan) {
        $shown = $plan
        if (-not $shown) { $shown = 'none' }
        return New-Row signin $name warn "$who, but this account's plan ($shown) doesn't include Claude Code. It needs Pro or Max." @(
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
    $name = "Studio's MCP server"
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
    $name = 'Pillow and NumPy'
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

function Get-AllChecks {
    # one at a time: Test-Pillow reads the Python result
    $script:Results = @()
    foreach ($t in 'Test-Git', 'Test-Template', 'Test-Claude', 'Test-SignIn', 'Test-KeySettings', 'Test-Python', 'Test-Studio', 'Test-Mcp', 'Test-Pillow', 'Test-GitHub') {
        $script:Results += & $t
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

function Set-Busy([bool]$On, [string]$Text) {
    $script:Busy = $On
    if (-not $script:Form) { return }
    $script:Tabs.Enabled = -not $On
    if ($On) { $script:Form.Cursor = 'WaitCursor' } else { $script:Form.Cursor = 'Default' }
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
    # keeps a copy of the exe next to the template, so the shortcut doesn't depend on the file in Downloads.
    # A newer exe that is run from somewhere else replaces it.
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

function New-AppShortcut {
    $file = Join-Path ([Environment]::GetFolderPath('Desktop')) "$AppName.lnk"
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
        if ($lnk) { $t += "`n`nFrom now on, open this window with the '$AppName' shortcut on your desktop. You can delete the file you downloaded." }
        Show-Info $t
    } else {
        Show-Info "The download didn't finish. Check the internet connection, then press Download again."
    }
}

function Update-Template {
    $T = $script:Template
    Set-Busy $true 'Checking for template updates...'
    try {
        $f = Invoke-Quiet git "-C `"$T`" fetch --quiet origin" 120
        if (-not $f -or $f.Code -ne 0) { Show-Info "Couldn't reach GitHub to check for updates. Check the internet connection and try again."; return }
        $n = Invoke-Quiet git "-C `"$T`" rev-list --count HEAD..@{u}"
        $count = 0
        if ($n -and $n.Code -eq 0) { [void][int]::TryParse($n.Out.Trim(), [ref]$count) }
        if ($count -eq 0) { Show-Info 'The template is up to date.'; return }
        $st = Invoke-Quiet git "-C `"$T`" status --porcelain"
        if ($st -and $st.Out.Trim()) {
            Show-Info "A newer template is on GitHub, but files in the template folder were changed, so it wasn't updated (that would overwrite them).`n`nFolder: $T"
            return
        }
        if (-not (Confirm-Box 'Update the template' "A newer template is on GitHub ($count changes). Update it now?`n`nGames you already made don't change. New games use the new template.")) { return }
        $p = Invoke-Quiet git "-C `"$T`" pull --ff-only --quiet" 180
        if ($p -and $p.Code -eq 0) {
            Read-Genres
            Show-Info 'The template is updated. Close this window and open it again from the desktop shortcut, so this window updates too.'
        } else {
            $why = ''
            if ($p) { $why = $p.Err.Trim() }
            Show-Info "The update failed. $why"
        }
    } finally { Set-Busy $false '' }
}

function Show-SignInTips([switch]$AskToGo) {
    $t = "Signing in to Claude safely`n`n" +
        "- A black window opens, then your web browser. Check the address bar shows claude.ai or claude.com before you sign in.`n" +
        "- Choose your Claude account (the one with the Pro or Max plan). Anthropic Console is a different, pay-per-use account.`n" +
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
        'template-get' { Get-Template; Invoke-Checks }
        'template-update' { Update-Template; Invoke-Checks }
    }
}

function Invoke-ActionSafe($a) {
    if ($script:Busy) { return }
    try { Invoke-Action $a }
    catch {
        Set-Busy $false ''
        Show-Info "Something went wrong: $($_.Exception.Message)" 'Error'
    }
}

function Invoke-Checks {
    if ($script:Busy) { return }
    Set-Busy $true 'Checking this PC...'
    try { [void](Get-AllChecks) } finally { Set-Busy $false '' }
    if ($script:Form) {
        Show-Rows $script:Results
        Update-StartPage
    }
}

# ---------------------------------------------------------------- window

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
        if ($Size -gt 0) { $sz = $Size }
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
function Get-StateColour([string]$State) {
    switch ($State) {
        'ok'   { return [System.Drawing.Color]::FromArgb(0, 135, 60) }
        'bad'  { return [System.Drawing.Color]::FromArgb(200, 30, 30) }
        'warn' { return [System.Drawing.Color]::FromArgb(200, 110, 0) }
        default { return [System.Drawing.Color]::FromArgb(40, 100, 200) }
    }
}

function Show-Rows($rows) {
    $g = $script:Grid
    $g.SuspendLayout()
    foreach ($c in @($g.Controls)) { $c.Dispose() }
    $g.Controls.Clear()
    $g.RowStyles.Clear()
    $i = 0
    foreach ($r in $rows) {
        $g.RowCount = $i + 1
        [void]$g.RowStyles.Add((New-Object System.Windows.Forms.RowStyle('AutoSize')))
        $glyph = New-Label (Get-Glyph $r.State)
        $glyph.Font = New-Object System.Drawing.Font('Segoe UI Symbol', 13, [System.Drawing.FontStyle]::Bold)
        $glyph.ForeColor = Get-StateColour $r.State
        $text = New-Flow
        $title = $r.Name
        if ($r.Optional) { $title += '   (optional)' }
        $text.Controls.Add((New-Label $title (S 540) -Bold))
        $text.Controls.Add((New-Label $r.Detail (S 540)))
        $text.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (S 10))
        $btns = New-Flow 'LeftToRight'
        foreach ($a in $r.Actions) { $btns.Controls.Add((New-Button $a.Text $a)) }
        $g.Controls.Add($glyph, 0, $i)
        $g.Controls.Add($text, 1, $i)
        $g.Controls.Add($btns, 2, $i)
        $i++
    }
    $g.ResumeLayout()
    $need = @($rows | Where-Object { -not $_.Optional -and $_.State -ne 'ok' }).Count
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

function Update-GenreText {
    $i = $script:GenreBox.SelectedIndex
    $own = ($i -ge $script:Genres.Count)
    $script:OwnLabel.Visible = $own
    $script:OwnBox.Visible = $own
    if ($i -ge 0 -and -not $own) { $script:GenreDesc.Text = $script:Genres[$i].Desc } else { $script:GenreDesc.Text = '' }
}

function Select-RandomGenre {
    $n = $script:Genres.Count
    if ($n -eq 0) { return }
    $cur = $script:GenreBox.SelectedIndex
    do { $pick = Get-Random -Maximum $n } while ($n -gt 1 -and $pick -eq $cur)
    $script:GenreBox.SelectedIndex = $pick
}

function Update-StartPage {
    if ($script:GenreBox.Items.Count -eq 0 -and $script:Genres.Count -gt 0) {
        foreach ($x in $script:Genres) { [void]$script:GenreBox.Items.Add($x.Name) }
        [void]$script:GenreBox.Items.Add('My own idea (type it below)')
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
    $script:GhCheck.Enabled = $ghOk
    if (-not $ghOk) {
        $script:GhCheck.Checked = $false
        $script:GhNote.Text = 'Set up the GitHub backup on page 1 to use this. Without it, your game folder is only on this PC (the game itself is still saved to your Roblox account).'
    } else {
        $script:GhNote.Text = 'Keep it private: it holds your game''s server scripts, which cheaters could study.'
    }
    Update-StudioLabel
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
    $i = $script:GenreBox.SelectedIndex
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
    if ($script:ScCheck.Checked) { $msg += ", Remote Control: $($yn[$script:RcCheck.Checked])" }
    if ($warn) { $msg += "`n`nNot ready yet:`n" + ($warn -join "`n") + "`n`nYou can still start. These are needed before the first build session." }
    $msg += "`n`nStart now?"
    if (-not (Confirm-Box 'Start making my game' $msg)) { return }

    $prompt = Get-SetupPrompt $genre $src $folder $script:GhCheck.Checked $script:ScCheck.Checked $script:RcCheck.Checked
    $line = "/s /k `"title Claude - new Roblox game && cd /d `"$T`" && `"$claude`" `"$prompt`"`""
    Start-Process -FilePath (Join-Path $env:WINDIR 'System32\cmd.exe') -ArgumentList $line -WorkingDirectory $T
    Show-Info "Claude is starting in a new window. Answer its questions there.`n`nThe first time, it asks whether you trust the folder (choose Yes) and whether to use the Roblox_Studio MCP server (choose Yes, not the option for all future servers).`n`nYou can close this window now."
}

function Show-Main {
    [void][RGT.Native]::SetProcessDPIAware()
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $gr = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
    $script:Scale = $gr.DpiX / 96.0
    $gr.Dispose()
    $script:BaseFont = New-Object System.Drawing.Font('Segoe UI', 10)
    $W = S 820

    $form = New-Object System.Windows.Forms.Form
    $form.Text = $AppName
    $form.Font = $script:BaseFont
    try { $form.Icon = [System.Drawing.Icon]::FromHandle((New-AppBitmap (S 32)).GetHicon()) } catch {}
    $form.StartPosition = 'CenterScreen'
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.Size = New-Object System.Drawing.Size([Math]::Min((S 960), $wa.Width), [Math]::Min((S 800), $wa.Height))
    $form.MinimumSize = New-Object System.Drawing.Size([Math]::Min((S 720), $wa.Width), [Math]::Min((S 500), $wa.Height))

    $tabs = New-Object System.Windows.Forms.TabControl
    $tabs.Dock = 'Fill'
    $tabs.Padding = New-Object System.Drawing.Point((S 12), (S 5))
    $script:Tabs = $tabs
    $status = New-Object System.Windows.Forms.StatusStrip
    $script:StatusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
    [void]$status.Items.Add($script:StatusLabel)

    # page 1: check this PC
    $p1 = New-Object System.Windows.Forms.TabPage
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
        'then come back here. Installs ask you first and open their own window, so you can watch them.') $W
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
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Absolute', (S 36))))
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('Percent', 100)))
    [void]$grid.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle('AutoSize')))
    $script:Grid = $grid
    $gscroll.Controls.Add($grid)
    $l1.Controls.Add($gscroll, 0, 1)
    $bar = New-Flow 'LeftToRight'
    $again = New-Button 'Check again'
    $again.Add_Click({ Invoke-Checks })
    $script:Summary = New-Label '' (S 640) -Bold
    $script:Summary.Margin = New-Object System.Windows.Forms.Padding((S 10), (S 8), 0, 0)
    $bar.Controls.Add($again)
    $bar.Controls.Add($script:Summary)
    $l1.Controls.Add($bar, 0, 2)
    $p1.Controls.Add($l1)

    # page 2: start a new game
    $p2 = New-Object System.Windows.Forms.TabPage
    $p2.Text = '2. Start a new game'
    $p2.Padding = New-Object System.Windows.Forms.Padding((S 10))
    $scroll = New-Object System.Windows.Forms.Panel
    $scroll.Dock = 'Fill'
    $scroll.AutoScroll = $true
    $flow = New-Flow
    $scroll.Controls.Add($flow)
    $p2.Controls.Add($scroll)
    $H = 11.5

    $script:StartNote = New-Label '' $W -Bold
    $script:StartNote.ForeColor = Get-StateColour 'bad'
    $flow.Controls.Add($script:StartNote)

    $flow.Controls.Add((New-Label '1. What kind of game?' $W -Bold -Size $H))
    $flow.Controls.Add((New-Label 'Pick a genre, press the button for a random one (press it again to reroll), or type your own idea. Claude then invents an original game for it and shows you the idea before it builds anything.' $W))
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
    $script:FolderPanel.Controls.Add((New-Label 'Your game gets its own folder inside this one, named after the game. The template stays as it is, so you can make more games from it.' $W))
    $frow = New-Flow 'LeftToRight'
    $script:FolderBox = New-Object System.Windows.Forms.TextBox
    $script:FolderBox.Width = S 560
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
    $script:GhNote = New-Label '' $W
    $flow.Controls.Add($script:GhNote)
    $script:ScCheck = New-Object System.Windows.Forms.CheckBox
    $script:ScCheck.Text = 'Put a "Keep Building" shortcut for the game on my desktop'
    $script:ScCheck.AutoSize = $true
    $script:ScCheck.Checked = $true
    $flow.Controls.Add($script:ScCheck)
    $flow.Controls.Add((New-Label 'It opens Claude in the game folder and carries on with the next task. To ask Claude something instead, press Esc once it starts and type.' $W))
    $script:RcCheck = New-Object System.Windows.Forms.CheckBox
    $script:RcCheck.Text = 'Turn on Remote Control in that shortcut'
    $script:RcCheck.AutoSize = $true
    $script:RcCheck.Checked = $true
    $flow.Controls.Add($script:RcCheck)
    $flow.Controls.Add((New-Label ('Lets you answer Claude from the Claude app on your phone while it builds, so the build doesn''t sit waiting until you''re back. ' +
        'Your PC must stay on with the Claude window open. Anyone signed in to your Claude account can watch and steer the session, so keep that account safe (page 3).') $W))
    $script:ScCheck.Add_CheckedChanged({ $script:RcCheck.Enabled = $script:ScCheck.Checked })

    $flow.Controls.Add((New-Label '4. Before you start' $W -Bold -Size $H))
    $srow = New-Flow 'LeftToRight'
    $script:StudioLabel = New-Label '' (S 400) -Bold
    $openStudio = New-Button 'Open Roblox Studio' (Act 'Open Studio' 'open-studio')
    $srow.Controls.Add($script:StudioLabel)
    $srow.Controls.Add($openStudio)
    $flow.Controls.Add($srow)
    $flow.Controls.Add((New-Label ('Open Roblox Studio with a new Baseplate (File > New > Baseplate) before you start, so Claude can connect to it.' + "`n`n" +
        'A Claude window opens. The first time, it may ask:' + "`n" +
        '   - Do you trust the files in this folder? Choose Yes.' + "`n" +
        '   - Use the Roblox_Studio MCP server? Choose Yes. Don''t choose the option for all future MCP servers.' + "`n" +
        'Then answer Claude''s questions with the arrow keys and Enter, or type your own answer. Sometimes it asks "Do you want to proceed?" before a command: see page 3.') $W))
    $script:StartButton = New-Button 'Start making my game'
    $script:StartButton.Font = New-Object System.Drawing.Font($script:BaseFont.FontFamily, 12, [System.Drawing.FontStyle]::Bold)
    $script:StartButton.Margin = New-Object System.Windows.Forms.Padding((S 3), (S 14), (S 3), (S 14))
    $script:StartButton.Add_Click({ try { Start-Setup } catch { Show-Info "Something went wrong: $($_.Exception.Message)" 'Error' } })
    $flow.Controls.Add($script:StartButton)

    # page 3: safety
    $p3 = New-Object System.Windows.Forms.TabPage
    $p3.Text = '3. Staying safe'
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
            'Choose your Claude account (the one with the Pro or Max plan). Anthropic Console is a different account that is billed for each use.',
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
            'Claude sometimes takes pictures of the whole screen to check Studio. Close or minimise private things (emails, bank pages, chats) while it works.',
            'Keep a GitHub backup private: it holds your game''s server scripts, which cheaters could study.'))
    )
    foreach ($sec in $safety) {
        $f3.Controls.Add((New-Label $sec[0] $W -Bold -Size $H))
        foreach ($line in $sec[1]) { $f3.Controls.Add((New-Label ('- ' + $line) $W)) }
    }

    $tabs.TabPages.Add($p1)
    $tabs.TabPages.Add($p2)
    $tabs.TabPages.Add($p3)
    $tabs.Add_SelectedIndexChanged({ if ($script:Tabs.SelectedIndex -eq 1) { Update-StudioLabel } })
    $form.Controls.Add($tabs)
    $form.Controls.Add($status)
    $script:Form = $form
    $form.Add_Shown({ Invoke-Checks })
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
}

$script:Template = Find-Template
if ($WriteIcon) { Save-AppIcon $WriteIcon; return }
if ($SelfTest) { Invoke-SelfTest; return }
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
# a newer exe run from Downloads updates the installed copy the desktop shortcut opens
if ($script:Template -and $AppExe) { [void](Install-AppExe) }
try { Show-Main }
catch {
    $con = [RGT.Native]::GetConsoleWindow()
    if ($con -ne [IntPtr]::Zero) { [void][RGT.Native]::ShowWindow($con, 5) }
    $msg = "$AppName stopped because of an error:`n`n$($_.Exception.Message)`n`nLine $($_.InvocationInfo.ScriptLineNumber)"
    [void][System.Windows.Forms.MessageBox]::Show($msg, $AppName, 'OK', 'Error')
    if (-not $AppExe) { Write-Host $msg; exit 1 }
}
