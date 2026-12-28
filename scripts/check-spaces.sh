#!/bin/bash
# Films the closed notch while macOS slides to a full-screen app and back, and fails if it is ever gone.
# Needs a Mac nobody is using: it takes over the screen and presses keys.
set -e
app=${1:-build/Boop.app}
work=$(mktemp -d)
cat > "$work/spaces.swift" <<'SWIFT'
import AppKit
// A window that goes full screen, which gives it a space of its own.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 700, height: 400), styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
window.collectionBehavior = [.fullScreenPrimary]
window.backgroundColor = .systemGreen
window.titlebarAppearsTransparent = true
window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps: true)
DispatchQueue.main.asyncAfter(deadline: .now() + 1) { window.toggleFullScreen(nil) }
app.run()
SWIFT
cat > "$work/frames.swift" <<'SWIFT'
import AppKit
import AVFoundation
// Prints # for each frame with black at the top center, where the notch is, and . for each without.
let film = AVURLAsset(url: URL(fileURLWithPath: CommandLine.arguments[1])), frames = AVAssetImageGenerator(asset: film)
frames.requestedTimeToleranceBefore = .zero
frames.requestedTimeToleranceAfter = .zero
var line = "", time = 0.0
while time < film.duration.seconds {
    if let frame = try? frames.copyCGImage(at: CMTime(seconds: time, preferredTimescale: 600), actualTime: nil) {
        let color = NSBitmapImageRep(cgImage: frame).colorAt(x: frame.width / 2, y: 2)?.usingColorSpace(.deviceRGB)
        line += (color?.brightnessComponent ?? 1) < 0.15 ? "#" : "."
    }
    time += 1.0 / 30
}
print(line)
SWIFT
swiftc "$work/spaces.swift" -o "$work/spaces" 2>/dev/null
swiftc "$work/frames.swift" -o "$work/frames" 2>/dev/null

film() {
    pkill -x Boop || true; sleep 1
    defaults write app.boop.Boop hasSeenWelcome -bool true
    defaults write app.boop.Boop usesOwnSpace -bool "$1"
    open "$app"; sleep 3
    open -g "boop://show?text=Stay+put&seconds=30"; sleep 1
    screencapture -x -V 11 "$work/$1.mov" & local camera=$!
    sleep 1; "$work/spaces" & local window=$!
    sleep 4; osascript -e 'tell application "System Events" to key code 123 using control down'
    sleep 2; osascript -e 'tell application "System Events" to key code 124 using control down'
    wait $camera; kill $window; pkill -x Boop || true
    "$work/frames" "$work/$1.mov"
}
before=$(film false)
after=$(film true)
defaults delete app.boop.Boop usesOwnSpace
echo "Without a space of its own: $before"
echo "With one:                   $after"
[[ "$before" == *.* ]] || echo "::warning::The notch never went away without one either, so this showed nothing"
[ ${#after} -gt 200 ] && [[ "$after" != *.* ]]
