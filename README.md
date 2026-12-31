# OmaKeyCastr

On-screen keybinding, keystroke, and pointer overlay for **screen recordings, streams, tutorials, and live demos** on **Omarchy 4.5 / 4.6+** — with **Hyprland Bindings** text or **Symbols**, three visualizers (**Default**, **Svelte**, **Minimal**), mouse/touch ripples, and **best-effort privacy guards** (shortcuts-only default, private unlinked FIFO, lock & `0 ms` unknown-focus pause, `sudo`/password-manager auto-pause, and browser `Command Only`).

[![Version](https://img.shields.io/badge/version-1.4.0-blue?style=flat)](https://github.com/quitefoundry/omakeycastr)
[![GitHub stars](https://img.shields.io/github/stars/quitefoundry/omakeycastr?style=flat&logo=github&label=stars)](https://github.com/quitefoundry/omakeycastr/stargazers)
[![GitHub forks](https://img.shields.io/github/forks/quitefoundry/omakeycastr?style=flat&logo=github&label=forks)](https://github.com/quitefoundry/omakeycastr/network/members)
[![Views](https://hits.sh/github.com/quitefoundry/omakeycastr.svg?label=views)](https://hits.sh/github.com/quitefoundry/omakeycastr/)
[![Installs (clones)](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/quitefoundry/omakeycastr/badges/clones.json)](https://github.com/quitefoundry/omakeycastr)
[![License: MIT](https://img.shields.io/badge/license-MIT-green?style=flat)](LICENSE)

> **Zero `sudo` for shortcuts.** `Command Only` works immediately via standard install (`omarchy plugin add ... --enable`) with no `input` group changes or Hyprland config edits.
>
> **About the badges:** `stars` and `forks` update live from GitHub. `installs (clones)` tracks cumulative `git clone` events (including `omarchy plugin add`) on a separate `badges` branch via [.github/workflows/clone-counter.yml](.github/workflows/clone-counter.yml) so `main` stays pinned to verified releases (requires a read-only `TRAFFIC_TOKEN` secret with `Administration: Read`). GitHub does not expose Copy-button clicks to README badges.

![OmaKeyCastr preview](preview.png)

---

## Step-by-Step Setup

### 1. Install and enable (zero setup for shortcuts)
Installs OmaKeyCastr, asks where to place the `⌘` icon on your bar (defaults to `right`), and starts casting immediately in **Hyprland Bindings** (`Command Only`, no `sudo` or group changes required):

```bash
omarchy plugin add https://github.com/quitefoundry/omakeycastr --enable
```

If you want to move the bar icon later:

```bash
omarchy bar put io.github.quitefoundry.omakeycastr --section right
```

### 2. Use it
- **Left-click `⌘`** on the bar to open **Display / General** settings.
- **Right-click `⌘`** anytime to pause or resume capture.
- **Middle-click `⌘`** (or click **Test Bezel**) to preview a bezel.

### 3. Enable `All Keys` typing & mouse clicks (Optional)
Shortcuts already work out of the box. Only run this if you also want full typing or mouse/touch ripples (review the helper file first if you like):

```bash
sudo install -D -o root -g root -m 0755 \
  ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-evdev-helper.py \
  /usr/lib/omakeycastr/keycastr-evdev-helper.py \
  && omarchy-shell io.github.quitefoundry.omakeycastr setupAllKeys
```

This opens the popup and highlights **All Keys** (or **Recheck** if already on) — click it and enter your password once to finish setup.

*After a restart, logout, or screen lock:* shortcuts keep working automatically, while `All Keys` / mouse capture drops back to shortcuts-only until you click **Recheck**, click **All Keys** / a mouse mode, or toggle capture **OFF → ON** to re-approve it for the new session. (No need to re-run the `sudo install` command.)

*Other options:* you can also copy this exact command using **Copy Command** in the popup. If the popup didn't open (or you cancelled), click **Recheck**, click **All Keys** / a mouse mode, or toggle capture **OFF → ON** anytime.

### 4. Optional: bind a global toggle shortcut
Click **Copy IPC** inside the **General** tab, or add this line to `~/.config/hypr/bindings.conf` (or `bindings.lua`):

```bash
bindd = SUPER ALT, K, Toggle OmaKeyCastr, exec, omarchy-shell io.github.quitefoundry.omakeycastr toggle
```

Supported IPC actions: `toggle`, `start`, `stop`, `open`, `openTab general`, `setupAllKeys`, `close`, `clear`, `test`.

### 5. Update
Pull the latest commit from GitHub with a diff preview and confirmation prompt:

```bash
omarchy plugin update io.github.quitefoundry.omakeycastr
```

Skip the diff/confirmation prompt and update immediately:

```bash
omarchy plugin update io.github.quitefoundry.omakeycastr --yes
```

After updating, run `omarchy-restart-shell` once so the shell loads the new QML files instead of a cached copy.

### 6. Remove
Uninstall the plugin and remove it from `omarchy-shell`:

```bash
omarchy plugin remove io.github.quitefoundry.omakeycastr
```

If you installed the optional helper in step 3, remove it too:

```bash
sudo rm -rf /usr/lib/omakeycastr
```

To clear saved settings, delete `~/.local/state/omarchy/omakeycastr.json`.

---

## Display Modes, Visualizers & Key Styles

Every visualizer supports both **Key Styles** in the **Display** tab:

| Key Style | Example |
| --- | --- |
| **Hyprland Bindings** *(default)* | `Super + K`, `Super + Enter`, `Ctrl + C` |
| **Symbols (⌃ ⌥ ⇧ ⌘)** | `⌘K`, `⌘↩`, `⌃C`, `⌘␣` |

| Display Mode | What It Shows |
| --- | --- |
| **Command Only** *(default)* | `Super`/`Ctrl`/`Alt` chords, `Esc`, `F1–F24`, `PrtSc`, and laptop media/hotkey actions |
| **Modified** | Shortcuts **plus** solo modifier taps and nav/editing keys (`Enter`, `Tab`, `Backspace`, arrows, `Home`/`End`) |
| **All Keys** *(opt-in)* | Full typing + shortcuts + special keys, with **Apply Modifiers** (`A` vs `⇧a`) |

- **Default:** Rising translucent stacked bezels with typing buffer, **Line Break Delay**, **Linger Time**, **Fade Duration**, **Max Rows**, and repeat badges (`×4`).
- **Svelte:** Single compact bezel (shortcuts only by default; optional 10-char typing tail) with a live 4-quarter modifier bar (`Shift | Ctrl | Alt | Super` or `⇧ | ⌃ | ⌥ | ⌘`).
- **Minimal:** Single-keycap HUD (`48–160 px` bezel, `20–136 px` font, border radius, `Left`/`Right` anchor) for **Modifiers**, **Special & Nav**, and optional **All Keys**.
- **Mouse & Touch:** `None` *(default)*, `With Mouse Pointer` (cursor ripples), `With Visualizer`, or `Pointer & Visualizer` (clicks, 1/2/3-finger touchpad taps, touchscreen taps).

---

## Dependencies

- `python3` (standard library only)
- `libxkbcommon` and `hyprctl` (standard on Omarchy)
- `polkit` (`pkexec`) and `libevdev` — optional, only for mouse/touch/`All Keys` without direct `/dev/input/event*` access
- `wl-copy` (`wl-clipboard`) — optional, for the popup **Copy Command** and **Copy IPC** buttons

---

## Security & Privacy

- **Zero shared `socket2` IPC:** Shortcuts-only capture uses Hyprland's Lua key bus over a per-session unlinked `0600` FIFO inside a `0700` `$XDG_RUNTIME_DIR` directory (128-bit handshake, `F_GETPIPE_SZ >= 16384`, credit-bounded to **128 events / 3,072 bytes** so it cannot block the compositor). `hl.dsp.event` is never called.
- **Fail-closed & generation-fenced:** Verifies `libxkbcommon` safety tables across attached keyboards (global `input:kb_file` or unknown mappings fail closed), tracks text-altering modifiers (`AltGr`/`lv3`/`lv5`/`compose`/`dead_*`), enforces `(owner, gen)` lease fencing with fresh `check_policy` acks, revokes on reader exit or missed heartbeat, and runs an 8s `hl.timer` watchdog.
- **Safe optional elevation:** Never runs plugin-writable files as root. Verifies every path component of `/usr/lib/omakeycastr/keycastr-evdev-helper.py`, `/usr/bin/python3`, and `/usr/bin/pkexec` is root-owned and non-writable (no symlinks). No `usermod -aG input`, no `sudoers`, no `/tmp` PID files, and no pipe-to-shell scripts.
- **Best-effort privacy guards:** Defaults to shortcuts only, pauses on lock or unknown focus (0 ms pause; 350 ms grace only for clearing already-visible bezels during window-spawn focus handoffs), auto-pauses on known auth/password managers, Incognito/login titles, and local terminal `ECHO=0` prompts (`sudo`, `ssh`, `gpg`, etc.), and keeps browsers in `Command Only`. Detection is **best effort** — pause manually before entering secrets or remote `sudo` passwords inside `ssh`.
- **No keylogging & `PluginBarApi` isolation:** Events live only in memory while displayed (`Text.PlainText` + `sanitizeText`); zero network sockets; runs inside `omarchy-shell` with no second Quickshell instance.

---

## Verification

Run the model tests, reader probe, and Omarchy manifest validator locally:

```bash
node ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/tests/test_model.mjs
```

```bash
python3 -B ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-reader.py --check
```

```bash
omarchy plugin validate ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr
```

## License

[MIT](LICENSE)
