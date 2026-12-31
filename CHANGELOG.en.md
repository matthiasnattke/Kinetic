# Changes

English version of [CHANGELOG.md](CHANGELOG.md). `Scripts/release.sh` puts both into the GitHub release notes.

## 1.1 – accessibility, contact & feedback

- **Simple mode:** a window with one sentence on the current state, the next step and a few large buttons, plus a
  short menu. One finger taps and scrolls, nothing else. Turn it on on the first page of the introduction, in the
  menu or in the new “Accessibility” tab; it turns on by itself with the system’s Assistive Access.
- **VoiceOver:** names, states, headings and order in every window; announcements for connection, touch, mode,
  calibration steps and practice.
- **Explore by touch:** your finger only moves the pointer, tapping twice clicks at the last spot you touched –
  so VoiceOver can read what is under your finger.
- **Steady hand** evens out trembling and slipping; the hold time for right-click is adjustable.
- **Text size** in three steps. Kinetic follows Increase Contrast, Reduce Transparency and Reduce Motion; small
  text has more contrast.
- **Keyboard:** ⌘1–6 for the tabs, ⌘W closes, Return continues in the introduction, ⌘← goes back.
- **Contact & Feedback:** new page in the menu and under “About Kinetic”. Choose problem, idea or question, see what
  goes along, then “Open email” – it is only sent when you click Send yourself. Without an email app you can copy the
  details. Reporting publicly on GitHub remains possible.
- **Log for troubleshooting:** 24 hours at most, only on your Mac, included in the email if you want. It holds only
  connection, permissions, other touch drivers and error codes – no touches, apps or serial numbers.

## 1.0.1 – Right to left, store gallery

- **Hebrew and Arabic:** the introduction and settings are mirrored from right to left – text, order,
  buttons, progress. Practice areas, animations and calibration stay as they are because they show real
  directions on the board; the pen points its tip at the “Fine end” card.
- **Introduction:** the “Gestures” and “Calibration” headings now appear translated in every language.
- **Mac App Store:** a gallery of six images and a preview video for every language, mixing light and dark
  (`Scripts/appstore-capture.sh`, `docs/AppStore.md`). Price €4.99, one-time purchase.
- **Share a model profile:** “Share profile by mail …” creates an email draft to mail@couch-blog.de with the
  profile attached – nothing is sent until you click Send. After a short check, it reaches everyone with the
  same board in the next version. “Save as file” is gone.
- **Open at login:** if you like, Kinetic starts when you log in – a checkbox on the last page of the
  introduction and a switch in the menu.

## 1.0 – Mac App Store and download

- **SpaceMouse:** the cap scrolls, zooms and rotates; buttons switch the mode or turn touch on/off. Works via
  the 3Dconnexion driver or directly over HID; Kinetic stays out of the way in 3D apps. A drifting zero point
  is corrected automatically. Animations, practice area, settings tab, introduction step.
- **Other touch driver:** detects an active third-party driver extension and helps switch it off – the
  notice only appears when there is a conflict.
- **Translations:** English and every App Store and EU language (machine-translated, reviews welcome).
- **Mac App Store:** sandboxed version, privacy manifest, build script, metadata.
- **Dark mode:** introduction, settings and practice areas follow the macOS appearance – dark like a school
  blackboard. The app icon has a dark board too.
- **About Kinetic:** new tab with project page, author, source code, license, privacy – and the stamp
  “Proudly made in Germany · Brandenburg”. Also in the menu: “About Kinetic …”.
- **SpaceMouse in the introduction** only when one is actually connected (even with the 3Dconnexion driver
  installed).
- **Download:** `Scripts/release.sh` builds a notarized DMG for GitHub releases (`docs/Release.md`).
- **Images:** introduction and settings in light and dark in the README and on the project page
  (`Scripts/screenshots.sh`).

## 0.1 – First version

- Menu bar app reads USB touch displays (HID digitizers) directly, without a driver extension.
- Tap, right-click, drag, two-finger scroll, zoom and rotate as real macOS events.
- Pen, finger and flat hand are told apart by contact width; erase with the hand or the broad pen end, tool
  switching in Miro and Goodnotes.
- Model profiles (`Profiles/`) and calibration per board.
- Introduction with permissions, calibration, gesture practice area and practice board; Bauhaus-style
  settings.
