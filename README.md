<div align="center">
	<img src="docs/images/dose-logo.png"
		title="Amphetamine Dose" alt="Amphetamine Dose Icon"
        width="120"/>
	<h1>Amphetamine Dose | Alfred Workflow</h1>
	<p>
        Keep your Mac awake with <a href="https://apps.apple.com/us/app/amphetamine/id937984704?mt=12">Amphetamine</a> for a set time, while an app runs, or indefinitely.
	</p>
</div>

## Download

<a href='https://ko-fi.com/vanstrouble' target='_blank'><img height='36' align='right' style='border:0px;height:36px;' src='https://storage.ko-fi.com/cdn/kofi1.png?v=3' border='0' alt='Buy Me a Coffee at ko-fi.com' /></a>

- Available on the Alfred Gallery. [Get it here](https://alfred.app/workflows/vanstrouble/amphetamine-dose/).
- Download it directly [from GitHub here](https://github.com/vanstrouble/dose-alfred-workflow/releases/latest).

**Prefer to keep it native? _Caffeine Dose_ uses `caffeinate`, built right into macOS. [Try it here](https://github.com/vanstrouble/caffeine-dose-alfred-workflow.git).**

## Usage

### Toggle

Keeps your Mac awake indefinitely. Run it again to end the session.

<img src="docs/images/dose.png" alt="Alfred toggle Amphetamine image" width="550"/>

Keyword: `dose`

### Session commands

Start a session, check its status, or end it early.

<img src="docs/images/ams-90.png" alt="Alfred toggle Amphetamine image" width="550"/>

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

Hold `⌘` with either command to let the display sleep during the session.

## Configuration

- **Time format:** 12-hour (AM/PM) or 24-hour.
- **Allow display sleep:** let the display sleep when a session is started with the hotkey.
- **Notifications:** optionally show a notification when a session starts or ends.

## Implementation notes

This repository contains the script elements used by the Alfred workflow; the Alfred workflow configuration is distributed as part of the release.

- [action_process.zsh](src/action_process.zsh) validates and dispatches `APP:<pid>:<start time>`, `indefinite`, `deactivate`, `TIME:HH:MM`, and numeric-duration arguments.
- Amphetamine’s AppleScript interface has no app-based start command. The workflow starts an indefinite session and watches the selected process. Package the filter and action together so they share `alfred_workflow_cache`.
- Alfred preferences are read through `alfred_time_format`, `start_notification`, `end_notification`, and `display_sleep_allow`; preserve these variable names and values when changing the workflow configuration.
- [ams_filter.js](src/ams_filter.js) parses timed-session inputs such as `15`, `2h`, `1 30`, `9:30`, and `8pm`, returning Alfred JSON items and maintaining live session status with JXA.
- [toggle_filter.zsh](src/toggle_filter.zsh) reads Amphetamine's session state and emits Alfred Script Filter JSON. [toggle_hotkey.zsh](src/toggle_hotkey.zsh) emits an Alfred workflow argument for the hotkey and passes `display_sleep_allow` to the action processor.
- Amphetamine state uses `session is active` for toggle operations. JXA status codes distinguish no active session (`-3`), an indefinite session (`0`), and a timed session (a positive remaining duration).
- The Zsh scripts use `/bin/zsh --no-rcs`, while [ams_filter.js](src/ams_filter.js) uses JavaScript for Automation. Preserve the `icon.png` reference and Alfred variable/argument contracts when packaging or modifying these scripts.

## Acknowledgments

This workflow is based on the [AppleScript Documentation: Amphetamine | Toothpicks Support Portal](https://iffy.freshdesk.com/support/solutions/articles/48000078223-applescript-documentation).
