# Changelog

## Unreleased

- The update notice now has a Download button (straight to the zip) and a What's new link.

## 1.1.0

- Scrubbing a video now tells you why it fell back to arrow keys (the browser's "Allow JavaScript from Apple Events" switch, a refused Automation permission, no video in the tab, or Accessibility off) in a note on screen, and tries the smooth seek again on every slide, so turning the browser setting on works straight away. A progress overlay shows while you scrub.
- Gestures can be limited to one app.
- New slide actions: Move window and Hold click and drag.
- 14 more presets (30 in all), and presets can be shared as `edgeslide://` links. Opening a link shows every rule, and anything that runs a command or opens an app, before it adds anything.
- Magic Mouse support (Pro), off by default and untested on a real mouse.
- Scrubbing works in Safari and other browsers with no browser setting: it uses the arrow keys (5 s steps) and only mentions the optional smooth-seek setting once. A haptic tick now marks every 5 s scrubbed. The "Accessibility is off" note appears on every attempt, so scrubbing never fails silently.

## 1.0.0

First public release.

- Hold ⌃ and slide an edge of the trackpad: right for volume, left for brightness, top to switch apps.
- Bottom edge scrubs video like the old Touch Bar: it seeks the video in Safari, Chrome, Brave, Edge and Arc in proportion to your finger, and uses the arrow keys elsewhere. Option + bottom edge is the keyboard backlight.
- Brightness and keyboard backlight ease to where you slide, so they are as smooth as the volume.
- The pointer freezes while you slide, and nothing happens unless the key is held.
- Home screen with a clickable trackpad map, a gesture editor (where, what you do, which keys, what happens), 16 presets, and export and import.
- Free tier: the three edge sliders, any key, swap edges, haptics, precision, edge width, pause per app, launch at login.
- A once-a-day licence check (refunds, 3 Macs) and an update notice from GitHub (can be switched off).
- Pro (a $5 one-time key): custom gestures, corners and multi-finger gestures, open apps/URLs/files, shell commands and Shortcuts, keyboard shortcuts, system actions, video scrubbing, keyboard backlight, external monitor brightness, presets, export and import.

Known limits:

- The app is universal (Apple silicon and Intel) but has only been tested on Apple silicon. External monitor brightness uses DDC on Apple silicon only. It has not been tested on every display.
- The app is ad-hoc signed and not notarized, so macOS asks you to allow it the first time, and again for Accessibility after each update.
- The 3-Mac limit and refund check run once a day when the Mac is online; offline, Pro keeps working.
