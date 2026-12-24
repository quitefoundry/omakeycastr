#!/usr/bin/env python3
"""
Unprivileged evdev + xkbcommon input reader for OmaKeyCastr (io.github.quitefoundry.omakeycastr).

Reads /dev/input/event* keyboards and mice (requires standard Linux 'input' group
membership), resolves key symbols via libxkbcommon using Hyprland's active layout,
queries Hyprland's UNIX socket for pointer click coordinates, and emits single-line
JSON events to stdout without persisting any input to disk.
"""

from __future__ import annotations

import ctypes
import errno
import fcntl
import glob
import grp
import json
import os
import pwd
import select
import signal
import socket
import struct
import subprocess
import sys
import termios
import time

# Linux input_event (64-bit): timeval (sec, usec), type, code, value
INPUT_EVENT = struct.Struct("llHHI")

EV_KEY = 0x01
EV_REL = 0x02
EV_ABS = 0x03
EV_MSC = 0x04
EV_LED = 0x11

# _IOW('E', 0x93, struct input_mask { __u32 type; __u32 codes_size; __u64 codes_ptr; })
EVIOCSMASK = (1 << 30) | (ord("E") << 8) | 0x93 | (16 << 16)

ABS_X = 0x00
ABS_Y = 0x01
ABS_MT_POSITION_X = 0x35
ABS_MT_POSITION_Y = 0x36

KEY_ESC = 1
KEY_1 = 2
KEY_ENTER = 28
KEY_LEFTCTRL = 29
KEY_A = 30
KEY_D = 32
KEY_J = 36
KEY_LEFTSHIFT = 42
KEY_C = 46
KEY_M = 50
KEY_RIGHTSHIFT = 54
KEY_LEFTALT = 56
KEY_SPACE = 57
KEY_F1 = 59
KEY_KP0 = 82
KEY_KPENTER = 96
KEY_RIGHTCTRL = 97
KEY_RIGHTALT = 100
KEY_UP = 103
KEY_MUTE = 113
KEY_VOLUMEDOWN = 114
KEY_VOLUMEUP = 115
KEY_LEFTMETA = 125
KEY_RIGHTMETA = 126
KEY_PLAYPAUSE = 164
KEY_CAMERA = 212
KEY_BRIGHTNESSDOWN = 224
KEY_BRIGHTNESSUP = 225
KEY_SWITCHVIDEOMODE = 227
KEY_KBDILLUMTOGGLE = 228
KEY_KBDILLUMDOWN = 229
KEY_KBDILLUMUP = 230
KEY_BLUETOOTH = 237
KEY_WLAN = 238
KEY_RFKILL = 247
KEY_MICMUTE = 248
KEY_FN = 464
KEY_FN_ESC = 465
KEY_TOUCHPAD_TOGGLE = 530
KEY_TOUCHPAD_ON = 531
KEY_TOUCHPAD_OFF = 532

KBD_PROBE_CODES = (
    KEY_ESC, KEY_1, KEY_A, KEY_SPACE, KEY_ENTER, KEY_F1, KEY_KP0, KEY_UP,
    KEY_LEFTCTRL, KEY_LEFTMETA, KEY_MUTE, KEY_VOLUMEDOWN, KEY_VOLUMEUP,
    KEY_PLAYPAUSE, KEY_CAMERA, KEY_BRIGHTNESSDOWN, KEY_BRIGHTNESSUP,
    KEY_SWITCHVIDEOMODE, KEY_KBDILLUMTOGGLE, KEY_KBDILLUMDOWN, KEY_KBDILLUMUP,
    KEY_BLUETOOTH, KEY_WLAN, KEY_RFKILL, KEY_MICMUTE, KEY_FN, KEY_FN_ESC,
    KEY_TOUCHPAD_TOGGLE, KEY_TOUCHPAD_ON, KEY_TOUCHPAD_OFF,
)

MOD_DISPLAY_NAMES = {
    "super": "Super",
    "ctrl": "Ctrl",
    "alt": "Alt",
    "shift": "Shift",
}

BTN_LEFT = 0x110
BTN_RIGHT = 0x111
BTN_MIDDLE = 0x112
BTN_SIDE = 0x113
BTN_EXTRA = 0x114
BTN_TOOL_FINGER = 0x145
BTN_TOUCH = 0x14a
BTN_TOOL_DOUBLETAP = 0x14d
BTN_TOOL_TRIPLETAP = 0x14e

MOD_KEY_CODES = {
    KEY_LEFTCTRL: "ctrl",
    KEY_RIGHTCTRL: "ctrl",
    KEY_LEFTSHIFT: "shift",
    KEY_RIGHTSHIFT: "shift",
    KEY_LEFTALT: "alt",
    KEY_RIGHTALT: "alt",
    KEY_LEFTMETA: "super",
    KEY_RIGHTMETA: "super",
}

MOUSE_BUTTONS = {
    BTN_LEFT: "left",
    BTN_RIGHT: "right",
    BTN_MIDDLE: "middle",
    BTN_SIDE: "back",
    BTN_EXTRA: "forward",
}

XKB_KEY_UP = 0
XKB_KEY_DOWN = 1

