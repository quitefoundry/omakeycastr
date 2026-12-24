# OmaKeyCastr (`io.github.quitefoundry.omakeycastr`)

A native keystroke, shortcut, and pointer visualizer built inside `omarchy-shell` for **Omarchy 4.5 / 4.6+** on Wayland (Hyprland).

---

## Quick Start (From the Beginning)

### 1. Install & enable the plugin
From Git (Omarchy Marketplace):

```bash
omarchy plugin add https://github.com/quitefoundry/omakeycastr --enable
```

Or if developing locally inside `~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr`:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr
omarchy-shell shell rescanPlugins
```

### 2. Grant one-time `input` group permission
Wayland compositors isolate global keyboard/mouse monitoring for security. Reading `/dev/input/event*` unprivileged requires standard Linux `input` group membership:

```bash
sudo usermod -aG input "$USER"
```

> **Important:** Log out and back in (or reboot) once so your active `omarchy-shell` session inherits the `input` group. If permission has not taken effect yet, opening the OmaKeyCastr bar popup automatically detects whether you need `usermod` or a re-login and gives a **Copy command** + **Recheck** button.

### 3. Add OmaKeyCastr to your bar
Place the `󰘳` toggle widget in your bar (supports horizontal top/bottom and vertical left/right bars):

```bash
omarchy bar put io.github.quitefoundry.omakeycastr --section right
```

### 4. Configure and start casting
- **Left-click `󰘳`** on the bar to open the **Display / General** settings popup.
- Turn on the top-right capture toggle (or **Right-click `󰘳`** on the bar anytime) to start live capture.
- **Middle-click `󰘳`** (or click **Test Bezel** in the popup) to preview bezels without enabling live capture.
- Switch between **Default**, **Svelte**, and **Minimal** visualizers, adjust **Display Mouse Events**, pick **Command Only / Modified / All Keys**, tune sliders/colors in **Display**, and choose **Screen Placement** or **Modifier Labels** in **General**.

### 5. Optional global Hyprland shortcut
Click **Copy IPC** inside the **General** tab, or bind any key in `~/.config/hypr/bindings.conf`:

```bash
bindd = SUPER ALT, K, Toggle OmaKeyCastr, exec, omarchy-shell io.github.quitefoundry.omakeycastr toggle
```

Supported IPC actions:
- `omarchy-shell io.github.quitefoundry.omakeycastr toggle` / `start` / `stop`
- `omarchy-shell io.github.quitefoundry.omakeycastr open` / `openTab general` / `close`
- `omarchy-shell io.github.quitefoundry.omakeycastr clear` / `test`

---

## Features

### 1. Three Visualizers
- **Default:** Vertically stacking rising translucent bezels (`BottomToTop` / `TopToBottom` depending on corner), with typing word buffering via configurable **Line Break Delay**, **Linger Time**, smooth linear **Fade Duration**, **Max Visible Rows**, and repeat badges (`⌫ ×4`).
- **Svelte:** Single compact bezel with large bold keystroke display (10-character sliding tail for typed letters/numbers when **Display all keystrokes** is ON, or shortcuts only when toggled OFF) and a live-lit 4-quarter **`⇧ | ⌃ | ⌥ | ⌘`** modifier footer.
- **Minimal:** Large floating single-keycap HUD (defaults to `80 px` bezel / `58 px` font; configurable `48–160 px` bezel, `20–136 px` font, custom border radius, and `Left`/`Right` anchor) showing 1 active keycap/mouse glyph + held modifier keycaps at a time, plus per-category toggles (**Modifiers**, **Special & Nav**, **All Keys**).

### 2. Mouse, Touchpad & Touchscreen Events
Four modes under **Display Mouse Events**:
- **None:** Suppress pointer and click display.
- **With Mouse Pointer:** Translucent expanding ripple at exact Hyprland cursor coordinates (theme accent for left click/touch, urgent color for right click).
- **With Visualizer:** Show clicks/taps inside the active visualizer (`󰍽 Click`, `󰍽 Right`, `󰍽 Middle`, `󰟸 Tap`, including modifier chords like `⌘ 󰍽 Click`).
- **Pointer & Visualizer:** Both cursor ripples and visualizer pills/slots.

Captures physical mouse buttons (`left`, `right`, `middle`, `back`, `forward`), clickpads, 1/2/3-finger touchpad tap-to-click (`left`, `right`, `middle`), and touchscreen taps (`touch`).

### 3. Display Modes, Color Rule & Labels
- **Command Only:** Modifier shortcuts (`Super`/`Ctrl`/`Alt` chords), `Esc`, `F1–F24`, `PrtSc`, and laptop media/hotkey actions.
- **Modified:** Any modifier combo (including solo modifier taps `Ctrl`, `Alt`, `Shift`, `Super` in Default mode) plus special/navigation keys.
- **All Keys:** Full typing stream + commands, with **Apply Modifiers** toggle (`A` vs `⇧a` when holding Shift).
- **Modifier Labels:** Switch between modifier symbols (**`⌃ ⌥ ⇧ ⌘`**) and text labels (**`Alt + Ctrl + Super`**).
- **Theme + Auto Coloring Rule:** Single keys render in the primary foreground color while multi-key modifier chords highlight cleanly in the active Omarchy theme accent (or choose **Bezel Color**: `Theme`, `Dark`, `Black`, `Cyan`, `Accent` + **Text Color**: `Auto`, `White`, `Accent`, `Dark`).
- **5 Screen Placements:** `Bottom Left`, `Bottom Center`, `Bottom Right`, `Top Left`, `Top Right` (bar-clearance aware).

---

## Multi-Laptop & Hardware Compatibility

- **Universal Linux evdev + XKB:** Reads `/dev/input/event*` via `libevdev` and resolves symbols through `libxkbcommon` using Hyprland's active `input:kb_layout`, `input:kb_variant`, and `input:kb_options`, with 5-second hotplug probing for USB/Bluetooth keyboards and keypads.
- **Laptop OEM WMI / HID Hotkeys:** Automatically detects keyboard and OEM hotkey sub-devices (HP WMI, Dell WMI, ThinkPad ACPI, ASUS WMI, Acer WMI, Intel HID, Video Bus, Apple HID) covering `Bright+`/`Bright-`, `Kbd+`/`Kbd-`/`KbdLight`, `Vol+`/`Vol-`/`Mute`/`MicMute`, `Play`/`Next`/`Prev`, `Display`, `Camera`, `Touchpad`, `Airplane` (`KEY_RFKILL`), `WiFi`, `BT`, and `FnLock`, with cross-device deduplication so WMI + AT controllers do not double-fire.
- **Why OEM `F1`/`F4` or `Fn` keys behave differently across laptops:**
  - Most laptops handle standalone `Fn` inside Embedded Controller firmware (`Fn` itself only emits if firmware exposes `KEY_FN`, while resulting `Fn+F1..F12` or media keys always appear).
  - On some laptops (e.g., HP laptops in Action Keys mode), `F1` (Help) and `F4` (Monitor Project) are sent by keyboard firmware as **`Super + F1`** (`⌘F1`) and **`Super + P`** (`⌘P`) rather than plain keysyms. Because they carry a real `Super` modifier chord, OmaKeyCastr highlights them in the theme accent color just like any other shortcut, whereas single hardware keys (`Bright-`, `Bright+`, `Mute`, `Vol-`, `Vol+`, `Airplane`, or plain `F1–F24` pressed with `Fn`/FnLock) stay primary foreground white.

---

## Keystroke Security, Privacy & Omarchy Compliance

1. **Read-Only, Unprivileged Capture:** `keycastr-reader.py` opens `/dev/input/event*` with `os.O_RDONLY | os.O_NONBLOCK` as your regular user inside the Linux `input` group — no `root` helper, no setuid binary, no `sudoers` rules, no `/tmp` PID files, and no remote pipe-to-shell scripts.
2. **Ephemeral In-Memory Processing (Zero Keylogging):** Keystrokes and click events remain solely in volatile QML memory during their display lifetime (`lingerMs + fadeMs`) and are cleared immediately on expiration, toggle-off, lock, or sensitive-window focus. Only UI preferences (`~/.local/state/omarchy/omakeycastr.json`) touch disk; zero network sockets or HTTP endpoints exist.
3. **Privacy Auto-Pause, Terminal `sudo` Guard & Browser Guard:**
   - **Window & Terminal Auth Auto-Pause (`autoPauseSensitive` — ON by default):** Automatically pauses casting and clears visible bezels whenever:
     - `bar.sessionLocked` is active,
     - a dedicated auth/password manager window (`polkit`, `pinentry`, `1password`, `bitwarden`, `keepass`, `gnome-keyring`, `kwallet`, `ssh-askpass`, etc.) is focused,
     - a browser **Incognito / Private Browsing** window or labeled login page (`Sign in`, `Log in`, `Login`, `Password`, `2FA`, `Passkey`, `OTP`, `Create account`) is open, **or**
     - a focused terminal (`foot`, `kitty`, `alacritty`, `ghostty`, `wezterm`, `tmux`, IDE terminal, etc.) has a foreground `sudo`, `su`, `doas`, `passwd`, `pkexec`, `ssh`, `ssh-add`, `gpg`, `cryptsetup`, or `kinit` password/passphrase prompt active with TTY `ECHO` disabled — so `sudo` passwords are hidden from the very first character and capture automatically resumes once authentication completes.
   - **Shortcuts Only in Browsers (`browserCommandOnly` — ON by default in `General` tab):** Keeps web browsers (`Google Chrome`, `Chromium`, `Chrome`/`Chromium` PWAs, `Brave`, `Firefox`, `LibreWolf`, `Zen`, `Vivaldi`, `Edge`, `Opera`, etc.) in `Command Only` mode even when `All Keys` is active, so typed emails, usernames, passwords, URLs, search queries, and DMs on **any website regardless of page title** never show on screen, while shortcuts (`⌘T`, `⌃L`, `Esc`) and pointer clicks still work cleanly (toggle OFF in **General** anytime if you want typed letters shown in browsers).
   - **Note on remote `sudo` inside `ssh`:** Local `ssh` login passphrases auto-pause via `ECHO=0, ICANON=1`; once connected to a remote host, remote `sudo` runs on the remote PTY, so press your toggle hotkey (`omarchy-shell io.github.quitefoundry.omakeycastr toggle` or right-click `󰘳`) before typing remote `sudo` passwords.
4. **Safe Text Rendering & Zero Idle Cost:** Every UI label uses `textFormat: Text.PlainText` paired with `Model.sanitizeText` control-char stripping. When casting is OFF and bezels have cleared, the `Loader` unloads `CastOverlay`, `keycastr-reader.py` exits cleanly, and no background timers run.
5. **Omarchy 4.5 / 4.6+ Facade Isolation:** Uses `PluginBarApi` (`qs.Ui.BarWidget`, `BarIconButton`, `PopupCard`, `qs.Commons as Commons`, `Style.*`, `Commons.Color.*`) inside `omarchy-shell` with no second Quickshell instance, no host-shell internal tampering, no other plugins' services, and no authentication service dependencies.

---

## Dependencies

Uses packages already standard on Omarchy:
- `python3` (standard library only; no external `pip` packages)
- `libevdev` (`libevdev.so.2`) and `libxkbcommon` (`libxkbcommon.so.0`)
- `hyprctl` + Hyprland UNIX socket (active XKB config and cursor position for click ripples)
- `wl-copy` (`wl-clipboard`, optional for popup copy buttons)

---

## Verification

```bash
node ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/tests/test_model.mjs
python3 -B ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-reader.py --check
omarchy plugin validate ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr
```

---

## Updating

When installed from Git via `omarchy plugin add`:

```bash
omarchy plugin update io.github.quitefoundry.omakeycastr
```

---

## Removal

```bash
omarchy plugin remove io.github.quitefoundry.omakeycastr
```

This disables the widget in `omarchy-shell` and removes its plugin directory. To also clear saved preferences, delete `~/.local/state/omarchy/omakeycastr.json`. If installed manually without Git, delete `~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr` and `~/.local/state/omarchy/omakeycastr.json`, then run `omarchy-shell shell rescanPlugins`.

---

## License

[MIT](LICENSE)
