# Contributing

Thanks for wanting to help. EdgeSlide is source-available (see [LICENSE](LICENSE)); fixes and ideas are welcome.

- **Bugs and ideas:** open an [issue](https://github.com/AdityaJainDXB/EdgeSlide/issues/new/choose). For a bug, say which gesture, which key you were holding and which app was in front.
- **Code:** fork, make a small focused change, open a pull request. By sending one you agree to section 3 of the licence (you assign the contribution to the owner).
- **Build:** `./build.sh` makes `build/EdgeSlide.app`. `swift build` is enough to check it compiles. The licence worker has tests: `cd server/license-worker && npm test`.
- **Don't:** change the licence files, add a way round the Pro key, or add tracking.
- **Never commit** a signing key, a key you minted, or a `.dev.vars` file. `.gitignore` covers the obvious names; check `git status` anyway.

## Layout

| Path | What |
| --- | --- |
| `Sources/EdgeSlide/` | the app (Swift, SwiftUI + AppKit) |
| `Sources/EdgeSlide/GestureEngine.swift` | turns raw touches into slides, taps and flicks |
| `Sources/EdgeSlide/Rules.swift` | the gesture rules and their store |
| `Sources/EdgeSlide/License.swift` | offline key check and the free/Pro split |
| `web/` | the website (GitHub Pages) |
| `server/license-worker/` | the Cloudflare Worker that turns a payment into a key |
| `scripts/` | build, release and site-check scripts |
| `docs/` | tiers, features and notes |
