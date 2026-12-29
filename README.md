# OmaKeyCastr

On-screen **Super, Ctrl, and Alt** keybinding and shortcut overlay for **screen recordings and streams** on **Omarchy 4.5 / 4.6+** — with **Hyprland Bindings** text or **Symbols** styles, **Default** rising bezels, **Svelte** live-modifier bar, **Minimal** keycap HUD, and pointer/touch ripples.

[![Version](https://img.shields.io/badge/version-1.4.0-blue)](https://github.com/quitefoundry/omakeycastr)
[![GitHub stars](https://img.shields.io/github/stars/quitefoundry/omakeycastr?style=flat)](https://github.com/quitefoundry/omakeycastr/stargazers)
[![Visitors](https://hits.sh/github.com/quitefoundry/omakeycastr.svg?label=views)](https://hits.sh/github.com/quitefoundry/omakeycastr/)
[![Installs (clones)](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/quitefoundry/omakeycastr/main/.github/badges/clones.json)](https://github.com/quitefoundry/omakeycastr)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

## Quick Install

```bash
omarchy plugin add https://github.com/quitefoundry/omakeycastr --enable
```

Starts casting **immediately** in **Hyprland Bindings** (`Command Only`, zero `sudo`, zero `pkexec`, zero group changes). `--enable` asks which bar section to place `󰘳` in (defaults to `right`).

To move the icon later:

```bash
omarchy bar put io.github.quitefoundry.omakeycastr --section right
```

> **Note on the `installs (clones)` counter:** GitHub does not expose clicks on its code-block **Copy** button to README badges. The `installs (clones)` badge instead tracks cumulative `git clone` counts (including `omarchy plugin add`) via [.github/workflows/clone-counter.yml](.github/workflows/clone-counter.yml) once a `TRAFFIC_TOKEN` repository secret (`Administration: Read`) is configured.

![OmaKeyCastr preview](preview.png)

---

## Display Modes & Key Styles

Click **`󰘳`** on the bar to open the **Display / General** popup (right-click toggles capture on/off; middle-click previews a bezel).

Every visualizer (`Default`, `Svelte`, `Minimal`) supports two **Key Styles** directly in the **Display** tab:

| Key Style | Example Output | Best For |
| --- | --- | --- |
| **Hyprland Bindings** *(default)* | `Super + K`, `Super + Enter`, `Ctrl + C` | Screen recordings, tutorials & streams |
| **Symbols (⌃ ⌥ ⇧ ⌘)** | `⌘K`, `⌘↩`, `⌃C`, `⌘󱁐` | Compact icon-based bezels |

| Display Mode | What It Shows | Zero-Setup Bus | Full Private Pipe |
| --- | --- | --- | --- |
| **Command Only** *(default)* | `Super`/`Ctrl`/`Alt` chords, `Esc`, `F1–F24`, `PrtSc`, and laptop media/hotkey actions | Yes | Yes |
| **Modified** | Shortcuts **plus** solo modifier taps (`Shift`, `Ctrl`, `Alt`, `Super`) and nav/editing keys (`Enter`, `Tab`, `Backspace`, arrows, `Home`/`End`) | Chords + special | Full |
| **All Keys** *(opt-in)* | Full typed characters + shortcuts + special keys, with **Apply Modifiers** toggle (`A` vs `⇧a`) | Shortcuts only | Yes |

### Three Visualizers
- **Default:** Vertically stacking rising translucent bezels (`BottomToTop` / `TopToBottom`), typing word buffer with **Line Break Delay**, **Linger Time**, smooth linear **Fade Duration**, **Max Visible Rows**, and repeat badges (`⌫ ×4`).
- **Svelte:** Single compact bezel with large bold keystroke display (shortcuts only by default; opt in via **Display all keystrokes** for a 10-character sliding tail) and a live-lit 4-quarter modifier footer (`Shift | Ctrl | Alt | Super` or `⇧ | ⌃ | ⌥ | ⌘`).
- **Minimal:** Floating single-keycap HUD (`48–160 px` bezel, `20–136 px` font, custom border radius, `Left`/`Right` anchor) showing the active keycap/mouse glyph + held modifiers (defaults to **Modifiers** and **Special & Nav** only; **All Keys** is opt-in).

### Mouse, Touchpad & Touchscreen Events
- **None** *(default)* — keyboard only (zero setup).
- **With Mouse Pointer** — translucent expanding ripple at exact Hyprland cursor coordinates (accent for left click/touch, urgent color for right click).
- **With Visualizer** — clicks/taps inside the active bezel (`Click`, `Right`, `Middle`, `Tap`, including chords like `Super + Click`).
- **Pointer & Visualizer** — both cursor ripples and visualizer pills/slots.

---

## Optional: Full Typing (`All Keys`) & Mouse/Touch Capture

Because bare typing is **never** sent over the Hyprland Lua shortcut bus — and Hyprland's Lua bus exposes keyboard events only — **Display Mouse Events** defaults to **`None`** and all visualizers default to **shortcuts only**.

To enable **`All Keys`** typing or **mouse/touchpad/touchscreen** capture over a **private anonymous pipe** on systems without direct `/dev/input/event*` read access, install the standalone, stdlib-only helper (`keycastr-evdev-helper.py`) in a **root-owned, user-immutable** location:

```bash
# Review the standalone helper first, then install as root:root (mode 0755):
sudo install -D -o root -g root -m 0755 \
  ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-evdev-helper.py \
  /usr/lib/omakeycastr/keycastr-evdev-helper.py
```

Then click **Recheck** inside the plugin popup — OmaKeyCastr verifies ownership and activates the private session-scoped helper (one-time `pkexec` prompt when casting).

- Verifies **every** path component of `/usr/lib/omakeycastr/keycastr-evdev-helper.py`, `/usr/bin/python3`, and `/usr/bin/pkexec` is owned by `uid 0` and not group/world-writable (regular file, no symlinks). Plugin-directory code is **never** elevated.
- Isolated Python (`/usr/bin/python3 -I -B`), stdlib only — no network, no subprocesses, no disk writes, no environment reads.
- Opens devices strictly read-only (`O_RDONLY | O_NONBLOCK | O_CLOEXEC`) and closes every fd immediately on pause, lock, toggle-off, or shell exit.
- If your session already has direct read access to `/dev/input/event*`, the unprivileged reader uses it directly without invoking `pkexec`.

> **Note:** Opening the popup or running `--check` never invokes `pkexec`.

---

## Optional Global Hyprland Shortcut

Click **Copy IPC** in the **General** tab, or bind any key in `~/.config/hypr/bindings.conf` (or `bindings.lua`):

```bash
bindd = SUPER ALT, K, Toggle OmaKeyCastr, exec, omarchy-shell io.github.quitefoundry.omakeycastr toggle
```

Supported IPC actions: `toggle`, `start`, `stop`, `open`, `openTab general`, `close`, `clear`, `test`.

---

## Multi-Laptop & Hardware Compatibility

- **Zero-setup Hyprland Lua bus + XKB:** Receives keycodes from Hyprland's Lua `input.keyboard.key` signal and resolves symbols via `libxkbcommon` using active layout, variant, and options.
- **Optional Linux evdev backend:** Supports USB/Bluetooth keyboards and hotplugging (5-second probe interval) plus OEM hotkey sub-devices (HP/Dell/ASUS/Acer WMI, ThinkPad ACPI, Intel HID, Video Bus, Apple HID) covering `Bright+`/`Bright-`, `Kbd+`/`Kbd-`/`KbdLight`, `Vol+`/`Vol-`/`Mute`/`MicMute`, `Play`/`Next`/`Prev`, `Display`, `Camera`, `Touchpad`, `Airplane`, `WiFi`, `BT`, and `FnLock` with cross-device deduplication.
- **Why OEM `F1`/`F4` or `Fn` vary across laptops:** Standalone `Fn` is usually handled in EC firmware, while resulting media/brightness keys always appear. On some laptops (e.g., HP Action Keys mode), firmware sends `Super + F1` or `Super + P`, so they highlight in accent color as real chords while single hardware keys stay primary foreground white.

---

## Security, Privacy & Omarchy Compliance

1. **Private Unlinked FIFO Transport (Bounded Credit Flow Control) + Effective-XKB Defense-in-Depth + Generation-Fenced Lease:** Shortcuts-only casting runs unprivileged via Hyprland's Lua key event bus (`hl.on("input.keyboard.key", ...)`) and **never broadcasts keycodes to Hyprland's shared `socket2` IPC stream** (`hl.dsp.event` is never called). Events travel over a per-session `0600` FIFO inside a `0700` dir under `$XDG_RUNTIME_DIR` (verified UID-owned and `F_GETPIPE_SZ >= 16384`), authenticated with a 128-bit handshake token and unlinked immediately upon handshake so no path remains on disk. Lua opens the FIFO `"r+"` unbuffered (`setvbuf("no")`) with a strict cap of **128 unacked events / 3,072 bytes** (below `PIPE_BUF` 4,096 B); `keycastr-reader.py` returns credits via generation-fenced `OMAKEYCASTR_ACK` calls on Hyprland's UNIX socket only after draining bytes from the pipe, and hitting the cap drops the event, closes the FIFO, and removes the listener immediately so the desktop can never stall. Effective `libxkbcommon` safety tables across every attached keyboard in `hyprctl devices -j` (global `input:kb_file`, failed option/device queries, missing `layout`, unknown/mismatched `active_keymap`, out-of-range `active_layout_index`, or uncompilable mappings fail closed), `blocked_hold` tracking for `Right Alt`/`AltGr`/`lv3`/`lv5`/`compose`/`dead_*`/group-switch/hybrid modifiers, `(OMAKEYCASTR_OWNER, OMAKEYCASTR_GEN)` fencing, `OMAKEYCASTR_REVOKED` tombstones, fresh nonce-matched `socket2_policy_ack` renewals, revoke-on-reader-exit, and an 8-second `hl.timer` watchdog all protect capture lifetime. Because Hyprland v0.57.2 omits per-device `kb_file` paths from IPC, the private unlinked FIFO guarantees zero shared-IPC exposure even with per-device keymap files. Full typing, `AltGr` chords, custom keymaps, and optional mouse/touch capture use direct `/dev/input/event*` (if already readable) or the fixed root-owned helper `/usr/lib/omakeycastr/keycastr-evdev-helper.py` via `pkexec /usr/bin/python3 -I -B`. No `usermod -aG input`, no `sudoers` rules, no `/tmp` PID files, and no pipe-to-shell scripts.
2. **Ephemeral In-Memory Processing (Zero Keylogging):** Keystrokes live only in volatile QML memory for `lingerMs + fadeMs` and clear immediately on expiration, toggle-off, lock, unknown focus, or pause. Only UI preferences (`~/.local/state/omarchy/omakeycastr.json`) touch disk; zero network sockets exist.
3. **Shortcuts-Only Default, Fail-Closed Pause & Best-Effort Guards:** All visualizers default to shortcuts only (`displayMode: "command"`, `svelteDisplayAll: false`, `minimalDisplayAll: false`). Capture pauses and clears bezels whenever `bar.sessionLocked` is `true`/unavailable or active window focus cannot be verified. **Best-effort** auto-pause (`autoPauseSensitive`, ON by default) detects known auth/password managers, Incognito/login titles, and local terminal `ECHO=0` prompts (`sudo`, `su`, `doas`, `passwd`, `pkexec`, `ssh`, `ssh-add`, `gpg`, `cryptsetup`, `kinit`). **Best-effort** browser guard (`browserCommandOnly`, ON by default) keeps recognized browsers in `Command Only` even if `All Keys` is enabled. *Limitation:* title matching, browser detection, and local PTY `ECHO=0` checks cannot catch every password field, embedded WebView, or remote `sudo` inside `ssh` — always pause manually before entering sensitive secrets.
4. **Safe Text Rendering & Zero Idle Cost:** All UI labels use `textFormat: Text.PlainText` with `Model.sanitizeText`. When casting is OFF and bezels have faded, the `Loader` unloads `CastOverlay`, the reader/helper exit, and no background timers run.
5. **Omarchy 4.5 / 4.6+ Facade Isolation:** Uses `PluginBarApi` (`qs.Ui.BarWidget`, `BarIconButton`, `PopupCard`, `qs.Commons as Commons`, `Style.*`, `Commons.Color.*`) inside `omarchy-shell` — no second Quickshell process, no host tampering, no cross-plugin services.

---

## Dependencies

- `python3` (stdlib only)
- `libxkbcommon` (`libxkbcommon.so.0`) and `hyprctl`
- `polkit` (`pkexec`) and `libevdev` (`libevdev.so.2`) — **optional**, only for mouse/touch/`All Keys` without direct `/dev/input/event*` access
- `wl-copy` (`wl-clipboard`, optional for popup copy button)

## Verification

```bash
node ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/tests/test_model.mjs
python3 -B ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-reader.py --check
omarchy plugin validate ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr
```

## Updating

```bash
omarchy plugin update io.github.quitefoundry.omakeycastr
```

## Removal

```bash
omarchy plugin remove io.github.quitefoundry.omakeycastr
sudo rm -rf /usr/lib/omakeycastr   # only if you installed the optional helper
```

To clear saved preferences too, delete `~/.local/state/omarchy/omakeycastr.json`. For manual installs, remove `~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr` and run `omarchy-shell shell rescanPlugins`.

## License

[MIT](LICENSE)
