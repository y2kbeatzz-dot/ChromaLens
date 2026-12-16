# ChromaLens

**Scan the world around you.** A native macOS studio for capturing colors, discovering palettes, reading QR codes and barcodes, and finding albums from cover text.

Created by **Ksyusha (Ксюша)**.

[![macOS build](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml/badge.svg)](https://github.com/y2kbeatzz-dot/ChromaLens/actions/workflows/macos.yml)
[![Release](https://img.shields.io/badge/release-v0.3.0--preview-4bd6b8)](https://github.com/y2kbeatzz-dot/ChromaLens/releases/tag/v0.3.0)
[![Platform](https://img.shields.io/badge/macOS-13%2B-8a8f9e)](#requirements)

## Download ChromaLens

**Upcoming v0.3.1 privacy update:** live camera video and captured camera photos are hidden in every workspace. Color, palette, barcode and album recognition continue locally. Check [Releases](https://github.com/y2kbeatzz-dot/ChromaLens/releases) for the new DMG once its automated build succeeds.

**[⬇ Download ChromaLens v0.3.0 — Universal macOS DMG](https://github.com/y2kbeatzz-dot/ChromaLens/releases/download/v0.3.0/ChromaLens-0.3.0-universal.dmg)**

[Release notes and assets](https://github.com/y2kbeatzz-dot/ChromaLens/releases/tag/v0.3.0) · [SHA-256 checksum](https://github.com/y2kbeatzz-dot/ChromaLens/releases/download/v0.3.0/ChromaLens-0.3.0-universal.dmg.sha256) · [Report an issue](https://github.com/y2kbeatzz-dot/ChromaLens/issues)

The v0.3.0 preview has successfully completed its automated build and release. The DMG is approximately 2 MB and supports Apple Silicon and Intel Macs. You do **not** need to build the app yourself or install Xcode.

> **Preview release:** The app is ad-hoc signed but not Apple-notarized. Automated color/palette tests and DMG verification passed; real-camera behavior, accuracy and usability still need hardware testing.

## Requirements

- macOS 13 (Ventura) or later
- Apple Silicon or Intel Mac
- Built-in or compatible external webcam for live scanning (optional for image-based tools)
- Internet access for media catalog searches, artwork and opening music-service links

## Installation

1. Download the DMG using the link above.
2. Double-click the downloaded disk image.
3. Drag **ChromaLens.app** into the **Applications** folder.
4. Eject the mounted disk image and open ChromaLens from Applications.
5. When macOS requests camera access, choose **Allow** if you want to use live scanning.

### If macOS blocks the app

ChromaLens is a preview without Apple notarization. macOS may show a security warning. Only continue if you've verified that your copy came from the official GitHub release and you trust it.

1. Try opening ChromaLens from Applications.
2. Open **System Settings → Privacy & Security**.
3. Look for the warning about ChromaLens and, if available, select **Open Anyway**.
4. Authenticate and confirm your choice if prompted.

See [Apple's official guidance on opening apps securely](https://support.apple.com/en-us/102445). Do not disable Gatekeeper globally. If macOS reports malware or a damaged app, stop and investigate rather than bypassing the warning.

If camera access was denied, open **System Settings → Privacy & Security → Camera**, enable ChromaLens, then reopen the app. See [Apple's camera permission guide](https://support.apple.com/en-us/guide/mac-help/mchlf6d108da/mac).

## Features

| Workspace | What it does |
| :--- | :--- |
| **Color Scanner** | Hands-free sampling, adjustable white screen illumination, private color-only scan guide, movable sampling target, scanning animation and completion chime. |
| **Color Inspector** | Display and copy HEX, RGB, HSL and estimated CMYK codes. |
| **Palette Studio** | Extract up to five dominant colors from a live camera frame or imported image, pick a screen color, generate color harmonies, adjust hue/saturation/lightness, compare saved colors, approximate names and calculate text contrast. |
| **QR & Barcodes** | Decode supported camera and imported-image codes; preview, copy, explicitly open links or save results locally. |
| **Music & Media** | Read visible album-cover text or UPC/EAN barcodes locally; browse albums, tracks, artists, podcasts, movies and audiobooks from Apple's catalog. Compare candidate artwork locally, show track lists, save titles and open Spotify searches. System Music Recognition handoff for songs playing nearby. |
| **Scan Library** | Search color swatches and metadata, rename, add notes, organize collections and export color-only CSV/JSON. In v0.2.1 the library never displays camera screenshots. |
| **Settings** | Configure automatic scanning, sound, illumination, sample area, hold duration, sensitivity, and white reference. |

## How to use

### Color Scanner

1. Allow camera access and leave the sampling target clear for approximately one second while the scanner learns the scene.
2. Hold an object in front of the sampling target. Keep it steady until the animation completes and the chime plays.
3. Copy the detected color code or save the scan to the library. Auto-save is enabled by default.
4. Remove the object to rearm automatic detection. Use **Scan now** or **Rearm** whenever needed.
5. To calibrate, hold a neutral white card over the target and select **Calibrate**. Remove the card, choose **Rearm** and allow the scene to settle again.

The large white panel uses your display to illuminate objects; it is not a hardware flashlight, nor does it automatically change system brightness. Increase your Mac's brightness manually if needed. Consistent lighting and disabling Night Shift or True Tone can help improve consistency.

### Palette Studio

Use **Camera palette** or **Import image** to generate a palette, then select a swatch to adjust, copy or save it. The eyedropper picks a color on screen, and the contrast checker compares foreground and background colors.

### QR & Barcodes

Point your camera at a supported code or import an image. The decoded text appears in the results panel. Copy it, explicitly open a web link if you trust its destination, or save it to your local history. Links never open automatically.

### Music & Media

1. Hold an album cover directly in front of the camera and choose **Read cover**, enable **Automatically read**, or import a cover image. Hold it steady so the text or UPC/EAN is readable.
2. Choose an OCR text suggestion or edit the artist/title, then select **Search Apple catalog**. Alternatively, select **Look up barcode** to use a detected or entered UPC/EAN. [Apple documents UPC lookup](https://developer.apple.com/library/archive/documentation/AudioVideo/Conceptual/iTuneSearchAPI/LookupExamples.html).
3. If **Compare cover artwork** is enabled and a cover was captured, up to 12 fetched catalog candidates are compared locally with the cover. This ranks search candidates and is not a reverse-image search through every album in existence. Confirm the artwork yourself.
4. Choose Albums, Songs, Artists, Podcasts, Movies or Audiobooks for text searches. Album matches can show track lists; bookmark media to save titles and catalog metadata locally. Saved media does not include camera frames.
5. **Open in Store** opens the returned Apple catalog entry; **Find on Spotify** opens a Spotify search for the title and artist. Spotify searches do not verify the exact Spotify catalog item and require no account integration in ChromaLens.
6. For music playing nearby on your Mac, use the [macOS Music Recognition guide](https://support.apple.com/guide/shazam/identify-a-song-on-mac-devfa00a0eb5/web), then copy the identified title/artist and choose **Paste song & search**. Native in-app ShazamKit audio identification requires enabling the service for a registered Apple App ID and is not enabled in this preview.

## Privacy and accuracy

- Color analysis, barcode decoding, and album text recognition happen on your Mac. Starting with v0.3.1, live camera frames and captured camera images are never rendered in the interface. Explicitly imported images and returned catalog artwork may still be shown.
- Camera frames are not uploaded. Only the submitted search text or barcode is sent to Apple's catalog service. Returned artwork is fetched and locally compared if enabled. Spotify search opens externally after you choose it. Saved media metadata stays local.
- Your color library is stored at `~/Library/Application Support/ChromaLens/Scans.json`; preferences and explicitly saved barcode history use macOS UserDefaults.
- Starting with v0.2.1, new color scans no longer retain camera images, and library exports omit any legacy photos. The Library never displays camera previews or screenshots.
- Previously saved images remain on disk until you choose **Library → Export → Remove previous camera photos** and confirm. This preserves the saved colors and metadata. Earlier exports are not modified.
- The camera pauses in Library and Settings.
- Color values are approximate and depend on lighting, exposure, and white balance. CMYK is a mathematical estimate, not a calibrated print profile.
- Automatic scanning responds to changes in sampled color rather than identifying physical objects. Similar colors may require manual scanning.
- Music & Media combines text/barcode lookup and local artwork ranking of catalog candidates. It is not unrestricted reverse-image recognition and does not directly record or identify audio in the public preview.

## Build from source (optional)

For developers, install Xcode or its command-line tools and Python 3 on macOS:

```sh
bash scripts/build.sh
open dist/ChromaLens.app
```

The build runs conversion and scan-state tests, compiles both architectures, creates the original app icon, ad-hoc signs the app bundle, verifies it, and creates the universal DMG and checksum in `dist/`. GitHub Actions automatically publishes the prebuilt release after a successful build.

## Project status

- [x] v0.2.0 public preview release and universal DMG
- [x] Automated color-conversion, palette and scan-state tests passed
- [x] Automated app signature and DMG verification
- [ ] Physical Mac camera and interface testing
- [ ] Apple Developer ID signing and notarization

Found an issue? [Open an issue on GitHub](https://github.com/y2kbeatzz-dot/ChromaLens/issues) with your macOS version, Mac model, relevant feature, and what happened. Avoid uploading private camera images or barcode contents.

---

**ChromaLens** · Built by **Ksyusha (Ксюша)**.
