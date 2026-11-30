param(
  [Parameter(Mandatory=$true)][ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })][string]$ExePath
)
$resolved = (Resolve-Path -LiteralPath $ExePath).Path
if ([IO.Path]::GetFileName($resolved) -notmatch '^smartdtm.*\.exe$') {
  throw 'Sélectionnez le programme SmartDTM installé.'
}
$command = '"' + $resolved + '" "%1"'
$key = 'HKCU:\Software\Classes\smartdtm'
New-Item -Path $key -Force | Out-Null
Set-Item -Path $key -Value 'URL:SmartDTM Video Link'
New-ItemProperty -Path $key -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
New-Item -Path "$key\shell\open\command" -Force | Out-Null
Set-Item -Path "$key\shell\open\command" -Value $command
Write-Host 'Protocole smartdtm:// enregistré pour cet utilisateur.'
