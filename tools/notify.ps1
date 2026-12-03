# Shows a Windows notification when Claude is waiting for you in this game: it finished a minute ago and nobody has
# typed since (-Kind idle), or it is asking before it runs something (-Kind permission). Claude Code runs it from the
# Notification hooks in .claude/settings.json, in the background, so Claude never waits for it.
# Try it:   powershell -ExecutionPolicy Bypass -File tools\notify.ps1 -Kind idle
# -DryRun prints the notification instead of showing it.
param([ValidateSet('idle', 'permission')][string]$Kind = 'idle', [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $PSScriptRoot

# the game's name from CLAUDE.md ("# <Game> - rules for Claude", with a long dash), or the folder's name
$name = Split-Path -Leaf $dir
$cm = Join-Path $dir 'CLAUDE.md'
if (Test-Path -LiteralPath $cm) {
    $pattern = '^# (.+?) ' + [char]0x2014 + ' rules for Claude'
    foreach ($line in [IO.File]::ReadAllLines($cm)) {
        if ($line -match $pattern) {
            if ($Matches[1] -notmatch '\{\{') { $name = $Matches[1].Trim() }
            break
        }
    }
}

# the next checklist item, found the same way as the My games page of Roblox Game Maker
$next = ''
foreach ($f in @(Get-ChildItem -LiteralPath $dir -File -Filter '*.md' | Where-Object { $_.Name -match '^\d\d_.+\.md$' } | Sort-Object Name)) {
    foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
        if ($line -match '^\s*- \[ \]\s*(.+)$') { $next = ($Matches[1] -replace '[*`]', '').Trim(); break }
    }
    if ($next) { break }
}

if ($Kind -eq 'permission') {
    $title = "${name}: Claude is asking you"
    $text = 'Claude wants to run something and is waiting for your answer. Open the Claude window to choose.'
} elseif ($next -match 'HUMAN CHECK') {
    $title = "$name is waiting for you"
    $text = "Your turn: $next"
} else {
    $title = "${name}: Claude has stopped"
    $text = 'Claude is waiting for you. Open the Claude window to see what it said.'
}
# Windows cuts the title at 63 characters and the text at 255
if ($title.Length -gt 63) { $title = $title.Substring(0, 60) + '...' }
if ($text.Length -gt 250) { $text = $text.Substring(0, 247) + '...' }

if ($DryRun) { "TITLE: $title"; "TEXT:  $text"; return }

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$icon = New-Object System.Windows.Forms.NotifyIcon
$icon.Icon = [System.Drawing.SystemIcons]::Information
$icon.Text = 'Claude is waiting'
$icon.Visible = $true
$icon.ShowBalloonTip(10000, $title, $text, [System.Windows.Forms.ToolTipIcon]::Info)
# the notification needs this script to stay running while Windows shows it
Start-Sleep -Seconds 10
$icon.Dispose()
