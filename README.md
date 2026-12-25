# Hi Bye

A small macOS menu bar companion for AnyDesk. A playful animated greeting, two buttons, and a quick way to check power before heading home.

![Day and night panels with simulated status](assets/preview.png)

**hi** stops the local AnyDesk controller. **bye** opens AnyDesk in the background. The landscape changes with the selected mode. Check the service row for actual process status. A running service does not guarantee remote connectivity.

## Install

Requires macOS 14 or newer, Apple Command Line Tools with Swift and Python 3, and AnyDesk installed in Applications with its macOS service. Use only on computers you administer and where remote access is permitted. This project does not configure credentials, screen permissions or power settings.

Run one command from a fresh checkout. The installer refuses to overwrite existing installations.

- Manual mode: `bash install.sh`
- Optional daily schedule: `bash install.sh --schedule`

The optional user LaunchAgent starts AnyDesk at 20:00 local time and checks at :00 and :30 while active. The Mac must be awake with a logged-in user. A missed start may run at the next check. **hi** pauses until the next 20:00. Use `~/.local/bin/adctl disable` for a longer pause and **bye** to resume. An explicit quit is detected on a best-effort basis from the local AnyDesk log. Closing the panel does not stop the schedule.

After **hi**, check the service row. If the service is still running, quit AnyDesk from its menu. Stopping AnyDesk may disconnect active sessions.

## Local data and removal

The controller saves its mode, schedule date and a quit-event marker under `~/Library/Application Support/AnyDeskWatch`. Power and sleep indicators come from pmset. The panel makes no network requests. AnyDesk is a separate application with its own networking and privacy settings.

Quit the panel. If scheduled, run `launchctl bootout "gui/$(id -u)/app.hibye.watch"` and remove `~/Library/LaunchAgents/app.hibye.watch.plist`. Remove the installed `~/.local/bin/adctl` symlink, the AnyDeskWatch support folder and `~/Applications/Hi Bye.app`. Quit AnyDesk separately if desired.

Run `bash preview.sh` to regenerate the illustration with simulated data. No live session or desktop screenshot is required.
