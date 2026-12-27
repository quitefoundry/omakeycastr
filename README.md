# OmaKeyCastr (`io.github.quitefoundry.omakeycastr`)

A native keystroke, shortcut, and pointer visualizer built inside `omarchy-shell` for **Omarchy 4.5 / 4.6+** on Wayland (Hyprland).

---

## Quick Start (From the Beginning)

### 1. Install & enable (zero setup for keyboard casting)
From Git (Omarchy Marketplace):

```bash
omarchy plugin add https://github.com/quitefoundry/omakeycastr --enable
```

`--enable` automatically asks which bar section to place `󰘳` in (defaults to `right`). If you skipped `--enable` or want to move it later, run:

```bash
omarchy bar put io.github.quitefoundry.omakeycastr --section right
```

Or if developing locally inside `~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr`:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr
omarchy-shell shell rescanPlugins
```

### 2. Configure and start casting
By default on Omarchy 4.5 / 4.6+ (Hyprland 0.56+ Lua mode), **shortcuts-only casting works immediately with zero `sudo`, zero `pkexec`, and zero group changes** via Hyprland's Lua key event bus (`hl.on("input.keyboard.key", ...)`). **No keycodes are ever published to Hyprland's shared `socket2` IPC stream (`hl.dsp.event` is never called).** Events travel strictly over a **private unlinked FIFO** created per session by `keycastr-reader.py --hyprland-bus` (`0600` inside a `0700` temp directory under `$XDG_RUNTIME_DIR`, verified owned by the current UID with kernel pipe capacity `>= 16 KB`, authenticated with a 128-bit handshake token, and unlinked immediately upon handshake so no filesystem path remains). Writes are **strictly credit-bounded** (`setvbuf("no")`, max **128** unacked events and **3,072** in-flight bytes including the handshake — below POSIX `PIPE_BUF` 4 KB and less than 5% of Linux's 64 KB pipe buffer): `keycastr-reader.py` sends generation-fenced `OMAKEYCASTR_ACK` credits over Hyprland's UNIX socket only after draining bytes from the FIFO, and if the reader stalls or stops draining, the Lua callback drops the event and immediately disconnects (`remove()` + `close()`) without ever filling the pipe or blocking the compositor. Before attaching any Lua listener, `keycastr-reader.py` also compiles the **effective `xkb_keymap` of every attached keyboard** from `hyprctl devices -j` with `libxkbcommon` as defense in depth (`socket2_policy`):

- Every remapped or text-altering keycode (`Right Alt`/`AltGr`, `ISO_Level3_*`, `ISO_Level5_*`, `Mode_switch`, `Multi_key`, `ISO_*Group*`, `dead_*`, hybrid modifiers, and any modifier that produces printable UTF-8 on any layout) is excluded from shortcut modifiers and tracked physically in `blocked_hold` to suppress emission while held.
- If `input:kb_file` is set, any keyboard reports a missing/empty `layout`, unknown or mismatched `active_keymap`, out-of-range `active_layout_index`, fails to compile, or cannot be inspected (including failed `hyprctl getoption` queries), the listener is **not registered** and events are suppressed (fail closed). Note: because Hyprland v0.57.2's keyboard IPC omits per-device `kb_file` paths, the private unlinked FIFO guarantees zero shared-IPC exposure even if a hidden per-device keymap file is configured.
- `configreloaded`, `activelayout`, pause/resume, reader exit, and a 3-second nonce-bound `check_policy` heartbeat enforce live verification: the lease **never renews from cached policy** — it only renews after the reader freshly inspects attached keyboards and returns a matching `socket2_policy_ack` (if the reader exits or fails to answer before the next heartbeat, the listener is revoked and the FIFO closed immediately, and an 8-second `OMAKEYCASTR_EXP` + `hl.timer` `oneshot` watchdog still expires it even if `omarchy-shell` itself hangs).
- The listener is bound to a **monotonic generation-fenced owner lease** (`OMAKEYCASTR_OWNER`, `OMAKEYCASTR_GEN`, `OMAKEYCASTR_REVOKED`, and an 8-second `OMAKEYCASTR_EXP` enforced both on every keypress and via an `hl.timer` `oneshot` watchdog). Queued renewals are never sent behind a running command, revoked tokens cannot be resurrected, delayed registrations are rejected if superseded, and the listener removes itself and closes the FIFO on reader exit, crash, hang, or host handoff.

- **Left-click `󰘳`** on the bar to open the **Display / General** settings popup.
- Turn on the top-right capture toggle (or **Right-click `󰘳`** on the bar anytime) to start live capture.
- **Middle-click `󰘳`** (or click **Test Bezel** in the popup) to preview bezels without enabling live capture.
- Switch between **Default**, **Svelte**, and **Minimal** visualizers, pick **Command Only / Modified / All Keys**, tune sliders/colors in **Display**, and choose **Screen Placement** or **Modifier Labels** in **General**.

### 3. Optional: full typing (`All Keys`) & mouse/touch capture (private pipe)
Because bare typing is **never** broadcast over Hyprland's shared `socket2` stream — and Hyprland's Lua event bus exposes keyboard events only — **Display Mouse Events** defaults to **`None`** and all visualizers default to **shortcuts only**. If you also want full typed characters (`All Keys` / `Svelte: Display all keystrokes` / `Minimal: All keys`) or mouse clicks, touchpad taps, and touchscreen taps visualized over a **private anonymous pipe**, install the standalone, stdlib-only helper (`keycastr-evdev-helper.py`) in a **root-owned, user-immutable** location so `pkexec` can run it for the casting session:

```bash
# Review the standalone helper first, then install as root:root (mode 0755):
sudo install -D -o root -g root -m 0755 \
  ~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr/keycastr-evdev-helper.py \
  /usr/lib/omakeycastr/keycastr-evdev-helper.py
