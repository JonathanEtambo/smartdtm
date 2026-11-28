param([string]$ConfigFile="$PSScriptRoot\heartbeat.local.env")
$ErrorActionPreference='Stop'
if(!(Test-Path -LiteralPath $ConfigFile)){throw "Configuration absente : $ConfigFile"}
Get-Content -LiteralPath $ConfigFile | ForEach-Object {if($_ -match '^([^#=]+)=(.*)$'){Set-Item -Path "Env:$($matches[1].Trim())" -Value $matches[2].Trim()}}
$headers=@{Authorization="Bearer $env:HEARTBEAT_TOKEN";Accept='application/json'}
$body=@{channel_slug=$env:CHANNEL_SLUG;status='online';stream_url=$env:STREAM_URL}|ConvertTo-Json
while($true){try{Invoke-RestMethod -Method Post -Uri $env:HEARTBEAT_API_URL -Headers $headers -ContentType 'application/json' -Body $body -TimeoutSec 8|Out-Null;Add-Content "$PSScriptRoot\logs\heartbeat.log" "$(Get-Date -Format o) heartbeat envoyé"}catch{Add-Content "$PSScriptRoot\logs\heartbeat.log" "$(Get-Date -Format o) échec heartbeat: $($_.Exception.Message)"};Start-Sleep -Seconds 30}
