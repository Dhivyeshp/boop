# Boop

A macOS app that turns the MacBook notch into something useful. Hover over it and it opens.

- **Boop**, a little face beside the camera and a 3D character up close. It blinks, watches your pointer, dances to music, naps when you're away and
  gets tired when the battery does. Click it in its own page to boop it, or keep going to tickle it. Choose its face and fur in the settings
- **Now playing**: Apple Music and Spotify, with artwork, shuffle, repeat, favorites (Music only), a volume slider, a choice of speakers and a progress bar you can drag.
  Lyrics and skipping songs with a swipe on the closed notch can be turned on
- **Live activities** beside the camera: music, a timer, an event about to start, volume changes, wireless headphones connecting, low battery, and how fast
  it charges when you plug in. Also the microphone or camera in use, going offline, Caps Lock, downloads and low batteries of wireless devices
- **Volume and brightness in the notch** instead of the macOS pop-ups (turn on in the settings). Hold Option and Shift for smaller steps
- **Swipe** sideways with two fingers, or turn the mouse wheel, to move between pages
- **Time**: up to four timers of any length, focus sessions with breaks, a stopwatch with laps, and clocks for other cities.
  Reminders to rest your eyes, stand up or drink something can be turned on
- **Today**: the date, what is planned and what is due, with a button to join video calls. Tick off reminders right there
- **Ask Claude**: type a question in the notch and it opens in the Claude app, or in your browser if you don't have the app. No API key
- **Copied things**: the last 20 files, images, texts and links you copied. Click one to copy it again, or drag it out.
  Pin, search, Quick Look, AirDrop and share them (turn on in the notch or the settings)
- **Drop files** on the notch to keep them in the same place. Boop only remembers where they are; it never moves or copies them
- **Quick notes**: type them in the notch. They are saved as you go, and a deleted one can be brought back
- **Tools**: a mirror, a color picker, the weather, processor, memory and network at a glance, and your Shortcuts
- **Keep the Mac awake** from the menu or the tools, until you turn it off or the battery runs low
- **Messages from scripts**: `open "boop://show?text=Build+done"`. See [docs/SCRIPTS.md](docs/SCRIPTS.md)
- **Your way**: three themes and sizes, pages in any order, a quiet mode, and it updates itself when you say so, or by itself if you like
- **For everyone**: every control has a name for VoiceOver, and Boop follows Reduce Motion, Reduce Transparency and Increase Contrast
- Works on Macs without a notch too: push the pointer against the top center of the screen

## Get it

The site in `site/` has a download button for the latest release and the steps to get past macOS's warning.
To make a release, raise the number in `VERSION` and push to `main`. Once every check passes, GitHub publishes it with `Boop.zip`
and `Boop.dmg`.

## Run it from source

Needs macOS 13 or later and Xcode 15 or later (or its Command Line Tools).

```bash
./scripts/build-app.sh && open build/Boop.app
```

It lives in the menu bar, and hardly uses the battery: nothing is drawn in 3D while the notch is closed, it moves less away from
power, and it stays still in Low Power Mode. macOS asks for Automation permission the first time a player is running;
without it you still see the song title, but not the artwork or controls.

## Privacy

Boop has no account, no tracking and no server. It uses the internet for these things only:

- Spotify's cover image, from the address Spotify gives.
- Looking for a new version on GitHub once a day. Turn it off in the settings.
- Lyrics, if you turn them on: the title, artist and length of each song go to [lrclib.net](https://lrclib.net).
- The weather, if you set a city: its name is looked up once at [open-meteo.com](https://open-meteo.com), and then its position, rounded to
  about 10 km, is sent for each forecast.

A question for Claude is handed to the Claude app as a link. Without the app it goes to your browser, and shows up in its history too.
Your calendar and reminders are only read on this Mac.
Copied things stay in memory, are gone when Boop quits, and skip whatever a password manager marks as private, as well as apps you choose.
Your settings and notes are stored on disk, and copied text and files too if you turn that on. They are in
`~/Library/Application Support/Boop`, unencrypted. The mirror records nothing. The count of Claude Code tokens is off until you turn it on, and only
reads the logs on this Mac.

## Layout

- `Sources/BoopCore`: geometry, activity priority, song parsing. No AppKit, fully tested.
- `Sources/Boop`: the window, the monitors and the SwiftUI views.

## Known limits

- Replacing the pop-ups needs Accessibility access. The settings say so while it waits for that. After an update
  or a rebuild, macOS may ask again, because the app isn't signed with a paid developer account: remove Boop from the Accessibility list and add it back.
- Brightness covers the built-in display only, through a macOS call Apple doesn't document, so an update may stop it.
- Music from browsers and other apps isn't shown: macOS has no public API for it.
- Microphones that are part of a headset or other device that also plays sound aren't noticed: macOS only says that the whole device is running.
- Changes of the Focus mode aren't shown: reading it would need access to the whole disk.
- Updates are checked against the SHA-256 that GitHub publishes, over a secure connection. They aren't signed with a separate key.
  If macOS doesn't let Boop replace itself, the download page opens instead.
- The app isn't notarized, so a copy sent to another Mac is blocked until allowed in Privacy & Security.
