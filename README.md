<h1 align="center">Contour</h1>

<p align="center"><b>Your trackpad's edges, tuned to the app you're in.</b></p>

<p align="center">
  <a href="https://github.com/getstudionine/contour/releases/latest"><img src="https://img.shields.io/github/v/release/getstudionine/contour?label=download&color=0a84ff" alt="Latest release"></a>
  <a href="https://github.com/getstudionine/contour/actions/workflows/build.yml"><img src="https://github.com/getstudionine/contour/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-1d1d1f" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-M1%20or%20later-1d1d1f" alt="Apple silicon, M1 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-MIT-30d158" alt="MIT licence"></a>
  <a href="https://github.com/getstudionine/contour/stargazers"><img src="https://img.shields.io/github/stars/getstudionine/contour?style=flat&color=ff9f0a" alt="Stars"></a>
</p>

<p align="center">
  <img src="docs/edges.svg" width="720" alt="Contour's default layout: right edge volume, left edge brightness, top edge keyboard light, bottom edge tracks, double-tap corners for mute and play">
</p>

<p align="center">
  <a href="https://github.com/getstudionine/contour/raw/main/docs/contour-demo.mp4"><b>▶ Watch the 30-second demo</b></a>
  · <a href="https://github.com/getstudionine/contour/raw/main/docs/contour-ui.mp4">the real app (MP4)</a>
  · <a href="https://github.com/getstudionine/contour/raw/main/docs/contour-demo-vertical.mp4">vertical version</a>
</p>

Slide a finger along an edge of the MacBook trackpad to change volume, brightness or keyboard light. Double-tap a corner to mute or play. Then give each app its own edges: scrub video along the bottom in IINA, switch tabs along the top in Safari, zoom in Preview, undo and redo by sliding in Figma.

**Free to use** and open source, from [studio nine](https://getstudionine.com/?ref=contour). Native Swift and SwiftUI, under 1 MB, no Electron, no analytics.

> **Like Contour? Get studio nine.** Nine more small Mac apps that each do one thing well: a home for the MacBook notch, window snapping, a quieter menu bar, screen capture and more. Free for 7 days, then US$9.99 once for all of them until 7 January 2027 (US$19.99 after that).
> **[getstudionine.com →](https://getstudionine.com/?ref=contour)**

## Install

**Homebrew** (recommended):

```sh
brew tap getstudionine/studionine https://github.com/getstudionine/studionine
brew install --cask contour
```

**Or download** the `.dmg` from the [latest release](https://github.com/getstudionine/contour/releases/latest), open it and drag Contour to Applications.

**First launch.** Contour isn't notarised by Apple yet, so macOS may block it the first time. Open it once, then go to **System Settings > Privacy & Security** and click **Open Anyway**. Or run:

```sh
xattr -dr com.apple.quarantine "/Applications/Contour.app"
```

**Permission.** Allow Contour in **System Settings > Privacy & Security > Accessibility**. It needs this to send volume, brightness and keyboard shortcuts.

**Update** with `brew upgrade --cask contour`. **Remove** with `brew uninstall --cask --zap contour`.

Requires macOS 13 Ventura or later. Apple silicon only (M1 or later).

## What it does

| Gesture | Default |
|---|---|
| Slide along the right edge | Volume |
| Slide along the left edge | Display brightness |
| Slide along the top edge | Keyboard light |
| Swipe along the bottom edge | Next / previous track |
| Double-tap the top-right corner | Mute |
| Double-tap the top-left corner | Play / pause |
| Three-finger tap | Middle click |
| Four-finger tap | Mission Control |

Every edge, corner and tap can be changed. Each edge can be volume, brightness, keyboard light, track skip, video scrubbing, zoom, undo/redo, tab switching, scrolling or switching desktops.

**Per-app edges.** In Settings > Per App, pick an app and change only the edges you want; the rest stay as they are everywhere else. Contour comes with a few to start: QuickTime, IINA and VLC (scrub video along the bottom), Safari and Chrome (tabs along the top), Preview (zoom) and Figma (zoom and undo/redo). The menu bar shows what the edges do in the app you're using right now.

**Draw to act.** In Settings > Draw, give a letter something to do: open an app or a website, run a Shortcut, or any tap action. Then hold Control and Option, draw the capital letter on the trackpad with one finger, and let go. If Contour doesn't read your handwriting, teach it: draw the letter once or twice. The drawings stay on your Mac.

**Ready-made sets.** One click sets every edge and corner for video editing, music, browsing or drawing. Your own setup is kept, and comes back with one click.

**Feels native.** You get the system's own volume and brightness overlays, a haptic tick on each step, and the pointer stays put while you slide. A finger that starts on an edge and moves inwards is normal pointer use, so the edges don't get in the way.

## Build from source

```sh
git clone https://github.com/getstudionine/contour && cd contour
swift test                 # gesture recogniser tests (run on macOS or Linux)
./scripts/build-app.sh     # builds dist/Contour.app and a .dmg
```

## How it works

- `Sources/CMultitouch` reads raw touch frames from Apple's private MultitouchSupport framework, loaded at run time. This is the same approach other trackpad tools use; if a future macOS removes it, Contour says so in the menu instead of crashing.
- `Sources/ContourCore` is plain Swift with no AppKit: the gesture recogniser (edges, corners, multi-finger taps) and settings. It has unit tests and runs on any platform.
- `Sources/Contour` is the SwiftUI menu bar app: it turns gestures into media keys, shortcuts, scrolls and clicks for the app in front.

## Notes

- **Corners and clicks.** While a finger is in a corner that has an action, Contour holds back tap-to-click so a double-tap doesn't also double-click. Corners set to "Nothing" are untouched.
- **Three-finger tap.** If macOS uses three-finger tap for Look Up (System Settings > Trackpad), choose one or the other.
- **Updates and permission.** Builds signed ad hoc get a new signature each version, so macOS may ask for Accessibility again after an update.
- **Light on battery.** Contour works only while your fingers are on the trackpad. Otherwise nothing runs: no timers (only while you draw a letter does it watch for the keys to be let go), and it stops checking for the Accessibility permission once you've allowed it.

## Screenshots

<p align="center">
  <img src="docs/contour-ui.gif" width="360" alt="Contour's menu: the trackpad map changes as you switch apps">
</p>

<p align="center">
  <img src="docs/contour-light.png" width="360" alt="Contour menu, light mode"> <img src="docs/contour-dark.png" width="360" alt="Contour menu, dark mode">
</p>

On macOS 26 Tahoe, Contour uses Liquid Glass; on earlier macOS it keeps the classic look. [Download the demo video](https://github.com/getstudionine/contour/raw/main/docs/contour-ui.mp4) (MP4).

These are recorded from the real app on a macOS 26 build machine: `Contour --showcase out.png [--dark]` saves a screenshot and `Contour --demo out.mp4` records the demo.

## Contributing

Issues and pull requests are welcome. Run `swift test` before you open one; the core tests run on macOS and Linux.

## Star history

<a href="https://star-history.com/#getstudionine/contour&Date">
  <img src="https://api.star-history.com/svg?repos=getstudionine/contour&type=Date" alt="Star history chart" width="600">
</a>

If Contour is useful to you, a star helps other people find it.

## Licence

MIT. See [LICENSE](LICENSE).
