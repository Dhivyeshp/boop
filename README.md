# Boop

A macOS app that turns the MacBook notch into something useful. Hover over it and it opens.

- **Boop**, a little face beside the camera and a 3D character up close. It blinks, watches your pointer, dances to music, naps when you're away and
  gets tired when the battery does. Click it in its own page to boop it. Turn it off in the settings
- **Now playing**: Apple Music and Spotify, with artwork, shuffle, repeat, favorites (Music only), a volume slider, a choice of speakers and a progress bar you can drag
- **Live activities** beside the camera: music, a timer, an event about to start, volume changes, wireless headphones connecting, low battery, and a flash when you plug in
- **Volume and brightness in the notch** instead of the macOS pop-ups (turn on in the settings). Hold Option and Shift for smaller steps
- **Swipe** sideways with two fingers, or turn the mouse wheel, to move between pages
- **Timer** with a countdown beside the camera
- **Ask Claude**: type a question in the notch and it opens in the Claude app, or in your browser if you don't have the app. No API key
- **Copied things**: the last 20 files, images, texts and links you copied. Click one to copy it again, or drag it out
  (turn on in the notch or the settings)
- **Drop files** on the notch to keep them in the same place. Boop only remembers where they are; it never moves or copies them
- **Quick notes**: type them in the notch. They are saved as you go, and a deleted one can be brought back
- **Keep the Mac awake** from the menu, until you turn it off or the battery runs low
- **Next event** from your calendar in the open notch (turn on in the settings)
- Works on Macs without a notch too: push the pointer against the top center of the screen

## Get it

The site in `site/` has a download button for the latest release and the steps to get past macOS's warning.
To make a release, raise the number in `VERSION` and push to `main`. Once every check passes, GitHub publishes it with `Boop.zip`.

## Run it from source

Needs macOS 13 or later and Xcode 15 or later (or its Command Line Tools).

```bash
./scripts/build-app.sh && open build/Boop.app
```

It lives in the menu bar, and hardly uses the battery: nothing is drawn in 3D while the notch is closed, it moves less away from
power, and it stays still in Low Power Mode. macOS asks for Automation permission the first time a player is running;
without it you still see the song title, but not the artwork or controls.

## Privacy

The only network request is for Spotify's cover image, from the address Spotify gives.
A question for Claude is handed to the Claude app as a link. Without the app it goes to your browser, and shows up in its history too.
Your calendar is only read on this Mac.
Copied things stay in memory, are gone when Boop quits, and skip whatever a password manager marks as private.
Only your settings and your notes are stored on disk. The notes are in `~/Library/Application Support/Boop/notes.json`, unencrypted.

## Layout

- `Sources/BoopCore`: geometry, activity priority, song parsing. No AppKit, fully tested.
- `Sources/Boop`: the window, the monitors and the SwiftUI views.

## Known limits

- Replacing the pop-ups needs Accessibility access. The settings say so while it waits for that. After rebuilding
  the app, macOS may ask again: remove Boop from the Accessibility list and add it back.
- Brightness covers the built-in display only, through a macOS call Apple doesn't document, so an update may stop it.
- Music from browsers and other apps isn't shown: macOS has no public API for it.
- The app isn't notarized, so a copy sent to another Mac is blocked until allowed in Privacy & Security.