KEYSYM_ALIASES = {
    "Return": "Return",
    "KP_Enter": "Return",
    "BackSpace": "BackSpace",
    "Tab": "Tab",
    "ISO_Left_Tab": "Tab",
    "ISO_Level3_Shift": "AltGr",
    "ISO_Level5_Shift": "Level5",
    "ISO_Next_Group": "Layout",
    "ISO_Prev_Group": "Layout",
    "Mode_switch": "AltGr",
    "Escape": "Escape",
    "space": "Space",
    "KP_Space": "Space",
    "Delete": "Delete",
    "KP_Delete": "Delete",
    "Insert": "Insert",
    "KP_Insert": "Insert",
    "Home": "Home",
    "KP_Home": "Home",
    "End": "End",
    "KP_End": "End",
    "Prior": "PageUp",
    "KP_Prior": "PageUp",
    "Page_Up": "PageUp",
    "Next": "PageDown",
    "KP_Next": "PageDown",
    "Page_Down": "PageDown",
    "Up": "Up",
    "KP_Up": "Up",
    "Down": "Down",
    "KP_Down": "Down",
    "Left": "Left",
    "KP_Left": "Left",
    "Right": "Right",
    "KP_Right": "Right",
    "KP_Begin": "5",
    "KP_Add": "+",
    "KP_Subtract": "-",
    "KP_Multiply": "*",
    "KP_Divide": "/",
    "KP_Decimal": ".",
    "KP_Equal": "=",
    "Caps_Lock": "CapsLock",
    "Num_Lock": "NumLock",
    "Scroll_Lock": "ScrollLock",
    "Print": "Print",
    "Pause": "Pause",
    "Menu": "Menu",
    "SunProps": "Props",
    "SunFront": "Front",
    "XF86MenuKB": "Menu",
    "Super_L": "Super",
    "Super_R": "Super",
    "Control_L": "Ctrl",
    "Control_R": "Ctrl",
    "Alt_L": "Alt",
    "Alt_R": "Alt",
    "Shift_L": "Shift",
    "Shift_R": "Shift",
    "XF86Fn": "Fn",
    "XF86Fn_Esc": "FnLock",
    "XF86AudioRaiseVolume": "Vol+",
    "XF86AudioLowerVolume": "Vol-",
    "XF86AudioMute": "Mute",
    "XF86AudioMicMute": "MicMute",
    "XF86AudioPlay": "Play",
    "XF86AudioPause": "Pause",
    "XF86AudioNext": "Next",
    "XF86AudioPrev": "Prev",
    "XF86AudioStop": "Stop",
    "XF86MonBrightnessUp": "Bright+",
    "XF86MonBrightnessDown": "Bright-",
    "XF86MonBrightnessCycle": "BrightCycle",
    "XF86BrightnessAuto": "AutoBright",
    "XF86DisplayOff": "DisplayOff",
    "XF86Display": "Display",
    "XF86AudioMedia": "Media",
    "XF86RFKill": "Airplane",
    "XF86RotationLockToggle": "RotateLock",
    "XF86KbdBrightnessUp": "Kbd+",
    "XF86KbdBrightnessDown": "Kbd-",
    "XF86KbdLightOnOff": "KbdLight",
    "XF86TouchpadToggle": "Touchpad",
    "XF86TouchpadOn": "Touchpad",
    "XF86TouchpadOff": "Touchpad",
    "XF86WebCam": "Camera",
    "XF86Calculator": "Calc",
    "XF86Search": "Search",
    "XF86ScreenSaver": "Lock",
    "XF86Sleep": "Sleep",
    "XF86WLAN": "WiFi",
    "XF86Bluetooth": "BT",
    "XF86Copy": "Copy",
    "XF86Open": "Open",
    "XF86Paste": "Paste",
    "XF86Cut": "Cut",
    "XF86Back": "Back",
    "XF86Forward": "Forward",
    "XF86RotateWindows": "Rotate",
    "Help": "Help",
    "dead_grave": "`",
    "dead_acute": "'",
    "dead_circumflex": "^",
    "dead_tilde": "~",
    "dead_diaeresis": "\"",
    "dead_cedilla": ",",
    "plus": "+",
    "minus": "-",
    "equal": "=",
    "slash": "/",
    "backslash": "\\",
    "period": ".",
    "comma": ",",
    "semicolon": ";",
    "apostrophe": "'",
    "grave": "`",
    "bracketleft": "[",
    "bracketright": "]",
}

SPECIAL_KEYSYMS = {
    "Return", "BackSpace", "Tab", "Escape", "Space", "Delete", "Insert",
    "Home", "End", "PageUp", "PageDown", "Up", "Down", "Left", "Right",
    "CapsLock", "NumLock", "ScrollLock", "Print", "Pause", "Menu",
    "Ctrl", "Alt", "Shift", "Super", "AltGr", "Fn", "FnLock",
    "Vol+", "Vol-", "Mute", "MicMute", "Play", "Next", "Prev", "Stop",
    "Bright+", "Bright-", "BrightCycle", "AutoBright", "DisplayOff", "Display",
    "Media", "Airplane", "Rotate", "RotateLock", "Help", "Back", "Forward",
    "Kbd+", "Kbd-", "KbdLight", "Touchpad", "Camera", "Calc", "Search", "Lock", "Sleep", "WiFi", "BT",
}

IGNORED_KEYSYMS = {
    "XF86WakeUp",
    "XF86PowerOff",
    "VoidSymbol",
}

EVDEV_FALLBACK_KEYS = {
    "KEY_BRIGHTNESSUP": "Bright+",
    "KEY_BRIGHTNESSDOWN": "Bright-",
    "KEY_BRIGHTNESS_CYCLE": "BrightCycle",
    "KEY_BRIGHTNESS_AUTO": "AutoBright",
    "KEY_SWITCHVIDEOMODE": "Display",
    "KEY_DISPLAY_OFF": "DisplayOff",
    "KEY_KBDILLUMUP": "Kbd+",
    "KEY_KBDILLUMDOWN": "Kbd-",
    "KEY_KBDILLUMTOGGLE": "KbdLight",
    "KEY_TOUCHPAD_TOGGLE": "Touchpad",
    "KEY_TOUCHPAD_ON": "Touchpad",
    "KEY_TOUCHPAD_OFF": "Touchpad",
    "KEY_CAMERA": "Camera",
    "KEY_ROTATE_LOCK_TOGGLE": "RotateLock",
    "KEY_BLUETOOTH": "BT",
    "KEY_WLAN": "WiFi",
    "KEY_MICMUTE": "MicMute",
    "KEY_MUTE": "Mute",
    "KEY_VOLUMEUP": "Vol+",
    "KEY_VOLUMEDOWN": "Vol-",
    "KEY_PLAYPAUSE": "Play",
    "KEY_NEXTSONG": "Next",
    "KEY_PREVIOUSSONG": "Prev",
    "KEY_STOPCD": "Stop",
    "KEY_RFKILL": "Airplane",
    "KEY_FN": "Fn",
    "KEY_FN_ESC": "FnLock",
    "KEY_SLEEP": "Sleep",
    "KEY_POWER": None,
    "KEY_WAKEUP": None,
    "KEY_UNKNOWN": None,
    "KEY_RESERVED": None,
}


class XkbRuleNames(ctypes.Structure):
    _fields_ = [
        ("rules", ctypes.c_char_p),
        ("model", ctypes.c_char_p),
        ("layout", ctypes.c_char_p),
        ("variant", ctypes.c_char_p),
        ("options", ctypes.c_char_p),
    ]


