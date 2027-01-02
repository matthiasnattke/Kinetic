# Kinetic

**Use touch displays on your Mac the way you know from the trackpad – and write cleanly on them.**

<p align="center">
  <a href="https://github.com/matthiasnattke/Kinetic/releases/latest/download/Kinetic.dmg"><img src="https://img.shields.io/badge/Download-Kinetic.dmg-1F5FBF?style=for-the-badge&logo=apple&logoColor=white" alt="Download Kinetic.dmg"></a>
  <a href="https://github.com/matthiasnattke/Kinetic/releases/latest"><img src="https://img.shields.io/github/v/release/matthiasnattke/Kinetic?style=for-the-badge&label=Release" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/matthiasnattke/Kinetic?style=for-the-badge" alt="License"></a>
  <a href="https://buymeacoffee.com/couch"><img src="https://img.shields.io/badge/Buy%20me%20a-coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>
</p>

[Deutsch](README.de.md) · [Project page](https://couch-blog.de/en/projekte/kinetic/)

Kinetic is a small menu bar app for macOS. It reads a USB touch display directly through macOS’s HID interface
and turns it into Mac-style input: click, drag, right-click, scroll with momentum, zoom and rotate – plus a pen
that writes instantly and cleanly. Made for digital whiteboards and flip charts in schools, universities and
meeting rooms.

Kinetic relies only on the open USB HID standard and public Apple APIs. It needs no driver extension:
installing means copying the app, removing means deleting it.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-1-dark.webp"><img src="docs/screenshots/en/onboarding-1.webp" alt="Kinetic onboarding: “The board becomes a Mac.”" width="820"></picture></p>

## Features

**Fingers – like a trackpad**
- Tap = click, double-tap = double-click, hold or two-finger tap = right-click
- Drag = click and drag, starting exactly where the finger touched down
- Two-finger slide = scrolling with momentum and rubber-banding
- Pinch = zoom, two-finger twist = rotate (e.g. Maps, Preview, Miro)

**Pen and hand**
- Kinetic tells the fine and the broad pen end, fingers and the flat hand apart by contact width
- Per pen end: write, erase or operate
- The flat hand wipes like a sponge; resting on the board it doesn’t disturb a stroke
- In Miro and Goodnotes, Kinetic switches to the eraser via keyboard shortcut
- Strokes arrive as tablet events with pressure – browsers report `pointerType: "pen"`

**Modes** (menu bar): *Automatic* (default – pen draws, fingers operate), *Operate only*, *Draw only*

**Right on the spot**
- Five-target calibration, saved for each individual board
- Model profiles provide contact widths and a base calibration for known displays ([Profiles/](Profiles/README.md))

**Learn what it can do**
- An introduction walks through permissions, connection, calibration, pen and gestures
- Practice areas for pen, hand and every gesture – including a little Bauhaus puzzle
- Animated guides for all gestures

**Accessibility**
- *Simple mode*: large buttons, little text; one finger taps and scrolls, nothing else
- Every window works with VoiceOver and the keyboard; *Explore by touch* only moves the pointer, tapping twice
  clicks
- *Steady hand*, adjustable hold time, three text sizes; follows the macOS settings for contrast, transparency
  and motion

**SpaceMouse**
- The cap scrolls, zooms and rotates; the buttons control Kinetic (mode, touch on/off, calibrate …)
- With the 3Dconnexion driver installed, Kinetic registers with it and releases the SpaceMouse in 3D apps;
  without the driver, Kinetic reads it directly
- A drifting rest position of the cap is compensated automatically

**Help with conflicts**
- If another touch driver occupies the display, Kinetic detects it and shows how to switch it off

**Languages:** German, English, all other App Store languages and all official EU languages.

macOS limitation: apps don’t know real touch input. There is always exactly one pointer, so drawing with two
hands at once isn’t possible with any driver.

## Screenshots

Kinetic walks you through setup on the board itself – big tap targets, Bauhaus colors, one step per page.

<table>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-2-dark.webp"><img src="docs/screenshots/en/onboarding-2.webp" alt="Two permissions, granted in one go"></picture><br><sub>Two permissions, granted in one go</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-4-dark.webp"><img src="docs/screenshots/en/onboarding-4.webp" alt="Calibration and the Bauhaus practice board"></picture><br><sub>Calibration and the Bauhaus practice board</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-5-dark.webp"><img src="docs/screenshots/en/onboarding-5.webp" alt="Try every gesture once"></picture><br><sub>Try every gesture once</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-6-dark.webp"><img src="docs/screenshots/en/onboarding-6.webp" alt="Fine end writes, broad end erases"></picture><br><sub>Fine end writes, broad end erases</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-7-dark.webp"><img src="docs/screenshots/en/onboarding-7.webp" alt="Everything the board understands"></picture><br><sub>Everything the board understands</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/onboarding-8-dark.webp"><img src="docs/screenshots/en/onboarding-8.webp" alt="The SpaceMouse joins in"></picture><br><sub>The SpaceMouse joins in</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/settings-gestures-dark.webp"><img src="docs/screenshots/en/settings-gestures.webp" alt="Settings: gestures with a practice area"></picture><br><sub>Settings: gestures with a practice area</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/settings-pen-hand-dark.webp"><img src="docs/screenshots/en/settings-pen-hand.webp" alt="Settings: pen and hand"></picture><br><sub>Settings: pen and hand</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/settings-calibration-dark.webp"><img src="docs/screenshots/en/settings-calibration.webp" alt="Settings: calibration and model profile"></picture><br><sub>Settings: calibration and model profile</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/en/settings-spacemouse-dark.webp"><img src="docs/screenshots/en/settings-spacemouse.webp" alt="Settings: SpaceMouse"></picture><br><sub>Settings: SpaceMouse</sub></td></tr>
</table>

## Requirements

- macOS 14 or later
- A touch display that connects via USB as a standard multi-touch device (HID digitizer).
  Tested with Samsung “Touch Signage (S)”, USB 04E8:20A6.
- Permissions in **System Settings → Privacy & Security**: **Input Monitoring** (read the display) and
  **Accessibility** (create clicks and gestures). The introduction takes you there.

## Install

- **Download** – [Kinetic.dmg](https://github.com/matthiasnattke/Kinetic/releases/latest/download/Kinetic.dmg)
  from the [latest release](https://github.com/matthiasnattke/Kinetic/releases/latest): signed with a Developer ID
  and notarized by Apple. Open it and drag Kinetic into Applications. This is the full version (3Dconnexion
  driver, detection of other touch drivers). The download is free – if Kinetic helps you, you can
  [buy me a coffee](https://buymeacoffee.com/couch).
- **Mac App Store** – once available, as a one-time purchase without a subscription, with Family Sharing. Schools
  and universities pay half from 20 licenses, bought through Apple School Manager. The App Store shows the current
  price. There you pay for easy installation and automatic updates, and you support development. This version runs
  in Apple’s sandbox and does a little less than the free download: the SpaceMouse works only without the
  3Dconnexion driver, and it does not detect other touch drivers.
- **Build it yourself** – see below. This version can also use the 3Dconnexion driver and detect other touch drivers.

## Build and run

```bash
Scripts/build-app.sh
open build/Kinetic.app
```

Tests:

```bash
xcodebuild -scheme Kinetic-Package -destination 'platform=macOS' -derivedDataPath .build/xcode test
```

More (in German): [architecture](docs/Architektur.md), [App Store](docs/AppStore.md),
[translating](docs/Uebersetzen.md), [contributing](CONTRIBUTING.md).

## License

MIT ([LICENSE](LICENSE)). Model profiles in `Profiles/` are public domain (CC0).
Kinetic is not a product of Samsung, 3Dconnexion or Apple; trademarks belong to their owners.
