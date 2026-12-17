cask "edgeslide" do
  version "1.1.0"
  sha256 "330488d2c88f1d6c6e08bd8bc6936ca0871f6ab9419f15e3c43cbea328878041"

  url "https://github.com/AdityaJainDXB/EdgeSlide/releases/download/v#{version}/EdgeSlide-#{version}.zip"
  name "EdgeSlide"
  desc "Turn the edges of the Mac trackpad into sliders and build your own gestures"
  homepage "https://adityajaindxb.github.io/EdgeSlide/"

  depends_on macos: :ventura

  app "EdgeSlide.app"

  zap trash: [
    "~/Library/Preferences/local.edgeslide.app.plist",
  ]

  caveats <<~EOS
    EdgeSlide is free to use and source-available, but not notarized by Apple.
    The first time you open it, macOS may block it. To allow it, go to
    System Settings → Privacy & Security and click "Open Anyway".
    Then switch EdgeSlide on under Privacy & Security → Accessibility.

    Pro ($5, one time, no subscription) unlocks custom gestures and more:
      https://adityajaindxb.github.io/EdgeSlide/pro.html
  EOS
end