def load_libs():
    evdev = ctypes.CDLL("libevdev.so.2")
    xkb = ctypes.CDLL("libxkbcommon.so.0")

    evdev.libevdev_new_from_fd.argtypes = [ctypes.c_int, ctypes.POINTER(ctypes.c_void_p)]
    evdev.libevdev_new_from_fd.restype = ctypes.c_int
    evdev.libevdev_free.argtypes = [ctypes.c_void_p]
    evdev.libevdev_free.restype = None
    evdev.libevdev_has_event_type.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    evdev.libevdev_has_event_type.restype = ctypes.c_int
    evdev.libevdev_has_event_code.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_uint]
    evdev.libevdev_has_event_code.restype = ctypes.c_int
    evdev.libevdev_get_abs_minimum.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    evdev.libevdev_get_abs_minimum.restype = ctypes.c_int
    evdev.libevdev_get_abs_maximum.argtypes = [ctypes.c_void_p, ctypes.c_uint]
    evdev.libevdev_get_abs_maximum.restype = ctypes.c_int
    evdev.libevdev_get_name.argtypes = [ctypes.c_void_p]
    evdev.libevdev_get_name.restype = ctypes.c_char_p
    evdev.libevdev_event_code_get_name.argtypes = [ctypes.c_uint, ctypes.c_uint]
    evdev.libevdev_event_code_get_name.restype = ctypes.c_char_p

    xkb.xkb_context_new.argtypes = [ctypes.c_int]
    xkb.xkb_context_new.restype = ctypes.c_void_p
    xkb.xkb_context_unref.argtypes = [ctypes.c_void_p]
    xkb.xkb_context_unref.restype = None
    xkb.xkb_keymap_new_from_names.argtypes = [ctypes.c_void_p, ctypes.POINTER(XkbRuleNames), ctypes.c_int]
    xkb.xkb_keymap_new_from_names.restype = ctypes.c_void_p
    xkb.xkb_keymap_unref.argtypes = [ctypes.c_void_p]
    xkb.xkb_keymap_unref.restype = None
    xkb.xkb_state_new.argtypes = [ctypes.c_void_p]
    xkb.xkb_state_new.restype = ctypes.c_void_p
    xkb.xkb_state_unref.argtypes = [ctypes.c_void_p]
    xkb.xkb_state_unref.restype = None
    xkb.xkb_state_update_key.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int]
    xkb.xkb_state_update_key.restype = ctypes.c_uint
    xkb.xkb_state_key_get_utf8.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_char_p, ctypes.c_size_t]
    xkb.xkb_state_key_get_utf8.restype = ctypes.c_int
    xkb.xkb_state_key_get_one_sym.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    xkb.xkb_state_key_get_one_sym.restype = ctypes.c_uint32
    xkb.xkb_keysym_get_name.argtypes = [ctypes.c_uint32, ctypes.c_char_p, ctypes.c_size_t]
    xkb.xkb_keysym_get_name.restype = ctypes.c_int

    return evdev, xkb


def emit(payload: dict) -> None:
    try:
        sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        sys.exit(0)


# 15-byte kernel task->comm limit aware sets for terminal password prompts.
ALWAYS_PROMPT_AUTH_COMMS = {
    "sudo", "su", "doas", "passwd", "chpasswd", "chfn", "chsh",
    "gpasswd", "pkexec", "pinentry", "pinentry-tty", "pinentry-curses",
    "ssh-add", "cryptsetup", "kinit", "age", "askpass", "ssh-askpass",
    "systemd-ask-pas",
}

ICANON_PROMPT_AUTH_COMMS = {
    "ssh", "scp", "sftp", "gpg", "gpg2", "openssl",
}

ALL_AUTH_COMMS = ALWAYS_PROMPT_AUTH_COMMS | ICANON_PROMPT_AUTH_COMMS

MULTIPLEXER_COMMS = {"tmux", "tmux: client", "zellij", "screen"}


def hyprland_socket_path() -> str:
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if not sig:
        return ""
    xdg = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    path = os.path.join(xdg, "hypr", sig, ".socket.sock")
    return path if os.path.exists(path) else ""


def _hypr_query_json(sock_path: str, cmd: bytes) -> dict | None:
    if not sock_path:
        return None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(0.06)
            s.connect(sock_path)
            s.sendall(cmd)
            chunks = []
            while True:
                chunk = s.recv(1024)
                if not chunk:
                    break
                chunks.append(chunk)
                if len(chunk) < 1024:
                    break
        data = b"".join(chunks).decode("utf-8", errors="ignore")
        parsed = json.loads(data)
        return parsed if isinstance(parsed, dict) else None
    except Exception:
        return None


def query_cursor_pos(sock_path: str) -> tuple[int | None, int | None]:
    parsed = _hypr_query_json(sock_path, b"j/cursorpos")
    if not parsed:
        return (None, None)
    x = parsed.get("x")
    y = parsed.get("y")
    if isinstance(x, (int, float)) and isinstance(y, (int, float)):
        return (int(round(x)), int(round(y)))
    return (None, None)


def query_active_window_pid(sock_path: str) -> int:
    parsed = _hypr_query_json(sock_path, b"j/activewindow")
    if not parsed:
        return 0
    pid = parsed.get("pid")
    return int(pid) if isinstance(pid, (int, float)) and pid > 0 else 0


def read_proc_stat(pid: int) -> tuple[str, int, int, int, int] | None:
    try:
        with open(f"/proc/{pid}/stat", "r", encoding="utf-8", errors="replace") as f:
            s = f.read()
        lpar = s.find("(")
        rpar = s.rfind(")")
        if lpar == -1 or rpar <= lpar:
            return None
        comm = s[lpar + 1:rpar]
        rest = s[rpar + 2:].split()
        if len(rest) < 6:
            return None
        return (comm, int(rest[1]), int(rest[2]), int(rest[4]), int(rest[5]))
    except OSError:
        return None


def pts_echo_flags(tty_nr: int, uid: int) -> tuple[bool, bool] | None:
    if tty_nr <= 0 or os.major(tty_nr) != 136:
        return None
    pts_path = f"/dev/pts/{os.minor(tty_nr)}"
    try:
        st = os.stat(pts_path)
        if st.st_uid != uid:
            return None
        fd = os.open(pts_path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOCTTY)
    except OSError:
        return None
    try:
        lflag = termios.tcgetattr(fd)[3]
        return (bool(lflag & termios.ECHO), bool(lflag & termios.ICANON))
    except OSError:
        return None
    finally:
        os.close(fd)


