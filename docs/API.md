# Portal API used by the app

The companion app expects the hotspot portal (`app/portal.py`, version 1.1+)
to expose these public, read-only JSON endpoints. No authentication, no
cookies. All responses are `application/json` with `Cache-Control: no-store`.

If an older portal is deployed, `/api/*` answers 404 or redirects to HTML; the
app treats that as "live figures unavailable" and still works as a WebView
shell.

## `GET /api/ping`

```json
{ "ok": true, "service": "annan-wifi", "version": "1.1" }
```

Cheap reachability probe. Used before joining the Wi-Fi, before every poll, and
by the background watcher (every 20 s).

## `GET /api/me`

The caller's newest session, matched by client key (`<ip>|<mac>` first, then
`<ip>`, newest `created_at` wins).

```json
{
  "ok": true,
  "client_key": "192.168.137.153",
  "session": {
    "id": "siw7K9cQsM9y",
    "status": "active",
    "plan_code": "day",
    "plan": "Day Pass",
    "price": 50,
    "data_mb": 1500,
    "mb_used": 976.2,
    "data_left_mb": 523.8,
    "percent_used": 65,
    "seconds_left": 67466,
    "started_at": "2026-12-07 07:31:41",
    "expires_at": "2026-12-08 07:31:41",
    "created_at": "2026-12-07 07:31:23",
    "phone": "254143***63",
    "receipt": "UL7BP52GYU",
    "mpesa_status": "confirmed"
  }
}
```

`session` is `null` when the client has never bought a pass. All fields are
always present (`null` when unknown).

## `GET /api/session/<id>`

Same session object, by id:

```json
{ "ok": true, "session": { "...": "..." } }
```

404: `{"ok": false, "error": "unknown session"}`.

## `GET /api/status/<id>`

```json
{ "ok": true, "status": "pending" }
```

Cheap poll while waiting for M-Pesa. `"unknown"` for an unknown id.

## `POST /api/adopt`

Body: `{"session": "<id>"}`. Re-keys an **active** pass to the caller's current
address. Phones come back on a new DHCP address after rejoining (Android
randomises the MAC per network), and passes are enforced by address, so without
this a guest's remaining time and data would look lost.

| Result | Meaning |
| --- | --- |
| 200 `{"ok": true, "session": {…}}` | The pass now belongs to this address |
| 404 `{"ok": false, "error": "unknown session"}` | Id not found |
| 409 | Pass is expired, used up, or not active |

The session id is a bearer token: whoever knows it is treated as the guest. It
appears in the `/session/<id>` URL after payment, and the app remembers it per
device. This is what lets the app restore a pass after the phone's IP changes.

## `GET /api/wifi`

```json
{
  "ok": true,
  "ssid": "ANNAN-WiFi",
  "password": "…",
  "security": "WPA2",
  "portal_url": "http://192.168.137.1:8080",
  "updated_at": "2026-12-07 12:46:58"
}
```

The passphrase is served on purpose: it is printed on the physical sign and is
needed for the app's one-tap join. On the server it lives in `app/wifi.json`,
which is git-ignored and regenerated from the live Windows hotspot by
`recon/export-wifi.ps1`.

## `GET /api/plans`

```json
{
  "ok": true,
  "plans": [
    { "code": "quick", "name": "Quick", "price": 10, "data_mb": 250,
      "minutes": 180, "data_label": "250 MB", "valid_label": "3 h" }
  ]
}
```

## Semantics the app relies on

- `mb_used` is updated by the enforcement process every ~5 s while a session is
  active, so polling every 5 s shows live numbers.
- `seconds_left` is `0` unless `status` is `active`; the app counts down locally
  between polls and recomputes the expiry from each response.
- `percent_used` is an integer `0–100`, clamped.
- Status values: `pending`, `active`, `expired`, `revoked`, `failed`.
- Timestamps are naive local time (`Africa/Nairobi`), `YYYY-MM-DD HH:MM:SS`.
- A session can stay `active` for a few seconds after its real expiry; the app
  treats `seconds_left == 0` as ended.
- Buying a pass still uses `POST /pay` `{"plan": "quick", "phone": "0712345678"}`
  from the WebView, and the page navigates to `/session/<id>` — which is how the
  app learns the new session id.
