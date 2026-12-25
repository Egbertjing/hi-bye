<div align="center">

<img src="assets/hi.svg" width="76" alt="A skeptical kangaroo clocking in"> &nbsp; &nbsp; &nbsp; &nbsp; <img src="assets/bye.svg" width="80" alt="The same kangaroo clocking out">

<h1>Hi Bye</h1>

<strong>One kangaroo. Two very different feelings about work.</strong>

A tiny macOS menu bar app for the last five seconds before you head home.

[Get started](#get-started) &nbsp; · &nbsp; [The five checks](#the-five-checks) &nbsp; · &nbsp; [Make it yours](#make-it-yours)

<img src="assets/preview.png" width="680" alt="Hi Bye in cream and cocoa. Hi stops AnyDesk. Bye checks the Mac and offers a three-second lock countdown.">

<sub>macOS 14+ &nbsp; / &nbsp; SwiftUI &nbsp; / &nbsp; Requires AnyDesk &nbsp; / &nbsp; Simulated status shown</sub>

</div>

## A day with Hi Bye

**☀️  09:12 · Back to work.** Click **hi** to stop AnyDesk and bring back sound if Hi Bye muted this output. An active remote session may disconnect.

**🌙  18:03 · Bag packed?** Click **bye** to start a **three-second lock countdown** immediately. Hi Bye mutes audio, starts AnyDesk and runs the five checks in parallel with the countdown.

**🎉  Friday · Fri-yay!** Same routine, slightly more confetti.

> [!IMPORTANT]
> **The countdown never waits for the checks.** Even if AnyDesk fails to start or a check hangs, Hi Bye requests screen lock when the timer ends. Before leaving, confirm the screen locked. Press **Control + Command + Q** to lock it yourself.

## Get started

You’ll need macOS 14 or later, Apple Command Line Tools with Swift and Python 3, and [AnyDesk](https://anydesk.com/en/downloads/mac-os) in Applications with its service installed. Use Hi Bye only on Macs where you’re authorized to enable remote access.

```sh
git clone https://github.com/Egbertjing/hi-bye.git
cd hi-bye
bash install.sh
```

Look for **Hi Bye** in your menu bar. To reopen it later, launch `~/Applications/Hi Bye.app`.

Want the **8 PM schedule**? Use `bash install.sh --schedule` in place of the last line. The installer leaves existing installations untouched.

## The five checks

| Check | What gets a ✓ |
| :--- | :--- |
| AnyDesk | The local service is running and the controller is active. |
| Power | Your Mac is plugged in. |
| Network | macOS reports an available network path. |
| Audio | The current output reports that it’s muted. |
| Sleep | Automatic system sleep is disabled on AC power. |

**First time?** Test a connection from your other device. A running service and a network path can’t tell you whether you can actually connect. Hi Bye leaves credentials, permissions and power settings alone.

**Changed your mind?** Click **Cancel** to skip the lock. Audio stays muted and AnyDesk stays on. Clicking outside hides the panel without canceling the countdown.

## Make it yours

<details>
<summary><strong>🕗 What happens at 8 PM?</strong></summary>

With the optional schedule, a user LaunchAgent starts AnyDesk at 20:00 local time and checks it every half hour while active. Your Mac must be awake with a user logged in. A missed start may run on the next check.

- **hi** pauses checks until the next 20:00. **bye** resumes them.
- Run `~/.local/bin/adctl disable` for a longer pause. Quitting AnyDesk directly is detected on a best-effort basis.
- Scheduled checks never mute audio or lock the screen. Quitting the panel leaves the schedule running.

</details>

<details>
<summary><strong>🦘 Bring your own two moods</strong></summary>

Put two square images named `hi.png` and `bye.png` in `~/Library/Application Support/Hi Bye/Portraits/`. Run this command and relaunch Hi Bye.

```sh
defaults write app.hibye.menubar UsePersonalPortraits -bool true
```

Remove either image and relaunch to bring back the kangaroo. Turn on **Reduce Motion** in macOS to skip the breathing animation and confetti.

</details>

<details>
<summary><strong>🔎 Privacy and implementation notes</strong></summary>

The panel uses local network status without contacting a test server. AnyDesk handles its own connections. Hi Bye keeps a mute flag per output in local preferences and stores controller state in `~/Library/Application Support/AnyDeskWatch`.

Screen lock uses the private macOS login framework. Future system updates may affect it. If AnyDesk still shows **Running** after **hi**, quit it from its own menu.

Run `bash preview.sh` to render the README preview with simulated values and the bundled SVGs. Personal portraits stay out of the preview.

</details>

<details>
<summary><strong>Remove Hi Bye</strong></summary>

Quit the panel. If you enabled the schedule, run `launchctl bootout "gui/$(id -u)/app.hibye.watch"` and remove `~/Library/LaunchAgents/app.hibye.watch.plist`.

Remove the installed `~/.local/bin/adctl` symlink, `~/Library/Application Support/AnyDeskWatch` and `~/Applications/Hi Bye.app`. Quit AnyDesk separately if desired. Your personal portraits remain in their own folder.

</details>
