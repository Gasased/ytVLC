# ytVLC — Open in VLC (Firefox, Windows)

One-click Firefox toolbar button that **streams** the current tab's video in VLC — YouTube up to 4K, plus anything else VLC or yt-dlp can handle. Nothing is downloaded; VLC plays the stream directly.

## Features

- 🖱️ One click — no menus, no copy-pasting URLs
- 🎞️ Quality picker in the extension options (Best / 4K / **2K default** / 1080p / 720p / 480p)
- 🔊 High resolutions work properly: yt-dlp resolves separate video+audio streams and VLC plays them in sync (`--input-slave`)
- 🎨 Theme-adaptive toolbar icon (`context-fill` SVG — matches Firefox's own icons in light and dark themes)
- 🌐 Non-YouTube URLs are passed straight to VLC (direct files, m3u8/HLS, anything VLC supports)

## How it works

Firefox extensions can't launch programs, so there are two parts:

| Part | What it does |
|---|---|
| `extension/` | Toolbar button; sends `{url, quality}` to the native host via [native messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging) |
| `host/` | A `.bat` + PowerShell script Firefox launches; resolves the stream with yt-dlp (for YouTube) and starts VLC |

VLC is launched via WMI (`Win32_Process.Create`) rather than a normal spawn — Firefox runs native hosts inside a Windows job object that kills all child processes when the host exits, and WMI escapes that job.

## Requirements

- Windows, Firefox
- [VLC](https://www.videolan.org/) (default install location auto-detected)
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) on PATH — required for YouTube quality selection and reliability:
  ```
  winget install --id yt-dlp.yt-dlp
  ```

## Install

1. Clone this repo anywhere (path can change later — just re-run the installer).
2. Register the native host (one HKCU registry key, **no admin needed**):
   ```
   powershell -ExecutionPolicy Bypass -File install.ps1
   ```
3. Restart Firefox (it reads the native-host registry at startup).
4. Load the extension:
   - **Temporary** (dev/testing, unloads on Firefox restart): `about:debugging#/runtime/this-firefox` → *Load Temporary Add-on* → select `extension/manifest.json`.
   - **Permanent**: zip the contents of `extension/`, submit for self-distribution signing on [addons.mozilla.org](https://addons.mozilla.org/developers/), and install the signed `.xpi`. (Or use Firefox Developer Edition / ESR with `xpinstall.signatures.required = false`.)

## Use

Open a video page and click the cone button. Expect ~5 seconds while yt-dlp resolves the stream, then VLC opens.

- `▶` green badge — sent to VLC
- `!` red badge — failed (see Troubleshooting)

Set quality: right-click the button → *Manage Extension* → *Options*.

## Troubleshooting

Every click writes a full trace to `host/last_run.log` (URL, yt-dlp result, VLC pid). Extension-side logs (prefix `[ytVLC]`) are in `about:debugging` → the extension's *Inspect* console.

| Symptom | Fix |
|---|---|
| Red `!` immediately | Host not registered — run `install.ps1`, restart Firefox |
| Green `▶` but no VLC | Check `host/last_run.log`; also check an existing VLC window's playlist (single-instance mode) |
| Low quality | Install yt-dlp; check the quality option |
| YouTube error inside VLC | Install yt-dlp (VLC's built-in YouTube support breaks often) |
| Moved the folder | Re-run `install.ps1` — it rewrites paths |

## License

MIT
