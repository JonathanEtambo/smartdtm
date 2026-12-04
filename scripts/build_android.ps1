param(
    [ValidateSet('apk', 'appbundle')][string]$Format = 'apk',
    [string]$ApiBaseUrl = $env:SMARTDTM_API_BASE_URL,
    [string]$VodApiBaseUrl = $env:SMARTDTM_VOD_API_BASE_URL,
    [string]$VodSiteUrl = $env:SMARTDTM_VOD_SITE_URL,
    [string]$YoutubeApiBaseUrl = $env:SMARTDTM_YOUTUBE_API_BASE_URL,
    [string]$PlayerOrigin = $env:SMARTDTM_PLAYER_ORIGIN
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
flutter build $Format --release --dart-define=APP_ENV=production `
    "--dart-define=SMARTDTM_API_BASE_URL=$ApiBaseUrl" `
    "--dart-define=SMARTDTM_VOD_API_BASE_URL=$VodApiBaseUrl" `
    "--dart-define=SMARTDTM_VOD_SITE_URL=$VodSiteUrl" `
    "--dart-define=SMARTDTM_YOUTUBE_API_BASE_URL=$YoutubeApiBaseUrl" `
    "--dart-define=SMARTDTM_PLAYER_ORIGIN=$PlayerOrigin" @args
if ($LASTEXITCODE -ne 0) {
    throw "La compilation Android $Format a échoué (code $LASTEXITCODE)."
}