def is_auth_proc_waiting(comm: str, pgrp: int, tpgid: int, tty_nr: int, uid: int) -> bool:
    if pgrp <= 0 or pgrp != tpgid:
        return False
    if comm in ALWAYS_PROMPT_AUTH_COMMS:
        flags = pts_echo_flags(tty_nr, uid)
        return flags is not None and (not flags[0])
    if comm in ICANON_PROMPT_AUTH_COMMS:
        flags = pts_echo_flags(tty_nr, uid)
        return flags is not None and (not flags[0]) and flags[1]
    return False


def collect_descendant_pids(root_pid: int, max_nodes: int = 128) -> list[int]:
    visited = {root_pid}
    queue = [root_pid]
    idx = 0
    while idx < len(queue) and len(queue) < max_nodes:
        cur = queue[idx]
        idx += 1
        task_dir = f"/proc/{cur}/task"
        try:
            tids = os.listdir(task_dir)
        except OSError:
            continue
        for tid in tids:
            try:
                with open(f"{task_dir}/{tid}/children", "r", encoding="utf-8", errors="replace") as f:
                    for tok in f.read().split():
                        if tok.isdigit():
                            cpid = int(tok)
                            if cpid not in visited:
                                visited.add(cpid)
                                queue.append(cpid)
                                if len(queue) >= max_nodes:
                                    return queue
            except OSError:
                continue
    return queue


def find_un_echoed_pts(uid: int) -> dict[int, bool]:
    """Return {tty_nr: icanon_enabled} for user-owned /dev/pts/* with ECHO disabled."""
    out: dict[int, bool] = {}
    try:
        names = os.listdir("/dev/pts")
    except OSError:
        return out
    for name in names:
        if not name.isdigit():
            continue
        pts_path = f"/dev/pts/{name}"
        try:
            st = os.stat(pts_path)
            if st.st_uid != uid:
                continue
            fd = os.open(pts_path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOCTTY)
        except OSError:
            continue
        try:
            lflag = termios.tcgetattr(fd)[3]
            if not (lflag & termios.ECHO):
                out[os.makedev(136, int(name))] = bool(lflag & termios.ICANON)
        except OSError:
            pass
        finally:
            os.close(fd)
    return out


def proc_has_ancestor(pid: int, ppid: int, active_pid: int) -> tuple[bool, bool]:
    """Walk upward via ppid (avoids scanning heavy multi-threaded apps' task trees)."""
    if pid == active_pid:
        return (True, False)
    cur = ppid
    seen = {pid}
    via_mux = False
    for _ in range(48):
        if cur <= 1 or cur in seen:
            break
        seen.add(cur)
        if cur == active_pid:
            return (True, via_mux)
        info = read_proc_stat(cur)
        if not info:
            break
        comm, next_ppid, _pgrp, _tty_nr, _tpgid = info
        if comm in MULTIPLEXER_COMMS or comm.startswith("tmux"):
            via_mux = True
        cur = next_ppid
    return (False, via_mux)


def detect_terminal_auth(sock_path: str, uid: int) -> bool:
    pts_echo_off = find_un_echoed_pts(uid)
    if not pts_echo_off:
        return False

    waiting_procs: list[tuple[int, int]] = []
    try:
        with os.scandir("/proc") as it:
            for entry in it:
                name = entry.name
                if not name.isdigit():
                    continue
                try:
                    if entry.stat(follow_symlinks=False).st_uid != uid:
                        continue
                    with open(f"/proc/{name}/comm", "r", encoding="utf-8", errors="replace") as cf:
                        comm_name = cf.read().strip()
                except OSError:
                    continue
                if comm_name not in ALL_AUTH_COMMS:
                    continue
                pid = int(name)
                info = read_proc_stat(pid)
                if not info:
                    continue
                comm, ppid, pgrp, tty_nr, tpgid = info
                if pgrp <= 0 or pgrp != tpgid or tty_nr not in pts_echo_off:
                    continue
                if comm in ALWAYS_PROMPT_AUTH_COMMS or (comm in ICANON_PROMPT_AUTH_COMMS and pts_echo_off[tty_nr]):
                    waiting_procs.append((pid, ppid))
    except OSError:
        return False

    if not waiting_procs:
        return False

    active_pid = query_active_window_pid(sock_path)
    if active_pid <= 0:
        return False

    need_mux_check = False
    for pid, ppid in waiting_procs:
        under_active, via_mux = proc_has_ancestor(pid, ppid, active_pid)
        if under_active:
            return True
        if via_mux:
            need_mux_check = True

    if need_mux_check:
        for dpid in collect_descendant_pids(active_pid):
            info = read_proc_stat(dpid)
            if not info:
                continue
            comm = info[0]
            if comm in MULTIPLEXER_COMMS or comm.startswith("tmux"):
                return True
    return False


def query_hyprland_option(option: str) -> str:
    try:
        proc = subprocess.run(
            ["hyprctl", "getoption", option, "-j"],
            capture_output=True,
            text=True,
            timeout=0.5,
            check=False,
        )
        if proc.returncode == 0 and proc.stdout:
            data = json.loads(proc.stdout)
            value = str(data.get("str") or "").strip()
            if value and value != "[[EMPTY]]":
                return value
    except Exception:
        pass
    return ""


def build_xkb_state(xkb):
    layout = query_hyprland_option("input:kb_layout") or "us"
    variant = query_hyprland_option("input:kb_variant")
    options = query_hyprland_option("input:kb_options")

    ctx = xkb.xkb_context_new(0)
    names = XkbRuleNames(
        None,
        None,
        layout.encode("utf-8"),
        variant.encode("utf-8") if variant else None,
        options.encode("utf-8") if options else None,
    )
    keymap = xkb.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0)
    if not keymap:
        fallback = XkbRuleNames(None, None, b"us", None, None)
        keymap = xkb.xkb_keymap_new_from_names(ctx, ctypes.byref(fallback), 0)
        layout = "us"
    state = xkb.xkb_state_new(keymap)
    base_state = xkb.xkb_state_new(keymap)
    return ctx, keymap, state, base_state, layout


def event_paths() -> list[str]:
    paths = glob.glob("/dev/input/event*")
    def sort_key(p: str) -> tuple[int, str]:
        tail = p.rsplit("event", 1)[-1]
        return (int(tail) if tail.isdigit() else 999999, p)
    return sorted(paths, key=sort_key)


