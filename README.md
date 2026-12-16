# ChromaLens

A native macOS studio for capturing real-world colors with your camera. Created by **Ksyusha (Ксюша)**.

[![Build macOS](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml/badge.svg)](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml)

## Download

Get the first preview from [Releases](https://github.com/y2kbeatzz-dot/ChromaLens/releases) after the automated build succeeds. It is a universal DMG for Apple Silicon and Intel Macs running macOS 13 or later.

## Features

- Hands-free, stability-based color detection with progress animation and a completion chime.
- Adjustable white display illumination, a live camera view, and a movable sampling target.
- Captured sRGB HEX, RGB, HSL and estimated CMYK values; copy a single value or all codes.
- Local library with searchable colors, snapshots, dates, custom names, notes and collections.
- Export the library to CSV or JSON (JSON includes saved snapshots).
- Optional white-reference calibration, adjustable detection sensitivity and hold duration, manual scanning, camera selection, and sound controls.
- Local camera processing and storage, no network calls or accounts. Camera pauses when the Library or Settings page opens.

## Using the scanner

1. Open ChromaLens and permit camera access.
2. Leave the target clear for about one second while the scanner learns the initial scene.
3. Hold the colored object up to the target, keep it steady and wait for the chime. Remove the object to rearm for another scan. You can also press Scan now.
4. Copy color values or save to the library (auto-save is enabled by default).
5. To calibrate, place a well-lit neutral white card over the target and click Calibrate. Remove the card, click Rearm and let the scene settle.

The app uses the Mac display as a large **white illumination panel**, not a hardware flash or automatic system-brightness override. Increase display brightness manually as needed. Keep illumination steady and consider turning off Night Shift/True Tone. A camera measures the light reflected from an object; its results vary by lighting, exposure and white balance. CMYK is an approximate mathematical conversion, not a printer profile. Automatic scanning uses color changes in the target rather than AI object identification. Similar colors and objects matching the background may require manual capture.

## Build locally

Requires Xcode or Xcode Command Line Tools, Python 3 and macOS.

```sh
bash scripts/build.sh
open dist/ChromaLens.app
```

The script runs the color-math and scan-state tests, builds both architectures, creates an original app icon, ad-hoc signs the application, and verifies the universal DMG in `dist/`. The preview is not notarized; macOS may restrict opening it. Inspect the source and build locally if you prefer.

## Storage

Your records stay in `~/Library/Application Support/ChromaLens/Scans.json`; preferences use macOS UserDefaults. Snapshots can be disabled before scanning, and already saved images can be removed by deleting their scan. Export or back up this folder before changing devices. JSON exports may contain private camera snapshots: only share them intentionally.

## Development status

Initial preview. Automated tests cover conversions and the scan-state machine. Real-camera, illumination and UI validation on physical Macs is still needed.
