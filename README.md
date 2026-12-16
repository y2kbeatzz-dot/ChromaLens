# ChromaLens

A native macOS scan studio for real-world colors, palettes, QR codes, barcodes, and album-cover text. Created by **Ksyusha (Ксюша)**.

[![Build macOS](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml/badge.svg)](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml)

## Download

Get a prebuilt preview from [Releases](https://github.com/y2kbeatzz-dot/ChromaLens/releases) after the automated build succeeds. It is a universal DMG for Apple Silicon and Intel Macs running macOS 13 or later.

## Install (no Xcode or build required)

1. Open [GitHub Releases](https://github.com/y2kbeatzz-dot/ChromaLens/releases). Choose the latest preview and download the **ChromaLens-0.2.0-universal.dmg** file under Assets (do not download Source code).
2. Double-click the DMG in Downloads. Drag ChromaLens.app into the Applications shortcut in the disk image.
3. Eject the disk image, then open ChromaLens from Applications.
4. This preview is ad-hoc signed, **not Apple-notarized**. macOS may block it. Verify that you downloaded the asset from this official project release and that you trust the publisher. If macOS reports that the developer can't be verified and you decide to proceed, attempt to open the application first, then go to **System Settings → Privacy & Security**, find the ChromaLens warning and choose **Open Anyway** if available. Authenticate and confirm if requested. See [Apple's official safety guidance](https://support.apple.com/en-us/102445). Never disable Gatekeeper globally; if there is a malware or damage warning, stop.
5. Allow Camera access when prompted. If you previously denied it, go to **System Settings → Privacy & Security → Camera**, enable ChromaLens, then reopen the app. See [Apple’s camera permission guide](https://support.apple.com/en-us/guide/mac-help/mchlf6d108da/mac). Camera access is needed only for live camera tools. Image imports and other tools can be used without it.

GitHub automatically builds, tests, verifies and publishes the universal DMG when the main-branch workflow succeeds. No developer tools are required to install the resulting app. The release also includes a SHA-256 checksum file to compare against the downloaded DMG if desired.

## Features

- Hands-free, stability-based color detection with progress animation and a completion chime.
- Adjustable white display illumination, a live camera view, and a movable sampling target.
- Captured sRGB HEX, RGB, HSL and estimated CMYK values; copy a single value or all codes.
- Local library with searchable colors, snapshots, dates, custom names, notes and collections.
- Export the library to CSV or JSON (JSON includes saved snapshots).
- Optional white-reference calibration, adjustable detection sensitivity and hold duration, manual scanning, camera selection, and sound controls.
- Local camera processing and storage; no account required. Camera pauses in Library and Settings. Album searches use the internet only when requested.
- **Palette Studio:** extract up to five dominant colors from a camera frame or imported photo, pick a pixel from the Mac display, name colors approximately, compare to saved colors, generate complementary/analogous/triadic colors, adjust HSL, and calculate text contrast.
- **QR & Barcodes:** live or imported-image decoding with explicit link opening, copying, and private opt-in local history.
- **Album Finder:** local text recognition from covers, editable artist/title search against the Apple iTunes catalog, returned artwork and album links. This is not unrestricted reverse-image recognition; textless covers need a manual search query.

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

Version 0.2 preview. Automated tests cover conversions and the scan-state machine. Real-camera, illumination and UI validation on physical Macs is still needed.
