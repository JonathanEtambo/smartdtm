$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$signingDirectory = Join-Path $projectRoot 'android/signing'
$keystore = Join-Path $signingDirectory 'smartdtm-upload.jks'
$properties = Join-Path $projectRoot 'android/key.properties'

if ((Test-Path -LiteralPath $keystore) -or (Test-Path -LiteralPath $properties)) {
    throw 'Une clé Android existe déjà. Conservez-la : cette commande ne la remplace jamais.'
}
if (-not (Get-Command keytool -ErrorAction SilentlyContinue)) {
    throw 'keytool est introuvable. Installez un JDK et relancez la commande.'
}

New-Item -ItemType Directory -Path $signingDirectory -Force | Out-Null
$password = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
try {
    $env:SMARTDTM_UPLOAD_KEY_PASSWORD = $password
    & keytool -genkeypair -v -keystore $keystore -storetype JKS `
        -alias upload -keyalg RSA -keysize 3072 -validity 10000 `
        -dname 'CN=SmartDTM Upload, O=Eglise DTM, C=CD' `
        -storepass:env SMARTDTM_UPLOAD_KEY_PASSWORD `
        -keypass:env SMARTDTM_UPLOAD_KEY_PASSWORD -noprompt
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $keystore)) {
        throw 'La génération de la clé a échoué.'
    }
    @(
        "storePassword=$password"
        "keyPassword=$password"
        'keyAlias=upload'
        'storeFile=../signing/smartdtm-upload.jks'
    ) | Set-Content -LiteralPath $properties -Encoding ascii
} finally {
    Remove-Item Env:SMARTDTM_UPLOAD_KEY_PASSWORD -ErrorAction SilentlyContinue
}

Write-Output "Clé créée : $keystore"
Write-Output "Configuration privée : $properties"
Write-Output 'Sauvegardez ces deux fichiers dans un emplacement privé distinct avant de publier.'
