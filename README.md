<div align="center">

<img src="docs/images/boop.webp" width="180" alt="Boop, a round, fluffy pink character, blinking">

# Boop

**A fluffy little friend that lives in your MacBook's notch.**<br>
Hover over the notch and it opens: music, timers, files, notes and more.

[**Download for Mac**](https://github.com/Dhivyeshp/boop/releases/latest/download/Boop.zip) · [Website](https://dhivyeshp.github.io/boop/) · [What's new](CHANGELOG.md)

Free. macOS 13 or later, Apple silicon and Intel. Works on Macs without a notch too.

<img src="docs/images/hero.png" alt="The open notch playing a song, above four Boops: a white bunny with glasses, a pink one, a black cat with a bow and a blue bear with a crown">

</div>

## Install

1. [Download Boop](https://github.com/Dhivyeshp/boop/releases/latest/download/Boop.zip), open the zip and drag Boop into Applications.
2. Open it. macOS stops it the first time, because Boop isn't signed with a paid Apple developer account. Click **Done**.
3. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

Boop looks for new versions once a day. To let it install them too, open Boop's settings with the gear in the notch, and turn on
**Install updates by itself** at the bottom of General.

To remove it, quit Boop from the menu bar and drag it to the Trash.

## What it does

| | |
|:-:|:-:|
| <img src="docs/images/timer-start.png" alt="Timers in the notch"><br>**Timers**, focus sessions, a stopwatch and clocks | <img src="docs/images/clips.png" alt="Copied things in the notch"><br>**Copied things** and files you drop on it |
| <img src="docs/images/today.png" alt="Today's plan in the notch"><br>**Today's plan**, with a button to join calls | <img src="docs/images/notes.png" alt="Notes in the notch"><br>**Quick notes**, saved as you type |
| <img src="docs/images/tools.png" alt="Tools in the notch"><br>**Tools**: mirror, color picker, weather and Shortcuts | <img src="docs/images/theme-color.png" alt="The notch in purple"><br>**Any color** you like |

- **Boop itself** blinks, watches your pointer, dances to music, dozes off when you're away and gets tired when your battery does. Click it to boop it.
  Give it any fur and eye color, ears, a hat or glasses.
- **Music** from Apple Music and Spotify: play, skip, shuffle, volume and speakers. You can turn on lyrics and swiping to skip.
- **Beside the camera**: the song, a running timer, your next event, volume, headphones connecting, charging and low battery.
  It can replace the macOS volume and brightness pop-ups too.
- **A place for files**: drag anything onto the notch and drag it out later in another app, or drop it on AirDrop. The three dots on a file
  make it smaller, turn pictures into a PDF or JPG, or zip it. The original stays as it is.
- **Levels and hats**: finished focus rounds earn Boop a flower, a beanie, a wizard hat and more.
- **Builds**: write `boop` in front of a long command, and the notch counts along and says how it went. [How to set it up](docs/SCRIPTS.md).
- **Claude Code alerts**: Boop perks up when Claude Code is done or needs your OK. Turn it on in the settings, under Alerts.
- **Ask Claude**: type a question in the notch and it opens in the Claude app, or in your browser. No API key.
- **Easy on the battery**: nothing is drawn in 3D while the notch is closed, and Boop stays still in Low Power Mode.
- **For everyone**: controls are named for VoiceOver, and Boop follows Reduce Motion, Reduce Transparency and Increase Contrast.
- **For scripts**: `open "boop://show?text=Build+done"` shows a message in the notch. See [docs/SCRIPTS.md](docs/SCRIPTS.md).

Swipe sideways with two fingers to change pages. Without a notch, push the pointer against the top center of the screen.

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
`~/Library/Application Support/Boop`, unencrypted. Files you shrink or convert are changed on this Mac, and the copies wait in a temporary folder until you drag them out.
The Claude Code alerts add three hooks to its settings file, which only open a link to Boop. Switching the alerts off removes them.
The mirror records nothing. The count of Claude Code tokens is off until you turn it on, and only
reads the logs on this Mac.

<details>
<summary><h2>Known limits</h2></summary>


- Replacing the pop-ups needs Accessibility access. The settings say so while it waits for that. After an update
  or a rebuild, macOS may ask again, because the app isn't signed with a paid developer account: remove Boop from the Accessibility list and add it back.
- Brightness covers the built-in display only, through a macOS call Apple doesn't document, so an update may stop it.
- Music from browsers and other apps isn't shown: macOS has no public API for it.
- Microphones that are part of a headset or other device that also plays sound aren't noticed: macOS only says that the whole device is running.
- Claude Code sessions that run in the cloud can't tell Boop when they are done.
- Changes of the Focus mode aren't shown: reading it would need access to the whole disk.
- Updates are checked against the SHA-256 that GitHub publishes, over a secure connection. They aren't signed with a separate key.
  If macOS doesn't let Boop replace itself, the download page opens instead.
- The app isn't notarized, so a copy sent to another Mac is blocked until allowed in Privacy & Security.

</details>

## Build it yourself

You need Xcode 15 or later, or its Command Line Tools.

```bash
./scripts/build-app.sh && open build/Boop.app
```

`Sources/BoopCore` holds the logic, tested with `swift test`. `Sources/Boop` holds the window, the 3D character and the views.
To help out, start with [CONTRIBUTING.md](CONTRIBUTING.md) and the [roadmap](docs/ROADMAP.md).

To make a release, add its changes to `CHANGELOG.md`, raise the number in `VERSION` and push to `main`. GitHub publishes it once every check passes.
