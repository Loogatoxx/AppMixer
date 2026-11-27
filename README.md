# 🎚️ AppMixer

**A per-app volume mixer for macOS.** Set the volume of each app on its own (Safari, Spotify, Discord, even FaceTime calls) from a small menu bar window with sliders.

![Swift](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-14.2%2B-000000?style=flat-square&logo=apple&logoColor=white)
![Built with Claude Code](https://img.shields.io/badge/Built%20with-Claude%20Code-D97757?style=flat-square)
![License: MIT](https://img.shields.io/badge/License-MIT-1a4d7a?style=flat-square)

🇫🇷 [Version française](README.fr.md)

<!-- DEMO -->

## Why

macOS has no public API for per-app volume. Existing tools either install a kernel driver or route all audio through a virtual device. AppMixer does it **without any driver**, using Core Audio **process taps** (macOS 14.2+):

1. For each controlled app, a *tap* captures its audio and mutes its original output.
2. A private *aggregate device* and a real-time IOProc mix all the taps.
3. Each stream is played back to the output device at the volume you chose.

## Features

- 🎚️ Per-app volume from 0 to **200 %** (boost mode)
- 🔇 Per-app mute
- 📊 Per-app VU meter, showing the level actually captured
- 🎧 Output device picker
- 👁️ "Only show apps that are playing" filter
- ↩️ One-click reset of every volume

## Requirements

- macOS 14.2 or later (tested on macOS 26)
- Xcode Command Line Tools (Swift 6+). The full Xcode is not required.

## Build & install

```bash
./install.sh        # builds, installs to /Applications and launches
# or just build the bundle:
./build.sh release  # outputs .build/release/AppMixer.app
```

The first time you control an app, macOS asks for **audio capture** permission. Accept it in System Settings → Privacy & Security.

## Architecture

| File | Role |
|---|---|
| `ProcessTapEngine.swift` | Taps, aggregate device and real-time IOProc (gain, mixing, clipping, VU meter) |
| `AudioProcess.swift` | Lists the apps that produce audio |
| `OutputDevice.swift` | Lists output devices |
| `MixerViewModel.swift` | UI state and logic |
| `ContentView.swift` | SwiftUI interface (sliders, mute, VU meter) |
| `AppMixerApp.swift` | `MenuBarExtra` app entry point |

## How it was built

I built AppMixer with **Claude Code**, and I use it every day. I set the goal: control FaceTime call volume with sliders, without installing a third-party driver. I turned down the easy route of reusing an existing audio router, which pushed us to build directly on Core Audio process taps. Every request, decision and fix is logged in [`historique_prompts.md`](historique_prompts.md) (in French).

## License

[MIT](LICENSE)
