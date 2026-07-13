# Native messaging host: receives {url: "..."} from Firefox, launches VLC to stream it.

$LogFile = Join-Path $PSScriptRoot "last_run.log"
function Log([string]$msg) {
    Add-Content -Path $LogFile -Value "$(Get-Date -Format 'HH:mm:ss.fff') $msg"
}

function Send-NativeResponse {
    param([hashtable]$Obj)
    $json = $Obj | ConvertTo-Json -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $lenBytes = [System.BitConverter]::GetBytes([UInt32]$bytes.Length)
    $stdout = [Console]::OpenStandardOutput()
    $stdout.Write($lenBytes, 0, 4)
    $stdout.Write($bytes, 0, $bytes.Length)
    $stdout.Flush()
    Log "response sent: $json"
}

Set-Content -Path $LogFile -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') host started"

try {
    # --- Read framed message from stdin ---
    $stdin = [Console]::OpenStandardInput()
    $lenBuf = New-Object byte[] 4
    $read = 0
    while ($read -lt 4) {
        $n = $stdin.Read($lenBuf, $read, 4 - $read)
        if ($n -le 0) { throw "stdin closed while reading length" }
        $read += $n
    }
    $msgLen = [System.BitConverter]::ToUInt32($lenBuf, 0)
    if ($msgLen -le 0 -or $msgLen -gt 1MB) { throw "invalid message length: $msgLen" }

    $msgBuf = New-Object byte[] $msgLen
    $read = 0
    while ($read -lt $msgLen) {
        $n = $stdin.Read($msgBuf, $read, $msgLen - $read)
        if ($n -le 0) { throw "stdin closed while reading message" }
        $read += $n
    }
    $json = [System.Text.Encoding]::UTF8.GetString($msgBuf)
    Log "received: $json"
    $msg = $json | ConvertFrom-Json
    $url = $msg.url
    if ([string]::IsNullOrWhiteSpace($url)) { throw "no url in message" }

    # --- Find VLC ---
    $vlc = $null
    foreach ($candidate in @(
        "C:\Program Files\VideoLAN\VLC\vlc.exe",
        "C:\Program Files (x86)\VideoLAN\VLC\vlc.exe"
    )) {
        if (Test-Path $candidate) { $vlc = $candidate; break }
    }
    if (-not $vlc) {
        $cmd = Get-Command vlc -ErrorAction SilentlyContinue
        if ($cmd) { $vlc = $cmd.Source }
    }
    if (-not $vlc) { throw "VLC not found" }
    Log "vlc: $vlc"

    # --- Find yt-dlp: PATH may be stale (Firefox started before install), so check known locations too ---
    $ytdlp = $null
    $cmd = Get-Command yt-dlp -ErrorAction SilentlyContinue
    if ($cmd) { $ytdlp = $cmd.Source }
    if (-not $ytdlp) {
        foreach ($candidate in @(
            "$env:LOCALAPPDATA\Microsoft\WinGet\Links\yt-dlp.exe",
            "$env:LOCALAPPDATA\Microsoft\WindowsApps\yt-dlp.exe"
        )) {
            if (Test-Path $candidate) { $ytdlp = $candidate; break }
        }
    }
    Log "yt-dlp: $(if ($ytdlp) { $ytdlp } else { 'not found' })"

    # --- Resolve stream URL(s) via yt-dlp for YouTube links, if available ---
    $vlcArgs = $null
    if ($ytdlp -and ($url -match "youtube\.com|youtu\.be")) {
        # Build format string from requested quality; high resolutions come as
        # separate video+audio streams (VLC joins them via --input-slave).
        $quality = "$($msg.quality)"
        if ($quality -match '^\d{3,4}$') {
            $fmt = "bestvideo[height<=$quality]+bestaudio/best[height<=$quality]/best"
        } else {
            $fmt = "bestvideo+bestaudio/best"
        }
        Log "resolving via yt-dlp, quality=$quality fmt=$fmt"
        try {
            $lines = & $ytdlp -g -f $fmt $url 2>$null
            Log "yt-dlp exit=$LASTEXITCODE lines=$(@($lines).Count)"
            if ($LASTEXITCODE -eq 0 -and $lines) {
                $lines = @($lines | Where-Object { $_ -and $_.Trim() })
                if ($lines.Count -ge 2) {
                    $vlcArgs = @("`"$($lines[0])`"", "--input-slave=`"$($lines[1])`"")
                } elseif ($lines.Count -eq 1) {
                    $vlcArgs = @("`"$($lines[0])`"")
                }
            }
        } catch {
            Log "yt-dlp error: $($_.Exception.Message)"
            $vlcArgs = $null
        }
    }
    if (-not $vlcArgs) { $vlcArgs = @("`"$url`"") }

    # Launch via WMI: Firefox runs this host in a job object that kills child
    # processes when the host exits, so a directly-spawned VLC dies instantly.
    # Win32_Process.Create spawns via the WMI service, outside Firefox's job.
    $cmdLine = "`"$vlc`" $($vlcArgs -join ' ')"
    Log "launching via WMI: $($cmdLine.Substring(0, [Math]::Min(250, $cmdLine.Length)))"
    $result = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmdLine }
    if ($result.ReturnValue -ne 0) { throw "WMI process create failed, code $($result.ReturnValue)" }
    Log "vlc started, pid=$($result.ProcessId)"

    Send-NativeResponse @{ ok = $true }
} catch {
    Log "ERROR: $($_.Exception.Message)"
    Send-NativeResponse @{ ok = $false; error = "$($_.Exception.Message)" }
}
