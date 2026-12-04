param([Parameter(Mandatory=$true)][string]$SigningCertificateSha256)
$ErrorActionPreference = 'Stop'
$fingerprint = $SigningCertificateSha256.Trim().ToUpperInvariant()
if ($fingerprint -notmatch '^([0-9A-F]{2}:){31}[0-9A-F]{2}$') {
    throw 'Fournissez la valeur de empreinte SHA-256 de la clé de signature Android publiée (32 octets hexadécimaux séparés par :).'
}
$destination = Join-Path $PSScriptRoot '..\backend\public\.well-known\assetlinks.json'
$payload = @(
    @{
        relation = @('delegate_permission/common.handle_all_urls')
        target = @{
            namespace = 'android_app'
            package_name = 'com.fraisetech.smartdtv'
            sha256_cert_fingerprints = @($fingerprint)
        }
    }
)
New-Item -ItemType Directory -Force (Split-Path -Parent $destination) | Out-Null
ConvertTo-Json -InputObject $payload -Depth 6 | Set-Content -LiteralPath $destination -Encoding utf8
Write-Host "Fichier généré : $destination"
Write-Host 'Déployez-le sous https://eglisedtm.org/.well-known/assetlinks.json puis vérifiez sa réponse HTTP 200.'
Write-Host 'Conservez aussi le fichier sur live.fermekilo6.com si les anciens liens /v/ y restent actifs.'

