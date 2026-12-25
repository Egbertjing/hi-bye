# Hi Bye

**One kangaroo. Two very different feelings about work.**

Hi Bye lives in your Mac’s menu bar. It starts or stops AnyDesk and shows two things worth checking before you head out — whether your Mac is plugged in and whether it stays awake on AC power.

![Hi shows a deadpan kangaroo. Bye shows the same kangaroo sticking out its tongue and flashing two peace signs. Status values are simulated.](assets/preview.png)

| Mode | What happens | With the optional schedule |
| --- | --- | --- |
| **hi** · Back to work. | Requests that AnyDesk stop | Pauses checks until the next 20:00 |
| **bye** · Free at last! | Starts AnyDesk and requests screen lock after 3 seconds | Resumes checks every half hour |

Click **bye** on Friday for a burst of confetti. **Cancel** during the countdown skips the lock and leaves AnyDesk running. Closing the panel does not cancel the countdown. Scheduled checks and command-line starts never lock the screen.

The lock request runs independently of AnyDesk startup. It uses the private macOS login framework, which may change in future releases. Check that your Mac locks before walking away. If needed, press Control–Command–Q.

The kangaroo changes pose only when the mode changes. Between shifts it just breathes. Turn on **Reduce Motion** in macOS to keep it still.

**Before leaving**, check the service row and try connecting from your other device. A running process alone cannot confirm remote access.

## Install

Requires macOS 14 or newer, Apple Command Line Tools with Swift and Python 3, and AnyDesk installed in Applications with its macOS service. Use only on computers you administer and where remote access is permitted. This project does not configure credentials, screen permissions or power settings.

Clone the repository and choose one installation mode. The installer leaves existing installations untouched.

```sh
git clone https://github.com/Egbertjing/hi-bye.git
cd hi-bye
```

- Manual mode: `bash install.sh`
- Optional daily schedule: `bash install.sh --schedule`

## How the schedule works

The optional user LaunchAgent starts AnyDesk at 20:00 local time and checks at :00 and :30 while active. The Mac must be awake with a logged-in user. A missed start may run at the next check. **hi** pauses until the next 20:00. Use `~/.local/bin/adctl disable` for a longer pause and **bye** to resume. An explicit quit is detected on a best-effort basis from the local AnyDesk log. Closing the panel does not stop the schedule.

After **hi**, check the service row. If the service is still running, quit AnyDesk from its menu. Stopping AnyDesk may disconnect active sessions.

## Local data and removal

The controller saves its mode, schedule date and a quit-event marker under `~/Library/Application Support/AnyDeskWatch`. Power and sleep indicators come from pmset. The panel makes no network requests. AnyDesk is a separate application with its own networking and privacy settings.

Quit the panel. If scheduled, run `launchctl bootout "gui/$(id -u)/app.hibye.watch"` and remove `~/Library/LaunchAgents/app.hibye.watch.plist`. Remove the installed `~/.local/bin/adctl` symlink, the AnyDeskWatch support folder and `~/Applications/Hi Bye.app`. Quit AnyDesk separately if desired.

## Preview

Run `bash preview.sh` to regenerate the illustration with simulated data. No live session or desktop screenshot is required.

## Personal portraits

Place both `hi.png` and `bye.png` in `~/Library/Application Support/Hi Bye/Portraits/`, enable the UsePersonalPortraits preference with `defaults write app.hibye.menubar UsePersonalPortraits -bool true`, then relaunch Hi Bye. Square images work best. The panel fades between them when the mode changes. Remove either file and relaunch to restore the built-in artwork. The preview script always uses the built-in artwork to keep your images private.