```

Before calling `pkexec`, `keycastr-reader.py` verifies that **every** path component of `/usr/lib/omakeycastr/keycastr-evdev-helper.py`, `/usr/bin/python3`, and `/usr/bin/pkexec` is owned by `uid 0` and not group- or world-writable (and that the helper itself is a regular file with no symlinks). If verification fails or the helper is not installed, `pkexec` is refused completely — plugin-directory code is never elevated.

- Runs in isolated Python mode (`/usr/bin/python3 -I -B`) with standard-library modules only — no network, no subprocesses, no disk writes, and no environment reads.
- Opens only keyboard, mouse, touchpad, and touchscreen character devices strictly read-only (`O_RDONLY | O_NONBLOCK | O_CLOEXEC`).
- Closes every `/dev/input/event*` file descriptor immediately whenever capture is paused (session lock, unknown focus, sensitive window, or terminal `ECHO=0` prompt) so no events are read or buffered while paused.
- Terminates immediately when casting is turned off, the session locks, or `omarchy-shell` exits.
- If your session already has direct read access to `/dev/input/event*` and mouse capture is enabled, the unprivileged reader uses it directly without invoking `pkexec` (and never runs both backends simultaneously).

> **Note:** Opening the popup or running `--check` never invokes `pkexec`. Authorization is only requested when you explicitly enable casting with mouse/touch capture and the system-owned helper installed.

### 4. Optional global Hyprland shortcut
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
- **Svelte:** Single compact bezel with large bold keystroke display (defaults to **shortcuts only**; opt in via **Display all keystrokes** for a 10-character sliding tail of typed letters/numbers) and a live-lit 4-quarter **`⇧ | ⌃ | ⌥ | ⌘`** modifier footer.
- **Minimal:** Large floating single-keycap HUD (defaults to `80 px` bezel / `58 px` font; configurable `48–160 px` bezel, `20–136 px` font, custom border radius, and `Left`/`Right` anchor) showing 1 active keycap/mouse glyph + held modifier keycaps at a time (defaults to **Modifiers** and **Special & Nav** only; opt in via **All Keys** for regular typing).

### 2. Mouse, Touchpad & Touchscreen Events
Four modes under **Display Mouse Events**:
- **None:** Suppress pointer and click display.
- **With Mouse Pointer:** Translucent expanding ripple at exact Hyprland cursor coordinates (theme accent for left click/touch, urgent color for right click).
- **With Visualizer:** Show clicks/taps inside the active visualizer (`󰍽 Click`, `󰍽 Right`, `󰍽 Middle`, `󰟸 Tap`, including modifier chords like `⌘ 󰍽 Click`).
- **Pointer & Visualizer:** Both cursor ripples and visualizer pills/slots.

Captures physical mouse buttons (`left`, `right`, `middle`, `back`, `forward`), clickpads, 1/2/3-finger touchpad tap-to-click (`left`, `right`, `middle`), and touchscreen taps (`touch`).

### 3. Display Modes, Color Rule & Labels
- **Command Only (default for all visualizers):** Modifier shortcuts (`Super`/`Ctrl`/`Alt` chords), `Esc`, `F1–F24`, `PrtSc`, and laptop media/hotkey actions.
- **Modified:** Any modifier combo (including solo modifier taps `Ctrl`, `Alt`, `Shift`, `Super` in Default mode) plus special/navigation keys.
- **All Keys (opt-in):** Full typing stream + commands, with **Apply Modifiers** toggle (`A` vs `⇧a` when holding Shift).
- **Modifier Labels:** Switch between modifier symbols (**`⌃ ⌥ ⇧ ⌘`**) and text labels (**`Alt + Ctrl + Super`**).
- **Theme + Auto Coloring Rule:** Single keys render in the primary foreground color while multi-key modifier chords highlight cleanly in the active Omarchy theme accent (or choose **Bezel Color**: `Theme`, `Dark`, `Black`, `Cyan`, `Accent` + **Text Color**: `Auto`, `White`, `Accent`, `Dark`).
- **5 Screen Placements:** `Bottom Left`, `Bottom Center`, `Bottom Right`, `Top Left`, `Top Right` (bar-clearance aware).

---

## Multi-Laptop & Hardware Compatibility

- **Hyprland Lua key event bus (default) + XKB:** Receives keycodes straight from Hyprland's Lua `input.keyboard.key` signal (zero setup) and resolves symbols through `libxkbcommon` using Hyprland's active `input:kb_layout`, `input:kb_variant`, and `input:kb_options`.
- **Optional Linux evdev backend:** When optional mouse/touch capture is enabled (or on older non-Lua Hyprland), reads `/dev/input/event*` via `libevdev` with 5-second hotplug probing for USB/Bluetooth keyboards and keypads.
- **Laptop OEM WMI / HID Hotkeys:** Automatically detects keyboard and OEM hotkey sub-devices (HP WMI, Dell WMI, ThinkPad ACPI, ASUS WMI, Acer WMI, Intel HID, Video Bus, Apple HID) covering `Bright+`/`Bright-`, `Kbd+`/`Kbd-`/`KbdLight`, `Vol+`/`Vol-`/`Mute`/`MicMute`, `Play`/`Next`/`Prev`, `Display`, `Camera`, `Touchpad`, `Airplane` (`KEY_RFKILL`), `WiFi`, `BT`, and `FnLock`, with cross-device deduplication so WMI + AT controllers do not double-fire.
- **Why OEM `F1`/`F4` or `Fn` keys behave differently across laptops:**
  - Most laptops handle standalone `Fn` inside Embedded Controller firmware (`Fn` itself only emits if firmware exposes `KEY_FN`, while resulting `Fn+F1..F12` or media keys always appear).
  - On some laptops (e.g., HP laptops in Action Keys mode), `F1` (Help) and `F4` (Monitor Project) are sent by keyboard firmware as **`Super + F1`** (`⌘F1`) and **`Super + P`** (`⌘P`) rather than plain keysyms. Because they carry a real `Super` modifier chord, OmaKeyCastr highlights them in the theme accent color just like any other shortcut, whereas single hardware keys (`Bright-`, `Bright+`, `Mute`, `Vol-`, `Vol+`, `Airplane`, or plain `F1–F24` pressed with `Fn`/FnLock) stay primary foreground white.

---

## Keystroke Security, Privacy & Omarchy Compliance

1. **Private Unlinked FIFO Transport (Bounded Credit Flow Control) + Effective-XKB Defense-in-Depth + Generation-Fenced Lease:** By default, shortcuts-only casting runs completely unprivileged via Hyprland's Lua key event bus (`hl.on("input.keyboard.key", ...)`), and **never broadcasts keycodes to Hyprland's shared `socket2` IPC stream** (`hl.dsp.event` is never called). Events flow exclusively over a per-session `0600` FIFO inside a `0700` directory in `$XDG_RUNTIME_DIR` (verified UID-owned, non-world/group-accessible, and kernel `F_GETPIPE_SZ >= 16384`), authenticated with a 128-bit handshake token and unlinked immediately upon handshake so no path remains on the filesystem. To guarantee the compositor thread can never stall even if the reader freezes or exits, Lua opens the FIFO `"r+"` unbuffered (`setvbuf("no")`) and enforces a strict in-flight budget of **at most 128 unacked events and 3,072 bytes** (including the handshake, strictly below `PIPE_BUF` 4,096 B); `keycastr-reader.py` only returns credits via generation-fenced `OMAKEYCASTR_ACK` calls on Hyprland's UNIX socket after actually draining those bytes from the pipe, and hitting the cap immediately drops the event, closes the FIFO, and removes the Lua listener so the `hl.timer` watchdog and desktop stay responsive. As defense in depth, the Lua callback also enforces compiled `libxkbcommon` safety tables across every attached keyboard in `hyprctl devices -j` (global `input:kb_file`, failed option/device queries, missing `layout`, unknown/mismatched `active_keymap`, out-of-range `active_layout_index`, or uncompilable mappings fail closed with no listener registered), tracking text-producing modifiers, `Right Alt`/`AltGr`, `lv3`/`lv5`/`compose`/`dead_*`/group-switch keys, and hybrid modifiers in `blocked_hold`. Because Hyprland v0.57.2's keyboard IPC omits per-device `kb_file` paths, using the private unlinked FIFO ensures zero shared-IPC exposure even when a per-device keymap file is active. The listener is fenced by `(OMAKEYCASTR_OWNER, OMAKEYCASTR_GEN)`, `OMAKEYCASTR_REVOKED` tombstones, client-side expiry timestamps, and an 8-second `hl.timer` watchdog; it revokes and closes the FIFO immediately on reader exit, pause, credit exhaustion, or missed heartbeat, and never renews from cached policy (requiring a fresh nonce-matched `socket2_policy_ack` after re-checking attached keyboards before every renewal). Full typing (`All Keys`), `AltGr` chords, custom keymaps, and optional mouse/touch capture read over a private anonymous pipe from direct `/dev/input/event*` access (if already granted) or from the strictly fixed, root-owned, non-writable helper `/usr/lib/omakeycastr/keycastr-evdev-helper.py` via `pkexec /usr/bin/python3 -I -B` after verifying root ownership and immutability of the entire path chain (plus `/usr/bin/python3` and `/usr/bin/pkexec`). Plugin-managed files under `~/.config/omarchy/plugins/` are **never** executed as root. No persistent `input` group change, no `sudoers` rules, no `/tmp` PID files, and no remote pipe-to-shell scripts are used. All device handles are opened read-only (`O_RDONLY | O_NONBLOCK | O_CLOEXEC`), closed immediately on pause, and released on stop, lock, or shell exit.
2. **Ephemeral In-Memory Processing (Zero Keylogging):** Keystrokes and click events remain solely in volatile QML memory during their display lifetime (`lingerMs + fadeMs`) and are cleared immediately on expiration, toggle-off, lock, unknown focus, or pause. Only UI preferences (`~/.local/state/omarchy/omakeycastr.json`) touch disk; zero network sockets or HTTP endpoints exist.
3. **Shortcuts-Only Default, Fail-Closed Pause & Best-Effort Guards:**
   - **Shortcuts only by default:** All three visualizers (`Default`, `Svelte`, `Minimal`) default to showing shortcuts/modifiers/special keys only (`displayMode: "command"`, `svelteDisplayAll: false`, `minimalDisplayAll: false`). Full typing display is strictly opt-in.
   - **Fail-closed session & focus checks:** Capture stops/pauses and clears visible bezels whenever `bar.sessionLocked` is `true` **or unavailable** (not a known boolean), or whenever the active window (`ToplevelManager.activeToplevel` / `appId`) cannot be verified.
   - **Best-effort sensitive-input detection (`autoPauseSensitive` — ON by default):** On a **best-effort** basis, OmaKeyCastr pauses casting and closes input device handles while focusing known auth/password manager windows (`polkit`, `pinentry`, `1password`, `bitwarden`, `keepass`, `gnome-keyring`, `kwallet`, `ssh-askpass`, etc.), browser Incognito/Private or labeled login titles, or local terminal foreground prompts with TTY `ECHO` disabled (e.g., `sudo`, `su`, `doas`, `passwd`, `pkexec`, `ssh`, `ssh-add`, `gpg`, `cryptsetup`, `kinit`).
   - **Best-effort browser guard (`browserCommandOnly` — ON by default in `General` tab):** Keeps recognized web browsers (`Google Chrome`, `Chromium`, `Chrome`/`Chromium` PWAs, `Brave`, `Firefox`, `LibreWolf`, `Zen`, `Vivaldi`, `Edge`, `Opera`, etc.) in `Command Only` mode even if you opt in to `All Keys`.
   - **Important limitation:** Title matching, browser detection, and local PTY `ECHO=0` checks are **best effort** and cannot reliably detect every custom password field, embedded WebView, non-standard browser, or remote command inside `ssh`. **Always pause casting manually** (right-click `󰘳` or press your toggle hotkey) before entering sensitive credentials or secrets.
4. **Safe Text Rendering & Zero Idle Cost:** Every UI label uses `textFormat: Text.PlainText` paired with `Model.sanitizeText` control-char stripping. When casting is OFF and bezels have cleared, the `Loader` unloads `CastOverlay`, the reader/helper exit cleanly, and no background timers run.
5. **Omarchy 4.5 / 4.6+ Facade Isolation:** Uses `PluginBarApi` (`qs.Ui.BarWidget`, `BarIconButton`, `PopupCard`, `qs.Commons as Commons`, `Style.*`, `Commons.Color.*`) inside `omarchy-shell` with no second Quickshell instance, no host-shell internal tampering, no other plugins' services, and no authentication service dependencies.

---

## Dependencies

Uses packages already standard on Omarchy:
- `python3` (standard library only; no external `pip` packages)
- `libxkbcommon` (`libxkbcommon.so.0`) and `hyprctl` (active XKB config, Lua key event bus, and cursor position for optional click ripples)
- `polkit` (`pkexec`) and `libevdev` (`libevdev.so.2`) — **optional**, only for mouse/touch capture without direct `/dev/input/event*` access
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

This disables the widget in `omarchy-shell` and removes its plugin directory. If you installed the optional system-owned helper, remove it with:

```bash
sudo rm -rf /usr/lib/omakeycastr
```

To also clear saved preferences, delete `~/.local/state/omarchy/omakeycastr.json`. If installed manually without Git, delete `~/.config/omarchy/plugins/io.github.quitefoundry.omakeycastr` and `~/.local/state/omarchy/omakeycastr.json`, then run `omarchy-shell shell rescanPlugins`.

---

## License

[MIT](LICENSE)
