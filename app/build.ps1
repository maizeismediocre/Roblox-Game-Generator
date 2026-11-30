# Builds RobloxGameMaker.exe and SHA256SUMS.txt into build\ from app\Launcher.cs and app\RobloxGameMaker.ps1.
# Uses only what comes with Windows: Windows PowerShell 5.1 and the .NET Framework 4 C# compiler (csc.exe).
# The GitHub Actions workflow (.github/workflows/release.yml) runs this for every release.
# Usage, from the template folder:
#   powershell -NoProfile -ExecutionPolicy Bypass -File app\build.ps1 [-Version 1.2.0]
param([string]$Version = '0.0.0')
$ErrorActionPreference = 'Stop'

$v = $Version.Trim().TrimStart('v', 'V')
if ($v -notmatch '^\d{1,5}(\.\d{1,5}){0,3}$') { throw "Version '$Version' must look like 1.2.0 (or v1.2.0)." }
$parts = @($v.Split('.'))
while ($parts.Count -lt 4) { $parts += '0' }
$v4 = $parts -join '.'

$app = $PSScriptRoot
$root = Split-Path -Parent $app
$out = Join-Path $root 'build'
New-Item -ItemType Directory -Force -Path $out | Out-Null

$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path -LiteralPath $csc)) { throw 'The .NET Framework 4 C# compiler (csc.exe) was not found.' }
$sma = [PSObject].Assembly.Location   # System.Management.Automation (Windows PowerShell 5.1)
$script = Join-Path $app 'RobloxGameMaker.ps1'
$launcher = Join-Path $app 'Launcher.cs'
$ico = Join-Path $out 'app.ico'
$info = Join-Path $out 'BuildInfo.cs'
$exe = Join-Path $out 'RobloxGameMaker.exe'   # no spaces: GitHub turns spaces in release file names into dots

# the icon is drawn by the app itself, so the exe and the window always match
$ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
& $ps -NoProfile -ExecutionPolicy Bypass -STA -File $script -WriteIcon $ico
if ($LASTEXITCODE -or -not (Test-Path -LiteralPath $ico)) { throw 'Writing the icon failed.' }

[IO.File]::WriteAllText($info, "static class BuildInfo { public const string Version = `"$v4`"; }`r`n", (New-Object Text.UTF8Encoding($false)))

& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$exe" "/win32icon:$ico" "/resource:$script,RobloxGameMaker.ps1" `
    /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "/reference:$sma" $launcher $info
if ($LASTEXITCODE) { throw "The C# compiler failed (exit code $LASTEXITCODE)." }

$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLower()
[IO.File]::WriteAllText((Join-Path $out 'SHA256SUMS.txt'), "$hash  RobloxGameMaker.exe`n", (New-Object Text.UTF8Encoding($false)))
Remove-Item -LiteralPath $info
"Built $exe (version $v4)"
"SHA256 $hash"