def apply_evdev_kernel_mask(fd: int, keep_abs: bool) -> None:
    """Drop EV_REL, EV_MSC, EV_LED (and EV_ABS on non-touch nodes) in kernel to stay idle during pointer moves."""
    zero_buf = (ctypes.c_ubyte * 64)()
    drop_types = [EV_REL, EV_MSC, EV_LED]
    if not keep_abs:
        drop_types.append(EV_ABS)
    for ev_t in drop_types:
        mask_struct = struct.pack("IIQ", ev_t, 64, ctypes.addressof(zero_buf))
        try:
            fcntl.ioctl(fd, EVIOCSMASK, mask_struct)
        except OSError:
            pass
    if keep_abs:
        abs_buf = (ctypes.c_ubyte * 16)()
        for code in (ABS_X, ABS_Y, ABS_MT_POSITION_X, ABS_MT_POSITION_Y):
            abs_buf[code >> 3] |= 1 << (code & 7)
        abs_struct = struct.pack("IIQ", EV_ABS, 16, ctypes.addressof(abs_buf))
        try:
            fcntl.ioctl(fd, EVIOCSMASK, abs_struct)
        except OSError:
            pass


def probe_devices(
    evdev,
    existing_fds: dict[str, dict],
    probed_paths: set[str] | None = None,
    include_mouse: bool = True,
) -> tuple[dict[str, dict], int, int]:
    """Open any newly available keyboard/mouse /dev/input/event* nodes."""
    perm_denied = 0
    total_nodes = 0
    current_paths = set(event_paths())

    if probed_paths is not None:
        probed_paths.intersection_update(current_paths)

    for path in list(existing_fds.keys()):
        if path not in current_paths:
            info = existing_fds.pop(path)
            try:
                os.close(info["fd"])
            except OSError:
                pass

    for path in sorted(current_paths):
        total_nodes += 1
        if path in existing_fds or (probed_paths is not None and path in probed_paths):
            continue
        try:
            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOCTTY)
        except PermissionError:
            perm_denied += 1
            continue
        except OSError:
            continue

        dev_ptr = ctypes.c_void_p()
        rc = evdev.libevdev_new_from_fd(fd, ctypes.byref(dev_ptr))
        if rc < 0 or not dev_ptr.value:
            os.close(fd)
            continue

        has_key = bool(evdev.libevdev_has_event_type(dev_ptr, EV_KEY))
        has_abs = bool(evdev.libevdev_has_event_type(dev_ptr, EV_ABS))
        is_kbd = has_key and any(
            bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, kc))
            for kc in KBD_PROBE_CODES
        )
        is_mouse = include_mouse and has_key and bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, BTN_LEFT))
        is_touchpad = (
            is_mouse
            and bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, BTN_TOUCH))
            and bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, BTN_TOOL_FINGER))
        )
        is_touchscreen = (
            include_mouse
            and has_key
            and has_abs
            and not is_mouse
            and bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, BTN_TOUCH))
            and not bool(evdev.libevdev_has_event_code(dev_ptr, EV_KEY, BTN_TOOL_FINGER))
        )

        x_span = 1000
        y_span = 1000
        if (is_touchpad or is_touchscreen) and has_abs:
            x_min = evdev.libevdev_get_abs_minimum(dev_ptr, ABS_X)
            x_max = evdev.libevdev_get_abs_maximum(dev_ptr, ABS_X)
            if x_max <= x_min:
                x_min = evdev.libevdev_get_abs_minimum(dev_ptr, ABS_MT_POSITION_X)
                x_max = evdev.libevdev_get_abs_maximum(dev_ptr, ABS_MT_POSITION_X)
            y_min = evdev.libevdev_get_abs_minimum(dev_ptr, ABS_Y)
            y_max = evdev.libevdev_get_abs_maximum(dev_ptr, ABS_Y)
            if y_max <= y_min:
                y_min = evdev.libevdev_get_abs_minimum(dev_ptr, ABS_MT_POSITION_Y)
                y_max = evdev.libevdev_get_abs_maximum(dev_ptr, ABS_MT_POSITION_Y)
            if x_max > x_min:
                x_span = x_max - x_min
            if y_max > y_min:
                y_span = y_max - y_min

        raw_name = evdev.libevdev_get_name(dev_ptr)
        name = raw_name.decode("utf-8", errors="replace") if raw_name else path
        evdev.libevdev_free(dev_ptr)

        if probed_paths is not None:
            probed_paths.add(path)

        if not (is_kbd or is_mouse or is_touchscreen):
            os.close(fd)
            continue

        apply_evdev_kernel_mask(fd, keep_abs=(is_touchpad or is_touchscreen))

        existing_fds[path] = {
            "fd": fd,
            "path": path,
            "name": name,
            "kbd": is_kbd,
            "mouse": is_mouse,
            "touchpad": is_touchpad,
            "touchscreen": is_touchscreen,
            "x_span": x_span,
            "y_span": y_span,
            "tap": None,
            "tool_fingers": 1,
        }

    return existing_fds, perm_denied, total_nodes


_NAME_BUF = ctypes.create_string_buffer(64)
_UTF_BUF = ctypes.create_string_buffer(32)
_BASE_UTF_BUF = ctypes.create_string_buffer(32)


