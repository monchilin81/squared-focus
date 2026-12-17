<p align="center">
  <img src="assets/icono-1024.png" width="128" height="128" alt="Squared Focus icon">
</p>

<h1 align="center">Squared Focus</h1>

<p align="center">
  A free, open-source focus timer for the Mac's menu bar.<br>
  Pick a subject, start the clock, and the apps that distract you stay blocked until you're done.
</p>

<p align="center">
  <a href="https://github.com/monchilin81/squared-focus/releases/latest"><b>Download</b></a> ·
  <a href="https://github.com/monchilin81/squared-focus/stargazers"><img src="https://img.shields.io/github/stars/monchilin81/squared-focus?style=social" alt="Star on GitHub" align="center"></a>
</p>

<p align="center">
  <picture><source srcset="web/img/en-3d-inicio-bloqueo-oscuro.png" media="(prefers-color-scheme: dark)"><img src="web/img/en-3d-inicio-bloqueo-claro.png" width="260" alt="Pick a subject, a timer and the apps to block"></picture>
  <picture><source srcset="web/img/en-6-pausa-oscuro.png" media="(prefers-color-scheme: dark)"><img src="web/img/en-6-pausa-claro.png" width="260" alt="A break: apps are free for up to 5 minutes"></picture>
  <picture><source srcset="web/img/en-10-historial-oscuro.png" media="(prefers-color-scheme: dark)"><img src="web/img/en-10-historial-claro.png" width="260" alt="History by day, week and subject"></picture>
</p>

## Why

On the iPhone there are plenty of focus apps: pick what you're working on, start a timer, and the phone stays out of the way. On the Mac, where most studying actually happens, the options I found were paid, or only blocked websites. WhatsApp, Telegram and Mail stayed one click away.

I'm a student and I wanted the same habit on my Mac, with no setup, no account and nothing leaving my computer. So I built it, and I study with it every day.

## What it does

1. **Pick a subject and a time.** Timer or stopwatch, straight from the menu bar. Subjects can be grouped by course or area.
2. **Focus.** The apps you chose are hidden and Do Not Disturb turns on. Open a blocked app, or Notification Center, and a full-screen overlay asks you to get back to your task. Apps are never quit, so nothing half-written is lost.
3. **See what you did.** Today, this week and per subject. Sessions under 10 minutes count as failed, but the time still adds up.

Also:

- Breaks of up to 5 minutes, with your apps unlocked
- Closing the lid pauses the session, and it picks up when you unlock the Mac
- A stopwatch you forget stops by itself after 3 hours
- Rate how productive you felt in one click, or skip it
- Export your history to CSV, in the format used by focus apps like Forest
- English and Spanish

## Why "squared"

x² grows faster than x. At first it barely shows, but keep going without interruptions and it takes off, while time full of interruptions only adds up in a straight line. Squared Focus takes the interruptions out so your focus can compound.

## Private by design

Everything stays on your Mac. No account, no analytics, no servers, and the app never connects to the internet. Your history is a JSON file in `~/Library/Application Support/Squared Focus`, with a daily backup kept for 14 days. You can open, export or delete it from Settings.

## Install

Requires macOS 15 or later.

1. Download the latest version from [Releases](https://github.com/monchilin81/squared-focus/releases/latest) and drag it to Applications.
2. It's not from the App Store, so the first time macOS asks you to confirm. Open System Settings → Privacy & Security and click "Open Anyway".
3. When the app asks, add the silence shortcut ("Squared Focus Silencio v4"). That's what turns Do Not Disturb on and off.

## How it works

- **Native Swift 6, SwiftUI and AppKit.** No dependencies.
- **Blocking** listens for app launches and activations and hides a blocked app the moment it comes forward. A check of the frontmost app every 0.3 s is the safety net. The overlay shows up in under 0.2 s, even when the app is opened from scratch.
- **Do Not Disturb.** macOS has no public API to turn on a Focus mode, so the app ships a signed Shortcut that you add once and runs it with `/usr/bin/shortcuts`. It only turns off a mode it turned on itself, and recovers if the app crashes mid-session.
- **Notification Center** is detected by its window's owner, layer and size. The app never reads window titles or notification contents.
- **Session rules** (breaks, the 10-minute minimum, lid closed, crash recovery) live in `Sources/Nucleo`, a module with no UI, covered by unit tests.

## Build from source

Requires Xcode 26 or later (the icon is an Icon Composer file).

```sh
swift test                 # run the tests
./construir.sh             # build "build/Squared Focus.app"
./construir.sh instalar    # build it and copy it to Applications
```

The code and its comments are in Spanish. UI text lives in `Recursos/Localizable.xcstrings`.

## License

[MIT](LICENSE) © Damián Vidal

If it helps you, a ⭐ helps other students find it.
