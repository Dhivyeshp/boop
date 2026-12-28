# Helping with Boop

Ideas, bug reports and changes are all welcome. The [roadmap](docs/ROADMAP.md) lists what is still open.

## Before you write code

- For anything bigger than a fix, open an issue first, so nobody does the same work twice.
- Boop asks for as little as it can. Something that needs a new permission, reads private things or uses the internet starts turned off
  and says why it asks.
- Other notch apps are fine as inspiration. Their code, artwork and texts are not: some use licenses that don't fit this one.

## Building

You need macOS 13 or later and Xcode 15 or later.

```bash
./scripts/build-app.sh && open build/Boop.app
```

## Where things go

- `Sources/BoopCore` is for logic: no AppKit, and every rule has a test. It also builds on Linux.
- `Sources/Boop` is for windows, views and whatever talks to macOS.

## Before you send it

```bash
swift test
swift run Boop --snapshots build/snapshots
```

The second one draws the notch in every state, so you can look at your change without clicking around. If you add a state, add its picture to
`Snapshots.swift`. Every push is also tried on a real Mac by GitHub: it counts frames, looks for stalls, measures processor use and types notes.

Keep commits small, and say in the first line what changes for the person using Boop.
