param(
    [string]$ApiBaseUrl = $env:SMARTDTM_API_BASE_URL,
    [string]$VodApiBaseUrl = $env:SMARTDTM_VOD_API_BASE_URL,
    [string]$VodSiteUrl = $env:SMARTDTM_VOD_SITE_URL,
    [string]$YoutubeApiBaseUrl = $env:SMARTDTM_YOUTUBE_API_BASE_URL,
    [string]$PlayerOrigin = $env:SMARTDTM_PLAYER_ORIGIN,
    [switch]$Build
)
$ErrorActionPreference = 'Stop'
$values = @{
    SMARTDTM_API_BASE_URL = $ApiBaseUrl
    SMARTDTM_VOD_API_BASE_URL = $VodApiBaseUrl
    SMARTDTM_VOD_SITE_URL = $VodSiteUrl
    SMARTDTM_YOUTUBE_API_BASE_URL = $YoutubeApiBaseUrl
    SMARTDTM_PLAYER_ORIGIN = $PlayerOrigin
}
foreach ($entry in $values.GetEnumerator()) {
    $uri = $null
    if (-not [Uri]::TryCreate($entry.Value, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') {
        throw "Définissez explicitement $($entry.Key) avec une URL HTTPS SmartDTM validée."
    }
}
if (-not $ApiBaseUrl.EndsWith('/api/v1') -or -not $VodApiBaseUrl.EndsWith('/api/v1') -or -not $YoutubeApiBaseUrl.EndsWith('/api/youtube')) {
    throw 'Les URL API doivent finir par /api/v1 ou /api/youtube selon le service.'
}
$nuget = & (Join-Path $PSScriptRoot 'setup_windows_nuget.ps1')
$env:PATH = "$(Split-Path -Parent $nuget);$env:PATH"
$defines = @(
    '--dart-define=APP_ENV=production'
    "--dart-define=SMARTDTM_API_BASE_URL=$ApiBaseUrl"
    "--dart-define=SMARTDTM_VOD_API_BASE_URL=$VodApiBaseUrl"
    "--dart-define=SMARTDTM_VOD_SITE_URL=$VodSiteUrl"
    "--dart-define=SMARTDTM_YOUTUBE_API_BASE_URL=$YoutubeApiBaseUrl"
    "--dart-define=SMARTDTM_PLAYER_ORIGIN=$PlayerOrigin"
)
if ($Build) {
    flutter build windows --release @defines @args
} else {
    flutter run -d windows @defines @args
}
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
