# Roadmap

Each line is small enough to be one or a few commits: the logic with its tests, the view, then polish.

Some ideas come from using other notch apps such as Alcove and [Atoll](https://github.com/Ebullioscopic/Atoll). Only ideas:
Atoll is GPL-licensed, so none of its code or artwork may be copied here.

## Done

- [x] Now playing for Music and Spotify
- [x] Volume and brightness in the notch
- [x] Headphones, charging and low battery alerts
- [x] Next calendar event
- [x] Copied things and dropped files
- [x] Timer
- [x] Colors from the album art, and a glass look
- [x] Swipe between pages
- [x] Ask Claude, answered in the browser
- [x] Ask in the Claude app when it is installed

## Boop itself

The part no other notch app has: Boop is a little character who lives in the notch.

- [x] A face: two eyes that blink beside the camera when nothing else is going on
- [x] Eyes that follow the pointer when it is near
- [x] Bops along to music
- [x] Falls asleep after a while, wakes up when the notch is opened
- [x] Moods: tired at low battery, happy when charging, proud when a timer ends
- [x] Reacts to being clicked ("boop!") with a squish and a soft sound
- [x] A choice of faces
- [x] Yawns before falling asleep
- [x] Tickling: something special after many boops in a row
- [x] Excited when a file is dragged close
- [x] Glances around, hops and tilts when nothing is going on
- [x] Levels, and things to wear earned by focusing
- [x] An off switch, and stillness when Reduce Motion is on

## Foundations

- [x] App icon
- [x] Settings window
- [x] More settings: alerts, hover delay, and a page for each part
- [x] Welcome tour that explains each permission before asking
- [ ] Keyboard shortcut to open the notch
- [x] Choose which display Boop lives on, or all of them
- [x] Respect Reduce Motion, Reduce Transparency and Increase Contrast
- [x] A name for every control, checked in each build
- [ ] A walk through every page with VoiceOver itself
- [ ] Translations
- [ ] Signed and notarized builds
- [x] Automatic updates
- [x] Universal build for Intel Macs
- [x] A site with a download button
- [x] A disk image to download

## Look and feel

- [x] Themes: black, glass, album colors to choose from
- [x] Adjustable size, hover delay and bounce
- [x] Reorder and hide pages
- [x] A minimal mode with just the essentials
- [x] Swipe on the closed notch to skip songs
- [x] Songs slide in the direction you skip
- [x] Numbers that roll when they change
- [x] Optional sounds

## Music

- [x] Shuffle, repeat and favorites
- [x] Choose the sound output
- [x] Volume slider on the player
- [x] Peek at the title when the song changes
- [x] Click the cover to open the player
- [ ] Bars that follow the actual sound
- [x] Lyrics
- [ ] Media from browsers and other apps, if macOS allows it

## Time

- [x] Custom timer length, and remembering the last one
- [x] Several timers at once
- [x] Save your own presets
- [x] Remind again if a finished timer goes unnoticed
- [x] Focus sessions with breaks
- [x] Stopwatch
- [x] Clocks for other cities
- [x] Reminders to rest your eyes, stand up or drink water

## Calendar

- [x] Today at a glance
- [x] Heads-up before an event starts
- [x] Join button for video calls
- [x] Choose which calendars count
- [x] Reminders due today, ticked off from the notch

## Copied things and files

- [x] Pin items so they stay
- [x] Search
- [x] Quick Look, from the menu of a tile
- [x] Previews of files instead of icons
- [x] AirDrop and Share
- [x] Drag several files out at once
- [x] Apps to ignore
- [x] Optionally keep items after quitting
- [x] Shrink, convert and zip
- [x] Drop straight onto AirDrop

## Alerts beside the camera

- [x] Microphone or camera in use
- [x] Downloads in progress
- [x] Charging speed in watts and time until full
- [ ] Focus mode changes: reading it needs access to the whole disk
- [x] Battery level of headphones, mouse and keyboard
- [x] Going offline and coming back
- [x] Caps Lock and keyboard language
- [x] Builds and other long commands
- [x] Claude Code is done or waits for an OK
- [ ] Screen recording: macOS has no public way to tell

## Ask Claude

- [ ] A shortcut that opens it ready to type
- [x] Ask about something you copied
- [ ] Answers in the notch, if there is a way without an API key

## Handy tools

- [x] Keep the Mac awake
- [x] Mirror to check yourself before a call
- [x] Quick notes
- [x] Search the notes, and add copied text to one
- [x] Color picker
- [x] Weather
- [x] Processor, memory and network at a glance
- [x] Run your Shortcuts
- [x] Claude Code tokens used today
- [ ] Limits of an AI plan: nothing on the Mac says what they are
- [x] A way for other apps and scripts to show something in the notch
- [ ] Now playing and timer on the lock screen, if macOS allows it

## Quality

- [x] Fail the build when an animation drops frames
- [x] Compare snapshots with the last build automatically
- [x] Measure processor use with the notch closed, and count the frames of a boop
- [x] Measure it while music plays
- [x] Contributing guide and issue templates
