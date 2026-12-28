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
- [ ] A choice of faces
- [x] Yawns before falling asleep
- [ ] Tickling: something special after many boops in a row
- [ ] Excited when a file is dragged close
- [x] Glances around, hops and tilts when nothing is going on
- [x] An off switch, and stillness when Reduce Motion is on

## Foundations

- [x] App icon
- [x] Settings window
- [ ] More settings: alerts, shortcuts, hover delay
- [x] Welcome tour that explains each permission before asking
- [ ] Keyboard shortcut to open the notch
- [ ] Choose which display Boop lives on, or all of them
- [ ] Respect Reduce Motion, Reduce Transparency and Increase Contrast
- [ ] VoiceOver through every page
- [ ] Translations
- [ ] Signed and notarized builds
- [ ] Automatic updates
- [x] Universal build for Intel Macs
- [x] A site with a download button
- [ ] A disk image to download

## Look and feel

- [ ] Themes: black, glass, album colors to choose from
- [ ] Adjustable size, hover delay and bounce
- [ ] Reorder and hide pages
- [ ] A minimal mode with just the essentials
- [ ] Swipe on the closed notch to skip songs
- [ ] Songs slide in the direction you skip
- [ ] Numbers that roll when they change
- [ ] Optional sounds

## Music

- [x] Shuffle, repeat and favorites
- [x] Choose the sound output
- [x] Volume slider on the player
- [ ] Peek at the title when the song changes
- [x] Click the cover to open the player
- [ ] Bars that follow the actual sound
- [ ] Lyrics
- [ ] Media from browsers and other apps, if macOS allows it

## Time

- [ ] Custom timer length, and remembering the last one
- [ ] Several timers at once
- [ ] Save your own presets
- [ ] Remind again if a finished timer goes unnoticed
- [ ] Focus sessions with breaks
- [ ] Stopwatch
- [ ] Clocks for other cities
- [ ] Reminders to rest your eyes, stand up or drink water

## Calendar

- [ ] Today at a glance
- [x] Heads-up before an event starts
- [ ] Join button for video calls
- [ ] Choose which calendars count
- [ ] Reminders due today, ticked off from the notch

## Copied things and files

- [ ] Pin items so they stay
- [ ] Search
- [ ] Quick Look with the space bar
- [ ] Previews of files instead of icons
- [ ] AirDrop and Share
- [ ] Drag several files out at once
- [ ] Apps to ignore
- [ ] Optionally keep items after quitting

## Alerts beside the camera

- [ ] Microphone or camera in use
- [ ] Downloads in progress
- [ ] Charging speed in watts and time until full
- [ ] Focus mode changes
- [ ] Battery level of headphones, mouse and keyboard
- [ ] Going offline and coming back
- [ ] Caps Lock and keyboard language
- [ ] Screen recording

## Ask Claude

- [ ] A shortcut that opens it ready to type
- [ ] Ask about something you copied
- [ ] Answers in the notch, if there is a way without an API key

## Handy tools

- [x] Keep the Mac awake
- [ ] Mirror to check yourself before a call
- [x] Quick notes
- [ ] Search the notes, and add copied text to one
- [ ] Color picker
- [ ] Weather
- [ ] Processor, memory and network at a glance
- [ ] Run your Shortcuts
- [ ] AI coding assistant usage and limits
- [ ] A way for other apps and scripts to show something in the notch
- [ ] Now playing and timer on the lock screen, if macOS allows it

## Quality

- [ ] Fail the build when an animation drops frames
- [ ] Compare snapshots with the last build automatically
- [x] Measure processor use with the notch closed, and count the frames of a boop
- [ ] Measure it while music plays
- [ ] Contributing guide and issue templates
