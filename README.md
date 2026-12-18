# Contour

**Your trackpad's edges, tuned to the app you're in.**

Slide a finger along an edge of the MacBook trackpad to change volume, brightness or keyboard light. Double-tap a corner to mute or play. Then give each app its own edges: scrub video along the bottom in IINA, switch tabs along the top in Safari, zoom in Preview, undo and redo by sliding in Figma.

Free and open source, from [studio nine](https://getstudionine.com). Native Swift and SwiftUI, about 1 MB, no Electron, no analytics.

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

**Feels native.** You get the system's own volume and brightness overlays, a haptic tick on each step, and the pointer stays put while you slide. A finger that starts on an edge and moves inwards is normal pointer use, so the edges don't get in the way.

## Install

Download the `.dmg` from [Releases](../../releases). A Homebrew cask in the [studio nine tap](https://github.com/Dharma-09/studionine) follows the first release. Requires macOS 13 Ventura or later. Works with the built-in trackpad, the Magic Trackpad and the Magic Mouse.

On first launch, allow Contour in **System Settings > Privacy & Security > Accessibility**. It needs this to send volume, brightness and keyboard shortcuts. Contour is not notarised yet, so the first time, open it, then click **Open Anyway** in Privacy & Security.

## Build from source

```sh
git clone https://github.com/Dharma-09/contour && cd contour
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

## Licence

MIT. See [LICENSE](LICENSE).
