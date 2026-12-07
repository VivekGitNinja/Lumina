# Lumina

**Lumina is a free, open-source macOS app that wraps your screen edges in a soft glow coloured by the album art of whatever you're playing** — with a floating now-playing window, synced lyrics, and a glow that pulses with the music.

It is a free alternative to Lumn (a paid $9.99 app). Lumina was written from scratch in Swift — no code or assets were copied from Lumn, and Lumina is not affiliated with or endorsed by Lumn.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift 5](https://img.shields.io/badge/Swift-5-orange) ![License: MIT](https://img.shields.io/badge/License-MIT-green)

## Features

- **Edge-glow overlay** — every display gets a soft gradient glow around its edges, coloured by the two dominant colours of the current track's album art (1- or 2-colour gradient, adjustable thickness and glow). The overlay is click-through and never steals focus.
- **Music Sync** — the glow pulses with the beat, driven by real-time system-audio analysis through a public CoreAudio output-device tap (no driver, no kernel extension). Also has Default, Idle (gentle breathing) and None animation modes.
- **Now-playing window** — big album art, track title and artist, progress bar with seek, play/pause, skip, ±15 s, shuffle and repeat controls. Keyboard shortcuts work when the window is focused: `Space` play/pause, `←` / `→` previous/next.
- **Synced lyrics** — word-accurate lyrics from the free [LRCLIB](https://lrclib.net) database, with the current line highlighted and auto-scrolled.
- **Works with Spotify and Apple Music** — reads the current track, artwork and playback state via AppleScript (public API) and can control playback.
- **Notch-aware** — on MacBooks with a camera notch, the glow is drawn clear of the notch when "Notch compatibility" is on.
- **Settings** — gradient (1/2 colours), animation mode, notch compatibility, thickness, glow, override album colour with custom primary/secondary pickers, per-display enable/disable, now-playing display picker, lock-screen player, show in Dock, launch at login, and update checking (against GitHub Releases).
- **Menu-bar app** — lives in the menu bar with the current track shown in its menu; "Show in Dock" can be turned off.

## Requirements

- A Mac running **macOS 14 or later** (Apple silicon recommended; Intel is best-effort)
- **Xcode 15 or later** (from the Mac App Store — free, needs an Apple ID, no paid developer account required)

> **Honest note:** this code was written on a Linux machine without access to a Mac, so it has **not been compiled or tested on macOS yet**. The APIs used are all public and standard for this kind of app, but please treat the first build as a test — if Xcode reports an error, open an issue with the error message and it will be fixed.

## Build & run

```bash
git clone https://github.com/VivekGitNinja/Lumina.git
cd Lumina
open Lumina.xcodeproj
```

Then in Xcode:

1. Select the **Lumina** scheme at the top and **My Mac** as the destination.
2. Press **⌘R** (Product → Run). Xcode builds the app and launches it.
3. The first time, macOS may ask for **Automation permission** so Lumina can read the current track from Spotify / Apple Music — click **OK**.
4. Play something on Spotify or Apple Music and the glow appears.

To build a release `.app` from the command line:

```bash
xcodebuild -project Lumina.xcodeproj -scheme Lumina -configuration Release build
# The app lands in ~/Library/Developer/Xcode/DerivedData/Lumina-*/Build/Products/Release/Lumina.app
```

Copy `Lumina.app` to `/Applications` if you want it to launch at login reliably.

## First-launch warning (unsigned app)

Lumina is not signed with an Apple Developer ID (that costs $99/year), so macOS will show **"Lumina can't be opened because Apple cannot check it for malicious software"** the first time you open the built app. To allow it:

1. Right-click (Control-click) `Lumina.app` → **Open**, then click **Open** in the dialog — or
2. Go to **System Settings → Privacy & Security**, scroll to the warning about Lumina, and click **Open Anyway**.

After that it opens normally.

## How Music Sync works

Lumina registers a CoreAudio IOProc on the default output device and reads (never writes) the mixed audio buffers to measure loudness and detect beats. This is a public API and needs no audio driver. It only works in a non-sandboxed app, which is why Lumina ships without an App Sandbox entitlement. If the tap ever yields silence, the glow falls back to its Idle animation.

## Permissions used

| Permission | Why |
|---|---|
| Automation (AppleScript) | Read the current track and control Spotify / Apple Music |
| Network (LRCLIB + update check) | Fetch synced lyrics and check GitHub Releases for updates |
| Launch at login (optional) | Only if you turn it on in Settings |

Lumina records nothing, uploads nothing, and has no analytics or tracking.

## Limitations

- **Lock-screen player:** true lock-screen display is not possible with public macOS APIs. The "Lock screen player" setting raises the player above full-screen apps instead.
- **Music Sync** needs audio actually playing through the default output device; Bluetooth/airplay routing quirks may reduce accuracy.
- **Lyrics** come from LRCLIB's community database — obscure tracks may have no synced lyrics.

## Project structure

```
Lumina/
├── Lumina.xcodeproj/          # Xcode project (open this)
└── Lumina/                    # App target
    ├── App/                   # @main entry + AppDelegate
    ├── GlowOverlay/           # Edge-glow windows + drawing + manager
    ├── Audio/                 # CoreAudio tap + beat detection
    ├── Metadata/              # Spotify / Apple Music bridge + track poller
    ├── Lyrics/                # LRCLIB client + LRC parser
    ├── NowPlaying/            # Player window, player UI, lyrics UI
    ├── Settings/              # Settings store, settings UI, updater, login item
    ├── MenuBar/               # Menu-bar status item
    ├── Color/                 # Dominant-colour extraction from album art
    ├── Assets.xcassets/       # App icon
    └── Info.plist
```

## Contributing

Issues and pull requests are welcome. If you build it on a Mac and something fails, please paste the exact Xcode error — that is the fastest way to get it fixed.

## License

MIT — see [LICENSE](LICENSE).
