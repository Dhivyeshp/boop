# Boop

A macOS app that turns the MacBook notch into something useful. Hover over it and it opens.

- **Now playing**: Apple Music and Spotify, with artwork, controls and a progress bar you can drag
- **Live activities** beside the camera: music, volume changes, and a flash when you plug in
- Works on Macs without a notch too: push the pointer against the top center of the screen

## Run it

Needs macOS 13 or later and Xcode 15 or later (or its Command Line Tools).

```bash
./scripts/build-app.sh && open build/Boop.app
```

It lives in the menu bar. macOS asks for Automation permission the first time a player is running;
without it you still see the song title, but not the artwork or controls.

## Privacy

The only network request is for Spotify's cover image, from the address Spotify gives.
Nothing is stored on disk.

## Layout

- `Sources/BoopCore`: geometry, activity priority, song parsing. No AppKit, fully tested.
- `Sources/Boop`: the window, the monitors and the SwiftUI views.

## Known limits

- Volume shows in the notch *as well as* in the macOS pop-up. Replacing the pop-up needs Accessibility access.
- Music from browsers and other apps isn't shown: macOS has no public API for it.
- The app isn't notarized, so a copy sent to another Mac is blocked until allowed in Privacy & Security.
