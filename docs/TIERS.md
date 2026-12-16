# Free and Pro

Rule of thumb: **the thing the app is known for is free; the power tools are Pro.** Anyone should be able to slide an edge for volume and brightness and decide whether they like it. People who want to build their own gestures, or run commands from a swipe, pay $5 once.

The check lives in one place, `Entitlements.isFree(_:)` in [`Sources/EdgeSlide/License.swift`](../Sources/EdgeSlide/License.swift). A gesture is free when it is a **slide along an edge** that does **volume, brightness or app switching**. Anything else needs a Pro key.

## Why each feature is where it is

| Feature | Tier | Why |
| --- | --- | --- |
| Slide right edge = volume | Free | The headline feature. Needs to be free so people try it. |
| Slide left edge = brightness | Free | Same. |
| Slide top edge = switch apps | Free | Cheap to give, and shows the idea is bigger than volume. |
| Any key (or keys) to arm a slide | Free | Basic comfort. Wispr Flow users can't use fn, so this can't be a paywall. |
| Swap which edge does what | Free | Reassigning the free sliders costs nothing and stops people feeling boxed in. |
| Haptics, pointer freeze, precision, edge width | Free | These are what make the sliders feel right. A bad first impression would cost more than $5. |
| Pause in chosen apps, launch at login | Free | Basic good behaviour. |
| Trackpad map, live feedback | Free | It's how people learn the app. |
| Bottom edge = scrub video (Touch Bar style) | Pro | The most "wow" feature after volume. It needs the most engineering: browser seeking and a fallback. |
| Keyboard backlight slider | Pro | A fourth slider. Niche, so it sits with the extras. |
| Taps, double and triple taps, press and hold, flicks | Pro | This is the gesture builder, the core of Pro. |
| Corners, three- and four-finger gestures | Pro | Same. |
| Open an app, URL, file or folder | Pro | Turns a swipe into a launcher. |
| Run a shell command or a Shortcut | Pro | Power-user automation. |
| Press any keyboard shortcut | Pro | Same. |
| System actions (Mission Control, lock, screenshot, dark mode...) | Pro | Part of the builder. |
| External monitor brightness (DDC) | Pro | Hardware-specific and the most support-heavy. |
| Move a window, or hold the click and drag | Pro | New power tools for people who build gestures. |
| Gestures limited to one app | Free for the three sliders, Pro for the rest | The scope is only a filter. What the gesture does decides the tier. |
| 30 presets | Pro | Time-savers for people who build gestures. |
| Share a preset as a link, import one | Free to copy and read; running the rules still follows the tiers | Links spread the app. Pro rules in a link appear in the list but stay locked without a key. |
| Magic Mouse (experimental, off by default) | Same as the trackpad | It reuses your rules, so the same free and Pro split applies. |
| Export and import | Pro | Same. |

## What the key is

- One payment of **$5**, once. No subscription. Every 1.x update is included.
- A signed key, checked **offline** by the app. See [PROTECTING_PAID_FEATURES.md](PROTECTING_PAID_FEATURES.md).
- Up to 3 of your Macs. The licence server counts Macs by a random id and refuses a fourth.
