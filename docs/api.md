# Lighting controller API

The phone and ESP32 communicate over local Wi-Fi using HTTP and JSON. The default
controller address is `http://192.168.4.1`, configurable in `lib/lamp_api.dart`.

## Read status

`GET /status` returns HTTP 200 with a JSON object.

```json
{
  "living": {"mode": "auto", "light_on": false},
  "bedroom": {"mode": "off", "light_on": false},
  "sensors": {"motion": false, "dark": true}
}
```

Living mode is `on`, `off`, or `auto`. Bedroom mode is `on` or `off`.
`light_on` is the actual output state, including in automatic mode. Both sensor
values are booleans. The app displays the mode as text and uses `light_on` for
the bulb icon. Missing or invalid required fields produce a status error.

## Set a zone

Send `Content-Type: application/json`.

| Endpoint | Body | Response |
| --- | --- | --- |
| `POST /zone/living` | `{"mode":"on"}`, `{"mode":"off"}`, or `{"mode":"auto"}` | 200 |
| `POST /zone/bedroom` | `{"mode":"on"}` or `{"mode":"off"}` | 200 |
| `POST /zone/bedroom` | `{"mode":"auto"}` | 400 |

After a successful command the app reads `/status` again. It also polls every
three seconds while foregrounded, skipping overlapping requests. Polling stops
when the app leaves the foreground.

## Presentation slide 11 replacement

**Communication: HTTP REST and JSON**

| Method and endpoint | Purpose |
| --- | --- |
| GET /status | Read both zones’ modes and light outputs, plus motion and darkness |
| POST /zone/living | Set living mode to on, off, or auto |
| POST /zone/bedroom | Set bedroom mode to on or off |

Example request body `{"mode":"auto"}` (living only).

The phone and ESP32 share a local Wi-Fi network. The app refreshes status after
commands and every three seconds while foregrounded.
