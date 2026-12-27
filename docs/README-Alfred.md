# Amphetamine Dose

Keep your Mac awake with [Amphetamine](https://apps.apple.com/us/app/amphetamine/id937984704?mt=12) for a set time, while an app runs, or indefinitely.

> Amphetamine must be installed and running.

## Usage

### Toggle

Keeps your Mac awake indefinitely. Run it again to end the session.

![Toggle command](images/dose.png)

Keyword: `dose`

### Session commands

Start a session, check its status, or end it early.

![Timed session command](images/ams-90.png)

Keyword: `ams`

| Command | Result |
|---|---|
| `ams 15` | 15 minutes |
| `ams 2h` | 2 hours |
| `ams 1 30` | 1 hour and 30 minutes |
| `ams 9:30` | Until the next 9:30 |
| `ams 8am` | Until 8:00 AM |
| `ams 11:40pm` | Until 11:40 PM |
| `ams app` | Choose a running app |
| `ams app safari` | Search running apps and processes by name |
| `ams i` | Indefinitely |
| `ams s` | Show session status |
| `ams d` | End the current session |

Both 12-hour and 24-hour formats are supported.

With `ams app`, select a result to stay awake until that process exits. Closing a window may leave the app running. Use `ams d` to stop early.

Use Alfred to switch sessions. If you replace the session directly in Amphetamine with another indefinite session, the workflow can’t tell them apart and may end the new one when the selected process exits.

Hold <kbd>⌘</kbd> with either command to let the display sleep during the session.

## Configuration

- **Time format:** 12-hour (AM/PM) or 24-hour.
- **Allow display sleep:** let the display sleep when a session is started with the hotkey.
- **Notifications:** optionally show a notification when a session starts or ends.

---

Created by **Pedro Vázquez** (vanstrouble) • [Buy me a coffee](https://ko-fi.com/vanstrouble)
