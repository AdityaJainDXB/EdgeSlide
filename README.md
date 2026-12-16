<p align="center">
  <img src="docs/icon.png" width="128" alt="EdgeSlide icon">
</p>

<h1 align="center">EdgeSlide</h1>

<p align="center"><b>Your trackpad, with edges that do things.</b><br>
Hold <kbd>⌃</kbd> and slide along an edge of your Mac's trackpad to change the volume, brightness or the app you're in. Build your own gestures for everything else.<br>
Free to use, source-available. Pro is $5 once, no subscription.</p>

<p align="center">
  <a href="https://github.com/AdityaJainDXB/EdgeSlide/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/AdityaJainDXB/EdgeSlide?color=7c5cff&label=release"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-7c5cff">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple%20silicon%20%7C%20Intel-7c5cff">
  <a href="LICENSE"><img alt="Source-available licence" src="https://img.shields.io/badge/license-source--available-7c5cff"></a>
  <a href="https://adityajaindxb.github.io/EdgeSlide/"><img alt="Website" src="https://img.shields.io/website?url=https%3A%2F%2Fadityajaindxb.github.io%2FEdgeSlide%2F&label=Website&up_message=online&down_message=offline&up_color=2ea043"></a>
</p>

<p align="center">
  <a href="#download"><b>⬇️ Download</b></a>
  &nbsp;·&nbsp; <a href="https://adityajaindxb.github.io/EdgeSlide/"><b>🌐 Website</b></a>
  &nbsp;·&nbsp; <a href="#whats-new"><b>✨ What's new</b></a>
  &nbsp;·&nbsp; <a href="#free-and-pro"><b>🔑 Free and Pro</b></a>
  &nbsp;·&nbsp; <a href="SUPPORT.md"><b>💬 Support</b></a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="760" alt="A tour of the EdgeSlide window: Gestures, Presets, Settings and Pro. A map of the trackpad on the left, the list of gestures on the right">
</p>

## What it does

Slide a finger along an edge of the trackpad while holding <kbd>⌃</kbd> (you can pick any other key, or several):

| Edge | Default | |
| --- | --- | --- |
| Right | Volume | Free |
| Left | Screen brightness | Free |
| Top | Switch apps | Free |
| Bottom | Scrub the video you're watching, like the old Touch Bar | Pro |
| Bottom, with <kbd>⌥</kbd> | Keyboard backlight | Pro |
| Bottom, double-tap | Play / pause | Pro |

The pointer stays still while you slide. Without the key held, nothing happens, so ordinary trackpad use is never touched.

### Build your own

The home screen lets you make a gesture out of four choices: **where** (four edges, four corners, three or four fingers), **what you do** (slide, tap, double-tap, triple-tap, press and hold, flick), **which keys you hold**, and **what happens**. That is over 30,000 combinations. *(Pro)*

Things a gesture can do: volume, brightness, keyboard backlight, scrub video, skip tracks, scroll, switch apps, play/pause, mute, Mission Control, Spotlight, lock the screen, screenshots, dark mode, sleep the display, middle/right/double click, **open any app, website, file or folder**, **run a shell command or a Shortcut**, or **press any keyboard shortcut**. A gesture can also **move a window** or **hold the click and drag**, and any gesture can be limited to one app, so the same edge does different things in Safari and in Logic. Thirty ready-made presets are included, you can share one as an `edgeslide://` link, and you can export and import your setup.

## Free and Pro

Free is a complete, useful app: the three edge sliders, any key to arm them, swap which edge does what, haptics, pointer freeze, precision mode, edge width, pause in chosen apps, launch at login.

Pro is a **$5 one-time lifetime key** (no subscription, every 1.x update included, up to 3 of your Macs). It unlocks the rest. See [docs/TIERS.md](docs/TIERS.md) for exactly what is in each and why. [Get Pro](https://adityajaindxb.github.io/EdgeSlide/pro.html).

## Download

**[⬇️ Download the latest EdgeSlide.zip](https://github.com/AdityaJainDXB/EdgeSlide/releases/latest)**, or with Homebrew:

```bash
brew tap adityajaindxb/edgeslide https://github.com/AdityaJainDXB/EdgeSlide
brew install --cask edgeslide
```

1. Unzip it and drag **EdgeSlide** into Applications.
2. The app is ad-hoc signed, not notarized, so on first launch right-click the app and choose **Open**, then confirm. (Or run `xattr -dr com.apple.quarantine /Applications/EdgeSlide.app`.)
3. Open **System Settings → Privacy & Security → Accessibility** and switch EdgeSlide on. It needs this to read the trackpad and to send the actions. macOS asks again after an update; that is normal for an app that isn't notarized.
4. Hold <kbd>⌃</kbd> and slide along the right edge.

Needs macOS 13 or later. It is a universal app (Apple silicon and Intel); it has only been tested on Apple silicon, and external-monitor brightness is Apple silicon only. Works on the built-in trackpad and on a Magic Trackpad. A Magic Mouse is ignored on purpose.

### Scrubbing video smoothly

In Safari, Chrome, Brave, Edge and Arc, the bottom edge seeks the video in proportion to your finger, so it works on YouTube and most sites. That needs one setting once: in the browser's **Develop** (Safari) or **View → Developer** (Chromium) menu, turn on **Allow JavaScript from Apple Events**, and allow EdgeSlide to control the browser when macOS asks. Without it, or in any other app, EdgeSlide falls back to the left and right arrow keys.

## What's new

See [CHANGELOG.md](CHANGELOG.md).

## Privacy

EdgeSlide runs on your Mac. No analytics, no accounts, no ads. It reads touches from the trackpad only to work out where your finger is, and does not store or send them. Your key is checked on your Mac, offline. Apart from that, EdgeSlide makes two small requests: once a day a Pro key's id and a random per-Mac id go to the licence server to see if it was refunded or is on too many Macs (if the server can't be reached, nothing changes), and once a day the app asks GitHub for the latest version number (you can switch that off in Settings). Nothing else is ever sent.

## Building it yourself

```bash
./build.sh            # builds build/EdgeSlide.app
scripts/build_zip.sh  # builds dist/EdgeSlide-<version>.zip
```

Needs Xcode's command line tools (Swift 6). The licence lets you build it for yourself; Pro features still need a key. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

EdgeSlide is source-available, not open source. You can read, build and learn from it, and send fixes. You can't sell or redistribute it, or get around the Pro key. See [LICENSE](LICENSE). Made by [Aditya Jain](https://github.com/AdityaJainDXB).
