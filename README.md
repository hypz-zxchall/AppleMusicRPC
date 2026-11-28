# Apple Music RPC for macOS

A lightweight native macOS utility (Swift + SwiftUI + AppKit) that broadcasts your currently playing **Apple Music** track to **Discord Rich Presence**, featuring album artwork, live timestamps, a **"Listen on Apple Music"** button, and a real-time Discord card preview.

## Features

- **Native Apple-style UI & Menu Bar Integration:** Translucent macOS vibrancy window with ambient album-art glow, live animated equalizer bars, and quick menu bar toggle.
- **Listening Rich Presence (`type: 2`):** Displays track title, artist, album, and synced start/end progress timestamps over Discord's local IPC Unix socket.
- **"Listen on Apple Music" Button:** Automatically resolves direct Apple Music links (`music.apple.com`) via the iTunes Search API (with search URL fallback) so friends can open the same song.
- **Album Artwork Lookup:** Extracts embedded artwork locally for the app UI/preview and fetches public `600×600` cover URLs via iTunes Search (with Deezer fallback) for Discord.
- **Live Discord Preview:** Preview how your status card looks in both Dark and Light Discord themes, plus an interactive demo mode when nothing is playing.
- **Multi-language Support:** Automatically follows your macOS system language or lets you choose manually:
  - English (`en`)
  - Русский (`ru`)
  - 简体中文 (`zh-Hans`)
  - 繁體中文 (`zh-Hant`)
  - 日本語 (`ja`)
  - Deutsch (`de`)
  - Español (`es`)
- **Privacy & Open Source Friendly:** Does not hardcode any shared Discord Application ID — each user supplies their own free Application ID. Does not launch `Music.app` in the background if it is closed.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 6+ / Xcode Command Line Tools
- Discord desktop app running locally

## Install from Releases (DMG)

1. Download the latest `AppleMusicRPC-*.dmg` from [Releases](https://github.com/hypz-zxchall/AppleMusicRPC/releases).
2. Open the `.dmg` and drag **AppleMusicRPC.app** into **Applications**.
3. On first launch, if macOS warns about an unsigned open-source build, right-click **AppleMusicRPC.app → Open**, or run:
   ```bash
   xattr -cr /Applications/AppleMusicRPC.app
   ```

## Build from Source (Universal macOS Binary + DMG)

```bash
git clone https://github.com/hypz-zxchall/AppleMusicRPC.git
cd AppleMusicRPC
./Scripts/build_dmg.sh
open dist/AppleMusicRPC.app
```

To build only the `.app` bundle (without `.dmg`): `./Scripts/build_app.sh`.

## Setup (Discord Application ID)

1. Open the [Discord Developer Portal](https://discord.com/developers/applications) and click **New Application**.
2. Name it **Apple Music** (so Discord displays `Listening to Apple Music`).
3. Open **General Information** and copy the **Application ID**.
4. Open **Settings** inside `Apple Music RPC`, paste the **Application ID**, and enable **Rich Presence**.
5. When prompted by macOS, allow `Apple Music RPC` to control `Music`.

> Note: Discord intentionally disables clicking your own Rich Presence buttons on your own profile. Other Discord users can click **Listen on Apple Music** on your profile card to open the track.

## Running Tests

```bash
swift test --disable-sandbox --disable-xctest --enable-swift-testing \
  -Xswiftc -F/Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F/Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/usr/lib
```

## License

MIT — see [LICENSE](LICENSE).
