$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$toolDirectory = Join-Path $projectRoot '.tools\nuget'
$package = Join-Path $toolDirectory 'NuGet.CommandLine.6.14.3.nupkg'
$executable = Join-Path $toolDirectory 'nuget.exe'
New-Item -ItemType Directory -Force -Path $toolDirectory | Out-Null
if (-not (Test-Path -LiteralPath $executable)) {
    Invoke-WebRequest -Uri 'https://www.nuget.org/api/v2/package/NuGet.CommandLine/6.14.3' -OutFile $package -TimeoutSec 60
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($package)
    try {
        $entry = $archive.GetEntry('tools/NuGet.exe')
        if ($null -eq $entry) { throw 'NuGet.exe absent du paquet officiel.' }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $executable, $true)
    } finally { $archive.Dispose() }
}
if ((Get-AuthenticodeSignature -LiteralPath $executable).Status -ne 'Valid') {
    throw 'La signature de nuget.exe est invalide.'
}
Write-Output $executable
