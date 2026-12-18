# Locus

<p align="center"><strong>English</strong> | <a href="README_CN.md">简体中文</a></p>

Free and open-source iPhone location teleport (forked from [ChrisMack32/Locus](https://github.com/ChrisMack32/Locus) with **One-Tap Quick Start / Stop**, **Apple Shortcuts App Intents**, **URL Schemes**, and automated `.ipa` GitHub Releases). Tap the map, search a place, drive a route, or trigger a one-tap Shortcut — Locus injects coordinates through Apple’s **developer location service** into `locationd`, so Maps and other apps see the spoofed GPS (not just a Wi‑Fi lookup that outdoor GPS will overwrite).

<p align="center">
  <img src="docs/screenshots/map.png" alt="Locus map with spoof pin" width="180" />
  <img src="docs/screenshots/spoofing.png" alt="Locus spoofing in 3D" width="180" />
  <img src="docs/screenshots/joystick.png" alt="Locus joystick controls" width="180" />
  <img src="docs/screenshots/route.png" alt="Locus route on map" width="180" />
</p>

## Features

- **One-Tap Start & Stop via Apple Shortcuts (`AppIntents`)** — automate `LocalDevVPN` connect/disconnect, cellular data off/on when off Wi‑Fi, and GPS teleportation in one tap
- **In-app Quick Start / Quick Stop (`⚡ Quick` / `⏹ Quick Stop`)** — teleport to your default favorite (or stop spoofing) from the bottom tray; auto-opens `LocalDevVPN` if disconnected and resumes teleporting on return
- **Custom URL Schemes** — `locus://start`, `locus://start?favorite=...`, `locus://start?lat=...&lon=...`, and `locus://stop`
- One-tap teleport (map pin or place search)
- Live joystick — walk / run / cycle / drive with light speed variation
- Walk/Drive routing on real roads & footpaths (MapKit)
- Draw a path or import / export GPX
- Background keep-alive + live status bar + drop alerts
- Favorites & recents (swipe right on any Favorite in **Places** to set it as your **Default** quick-start spot)
- First-run setup walkthrough
- Fully on-device — no analytics, nothing uploaded

## Install

See [SETUP.md](SETUP.md) for full setup steps. Grab the ready-to-sideload, unzipped `Locus.ipa` directly from **[Releases](https://github.com/JieHou3/Locus/releases)** (direct link: [`Locus.ipa`](https://github.com/JieHou3/Locus/releases/latest/download/Locus.ipa)), or build from source below.

- Bundle ID: `com.chrismack.locus`
- **Important for Shortcuts**: Sideload `Locus.ipa` directly to your Home Screen using **SideStore**, **AltStore**, **Feather**, or **Sideloadly** rather than running inside LiveContainer, because iOS **Shortcuts** only discovers App Intents from standalone installed apps.
- **SideStore tip**: If SideStore shows `The bundle ID "com.chrismack.locus" does not match the one specified by the source ("Locus")`, delete the older Locus app from your Home Screen and remove its cached entry/source in SideStore first, then tap **`+`** in SideStore → **My Apps** to install the downloaded `Locus.ipa` cleanly.

### LiveContainer

If you don't need Shortcuts integration and run inside LiveContainer, file pickers often don’t work. Use one of these:

1. Long-press **Locus** → **Settings** → enable **Fix File Picker**, then try Import again.
2. Share the pairing file **into LiveContainer → Locus**.
3. Copy the RPPairing plist contents → in Locus use **Paste RPPairing from clipboard** (setup or Settings).

---

## One-Tap Start & Stop (Apple Shortcuts Guide)

### One-Click Download Ready-Made Shortcuts

Prefer not to build the shortcuts manually? Download the pre-built, Apple-signed `.shortcut` files directly from Releases in iPhone Safari:

- **One-Tap Start**: [`Locus-Start.shortcut`](https://github.com/JieHou3/Locus/releases/latest/download/Locus-Start.shortcut)
- **One-Tap Stop**: [`Locus-Stop.shortcut`](https://github.com/JieHou3/Locus/releases/latest/download/Locus-Stop.shortcut)

> **Import notes**:
> 1. These files are signed with Apple's native `shortcuts sign --mode anyone` so iOS imports them directly.
> 2. When prompted during import (or in the shortcut editor), choose **`LocalDevVPN`** once for the `Set VPN` action (VPN configuration IDs are unique to each iPhone).
> 3. The downloadable shortcuts use `locus://start` and `locus://stop` so they work across all SideStore / AltStore personal Team IDs. If you want silent background execution without bringing Locus to the foreground, you can swap the `Open URLs` action for Locus's native `Start Teleport` / `Stop Teleport` App Intent action inside the Shortcuts editor (guide below).

With the built-in **App Intents** (`Start Teleport`, `Stop Teleport`, `Teleport to Coordinates`, `Is Spoofing`), you can also build or customize them in Apple's **Shortcuts** app:

- **Off Wi‑Fi (Cellular only)**: Connect `LocalDevVPN` → Turn off Cellular Data → Wait 1s → Teleport to default Favorite → Turn Cellular Data back on **only after teleport succeeds**
- **On Wi‑Fi**: Connect `LocalDevVPN` → Skip toggling Cellular Data → Teleport directly to default Favorite
- **One-Tap Stop**: Stop location simulation (`Stop Teleport`) → Disconnect `LocalDevVPN`

### 1. Set your Default Favorite in Locus

1. Open Locus and make sure developer pairing is configured (`RPPairing` imported or iOS 27 **Pair on this iPhone** completed) and at least one location is starred under **⭐ Places**.
2. By default, Locus uses the **first place** in your Favorites list.
3. To pick a different default location: tap **⭐** (**Places**) → **swipe right** on a Favorite → tap **Default (`⚡`)**. A `Default` badge will appear next to it.

> Tip: Inside Locus, the bottom speed bar also includes a **⚡ Quick** / **⏹ Quick Stop** pill button. When `LocalDevVPN` is disconnected, tapping **⚡ Quick** jumps to `LocalDevVPN` to connect and automatically completes the teleport once you switch back to Locus.

### 2. Shortcut 1: “One-Tap Start Teleport”

Open Apple’s **Shortcuts** app, tap **`+`** to create a new shortcut (e.g. `One-Tap Start`), and add these actions in order:

1. **Connect LocalDevVPN**
   - Add **`Set VPN`** → set operation to **`Connect`** → select **`LocalDevVPN`**
2. **Check current Wi‑Fi connection**
   - Add **`Get Network Details`** → keep **`Wi‑Fi`** → **`Network Name`**
3. **Branch on whether Wi‑Fi is connected**
   - Add **`If`** → set condition on **`Network Name`** to **`does not have any value`**
4. **Inside `If` (no Wi‑Fi): disable cellular → teleport → re-enable cellular**
   - Add **`Set Cellular Data`** → **`Turn Off`**
   - Add **`Wait`** → **`1 second`**
   - Add Locus’s **`Start Teleport`** action (leave `Favorite Place` empty to use your Default Favorite, or pick a specific Favorite)
   - Add **`Set Cellular Data`** → **`Turn On`**
5. **Inside `Otherwise` (Wi‑Fi connected): teleport directly**
   - Add Locus’s **`Start Teleport`** action
6. **Keep `End If`**

> Why this works reliably: `Start Teleport` has `openAppWhenRun = false`, waits for the `LocalDevVPN` tunnel to settle, and injects coordinates with automatic retries before returning to Shortcuts — so Cellular Data is **only turned back on after spoofing is active**.

### 3. Shortcut 2: “One-Tap Stop Teleport”

Create a second shortcut (e.g. `One-Tap Stop`) and add:

1. **Stop spoofing**
   - Add Locus’s **`Stop Teleport`** action (restores real GPS)
2. **Short delay**
   - Add **`Wait`** → **`1 second`**
3. **Disconnect LocalDevVPN**
   - Add **`Set VPN`** → **`Disconnect`** → **`LocalDevVPN`**

> **Troubleshooting `LocalDevVPN` disconnect**: On some iOS versions, `Set VPN → Disconnect LocalDevVPN` can occasionally leave the tunnel connected on the first call. If that happens on your device, append a second **`Wait 1 second`** + **`Set VPN (Toggle / Disconnect LocalDevVPN)`** at the end.

### 4. Put them on your Home Screen / Control Center

- **Home Screen**: Open the shortcut → tap Share → **Add to Home Screen**.
- **Control Center (iOS 18+)**: Open Control Center → long-press empty space → **Add a Control** → search **Shortcuts**, and bind both shortcuts.
- **Widgets**: Add a **Shortcuts** widget to your Home Screen with both buttons side by side.

### 5. Notes & URL Scheme Reference

- **First-run permissions**: The first time you run the shortcuts, iOS may prompt you to allow Shortcuts to run Locus actions and toggle VPN / Cellular Data. Open the updated Locus app at least once beforehand to ensure location permissions (`While Using` / `Always`) are granted.
- **URL Schemes (optional)**:
  - Quick start default favorite: `locus://start`
  - Quick start named favorite: `locus://start?favorite=Home`
  - Teleport to coordinates: `locus://start?lat=32.67073&lon=112.09754&name=Target`
  - Stop spoofing: `locus://stop`

---

## How it works

Locus uses the MIT-licensed [idevice](https://github.com/jkcoxson/idevice) FFI to talk to Apple’s DVT location simulation over an on-device developer tunnel (the same class of mechanism Xcode uses).

**iOS 27:** Settings → **Pair on this iPhone** advertises `_remotepairing-pairable-host._tcp`. Confirm the 6-digit code under Settings › Privacy & Security › Developer Mode › Pair with Host — no computer.

**iOS 18–26:** import an **RPPairing** file once from [idevice_pair](https://github.com/jkcoxson/idevice_pair/releases).

Also install **[LocalDevVPN](https://apps.apple.com/us/app/localdevvpn/id6755608044)** (loopback tunnel, default `10.7.0.1`), then sideload Locus.

Start a teleport on Wi‑Fi first (or temporarily toggle off Cellular Data via the Shortcut above); the session can keep working on cellular afterward.

### Pokémon GO & similar games

Locus spoofs location the same way Xcode’s developer tools do: it tells iOS “you’re here,” and other apps read that from the system. Apps that just trust GPS (Apple Maps, etc.) will follow it.

**Pokémon GO is different.** It runs its own location checks and often rejects developer / simulated GPS (e.g. “Failed to detect location”). That’s expected with this method, not a Locus bug, and there’s no supported fix for it in this app.

Tools like **iPogo** (and similar modified clients such as SpooferPro) work differently: they’re a **modified Pokémon GO app**, not a system-wide location spoof. Features live *inside* that altered game client, instead of feeding coordinates through iOS for every app. Locus never patches or replaces Pokémon GO; it only changes what the system reports. So those tools can appear to “work in Pokémon GO” while Locus correctly drives Maps but still gets blocked by Pokémon GO’s checks.

Locus is for system-level teleporting. It isn’t a Pokémon GO client or an anti-cheat bypass.

## Build

Building from source needs an Apple Developer account (free or paid) for code signing. The published IPA does **not** — just sideload it.

1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) if needed: `brew install xcodegen`
2. Set your **Team ID** in `project.yml` (`DEVELOPMENT_TEAM`), *or* pick your team under Xcode → Signing & Capabilities after generating the project.
3. Generate and open:

```bash
xcodegen generate
open Locus.xcodeproj
```

Or build from the CLI (replace with your Team ID from [developer.apple.com/account](https://developer.apple.com/account) → Membership):

```bash
xcodegen generate
xcodebuild -project Locus.xcodeproj -scheme Locus -configuration Release \
  -destination 'generic/platform=iOS' DEVELOPMENT_TEAM=YOUR_TEAM_ID build
```

## License

MIT. Forked from [ChrisMack32/Locus](https://github.com/ChrisMack32/Locus). `Vendor/idevice` contains the idevice FFI (MIT). Locus is an independent open-source project and is not affiliated with Mirage / Wapixel.
