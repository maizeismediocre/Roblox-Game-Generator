# Opens the game in Roblox Studio and waits for its window. Used by the open-studio skill.
#   From the cloud save (normal):  powershell -ExecutionPolicy Bypass -File .claude/skills/open-studio/scripts/open-place.ps1 -PlaceId 1234567890
#   From the backup file (only if the place was never saved to Roblox):
#                                  powershell -ExecutionPolicy Bypass -File .claude/skills/open-studio/scripts/open-place.ps1 -File "C:\path\Game Backup.rbxl"
# Prints one line: OPENED / TIMEOUT / ERROR, plus every open Studio window.
# It only starts Roblox Studio; it never clicks, types or closes anything.
param(
    [string]$PlaceId,
    [string]$File,
    [int]$TimeoutSec = 150
)

function Get-StudioWindows {
    @(Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle } |
        ForEach-Object { [pscustomobject]@{ Id = $_.Id; Title = $_.MainWindowTitle } })
}
function Format-Windows($list) {
    if ($list.Count -eq 0) { return "Windows: (none)" }
    "Windows: " + (($list | ForEach-Object { "$($_.Id): $($_.Title)" }) -join " | ")
}

if (-not $PlaceId -and -not $File) { "ERROR: give -PlaceId (the cloud save) or -File (the backup .rbxl)"; exit 1 }
if ($PlaceId -and $PlaceId -notmatch '^\d+$') { "ERROR: -PlaceId must be digits only (got '$PlaceId'); is save-game's place id still a placeholder?"; exit 1 }
if ($File -and -not (Test-Path -LiteralPath $File)) { "ERROR: backup file not found: $File"; exit 1 }

# Newest installed Studio (the version folder changes with every Studio update).
$exe = Get-ChildItem "$env:LOCALAPPDATA\Roblox\Versions" -Recurse -Filter RobloxStudioBeta.exe -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $exe) { "ERROR: Roblox Studio is not installed (no RobloxStudioBeta.exe under $env:LOCALAPPDATA\Roblox\Versions)"; exit 1 }

$before = Get-StudioWindows
if ($PlaceId) {
    # The place's universe (experience) id, from Roblox's public API (sends only the place id).
    try {
        $universeId = (Invoke-RestMethod "https://apis.roblox.com/universes/v1/places/$PlaceId/universe" -TimeoutSec 20).universeId
    } catch {
        "ERROR: couldn't look up the universe id for place $PlaceId (offline, or the place id is wrong): $($_.Exception.Message)"; exit 1
    }
    if (-not $universeId) { "ERROR: Roblox returned no universe for place $PlaceId"; exit 1 }
    Start-Process $exe.FullName -ArgumentList "-task", "EditPlace", "-placeId", $PlaceId, "-universeId", $universeId
    $what = "place $PlaceId (universe $universeId) from the cloud"
} else {
    Start-Process $exe.FullName -ArgumentList "`"$File`""
    $what = "backup file $File"
}

# Wait for a NEW Studio window with a place open ("<name> - Roblox Studio"), skipping the bare start
# page and the stand-in "Place1 - Roblox Studio" title Studio shows while a cloud place loads, and
# only once the title has stayed the same for two checks in a row.
$start = Get-Date
$lastSeen = $null
while (((Get-Date) - $start).TotalSeconds -lt $TimeoutSec) {
    Start-Sleep -Seconds 3
    $now = Get-StudioWindows
    $candidate = $now | Where-Object {
        $w = $_
        $_.Title -like "* - Roblox Studio*" -and $_.Title -notmatch '^Place\d+ - Roblox Studio' -and
            -not ($before | Where-Object { $_.Id -eq $w.Id -and $_.Title -eq $w.Title })
    } | Select-Object -First 1
    $key = if ($candidate) { "$($candidate.Id)|$($candidate.Title)" } else { $null }
    $new = if ($key -and $key -eq $lastSeen) { $candidate } else { $null }
    $lastSeen = $key
    if ($new) {
        "OPENED: $what -> window '$($new.Title)' after $([int]((Get-Date) - $start).TotalSeconds) s"
        Format-Windows $now
        exit 0
    }
}
"TIMEOUT: no new place window after $TimeoutSec s (a sign-in, update or recovery dialog may be waiting)"
Format-Windows (Get-StudioWindows)
exit 2