def classify_key(evdev, xkb, state, base_state, evdev_code: int, active_mods: list[str]) -> dict | None:
    xkb_code = evdev_code + 8
    sym = xkb.xkb_state_key_get_one_sym(state, xkb_code)
    if sym == 0:
        sym = xkb.xkb_state_key_get_one_sym(base_state, xkb_code)
    xkb.xkb_keysym_get_name(sym, _NAME_BUF, 64)
    raw_sym_name = _NAME_BUF.value.decode("utf-8", errors="replace")

    if not raw_sym_name or raw_sym_name in ("NoSymbol", "(null)"):
        raw_code_name = evdev.libevdev_event_code_get_name(EV_KEY, evdev_code)
        code_name = raw_code_name.decode("utf-8", errors="replace") if raw_code_name else ""
        if code_name in EVDEV_FALLBACK_KEYS:
            fb = EVDEV_FALLBACK_KEYS[code_name]
            if not fb:
                return None
            return {"key": fb, "baseKey": fb, "text": "", "special": True, "printable": False}
        if code_name.startswith("KEY_"):
            pretty = code_name[4:].replace("_", " ").title().replace(" ", "")
            if pretty:
                return {"key": pretty, "baseKey": pretty, "text": "", "special": True, "printable": False}
        return None

    if raw_sym_name in IGNORED_KEYSYMS or raw_sym_name.startswith("XF86Switch_VT"):
        return None

    utf_len = xkb.xkb_state_key_get_utf8(state, xkb_code, _UTF_BUF, 32)
    utf_text = _UTF_BUF.value[:max(0, utf_len)].decode("utf-8", errors="replace")

    base_utf_len = xkb.xkb_state_key_get_utf8(base_state, xkb_code, _BASE_UTF_BUF, 32)
    base_utf_text = _BASE_UTF_BUF.value[:max(0, base_utf_len)].decode("utf-8", errors="replace")

    if raw_sym_name.startswith("F") and raw_sym_name[1:].isdigit():
        return {"key": raw_sym_name, "baseKey": raw_sym_name, "text": "", "special": True, "printable": False}

    mapped = KEYSYM_ALIASES.get(raw_sym_name, raw_sym_name)
    if mapped in SPECIAL_KEYSYMS:
        return {"key": mapped, "baseKey": mapped, "text": "", "special": True, "printable": False}

    non_shift_mods = [m for m in active_mods if m != "shift"]
    if not non_shift_mods and utf_text and all(ord(ch) >= 32 and ord(ch) != 127 for ch in utf_text):
        base_label = base_utf_text if (base_utf_text and all(ord(ch) >= 32 and ord(ch) != 127 for ch in base_utf_text)) else utf_text
        return {
            "key": utf_text,
            "baseKey": base_label,
            "text": utf_text,
            "special": False,
            "printable": True,
        }

    if len(mapped) == 1 and mapped.isalpha():
        label = mapped.upper()
    elif mapped.startswith("KP_") and len(mapped) == 4:
        label = mapped[3:]
    elif mapped.startswith("XF86"):
        label = mapped[4:].replace("_", "")
        return {"key": label, "baseKey": label, "text": "", "special": True, "printable": False}
    elif mapped.startswith("dead_"):
        label = mapped[5:]
    else:
        label = mapped

    return {"key": label, "baseKey": label, "text": "", "special": False, "printable": False}


def ordered_mods(held: dict[str, set[tuple[int, int]]]) -> list[str]:
    order = ["super", "ctrl", "alt", "shift"]
    return [m for m in order if held.get(m)]


def boottime_offset() -> float | None:
    if hasattr(time, "CLOCK_BOOTTIME"):
        try:
            return time.clock_gettime(time.CLOCK_BOOTTIME) - time.monotonic()
        except OSError:
            pass
    return None


def prune_dead_fds(
    devices: dict[str, dict],
    probed_paths: set[str],
    held_mods: dict[str, set[tuple[int, int]]],
) -> bool:
    dropped = False
    for path, info in list(devices.items()):
        fd = info["fd"]
        try:
            os.fstat(fd)
        except OSError:
            dropped = True
            devices.pop(path, None)
            probed_paths.discard(path)
            try:
                os.close(fd)
            except OSError:
                pass
            for mod_set in held_mods.values():
                stale = {item for item in mod_set if item[0] == fd}
                mod_set -= stale
    return dropped


