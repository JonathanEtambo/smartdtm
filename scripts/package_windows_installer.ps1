$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$manifest = Get-Content (Join-Path $projectRoot 'pubspec.yaml') -Raw
if ($manifest -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$') { throw 'Version Flutter invalide dans pubspec.yaml.' }
$version = $Matches[1]
$build = $Matches[2]
$exe = Join-Path $projectRoot 'build/windows/x64/runner/Release/smartdtm.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw 'Compilez Windows release avant de créer le programme installation.' }
$actual = (Get-Item -LiteralPath $exe).VersionInfo.ProductVersion
if ($actual -ne "$version+$build") { throw "Le build Windows ($actual) ne correspond pas à pubspec.yaml ($version+$build)." }
$installer = Get-Command ISCC.exe -ErrorAction SilentlyContinue
if (-not $installer) {
    foreach ($candidate in @((Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'), 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe', 'C:\Program Files\Inno Setup 6\ISCC.exe')) {
        if (Test-Path -LiteralPath $candidate) { $installer = Get-Item -LiteralPath $candidate; break }
    }
}
if (-not $installer) { throw 'Inno Setup 6 est requis. Installez-le depuis jrsoftware.org, puis relancez ce script.' }
$installerPath = if ($installer -is [System.Management.Automation.CommandInfo]) { $installer.Source } else { $installer.FullName }
& $installerPath "/DAppVersion=$version" "/DBuildNumber=$build" (Join-Path $projectRoot 'windows/installer/SmartDTM.iss')
if ($LASTEXITCODE -ne 0) { throw "Inno Setup a échoué (code $LASTEXITCODE)." }
$output = Join-Path $projectRoot "release/SmartDTM-$version+$build-setup.exe"
if (-not (Test-Path -LiteralPath $output)) { throw 'Installateur introuvable après compilation.' }
Get-Item -LiteralPath $output | Select-Object FullName,Length
Get-FileHash -LiteralPath $output -Algorithm SHA256 | Select-Object Hash
