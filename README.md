# Boop

A macOS app that turns the MacBook notch into something useful. Hover over it and it opens.

- **Boop**, a little face beside the camera. It blinks, watches your pointer, dances to music, naps when you're away and
  gets tired when the battery does. Click it in its own page to boop it. Turn it off in the menu
- **Now playing**: Apple Music and Spotify, with artwork, controls and a progress bar you can drag
- **Live activities** beside the camera: music, volume changes, wireless headphones connecting, low battery, and a flash when you plug in
- **Volume and brightness in the notch** instead of the macOS pop-ups (turn on in the menu). Hold Option and Shift for smaller steps
- **Swipe** sideways with two fingers, or turn the mouse wheel, to move between pages
- **Timer** with a countdown beside the camera
- **Ask Claude**: a small chat for quick questions, with the answer appearing as it is written. Needs your own
  [Claude API key](https://platform.claude.com/keys/api-keys); Anthropic bills your account for each question
- **Copied things**: the last 20 files, images, texts and links you copied. Click one to copy it again, or drag it out
  (turn on in the notch or the menu)
- **Drop files** on the notch to keep them in the same place. Boop only remembers where they are; it never moves or copies them
- **Next event** from your calendar in the open notch (turn on in the menu)
- Works on Macs without a notch too: push the pointer against the top center of the screen

## Run it

Needs macOS 13 or later and Xcode 15 or later (or its Command Line Tools).

```bash
./scripts/build-app.sh && open build/Boop.app
```

It lives in the menu bar. macOS asks for Automation permission the first time a player is running;
without it you still see the song title, but not the artwork or controls.

## Privacy

Boop goes online for two things only: Spotify's cover image, from the address Spotify gives, and your questions to Claude.
A question goes straight to Anthropic together with the chat so far. Your API key is kept in the Mac's Keychain, and the
chat is gone when you clear it or quit Boop; Anthropic keeps what it receives under its own retention rules.
Your calendar is only read on this Mac.
Copied things stay in memory, are gone when Boop quits, and skip whatever a password manager marks as private.
Only your menu choices are stored on disk.

## Layout

- `Sources/BoopCore`: geometry, activity priority, song parsing. No AppKit, fully tested.
- `Sources/Boop`: the window, the monitors and the SwiftUI views.

## Known limits

- Replacing the pop-ups needs Accessibility access. The menu item shows a dash while it waits for that. After rebuilding
  the app, macOS may ask again: remove Boop from the Accessibility list and add it back.
- macOS may ask once whether Boop can use the key in your Keychain after you rebuild the app. Choose Always Allow.
- Brightness covers the built-in display only, through a macOS call Apple doesn't document, so an update may stop it.
- Music from browsers and other apps isn't shown: macOS has no public API for it.
- The app isn't notarized, so a copy sent to another Mac is blocked until allowed in Privacy & Security.