def main() -> int:
    args = sys.argv[1:]
    check_only = "--check" in args
    enable_mouse = "--no-mouse" not in args
    enable_cursor = enable_mouse and ("--no-cursor" not in args)

    try:
        evdev, xkb = load_libs()
    except OSError as exc:
        emit({"type": "status", "ok": False, "reason": "missing_library", "detail": str(exc)})
        return 1

    devices: dict[str, dict] = {}
    probed_paths: set[str] = set()
    devices, perm_denied, total_nodes = probe_devices(
        evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
    )

    if not devices:
        reason = "permission_denied" if perm_denied > 0 else "no_devices"
        if reason == "permission_denied":
            try:
                user_name = pwd.getpwuid(os.getuid()).pw_name
                input_grp = grp.getgrnam("input")
                in_group_config = (os.getgid() == input_grp.gr_gid) or (user_name in input_grp.gr_mem)
                in_active_groups = input_grp.gr_gid in os.getgroups()
                if in_group_config and not in_active_groups:
                    reason = "relogin_required"
            except Exception:
                pass

        if reason == "relogin_required":
            detail = "Added to 'input' group, but this session was started before the change. Log out and back in (or reboot) to apply."
        elif reason == "permission_denied":
            detail = "Permission denied reading /dev/input/event*. Add your user to the input group: sudo usermod -aG input $USER"
        else:
            detail = "No keyboard or mouse input devices found under /dev/input/event*."
        emit({"type": "status", "ok": False, "reason": reason, "detail": detail, "nodes": total_nodes})
        return 0 if check_only else 1

    ctx, keymap, xkb_state, base_xkb_state, layout = build_xkb_state(xkb)
    emit({
        "type": "status",
        "ok": True,
        "devices": len(devices),
        "layout": layout,
    })

    if check_only:
        for info in devices.values():
            try:
                os.close(info["fd"])
            except OSError:
                pass
        if base_xkb_state:
            xkb.xkb_state_unref(base_xkb_state)
        if xkb_state:
            xkb.xkb_state_unref(xkb_state)
        if keymap:
            xkb.xkb_keymap_unref(keymap)
        if ctx:
            xkb.xkb_context_unref(ctx)
        return 0

    sock_path = hyprland_socket_path()
    my_uid = os.getuid()
    running = True
    start_ppid = os.getppid()
    terminal_auth_paused = False
    last_auth_check_mono = -1.0
    enter_grace_until = -1.0
    stop_rfd, stop_wfd = os.pipe()
    os.set_blocking(stop_rfd, False)
    os.set_blocking(stop_wfd, False)

    def stop_handler(_signum, _frame):
        nonlocal running
        running = False
        try:
            os.write(stop_wfd, b"x")
        except OSError:
            pass

    def reset_xkb_modifiers() -> None:
        nonlocal xkb_state
        if xkb_state and keymap:
            next_state = xkb.xkb_state_new(keymap)
            if next_state:
                xkb.xkb_state_unref(xkb_state)
                xkb_state = next_state

    def refresh_terminal_auth(now_mono: float | None = None, force: bool = False, is_repeat: bool = False) -> bool:
        nonlocal sock_path, terminal_auth_paused, last_auth_check_mono
        now = time.monotonic() if now_mono is None else now_mono
        if not force and not terminal_auth_paused and now > enter_grace_until and last_auth_check_mono >= 0.0:
            ttl = 0.25 if is_repeat else 0.16
            if (now - last_auth_check_mono) < ttl:
                return False
        if not sock_path:
            sock_path = hyprland_socket_path()
        paused_now = detect_terminal_auth(sock_path, my_uid) if sock_path else False
        last_auth_check_mono = now
        if paused_now != terminal_auth_paused:
            terminal_auth_paused = paused_now
            emit({"type": "pause", "paused": paused_now, "reason": "terminal_auth"})
        return terminal_auth_paused

    signal.signal(signal.SIGTERM, stop_handler)
    signal.signal(signal.SIGINT, stop_handler)

    held_mods: dict[str, set[tuple[int, int]]] = {
        "super": set(),
        "ctrl": set(),
        "alt": set(),
        "shift": set(),
    }
    solo_mods: set[tuple[int, int]] = set()
    last_mods: list[str] = []
    last_hotkey_seen: dict[str, tuple[float, int]] = {}

    last_probe = time.monotonic()
    last_boot_offset = boottime_offset()

    try:
        while running:
            if start_ppid > 1 and os.getppid() != start_ppid:
                break
            fd_map = {info["fd"]: info for info in devices.values()}
            watch_fds = list(fd_map.keys())
            if not watch_fds:
                time.sleep(0.5)
                devices, _, _ = probe_devices(
                    evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                )
                continue
            try:
                wait_s = 0.25 if terminal_auth_paused else 5.0
                readable, _, _ = select.select(watch_fds + [stop_rfd], [], [], wait_s)
            except InterruptedError:
                continue
            except (ValueError, OSError):
                if not running:
                    break
                if prune_dead_fds(devices, probed_paths, held_mods):
                    next_mods = ordered_mods(held_mods)
                    if next_mods != last_mods:
                        last_mods = next_mods
                        emit({"type": "mods", "mods": next_mods})
                    reset_xkb_modifiers()
                probed_paths.clear()
                devices, _, _ = probe_devices(
                    evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                )
                continue

            if not running or stop_rfd in readable:
                break

            cur_boot_offset = boottime_offset()
            if (
                cur_boot_offset is not None
                and last_boot_offset is not None
                and (cur_boot_offset - last_boot_offset) > 1.5
            ):
                last_boot_offset = cur_boot_offset
                for mod_set in held_mods.values():
                    mod_set.clear()
                solo_mods.clear()
                for info in devices.values():
                    info["tap"] = None
                    info["tool_fingers"] = 1
                if last_mods:
                    last_mods = []
                    emit({"type": "mods", "mods": []})
                reset_xkb_modifiers()
                probed_paths.clear()
                devices, _, _ = probe_devices(
                    evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                )
                refresh_terminal_auth(force=True)
                fd_map = {info["fd"]: info for info in devices.values()}
                readable = [rfd for rfd in readable if rfd in fd_map]
            elif cur_boot_offset is not None:
                last_boot_offset = cur_boot_offset

            if not readable and terminal_auth_paused:
                refresh_terminal_auth(force=True)

            for rfd in readable:
                info = fd_map.get(rfd)
                if not info:
                    continue

                while True:
                    try:
                        raw = os.read(rfd, INPUT_EVENT.size * 16)
                    except BlockingIOError:
                        break
                    except OSError as exc:
                        if exc.errno in (errno.EAGAIN, errno.EWOULDBLOCK):
                            break
                        devices.pop(info["path"], None)
                        probed_paths.discard(info["path"])
                        try:
                            os.close(rfd)
                        except OSError:
                            pass
                        for mod_set in held_mods.values():
                            stale = {item for item in mod_set if item[0] == rfd}
                            mod_set -= stale
                        next_mods = ordered_mods(held_mods)
                        if next_mods != last_mods:
                            last_mods = next_mods
                            emit({"type": "mods", "mods": next_mods})
                        if not any(held_mods.values()):
                            reset_xkb_modifiers()
                        break

                    if not raw:
                        break

                    usable = len(raw) - (len(raw) % INPUT_EVENT.size)
                    now_mono = time.monotonic()
                    for offset in range(0, usable, INPUT_EVENT.size):
                        _sec, _usec, ev_type, code, value = INPUT_EVENT.unpack_from(raw, offset)

                        if enable_mouse and (info.get("touchpad") or info.get("touchscreen")) and ev_type == EV_ABS:
                            tap = info.get("tap")
                            if tap is not None:
                                if (now_mono - tap["t0"]) > 0.28:
                                    info["tap"] = None
                                elif code in (ABS_X, ABS_MT_POSITION_X):
                                    if tap["sx"] is None:
                                        tap["sx"] = value
                                    tap["dx"] = max(tap["dx"], abs(value - tap["sx"]))
                                    if tap["dx"] / max(1, info["x_span"]) > 0.05:
                                        info["tap"] = None
                                elif code in (ABS_Y, ABS_MT_POSITION_Y):
                                    if tap["sy"] is None:
                                        tap["sy"] = value
                                    tap["dy"] = max(tap["dy"], abs(value - tap["sy"]))
                                    if tap["dy"] / max(1, info["y_span"]) > 0.05:
                                        info["tap"] = None
                            continue

                        if ev_type != EV_KEY:
                            continue

                        if enable_mouse and info.get("touchpad"):
                            if code == BTN_TOOL_DOUBLETAP:
                                info["tool_fingers"] = 2 if value == 1 else 1
                                if value == 1 and info.get("tap") is not None:
                                    info["tap"]["fingers"] = max(info["tap"]["fingers"], 2)
                                continue
                            if code == BTN_TOOL_TRIPLETAP:
                                info["tool_fingers"] = 3 if value == 1 else 1
                                if value == 1 and info.get("tap") is not None:
                                    info["tap"]["fingers"] = max(info["tap"]["fingers"], 3)
                                continue
                            if code == BTN_TOOL_FINGER:
                                if value == 1:
                                    info["tool_fingers"] = max(1, info.get("tool_fingers", 1))
                                elif value == 0:
                                    info["tool_fingers"] = 1
                                continue
                            if code == BTN_TOUCH:
                                if value == 1:
                                    info["tap"] = {
                                        "t0": now_mono,
                                        "sx": None,
                                        "sy": None,
                                        "dx": 0,
                                        "dy": 0,
                                        "fingers": max(1, info.get("tool_fingers", 1)),
                                        "phys": False,
                                    }
                                elif value == 0 and info.get("tap") is not None:
                                    tap = info["tap"]
                                    info["tap"] = None
                                    dt = now_mono - tap["t0"]
                                    moved_x = tap["dx"] / max(1, info["x_span"])
                                    moved_y = tap["dy"] / max(1, info["y_span"])
                                    if not tap["phys"] and dt <= 0.28 and moved_x <= 0.05 and moved_y <= 0.05:
                                        btn = "left"
                                        if tap["fingers"] == 2:
                                            btn = "right"
                                        elif tap["fingers"] >= 3:
                                            btn = "middle"
                                        cx, cy = (None, None)
                                        if enable_cursor:
                                            if not sock_path:
                                                sock_path = hyprland_socket_path()
                                            cx, cy = query_cursor_pos(sock_path)
                                        solo_mods.clear()
                                        last_auth_check_mono = -1.0
                                        emit({
                                            "type": "mouse",
                                            "button": btn,
                                            "mods": ordered_mods(held_mods),
                                            "x": cx,
                                            "y": cy,
                                        })
                                continue

                        if enable_mouse and info.get("touchscreen"):
                            if code == BTN_TOUCH:
                                if value == 1:
                                    info["tap"] = {
                                        "t0": now_mono,
                                        "sx": None,
                                        "sy": None,
                                        "dx": 0,
                                        "dy": 0,
                                    }
                                elif value == 0 and info.get("tap") is not None:
                                    tap = info["tap"]
                                    info["tap"] = None
                                    dt = now_mono - tap["t0"]
                                    moved_x = tap["dx"] / max(1, info["x_span"])
                                    moved_y = tap["dy"] / max(1, info["y_span"])
                                    if dt <= 0.28 and moved_x <= 0.05 and moved_y <= 0.05:
                                        cx, cy = (None, None)
                                        if enable_cursor:
                                            if not sock_path:
                                                sock_path = hyprland_socket_path()
                                            cx, cy = query_cursor_pos(sock_path)
                                        solo_mods.clear()
                                        last_auth_check_mono = -1.0
                                        emit({
                                            "type": "mouse",
                                            "button": "touch",
                                            "mods": ordered_mods(held_mods),
                                            "x": cx,
                                            "y": cy,
                                        })
                            continue

                        if code in MOUSE_BUTTONS:
                            if enable_mouse and value == 1:
                                if info.get("touchpad") and info.get("tap") is not None:
                                    info["tap"]["phys"] = True
                                cx, cy = (None, None)
                                if enable_cursor:
                                    if not sock_path:
                                        sock_path = hyprland_socket_path()
                                    cx, cy = query_cursor_pos(sock_path)
                                solo_mods.clear()
                                last_auth_check_mono = -1.0
                                emit({
                                    "type": "mouse",
                                    "button": MOUSE_BUTTONS[code],
                                    "mods": ordered_mods(held_mods),
                                    "x": cx,
                                    "y": cy,
                                })
                            continue

                        if code in MOD_KEY_CODES:
                            mod_name = MOD_KEY_CODES[code]
                            if value == 1:
                                solo_mods.clear()
                                if not any(held_mods.values()):
                                    solo_mods.add((rfd, code))
                                held_mods[mod_name].add((rfd, code))
                                xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_DOWN)
                            elif value == 0:
                                was_solo = (rfd, code) in solo_mods
                                solo_mods.discard((rfd, code))
                                held_mods[mod_name].discard((rfd, code))
                                xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_UP)
                                if was_solo and not any(held_mods.values()):
                                    if not refresh_terminal_auth(now_mono, force=(mod_name != "shift")):
                                        mod_label = MOD_DISPLAY_NAMES.get(mod_name, mod_name.title())
                                        emit({
                                            "type": "key",
                                            "code": code,
                                            "key": mod_label,
                                            "baseKey": mod_label,
                                            "text": "",
                                            "mods": [],
                                            "repeat": False,
                                            "special": True,
                                            "printable": False,
                                            "soloMod": True,
                                        })
                            next_mods = ordered_mods(held_mods)
                            if next_mods != last_mods:
                                last_mods = next_mods
                                if not refresh_terminal_auth(now_mono, force=(mod_name != "shift" and value == 1)):
                                    emit({"type": "mods", "mods": next_mods})
                            continue

                        if value == 0:
                            xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_UP)
                            continue

                        solo_mods.clear()
                        is_repeat = value == 2
                        if value == 1:
                            xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_DOWN)

                        active_mods = ordered_mods(held_mods)
                        has_cmd_mod = any(m != "shift" for m in active_mods)
                        is_enter_or_ctrl_line = (
                            code in (KEY_ENTER, KEY_KPENTER)
                            or ("ctrl" in active_mods and code in (KEY_J, KEY_M, KEY_C, KEY_D))
                        )
                        if is_enter_or_ctrl_line:
                            enter_grace_until = max(enter_grace_until, now_mono + 0.45)
                        if refresh_terminal_auth(now_mono, force=(has_cmd_mod or is_enter_or_ctrl_line), is_repeat=is_repeat):
                            continue
                        parsed = classify_key(evdev, xkb, xkb_state, base_xkb_state, code, active_mods)
                        if parsed is not None:
                            # Laptops often echo hardware hotkeys on both HID/WMI and AT keyboard nodes.
                            if not is_repeat and not active_mods and code >= 102 and parsed["special"]:
                                prev_hot = last_hotkey_seen.get(parsed["key"])
                                if prev_hot and prev_hot[1] != rfd and (now_mono - prev_hot[0]) <= 0.04:
                                    continue
                                last_hotkey_seen[parsed["key"]] = (now_mono, rfd)
                            emit({
                                "type": "key",
                                "code": code,
                                "key": parsed["key"],
                                "baseKey": parsed["baseKey"],
                                "text": parsed["text"],
                                "mods": active_mods,
                                "repeat": is_repeat,
                                "special": parsed["special"],
                                "printable": parsed["printable"],
                            })

            now = time.monotonic()
            if running and now - last_probe >= 5.0:
                last_probe = now
                devices, _, _ = probe_devices(
                    evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                )
                if len(last_hotkey_seen) > 32:
                    last_hotkey_seen = {
                        k: v for k, v in last_hotkey_seen.items() if (now - v[0]) <= 1.0
                    }
    finally:
        for pipe_fd in (stop_rfd, stop_wfd):
            try:
                os.close(pipe_fd)
            except OSError:
                pass
        for info in devices.values():
            try:
                os.close(info["fd"])
            except OSError:
                pass
        if base_xkb_state:
            xkb.xkb_state_unref(base_xkb_state)
        if xkb_state:
            xkb.xkb_state_unref(xkb_state)
        if keymap:
            xkb.xkb_keymap_unref(keymap)
        if ctx:
            xkb.xkb_context_unref(ctx)

    return 0


if __name__ == "__main__":
    sys.exit(main())
