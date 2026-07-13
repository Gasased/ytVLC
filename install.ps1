# Installs the ytVLC native messaging host for Firefox (current user).
$ErrorActionPreference = "Stop"

$manifestPath = Join-Path $PSScriptRoot "host\com.ytvlc.host.json"
$batPath = Join-Path $PSScriptRoot "host\open_in_vlc.bat"

if (-not (Test-Path $manifestPath)) { throw "Manifest not found: $manifestPath" }
if (-not (Test-Path $batPath)) { throw "Host launcher not found: $batPath" }

# Rewrite the "path" field in the manifest so it points to this folder's .bat
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$manifest.path = $batPath
$manifest | ConvertTo-Json | Set-Content -Path $manifestPath -Encoding UTF8

# Register with Firefox via HKCU
$regKey = "HKCU:\Software\Mozilla\NativeMessagingHosts\com.ytvlc.host"
New-Item -Path $regKey -Force | Out-Null
Set-ItemProperty -Path $regKey -Name "(Default)" -Value $manifestPath

Write-Host "ytVLC native messaging host installed successfully." -ForegroundColor Green
Write-Host ""
Write-Host "Registry: $regKey"
Write-Host "Manifest: $manifestPath"
Write-Host "Host:     $batPath"
Write-Host ""
Write-Host "Next steps:"
Write-Host "  1. Open Firefox and go to about:debugging#/runtime/this-firefox"
Write-Host "  2. Click 'Load Temporary Add-on...' and select the extension's manifest.json"
Write-Host "  3. Make sure the extension ID is 'ytvlc@dru'"
Write-Host "  4. Optional: install yt-dlp on PATH for direct YouTube stream resolution"
