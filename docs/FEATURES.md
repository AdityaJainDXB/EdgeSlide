# Features

## Zones

Four edges (left, right, top, bottom), four corners, and three- or four-finger gestures anywhere. Edge and corner zones are a few per cent of the trackpad wide, set by **Edge width** in Settings.

## Gestures

Slide, tap, double-tap, triple-tap, press and hold (0.55 s), and flick up, down, left or right.

## While holding

Any combination of ⌃ ⌥ ⇧ ⌘. The most specific rule wins: a rule that needs ⌃⌥ beats one that needs only ⌃. A gesture with no key held does nothing, and the pointer is not frozen.

## Actions

Continuous (follow your finger): volume, brightness, keyboard backlight, switch apps, scrub video, skip tracks, scroll.

One-shot: play/pause, mute, volume and brightness steps, sleep display, screen saver, dark mode, Mission Control, Spotlight, lock screen, screenshots, middle/right/double click, open app, open URL, open file or folder, run a shell command, run a Shortcut, press a keyboard shortcut.

## Smoothness

The finger position is low-pass filtered. Brightness and keyboard backlight ease to the target about 100 times a second instead of jumping with each touch frame. Volume writes only when the change is large enough to matter. A light haptic tick every sixteenth of the range.

## Video scrubbing

In Safari, Chrome, Brave, Edge and Arc, the video element is seeked directly (full trackpad width is about 2.5 minutes), throttled so it never queues up. This needs *Allow JavaScript from Apple Events* in the browser. Everywhere else, or if that is off, the arrow keys are used.

## The home screen

Clickable trackpad map, the list of gestures with on/off switches, an editor with a **Try it** button, 30 presets, and Settings (export, import, reset).

## Sharing presets

Right-click a preset (or use **Copy my rules as a link**) to copy an `edgeslide://preset?d=…` link. Opening or pasting one lists its rules, and any app, file or shell command it runs, before anything is added.

## Gestures per app

Each gesture has an **App** setting. Leave it on Everywhere, or pick an app and the gesture only runs while that app is in front. If two gestures use the same edge, keys and movement, the one for the front app wins.

## Move a window, hold and drag

Two slide actions in the Pointer group. **Move window** moves the window under the pointer along the edge you slide (it uses Accessibility, so it works on windows without a normal title bar, but not on full-screen windows). **Hold click and drag** presses the mouse button when the slide starts, drags as you slide, and lets go when you stop. An edge only gives movement along its own direction, so the preset moves windows sideways.

## Magic Mouse (experimental)

Settings has **Use Magic Mouse** (Pro, off by default). When on, the sides of the mouse act as the left and right edges and the nose and back act as the top and bottom edges, using the same gestures as the trackpad. It has not been tried on a real Magic Mouse yet, so treat it as a preview.
