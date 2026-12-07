<h1 align="center">Annan Wi-Fi</h1>

<p align="center">One tap to join the hotspot. Live time and data left. Alerts before a pass runs out. A QR code for sharing. Self-updating.</p>

<p align="center"><img src="docs/screenshots/home.png" alt="Home screen: online, 18h 41m left, 983 MB of 1.5 GB used" width="300"></p>

Annan Wi-Fi is the Android companion for the pay-as-you-go hotspot on the shop
laptop. It is a thin Flutter shell around the existing captive portal
(`http://192.168.137.1:8080`) that removes the two annoying parts of buying
Wi-Fi: typing the network password and finding the portal in a browser.

The portal still does the selling. This app handles the part a browser cannot:
telling you what is left, warning you before it runs out, and getting you back
on the Wi-Fi next time.

## Download

Get the latest APK from **[Releases](https://github.com/01annanogero-coder/annan-wifi-app/releases/latest)**
(Android 7.0+). Open it on the phone; the first time, Android asks you to allow
installing apps from your browser or file manager.

## What it does

| | |
| --- | --- |
| **One-tap join** | Tap **Connect & open portal**. Android shows its own "Connect to device" dialog (there is no silent-join API on modern Android), the phone joins without the password being typed, and the portal opens inside the app. |
| **Portal shell** | The full payment flow (plans, M-Pesa number, STK prompt, session) runs in an in-app WebView. No browser, no address bar. |
| **Live usage** | Time left and data left, refreshed from the hotspot every 5 s, with a countdown that ticks every second while the app is open. Every figure shows when it was last synced. |
| **Reconnect-safe pass** | A pass follows the phone, not one DHCP address. The app sends a stable device id, the portal re-keys the pass when the phone comes back on a new address, and buying again merges the remaining data and time into the new pass instead of leaving two active passes. |
| **Speed test** | A dial with a 0-100+ Mbps scale, live download and upload readings, latency and data used, plus **Stop**. An automatic quick test runs at most every 6 hours while a pass is active. |
| **Background alerts** | A small ongoing notification watches the hotspot even when the app is closed. It tells you when you have joined and have no pass, at 80% and 95% data, at 10 and 2 minutes left, and when a pass ends. |
| **Honest failures** | When a join fails it says why: user cancelled, hotspot not found or out of range, Android blocked it, or the phone is connected but the portal is not answering. |
| **QR sharing** | A standard `WIFI:` QR code with the network name and password, plus the portal link. Anyone can scan it with a normal camera to join. |
| **Expired passes** | A red "Your pass ended" card explains whether time or data ran out and puts **Buy another pass** front and centre. |
| **First-run intro** | Three short slides, replayable from Settings. |
| **Self-update** | Checks this repository's latest release on launch, shows **what's new before installing**, downloads quietly on Wi-Fi, verifies size and SHA-256, and hands the APK to Android's installer. No Play Store. |

<p align="center">
  <img src="docs/screenshots/portal.png" alt="Portal inside the app: plans and M-Pesa" width="240">
  <img src="docs/screenshots/speed.png" alt="Speed test dial: 13.8 Mbps download, 5.21 upload, 131 ms" width="240">
  <img src="docs/screenshots/share.png" alt="Wi-Fi QR code and credentials" width="240">
</p>
<p align="center">
  <img src="docs/screenshots/notifications.png" alt="Ongoing notification with live time and data left" width="240">
  <img src="docs/screenshots/expired.png" alt="Expired pass with a prominent Buy another pass button" width="240">
  <img src="docs/screenshots/onboarding.png" alt="First-run intro" width="240">
</p>

## How the one-tap join works

Android does not let apps save a Wi-Fi network and connect to it silently. The
supported path is a `WifiNetworkSpecifier`: the app names the network and the
passphrase, Android shows a single "Connect to device" dialog, and on approval
the network is available to the app. No password typing.

That dialog is Android's rule, and so is the next part: a specifier network is
scoped to the app that asked for it. The app's WebView and the portal work
normally, but other apps stay on mobile data. To put the whole phone on the
hotspot, join **ANNAN-WiFi** once from Android's Wi-Fi settings. The password is
on the Share screen (and on the sign at the shop), and the app still opens the
portal by itself afterwards.

- **Android 10+**: the specifier dialog, no password typing.
- **Android 7-9**: the legacy `WifiManager.addNetwork` path is used. Android
  requires location permission for that API, so the app asks once if needed.
- If the phone is already on the hotspot, the app skips all of this and just
  opens the portal.

The Wi-Fi password has to be inside the APK for this to work. It is injected at
build time from `wifi.local.json` (git-ignored) and is also printed on the sign
at the shop, so it is not a secret from guests. After joining, the app refreshes
the credentials from the portal's `/api/wifi`, so a password change reaches
installed copies without a rebuild.

## Live data

The app polls the portal's JSON API:

| Endpoint | Used for |
| --- | --- |
| `GET /api/me` | The caller's newest session: plan, `mb_used`, `data_left_mb`, `percent_used`, `seconds_left`, receipt, status |
| `GET /api/session/<id>` | The session the WebView just navigated to (`/session/<id>`), so the countdown starts the moment a pass is bought |
| `GET /api/wifi` | SSID, passphrase, portal URL (refreshes the built-in values) |
| `GET /api/plans` | Plan list, if the app ever needs it outside the WebView |
| `GET /api/ping` | Cheap reachability check, used before every join and poll |

`mb_used` is written by the hotspot's enforcement layer every 5 seconds, so the
numbers are live, not estimates. The app needs portal version **1.1 or newer**;
older portals return 404 for `/api/*` and the app still works as a WebView
shell, just without live figures or alerts. The exact shapes are in
[docs/API.md](docs/API.md).

Android gives a phone a new DHCP address when it rejoins the hotspot (its MAC is
randomised per network). Since passes are enforced by address, the app remembers
the pass id and calls `POST /api/adopt` to re-key it to the phone's new address,
so an hour of paid time does not disappear just because the Wi-Fi was toggled.

The app also carries a stable **device id** (`X-Device`, plus the
`annan_device` cookie in the WebView). The portal prefers that identity over the
address and re-keys the pass automatically when it sees the device on a new one,
so a reconnect through Android's Wi-Fi settings does not lose the subscription.
Buying again while a pass is active merges the old pass's remaining data and
time into the new one; there is only ever one active pass per device.

## Speed test

Tap **Check internet speed** on Home, or open **Settings > Speed**. The dial
moves with the live rate while data flows, then settles on the final download,
upload, latency and how much of the pass the test used. **Stop** cancels
immediately.

- Measured against Cloudflare's public speed-test endpoints, the same service
  `speed.cloudflare.com` uses. No key, no account.
- A full test moves about 12 MB (10 MB down, 2 MB up). The automatic test moves
  about 5 MB, runs at most every 6 hours, and is skipped when less than 40 MB is
  left on the pass. Both are real traffic off the pass, so they are deliberately
  not continuous.
- Turn the automatic test off under **Settings > Speed**.

## Client feedback

| Area | What changed |
| --- | --- |
| Connection failures | The connect card explains the actual failure: cancelled, hotspot not found / out of range, Android blocked it, or Wi-Fi is up but the portal is not answering (with the last successful sync). Settings has a live Wi-Fi / portal / last-sync / battery diagnostic. |
| Background service | A "Keep alerts running" card shows whether Android may pause the watcher, with a one-tap "Allow background" prompt and an app-settings shortcut. |
| Updates | Release notes from GitHub are shown in Settings and in the install confirmation dialog before anything installs. |
| Usage monitoring | "Synced 3s ago" sits in the live card and turns amber when the data is stale. |
| Expired passes | A red pass-ended card names the reason (time or data) and leads with "Buy another pass". |
| First launch | A three-slide intro, skippable and replayable from Settings. |

## Notifications

Alerts run in a foreground service (`specialUse` type) that starts when you
turn on **Background alerts** and comes back with the app after a restart.

| Channel | When |
| --- | --- |
| `wifi_join` | You joined the hotspot and have no active pass: "Buy a Wi-Fi pass to browse" |
| `usage_alerts` | 80% and 95% of data used; 10 and 2 minutes left; pass ended |
| `watch_status` | The quiet ongoing notification with the live time/data left |
| `updates` | A new release is downloaded and ready to install |

Each alert is posted once per pass; the app remembers which thresholds have
already fired. Tapping any notification opens the portal. Notifications require
Android's permission (asked when you enable alerts, and from Settings).

## Building from source

Requires Flutter 3.47+ and the Android SDK (API 36). Java 17 comes from Android
Studio.

```powershell
git clone https://github.com/01annanogero-coder/annan-wifi-app.git
cd annan-wifi-app
copy wifi.local.example.json wifi.local.json   # then edit the password
flutter pub get
flutter build apk --debug
```

For a signed release, create `android/key.properties` pointing at your keystore
(see `android/.gitignore`); without it the build falls back to the debug key.
Then:

```powershell
scripts\release.ps1              # build, sign, verify, hash, back up
scripts\release.ps1 -Publish     # ... and create the GitHub release
```

`release.ps1` reads the version from `pubspec.yaml`, injects `WIFI_SSID`,
`WIFI_PASSWORD`, `PORTAL_URL` and `APP_VERSION` with `--dart-define`, checks the
APK signature, copies it to `dist/AnnanWiFi-<version>.apk`, writes the SHA-256,
and keeps a backup next to the keystore.

## How updates work

On every launch the app reads
`https://api.github.com/repos/01annanogero-coder/annan-wifi-app/releases/latest`.
If the tag is newer and Wi-Fi is available, it downloads the release APK into
app-private storage, checks its byte size and SHA-256 (GitHub provides both),
and installs it through `PackageInstaller`, which means Android shows its own
"Update this app?" prompt. The next launch (or Settings > Install) does the
same. An update only installs over an APK signed with the same key, so the
keystore in `keys/` must never be lost.

## Project layout

```
lib/
  core/      config, portal API client, models, native bridge, app state
  ui/        Home, Browse (WebView), Share (QR), Settings
android/app/src/main/kotlin/com/annan/wifi/
  MainActivity.kt      method/event channels
  PortalWifi.kt        WifiNetworkSpecifier + legacy join, process binding
  Notifier.kt          channels and notification builders
  WifiWatchService.kt  foreground watcher, live notification, threshold alerts
  Updater.kt           GitHub release check, download, PackageInstaller
scripts/release.ps1    build + sign + verify + publish
docs/API.md            the portal endpoints this app expects
```

## Privacy

No analytics, no accounts, no tracking. The app stores the portal address, the
Wi-Fi credentials fetched from the hotspot, and your alert preferences on the
phone. Usage and payments stay in the hotspot's own database.

## Known limitations

- A `WifiNetworkSpecifier` network belongs to this app. Other apps keep using
  mobile data until the phone joins ANNAN-WiFi from Android Wi-Fi settings.
- Android always asks before letting an app join a network; that confirmation
  cannot be skipped.
- The phone must be within range of the hotspot, and the laptop must be awake
  for the portal to answer.
- Background alerts need the ongoing notification to stay visible; some phones
  kill foreground services aggressively under battery savers, which stops the
  alerts (the app still works while open).
- The portal is plain HTTP on a LAN address, so cleartext traffic is allowed for
  it; the app does not talk to anything else over cleartext.
- The Wi-Fi password is recoverable from the APK. That is the cost of one-tap
  joining; it is the same password printed on the sign.

## License

MIT, see [LICENSE](LICENSE).
