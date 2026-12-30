#!/usr/bin/env python3
"""
evdev + xkbcommon input reader for OmaKeyCastr (io.github.quitefoundry.omakeycastr).

Reads keyboard and pointer events directly when read access exists, or through
the minimal session-scoped keycastr-evdev-helper.py via pkexec when explicitly
authorized by the user for a casting session. Resolves key symbols via
libxkbcommon using Hyprland's active layout, queries Hyprland's UNIX socket for
pointer click coordinates, and emits single-line JSON events to stdout without
persisting any input to disk.
"""

from __future__ import annotations

import ctypes
import errno
import fcntl
import glob
import hashlib
import json
import os
import re
import secrets
import select
import signal
import socket
import stat
import struct
import subprocess
import sys
import tempfile
import termios
import time

SYSTEM_HELPER_PATH = "/usr/lib/omakeycastr/keycastr-evdev-helper.py"
SYSTEM_PYTHON_PATH = "/usr/bin/python3"
SYSTEM_PKEXEC_PATH = "/usr/bin/pkexec"

FRAME_DEVICE = struct.Struct("<cHBBBii")
FRAME_EVENT = struct.Struct(f"<cH{struct.calcsize('llHHI')}s")
FRAME_DEV_ID = struct.Struct("<cH")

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


def load_libs(need_evdev: bool = True):
    evdev = None
    if need_evdev:
        evdev = ctypes.CDLL("libevdev.so.2")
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

    xkb = ctypes.CDLL("libxkbcommon.so.0")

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
    xkb.xkb_keymap_min_keycode.argtypes = [ctypes.c_void_p]
    xkb.xkb_keymap_min_keycode.restype = ctypes.c_uint32
    xkb.xkb_keymap_max_keycode.argtypes = [ctypes.c_void_p]
    xkb.xkb_keymap_max_keycode.restype = ctypes.c_uint32
    xkb.xkb_keymap_num_layouts.argtypes = [ctypes.c_void_p]
    xkb.xkb_keymap_num_layouts.restype = ctypes.c_uint32
    xkb.xkb_keymap_layout_get_name.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    xkb.xkb_keymap_layout_get_name.restype = ctypes.c_char_p
    xkb.xkb_keymap_num_layouts_for_key.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    xkb.xkb_keymap_num_layouts_for_key.restype = ctypes.c_uint32
    xkb.xkb_keymap_num_levels_for_key.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32]
    xkb.xkb_keymap_num_levels_for_key.restype = ctypes.c_uint32
    xkb.xkb_keymap_key_get_syms_by_level.argtypes = [
        ctypes.c_void_p,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.POINTER(ctypes.POINTER(ctypes.c_uint32)),
    ]
    xkb.xkb_keymap_key_get_syms_by_level.restype = ctypes.c_int
    xkb.xkb_state_update_mask.argtypes = [
        ctypes.c_void_p,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.c_uint32,
        ctypes.c_uint32,
    ]
    xkb.xkb_state_update_mask.restype = ctypes.c_uint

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


def _hypr_query_json(sock_path: str, cmd: bytes, timeout: float = 0.06) -> dict | None:
    if not sock_path:
        return None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(timeout)
            s.connect(sock_path)
            s.sendall(cmd)
            buf = bytearray()
            while len(buf) < (1 << 20):
                chunk = s.recv(65536)
                if not chunk:
                    break
                buf.extend(chunk)
        parsed = json.loads(buf.decode("utf-8", errors="ignore"))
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
                    proc_uid = entry.stat(follow_symlinks=False).st_uid
                    # sudo/su/passwd/pkexec are setuid root (euid 0); still strictly
                    # gated below by user-owned pts_echo_off, pgrp==tpgid, and active window ancestry.
                    if proc_uid != uid and proc_uid != 0:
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


def query_hyprland_option_strict(option: str) -> tuple[bool, str]:
    if not option or not re.fullmatch(r"[A-Za-z0-9_:.-]+", option):
        return (False, "")
    data = _hypr_query_json(hyprland_socket_path(), f"j/getoption {option}".encode("utf-8"), timeout=0.35)
    if not data or "str" not in data:
        return (False, "")
    value = str(data.get("str") or "").strip()
    if value == "[[EMPTY]]":
        value = ""
    return (True, value)


def query_hyprland_option(option: str) -> str:
    ok, value = query_hyprland_option_strict(option)
    return value if ok else ""


SAFE_BARE_COMMAND_KEYSYMS = {
    "Escape",
    "Print",
    "XF86AudioRaiseVolume",
    "XF86AudioLowerVolume",
    "XF86AudioMute",
    "XF86AudioMicMute",
    "XF86AudioPlay",
    "XF86AudioPause",
    "XF86AudioNext",
    "XF86AudioPrev",
    "XF86AudioStop",
    "XF86MonBrightnessUp",
    "XF86MonBrightnessDown",
    "XF86KbdBrightnessUp",
    "XF86KbdBrightnessDown",
    "XF86KbdLightOnOff",
    "XF86Display",
    "XF86WebCam",
    "XF86RFKill",
    "XF86WLAN",
    "XF86Bluetooth",
    "XF86TouchpadToggle",
    "XF86TouchpadOn",
    "XF86TouchpadOff",
    "XF86Fn",
    "XF86Fn_Esc",
} | {f"F{i}" for i in range(1, 25)} | {f"XF86Switch_VT_{i}" for i in range(1, 13)}

TEXT_ALTERING_KEYSYMS = {
    "ISO_Level3_Shift", "ISO_Level3_Latch", "ISO_Level3_Lock",
    "ISO_Level5_Shift", "ISO_Level5_Latch", "ISO_Level5_Lock",
    "Mode_switch", "Multi_key",
    "ISO_Next_Group", "ISO_Prev_Group", "ISO_First_Group", "ISO_Last_Group",
    "ISO_Group_Shift", "ISO_Group_Latch", "ISO_Group_Lock",
    "ISO_Next_Group_Lock", "ISO_Prev_Group_Lock",
    "Alt_R", "Meta_R",
}

CTRL_SYMS = {"Control_L", "Control_R"}
LALT_SYMS = {"Alt_L"}
SUPER_SYMS = {"Super_L", "Super_R"}
SHIFT_SYMS = {"Shift_L", "Shift_R"}
BENIGN_MOD_ALIASES = {"NoSymbol", "Meta_L", "Hyper_L", "Hyper_R"}


def query_hyprland_keyboards() -> list[dict] | None:
    data = _hypr_query_json(hyprland_socket_path(), b"j/devices", timeout=0.35)
    if not data:
        return None
    kbds = data.get("keyboards")
    return kbds if isinstance(kbds, list) else None


def _is_printable_utf8(text: str) -> bool:
    return bool(text) and all(ord(ch) >= 32 and ord(ch) != 127 for ch in text)


def _syms_for_level(xkb, keymap, kc: int, layout_idx: int, level_idx: int, buf) -> list[str]:
    syms_ptr = ctypes.POINTER(ctypes.c_uint32)()
    count = xkb.xkb_keymap_key_get_syms_by_level(keymap, kc, layout_idx, level_idx, ctypes.byref(syms_ptr))
    out: list[str] = []
    for i in range(max(0, count)):
        xkb.xkb_keysym_get_name(syms_ptr[i], buf, 64)
        name = buf.value.decode("utf-8", errors="replace")
        if name:
            out.append(name)
    return out


def analyze_keymap_safety(xkb, keymap) -> dict | None:
    """Compute per-keycode safety sets directly from a compiled xkb_keymap."""
    num_layouts = xkb.xkb_keymap_num_layouts(keymap)
    if num_layouts <= 0:
        return None
    min_kc = xkb.xkb_keymap_min_keycode(keymap)
    max_kc = xkb.xkb_keymap_max_keycode(keymap)
    if max_kc < min_kc or (max_kc - min_kc) > 2048:
        return None

    name_buf = ctypes.create_string_buffer(64)
    utf_buf = ctypes.create_string_buffer(32)

    layout_names: list[str] = []
    for g in range(num_layouts):
        raw_name = xkb.xkb_keymap_layout_get_name(keymap, g)
        lname = raw_name.decode("utf-8", errors="replace").strip() if raw_name else ""
        if not lname:
            return None
        layout_names.append(lname)

    ctrl_kcs: set[int] = set()
    lalt_kcs: set[int] = set()
    super_kcs: set[int] = set()
    shift_kcs: set[int] = set()
    bare_kcs: set[int] = set()
    blocked_hold_kcs: set[int] = set()
    has_text_level3_or_5 = False

    # First pass: inspect every keysym at every layout & level of every keycode.
    key_classes: dict[int, set[str]] = {}
    for kc in range(min_kc, max_kc + 1):
        n_lay = xkb.xkb_keymap_num_layouts_for_key(keymap, kc)
        if n_lay <= 0:
            continue
        classes: set[str] = set()
        saw_text_altering = False
        all_levels_bare_safe = True
        for g in range(n_lay):
            n_lvl = xkb.xkb_keymap_num_levels_for_key(keymap, kc, g)
            if n_lvl <= 0:
                all_levels_bare_safe = False
                continue
            for lvl in range(n_lvl):
                syms = _syms_for_level(xkb, keymap, kc, g, lvl, name_buf)
                if not syms:
                    continue
                for sym in syms:
                    if sym in TEXT_ALTERING_KEYSYMS or sym.startswith("dead_"):
                        saw_text_altering = True
                    if lvl >= 2 and sym not in SAFE_BARE_COMMAND_KEYSYMS and sym not in BENIGN_MOD_ALIASES and sym not in CTRL_SYMS and sym not in LALT_SYMS and sym not in SUPER_SYMS and sym not in SHIFT_SYMS and sym not in TEXT_ALTERING_KEYSYMS:
                        # A key actually defines a level >= 3 symbol (e.g. AltGr/@/€/dead key).
                        has_text_level3_or_5 = True
                    if sym in CTRL_SYMS:
                        classes.add("ctrl")
                    elif sym in LALT_SYMS:
                        classes.add("lalt")
                    elif sym in SUPER_SYMS:
                        classes.add("super")
                    elif sym in SHIFT_SYMS:
                        classes.add("shift")
                    elif sym in BENIGN_MOD_ALIASES:
                        pass
                    else:
                        classes.add("other")
                    if sym not in SAFE_BARE_COMMAND_KEYSYMS and sym != "NoSymbol":
                        all_levels_bare_safe = False
        if saw_text_altering:
            blocked_hold_kcs.add(kc)
            continue
        if classes == {"ctrl"}:
            ctrl_kcs.add(kc)
        elif classes == {"lalt"}:
            lalt_kcs.add(kc)
        elif classes == {"super"}:
            super_kcs.add(kc)
        elif classes == {"shift"}:
            shift_kcs.add(kc)
        elif len(classes & {"ctrl", "lalt", "super", "shift"}) > 0:
            # Hybrid/ambiguous modifier mapping -> never emit as shortcut mod, suppress while held.
            blocked_hold_kcs.add(kc)
        elif all_levels_bare_safe and "other" in classes:
            bare_kcs.add(kc)
        key_classes[kc] = classes

    # Second pass: verify candidate shortcut modifiers and bare keys do not produce printable UTF-8 text.
    candidate_mods = ctrl_kcs | lalt_kcs | super_kcs
    for g in range(num_layouts):
        base_st = xkb.xkb_state_new(keymap)
        if not base_st:
            return None
        try:
            xkb.xkb_state_update_mask(base_st, 0, 0, 0, 0, 0, g)
            bare_utf: dict[int, str] = {}
            for kc in range(min_kc, max_kc + 1):
                ln = xkb.xkb_state_key_get_utf8(base_st, kc, utf_buf, 32)
                u = utf_buf.value[:max(0, ln)].decode("utf-8", errors="replace")
                bare_utf[kc] = u
                if kc in bare_kcs and _is_printable_utf8(u):
                    bare_kcs.discard(kc)
        finally:
            xkb.xkb_state_unref(base_st)

        for m_kc in list(candidate_mods):
            st = xkb.xkb_state_new(keymap)
            if not st:
                return None
            try:
                xkb.xkb_state_update_mask(st, 0, 0, 0, 0, 0, g)
                xkb.xkb_state_update_key(st, m_kc, XKB_KEY_DOWN)
                produces_text = False
                for k_kc in range(min_kc, max_kc + 1):
                    if k_kc == m_kc:
                        continue
                    ln = xkb.xkb_state_key_get_utf8(st, k_kc, utf_buf, 32)
                    u_with = utf_buf.value[:max(0, ln)].decode("utf-8", errors="replace")
                    if _is_printable_utf8(u_with) and u_with != bare_utf.get(k_kc, ""):
                        produces_text = True
                        break
                if produces_text:
                    ctrl_kcs.discard(m_kc)
                    lalt_kcs.discard(m_kc)
                    super_kcs.discard(m_kc)
                    candidate_mods.discard(m_kc)
                    blocked_hold_kcs.add(m_kc)
            finally:
                xkb.xkb_state_unref(st)

    non_us = num_layouts > 1 or any("English (US)" not in n for n in layout_names)
    return {
        "ctrl": ctrl_kcs,
        "lalt": lalt_kcs,
        "super": super_kcs,
        "shift": shift_kcs,
        "bare": bare_kcs,
        "blocked_hold": blocked_hold_kcs,
        "block_ctrl_alt": bool(non_us or has_text_level3_or_5),
        "layout_names": layout_names,
    }


def _policy_digest(device_snapshots: list[tuple], body: dict) -> str:
    canonical = json.dumps(
        {"devices": device_snapshots, "policy": body},
        sort_keys=True,
        separators=(",", ":"),
    ).encode("utf-8")
    return hashlib.sha256(canonical).hexdigest()


_KEYMAP_SAFETY_CACHE: dict[tuple[str, str, str, str, str], dict] = {}


def compute_socket2_safety_policy(xkb) -> tuple[dict, str]:
    """Compute intersection of safe shortcut keycodes across ALL attached Hyprland keyboards."""
    kb_file_ok, kb_file = query_hyprland_option_strict("input:kb_file")
    if not kb_file_ok:
        return ({"type": "socket2_policy", "safe": False, "reason": "kb_file_query_failed"}, "")
    if kb_file:
        return ({"type": "socket2_policy", "safe": False, "reason": "custom_kb_file"}, "")

    keyboards = query_hyprland_keyboards()
    if not keyboards:
        return ({"type": "socket2_policy", "safe": False, "reason": "devices_unavailable"}, "")

    specs: set[tuple[str, str, str, str, str]] = set()
    active_checks: list[tuple[tuple[str, str, str, str, str], int, str]] = []
    device_snapshots_set: set[tuple[str, str, str, str, str, int, str]] = set()
    device_layouts: dict[str, str] = {}
    for kb in keyboards:
        if not isinstance(kb, dict):
            return ({"type": "socket2_policy", "safe": False, "reason": "invalid_device_entry"}, "")
        dev_kb_file = kb.get("kb_file")
        if dev_kb_file is not None and not isinstance(dev_kb_file, str):
            return ({"type": "socket2_policy", "safe": False, "reason": "invalid_device_kb_file"}, "")
        if isinstance(dev_kb_file, str) and dev_kb_file.strip() and dev_kb_file.strip() != "[[EMPTY]]":
            return ({"type": "socket2_policy", "safe": False, "reason": "custom_device_kb_file"}, "")
        for field in ("name", "rules", "model", "layout", "variant", "options", "active_keymap"):
            val = kb.get(field)
            if val is not None and not isinstance(val, str):
                return ({"type": "socket2_policy", "safe": False, "reason": f"invalid_{field}"}, "")
        kb_name = str(kb.get("name") or "").strip()
        rules = str(kb.get("rules") or "").strip()
        model = str(kb.get("model") or "").strip()
        layout = str(kb.get("layout") or "").strip()
        variant = str(kb.get("variant") or "").strip()
        options = str(kb.get("options") or "").strip()
        if not layout or layout == "[[EMPTY]]":
            return ({"type": "socket2_policy", "safe": False, "reason": "missing_keyboard_layout"}, "")
        active_idx = kb.get("active_layout_index")
        if isinstance(active_idx, bool) or not isinstance(active_idx, int) or active_idx < 0:
            return ({"type": "socket2_policy", "safe": False, "reason": "unknown_active_layout"}, "")
        active_keymap = str(kb.get("active_keymap") or "").strip()
        if not active_keymap or active_keymap in ("[[EMPTY]]", "(unnamed)") or active_keymap.casefold() == "unknown":
            return ({"type": "socket2_policy", "safe": False, "reason": "unknown_active_keymap"}, "")
        if kb_name:
            device_layouts[kb_name] = active_keymap
        spec = (rules, model, layout, variant, options)
        specs.add(spec)
        active_checks.append((spec, active_idx, active_keymap))
        device_snapshots_set.add((rules, model, layout, variant, options, active_idx, active_keymap))

    ctrl_all: set[int] | None = None
    lalt_all: set[int] | None = None
    super_all: set[int] | None = None
    shift_all: set[int] | None = None
    bare_all: set[int] | None = None
    blocked_union: set[int] = set()
    block_ctrl_alt = False
    layout_names_by_spec: dict[tuple[str, str, str, str, str], list[str]] = {}
    ctx = None
    try:
        for spec in sorted(specs):
            res = _KEYMAP_SAFETY_CACHE.get(spec)
            if res is None:
                if ctx is None:
                    ctx = xkb.xkb_context_new(0)
                    if not ctx:
                        return ({"type": "socket2_policy", "safe": False, "reason": "xkb_context_failed"}, "")
                rules, model, layout, variant, options = spec
                names = XkbRuleNames(
                    rules.encode("utf-8") if rules else None,
                    model.encode("utf-8") if model else None,
                    layout.encode("utf-8"),
                    variant.encode("utf-8") if variant else None,
                    options.encode("utf-8") if options else None,
                )
                keymap = xkb.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0)
                if not keymap:
                    return ({"type": "socket2_policy", "safe": False, "reason": "keymap_compile_failed"}, "")
                try:
                    res = analyze_keymap_safety(xkb, keymap)
                finally:
                    xkb.xkb_keymap_unref(keymap)
                if res is None:
                    return ({"type": "socket2_policy", "safe": False, "reason": "keymap_analysis_failed"}, "")
                if len(_KEYMAP_SAFETY_CACHE) >= 16:
                    _KEYMAP_SAFETY_CACHE.clear()
                _KEYMAP_SAFETY_CACHE[spec] = res
            layout_names_by_spec[spec] = res["layout_names"]
            if ctrl_all is None:
                ctrl_all = set(res["ctrl"])
                lalt_all = set(res["lalt"])
                super_all = set(res["super"])
                shift_all = set(res["shift"])
                bare_all = set(res["bare"])
            else:
                ctrl_all &= res["ctrl"]
                lalt_all &= res["lalt"]
                super_all &= res["super"]
                shift_all &= res["shift"]
                bare_all &= res["bare"]
            blocked_union |= res["blocked_hold"]
            block_ctrl_alt = block_ctrl_alt or res["block_ctrl_alt"]
    finally:
        if ctx:
            xkb.xkb_context_unref(ctx)

    for spec, active_idx, active_keymap in active_checks:
        lnames = layout_names_by_spec.get(spec) or []
        if active_idx >= len(lnames):
            return ({"type": "socket2_policy", "safe": False, "reason": "active_layout_out_of_range"}, "")
        if active_keymap.casefold() != lnames[active_idx].casefold():
            return ({"type": "socket2_policy", "safe": False, "reason": "active_keymap_mismatch"}, "")

    # Always keep Right Alt (xkb 108 / evdev 100) out of shortcut mods and in blocked_hold.
    safe_ctrl = sorted((ctrl_all or set()) - blocked_union - {108})
    safe_lalt = sorted((lalt_all or set()) - blocked_union - {108})
    safe_super = sorted((super_all or set()) - blocked_union - {108})
    safe_shift = sorted((shift_all or set()) - blocked_union - {108})
    safe_bare = sorted((bare_all or set()) - blocked_union - {108})
    blocked_hold = sorted(blocked_union | {108})

    body = {
        "ctrl": safe_ctrl,
        "lalt": safe_lalt,
        "super": safe_super,
        "shift": safe_shift,
        "blocked_hold": blocked_hold,
        "bare": safe_bare,
        "block_ctrl_alt": block_ctrl_alt,
    }
    sig = _policy_digest(sorted(device_snapshots_set), body)
    return (
        {
            "type": "socket2_policy",
            "safe": True,
            "sig": sig,
            "deviceLayouts": device_layouts,
            **body,
        },
        sig,
    )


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
        if evdev is None:
            return None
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


def _is_root_immutable_chain(path: str, allow_leaf_symlink: bool = False) -> bool:
    if not path.startswith("/"):
        return False
    parts = [p for p in path.split("/") if p]
    cur = "/"
    try:
        root_st = os.lstat(cur)
        if root_st.st_uid != 0 or (root_st.st_mode & 0o022):
            return False
    except OSError:
        return False
    for idx, part in enumerate(parts):
        cur = os.path.join(cur, part)
        is_leaf = idx == (len(parts) - 1)
        try:
            st = os.lstat(cur)
        except OSError:
            return False
        if stat.S_ISLNK(st.st_mode):
            if not (is_leaf and allow_leaf_symlink):
                return False
            if st.st_uid != 0:
                return False
            resolved = os.path.realpath(cur)
            return _is_root_immutable_chain(resolved, allow_leaf_symlink=False)
        if st.st_uid != 0 or (st.st_mode & 0o022):
            return False
        if is_leaf:
            if not stat.S_ISREG(st.st_mode):
                return False
        elif not stat.S_ISDIR(st.st_mode):
            return False
    return True


def verify_system_helper(path: str = SYSTEM_HELPER_PATH) -> bool:
    return path == SYSTEM_HELPER_PATH and _is_root_immutable_chain(path, allow_leaf_symlink=False)


def verify_system_binary(path: str) -> bool:
    return _is_root_immutable_chain(path, allow_leaf_symlink=True)


def close_direct_devices(devices: dict[str, dict], probed_paths: set[str]) -> None:
    for path, info in list(devices.items()):
        fd = info.get("fd")
        if isinstance(fd, int) and fd >= 0:
            try:
                os.close(fd)
            except OSError:
                pass
        devices.pop(path, None)
    probed_paths.clear()


def stop_helper(helper_proc: subprocess.Popen | None) -> None:
    if helper_proc is None:
        return
    try:
        if helper_proc.stdin and not helper_proc.stdin.closed:
            try:
                os.write(helper_proc.stdin.fileno(), b"Q")
            except OSError:
                pass
            try:
                helper_proc.stdin.close()
            except OSError:
                pass
    except Exception:
        pass
    try:
        helper_proc.wait(timeout=0.5)
    except subprocess.TimeoutExpired:
        try:
            helper_proc.terminate()
            helper_proc.wait(timeout=0.5)
        except Exception:
            try:
                helper_proc.kill()
            except Exception:
                pass
    except Exception:
        pass
    try:
        if helper_proc.stdout and not helper_proc.stdout.closed:
            helper_proc.stdout.close()
    except OSError:
        pass


def main() -> int:
    args = sys.argv[1:]
    check_only = "--check" in args
    hyprland_bus = "--hyprland-bus" in args
    enable_mouse = (not hyprland_bus) and ("--no-mouse" not in args)
    enable_cursor = enable_mouse and ("--no-cursor" not in args)
    allow_pkexec = (not hyprland_bus) and ("--allow-pkexec" in args)
    control_stdin = hyprland_bus or ("--control-stdin" in args)
    host_paused = "--start-paused" in args

    try:
        evdev, xkb = load_libs(need_evdev=(not hyprland_bus))
    except OSError as exc:
        emit({"type": "status", "ok": False, "reason": "missing_library", "detail": str(exc)})
        return 1

    devices: dict[str, dict] = {}
    probed_paths: set[str] = set()
    perm_denied = 0
    total_nodes = 0
    use_helper = False
    helper_proc: subprocess.Popen | None = None
    helper_devices: dict[int, dict] = {}
    helper_buf = bytearray()
    helper_ok = (
        verify_system_helper(SYSTEM_HELPER_PATH)
        and verify_system_binary(SYSTEM_PYTHON_PATH)
        and verify_system_binary(SYSTEM_PKEXEC_PATH)
    )

    if not hyprland_bus:
        devices, perm_denied, total_nodes = probe_devices(
            evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
        )

        if not devices and perm_denied > 0:
            if not helper_ok:
                emit({
                    "type": "status",
                    "ok": False,
                    "reason": "helper_not_installed",
                    "evdevAvailable": False,
                    "helperInstalled": False,
                    "detail": f"System-owned helper not installed or failed ownership verification: {SYSTEM_HELPER_PATH}",
                    "nodes": total_nodes,
                })
                return 0 if check_only else 1
            if check_only or not allow_pkexec:
                emit({
                    "type": "status",
                    "ok": False,
                    "reason": "pkexec_required",
                    "evdevAvailable": False,
                    "helperInstalled": True,
                    "detail": "Session-scoped authorization (pkexec) will be requested for optional mouse/touch capture.",
                    "nodes": total_nodes,
                })
                return 0 if check_only else 1
            use_helper = True
        elif not devices:
            emit({
                "type": "status",
                "ok": False,
                "reason": "no_devices",
                "evdevAvailable": False,
                "helperInstalled": helper_ok,
                "detail": "No keyboard or mouse input devices found under /dev/input/event*.",
                "nodes": total_nodes,
            })
            return 0 if check_only else 1

    if check_only:
        layout = query_hyprland_option("input:kb_layout") or "us"
        emit({
            "type": "status",
            "ok": True,
            "devices": len(devices),
            "layout": layout,
            "mode": "direct",
            "evdevAvailable": True,
            "helperInstalled": helper_ok,
        })
        close_direct_devices(devices, probed_paths)
        return 0

    ctx, keymap, xkb_state, base_xkb_state, layout = build_xkb_state(xkb)

    policy_sig = ""
    fifo_dir = ""
    fifo_path = ""
    fifo_rfd = -1
    fifo_hs = ""
    fifo_owner_tok = ""
    fifo_owner_gen = 0
    fifo_last_seq = 0
    fifo_ready = False
    fifo_created_at = 0.0
    fifo_buf = bytearray()
    last_bus_sig = ""
    last_bus_stamp = -1
    last_bus_at = 0.0

    F_GETPIPE_SZ = 1032
    MIN_PIPE_SZ = 16384

    def unlink_private_fifo_path() -> None:
        nonlocal fifo_dir, fifo_path
        if fifo_path:
            try:
                os.unlink(fifo_path)
            except OSError:
                pass
            fifo_path = ""
        if fifo_dir:
            try:
                os.rmdir(fifo_dir)
            except OSError:
                pass
            fifo_dir = ""

    def close_private_fifo() -> None:
        nonlocal fifo_rfd, fifo_hs, fifo_owner_tok, fifo_owner_gen, fifo_last_seq, fifo_ready, fifo_created_at
        unlink_private_fifo_path()
        if fifo_rfd >= 0:
            try:
                os.close(fifo_rfd)
            except OSError:
                pass
            fifo_rfd = -1
        fifo_hs = ""
        fifo_owner_tok = ""
        fifo_owner_gen = 0
        fifo_last_seq = 0
        fifo_ready = False
        fifo_created_at = 0.0
        fifo_buf.clear()

    def open_private_fifo() -> tuple[str, str] | None:
        nonlocal fifo_dir, fifo_path, fifo_rfd, fifo_hs, fifo_owner_tok, fifo_owner_gen, fifo_last_seq, fifo_ready, fifo_created_at
        close_private_fifo()
        xdg = os.environ.get("XDG_RUNTIME_DIR", "")
        if not xdg or not xdg.startswith("/"):
            return None
        tmp_dir = ""
        tmp_path = ""
        rfd = -1
        try:
            st_xdg = os.lstat(xdg)
            if not stat.S_ISDIR(st_xdg.st_mode) or st_xdg.st_uid != os.getuid() or (st_xdg.st_mode & 0o077):
                return None
            tmp_dir = tempfile.mkdtemp(prefix="omakeycastr-", dir=xdg)
            os.chmod(tmp_dir, 0o700)
            tmp_path = os.path.join(tmp_dir, "k")
            os.mkfifo(tmp_path, 0o600)
            rfd = os.open(tmp_path, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW | os.O_CLOEXEC)
            st_f = os.fstat(rfd)
            if not stat.S_ISFIFO(st_f.st_mode) or st_f.st_uid != os.getuid() or (st_f.st_mode & 0o077):
                raise OSError("FIFO verification failed")
            pipe_sz = fcntl.fcntl(rfd, F_GETPIPE_SZ)
            if pipe_sz < MIN_PIPE_SZ:
                raise OSError("FIFO pipe buffer too small")
            hs = secrets.token_hex(16)
        except OSError:
            if rfd >= 0:
                try:
                    os.close(rfd)
                except OSError:
                    pass
            if tmp_path:
                try:
                    os.unlink(tmp_path)
                except OSError:
                    pass
            if tmp_dir:
                try:
                    os.rmdir(tmp_dir)
                except OSError:
                    pass
            return None
        fifo_dir = tmp_dir
        fifo_path = tmp_path
        fifo_rfd = rfd
        fifo_hs = hs
        fifo_owner_tok = ""
        fifo_owner_gen = 0
        fifo_last_seq = 0
        fifo_ready = False
        fifo_created_at = time.monotonic()
        fifo_buf.clear()
        return (fifo_path, hs)

    def emit_bus_policy_with_fifo(policy: dict, computed_sig: str, nonce: str = "") -> None:
        nonlocal policy_sig
        if policy.get("safe") is True and computed_sig:
            transport = open_private_fifo()
            if transport is None:
                close_private_fifo()
                policy_sig = ""
                fail = {"type": "socket2_policy", "safe": False, "reason": "private_transport_unavailable"}
                if nonce:
                    fail["nonce"] = nonce
                emit(fail)
                return
            policy_sig = computed_sig
            payload = {**policy, "fifo": transport[0], "hs": transport[1]}
            if nonce:
                payload["nonce"] = nonce
            emit(payload)
            return
        close_private_fifo()
        policy_sig = ""
        if nonce:
            policy["nonce"] = nonce
        emit(policy)

    if hyprland_bus:
        emit({
            "type": "status",
            "ok": True,
            "devices": 1,
            "layout": layout,
            "mode": "hyprland-bus",
            "helperInstalled": helper_ok,
        })
        if not host_paused:
            policy, computed_sig = compute_socket2_safety_policy(xkb)
            emit_bus_policy_with_fifo(policy, computed_sig)
    elif not use_helper:
        if host_paused:
            close_direct_devices(devices, probed_paths)
        emit({
            "type": "status",
            "ok": True,
            "devices": len(devices),
            "layout": layout,
            "mode": "direct",
            "evdevAvailable": True,
            "helperInstalled": helper_ok,
        })
    else:
        helper_cmd = [SYSTEM_PKEXEC_PATH, SYSTEM_PYTHON_PATH, "-I", "-B", SYSTEM_HELPER_PATH]
        if not enable_mouse:
            helper_cmd.append("--no-mouse")
        if host_paused:
            helper_cmd.append("--start-paused")
        try:
            helper_proc = subprocess.Popen(
                helper_cmd,
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                close_fds=True,
                bufsize=0,
            )
            os.set_blocking(helper_proc.stdout.fileno(), False)
        except OSError as exc:
            emit({"type": "status", "ok": False, "reason": "auth_cancelled", "detail": str(exc)})
            if base_xkb_state:
                xkb.xkb_state_unref(base_xkb_state)
            if xkb_state:
                xkb.xkb_state_unref(xkb_state)
            if keymap:
                xkb.xkb_keymap_unref(keymap)
            if ctx:
                xkb.xkb_context_unref(ctx)
            return 1

    sock_path = hyprland_socket_path()
    my_uid = os.getuid()
    running = True
    helper_ready = not use_helper
    start_ppid = os.getppid()
    terminal_auth_paused = False
    last_auth_check_mono = -1.0
    enter_grace_until = -1.0
    stop_rfd, stop_wfd = os.pipe()
    os.set_blocking(stop_rfd, False)
    os.set_blocking(stop_wfd, False)
    ctrl_fd = sys.stdin.fileno() if control_stdin else -1
    ctrl_buf = bytearray()
    if ctrl_fd >= 0:
        try:
            os.set_blocking(ctrl_fd, False)
        except OSError:
            ctrl_fd = -1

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
        # Never deadlock on host_paused when terminal_auth itself caused the pause:
        # keep polling so exit from sudo/ssh/etc. always emits paused:false.
        if host_paused and not terminal_auth_paused:
            return True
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

    def clear_input_state() -> None:
        nonlocal last_mods
        for mod_set in held_mods.values():
            mod_set.clear()
        solo_mods.clear()
        for info in devices.values():
            info["tap"] = None
            info["tool_fingers"] = 1
        for info in helper_devices.values():
            info["tap"] = None
            info["tool_fingers"] = 1
        if last_mods:
            last_mods = []
            emit({"type": "mods", "mods": []})
        reset_xkb_modifiers()

    def set_host_paused(next_paused: bool) -> None:
        nonlocal host_paused, last_probe, last_auth_check_mono
        if next_paused == host_paused:
            return
        host_paused = next_paused
        clear_input_state()
        if not host_paused:
            last_auth_check_mono = -1.0
        if hyprland_bus:
            if host_paused:
                close_private_fifo()
            return
        if host_paused:
            if use_helper and helper_proc and helper_proc.stdin and not helper_proc.stdin.closed:
                try:
                    os.write(helper_proc.stdin.fileno(), b"P")
                except OSError:
                    pass
            elif not use_helper:
                close_direct_devices(devices, probed_paths)
        else:
            if use_helper and helper_proc and helper_proc.stdin and not helper_proc.stdin.closed:
                try:
                    os.write(helper_proc.stdin.fileno(), b"R")
                except OSError:
                    pass
            elif not use_helper:
                probed_paths.clear()
                probe_devices(evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse)
                last_probe = time.monotonic()

    bus_info = {"mouse": False, "touchpad": False, "touchscreen": False}

    def emit_socket2_policy(force: bool = False, nonce: str = "") -> None:
        if not hyprland_bus:
            return
        policy, new_sig = compute_socket2_safety_policy(xkb)
        if not force:
            if fifo_rfd < 0 or not fifo_ready:
                emit_bus_policy_with_fifo(policy, new_sig, nonce=nonce)
                return
            if policy.get("safe") is True and new_sig and new_sig == policy_sig:
                ack = {"type": "socket2_policy_ack", "safe": True, "sig": new_sig}
                if nonce:
                    ack["nonce"] = nonce
                emit(ack)
                return
        emit_bus_policy_with_fifo(policy, new_sig, nonce=nonce)

    def reload_keymap() -> None:
        nonlocal ctx, keymap, xkb_state, base_xkb_state, layout
        _KEYMAP_SAFETY_CACHE.clear()
        new_ctx, new_km, new_st, new_bst, new_layout = build_xkb_state(xkb)
        if new_ctx and new_km and new_st and new_bst:
            if base_xkb_state:
                xkb.xkb_state_unref(base_xkb_state)
            if xkb_state:
                xkb.xkb_state_unref(xkb_state)
            if keymap:
                xkb.xkb_keymap_unref(keymap)
            if ctx:
                xkb.xkb_context_unref(ctx)
            ctx, keymap, xkb_state, base_xkb_state, layout = new_ctx, new_km, new_st, new_bst, new_layout
            clear_input_state()
            emit({
                "type": "status",
                "ok": True,
                "devices": 1 if hyprland_bus else len(devices),
                "layout": layout,
                "mode": "hyprland-bus" if hyprland_bus else ("pkexec" if use_helper else "direct"),
            })
        if not (hyprland_bus and host_paused):
            emit_socket2_policy(force=True)

    def process_event(info: dict, src_key: int, ev_type: int, code: int, value: int, now_mono: float) -> None:
        nonlocal sock_path, last_auth_check_mono, last_mods, enter_grace_until
        if host_paused:
            return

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
            return

        if ev_type != EV_KEY:
            return

        if enable_mouse and info.get("touchpad"):
            if code == BTN_TOOL_DOUBLETAP:
                info["tool_fingers"] = 2 if value == 1 else 1
                if value == 1 and info.get("tap") is not None:
                    info["tap"]["fingers"] = max(info["tap"]["fingers"], 2)
                return
            if code == BTN_TOOL_TRIPLETAP:
                info["tool_fingers"] = 3 if value == 1 else 1
                if value == 1 and info.get("tap") is not None:
                    info["tap"]["fingers"] = max(info["tap"]["fingers"], 3)
                return
            if code == BTN_TOOL_FINGER:
                if value == 1:
                    info["tool_fingers"] = max(1, info.get("tool_fingers", 1))
                elif value == 0:
                    info["tool_fingers"] = 1
                return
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
                return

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
            return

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
            return

        if code in MOD_KEY_CODES:
            mod_name = MOD_KEY_CODES[code]
            if value == 1:
                solo_mods.clear()
                if not any(held_mods.values()):
                    solo_mods.add((src_key, code))
                held_mods[mod_name].add((src_key, code))
                xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_DOWN)
            elif value == 0:
                was_solo = (src_key, code) in solo_mods
                solo_mods.discard((src_key, code))
                held_mods[mod_name].discard((src_key, code))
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
            return

        if value == 0:
            xkb.xkb_state_update_key(xkb_state, code + 8, XKB_KEY_UP)
            return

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
            return
        parsed = classify_key(evdev, xkb, xkb_state, base_xkb_state, code, active_mods)
        if parsed is not None:
            # Laptops often echo hardware hotkeys on both HID/WMI and AT keyboard nodes.
            if not is_repeat and not active_mods and code >= 102 and parsed["special"]:
                prev_hot = last_hotkey_seen.get(parsed["key"])
                if prev_hot and prev_hot[1] != src_key and (now_mono - prev_hot[0]) <= 0.04:
                    return
                last_hotkey_seen[parsed["key"]] = (now_mono, src_key)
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

    def drain_helper_frames() -> bool:
        nonlocal helper_ready, last_mods
        while helper_buf:
            tag = helper_buf[:1]
            if tag == b"D":
                if len(helper_buf) < FRAME_DEVICE.size:
                    break
                _t, dev_id, is_m, is_tp, is_ts, xs, ys = FRAME_DEVICE.unpack_from(helper_buf, 0)
                del helper_buf[:FRAME_DEVICE.size]
                helper_devices[dev_id] = {
                    "mouse": bool(is_m),
                    "touchpad": bool(is_tp),
                    "touchscreen": bool(is_ts),
                    "x_span": max(1, xs),
                    "y_span": max(1, ys),
                    "tap": None,
                    "tool_fingers": 1,
                }
            elif tag == b"X":
                if len(helper_buf) < FRAME_DEV_ID.size:
                    break
                _t, dev_id = FRAME_DEV_ID.unpack_from(helper_buf, 0)
                del helper_buf[:FRAME_DEV_ID.size]
                helper_devices.pop(dev_id, None)
                for mod_set in held_mods.values():
                    stale = {item for item in mod_set if item[0] == dev_id}
                    mod_set -= stale
                next_mods = ordered_mods(held_mods)
                if next_mods != last_mods:
                    last_mods = next_mods
                    emit({"type": "mods", "mods": next_mods})
                if not any(held_mods.values()):
                    reset_xkb_modifiers()
            elif tag == b"S":
                if len(helper_buf) < FRAME_DEV_ID.size:
                    break
                _t, dev_count = FRAME_DEV_ID.unpack_from(helper_buf, 0)
                del helper_buf[:FRAME_DEV_ID.size]
                helper_ready = True
                emit({
                    "type": "status",
                    "ok": True,
                    "devices": int(dev_count),
                    "layout": layout,
                    "mode": "pkexec",
                })
            elif tag == b"E":
                if len(helper_buf) < FRAME_EVENT.size:
                    break
                _t, dev_id, raw_ev = FRAME_EVENT.unpack_from(helper_buf, 0)
                del helper_buf[:FRAME_EVENT.size]
                info = helper_devices.get(dev_id)
                if info is not None and not host_paused:
                    _sec, _usec, ev_type, code, value = INPUT_EVENT.unpack(raw_ev)
                    process_event(info, dev_id, ev_type, code, value, time.monotonic())
            elif tag in (b"P", b"R"):
                del helper_buf[:1]
            else:
                emit({"type": "status", "ok": False, "reason": "helper_error", "detail": "Unexpected helper stream framing."})
                return False
        return True

    def send_fifo_ack(tok: str, gen: int, seq: int, hs_acked: bool) -> bool:
        nonlocal sock_path
        if not tok or gen <= 0:
            return False
        if not sock_path:
            sock_path = hyprland_socket_path()
        if not sock_path:
            return True
        hs_lit = "true" if hs_acked else "false"
        cmd = (
            f'repl if OMAKEYCASTR_ACK then return OMAKEYCASTR_ACK("{tok}",{gen},{seq},{hs_lit}) end return false'
        ).encode("utf-8")
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(0.15)
                s.connect(sock_path)
                s.sendall(cmd)
                resp = s.recv(128).strip()
            return resp != b"false"
        except OSError:
            return True

    def drain_private_fifo() -> None:
        nonlocal fifo_ready, fifo_owner_tok, fifo_owner_gen, fifo_last_seq
        nonlocal policy_sig, last_bus_sig, last_bus_stamp, last_bus_at
        if fifo_rfd < 0:
            return
        hs_just_acked = False
        drained_any = False
        while True:
            try:
                chunk = os.read(fifo_rfd, 1024)
            except BlockingIOError:
                break
            except OSError:
                close_private_fifo()
                policy_sig = ""
                emit({"type": "socket2_policy", "safe": False, "reason": "private_transport_error"})
                return
            if not chunk:
                close_private_fifo()
                policy_sig = ""
                emit({"type": "socket2_policy", "safe": False, "reason": "private_transport_closed"})
                return
            fifo_buf.extend(chunk)
            if len(fifo_buf) > 4096:
                close_private_fifo()
                policy_sig = ""
                emit({"type": "socket2_policy", "safe": False, "reason": "private_transport_overflow"})
                return
            while b"\n" in fifo_buf:
                idx = fifo_buf.index(b"\n")
                line = bytes(fifo_buf[:idx]).strip().decode("utf-8", errors="ignore")
                del fifo_buf[:idx + 1]
                if not line:
                    continue
                if not fifo_ready:
                    parts = line.split(",")
                    if (
                        len(parts) == 4
                        and parts[0] == "R"
                        and re.fullmatch(r"[A-Za-z0-9_-]{1,64}", parts[1])
                        and re.fullmatch(r"[1-9][0-9]{0,18}", parts[2])
                        and secrets.compare_digest(parts[3], fifo_hs)
                    ):
                        fifo_owner_tok = parts[1]
                        fifo_owner_gen = int(parts[2])
                        fifo_ready = True
                        hs_just_acked = True
                        unlink_private_fifo_path()
                        continue
                    close_private_fifo()
                    policy_sig = ""
                    emit({"type": "socket2_policy", "safe": False, "reason": "transport_handshake_failed"})
                    return
                parts = line.split(",")
                if len(parts) != 4:
                    continue
                try:
                    seq = int(parts[0])
                    kc = int(parts[1])
                    st = int(parts[2])
                    stamp = int(parts[3])
                except ValueError:
                    continue
                if seq <= fifo_last_seq or kc <= 8 or kc >= 0x300 + 8 or st not in (0, 1, 2) or stamp < 0:
                    continue
                fifo_last_seq = seq
                drained_any = True
                if host_paused:
                    continue
                ev_code = kc - 8
                now_mono = time.monotonic()
                sig = f"{ev_code}:{st}"
                dup = sig == last_bus_sig and (
                    (stamp > 0 and stamp == last_bus_stamp) or (now_mono - last_bus_at) < 0.025
                )
                last_bus_sig = sig
                last_bus_stamp = stamp
                last_bus_at = now_mono
                if dup:
                    continue
                process_event(bus_info, 1, EV_KEY, ev_code, st, now_mono)
        if fifo_ready and (hs_just_acked or drained_any):
            if not send_fifo_ack(fifo_owner_tok, fifo_owner_gen, fifo_last_seq, hs_just_acked):
                close_private_fifo()
                policy_sig = ""
                emit({"type": "socket2_policy", "safe": False, "reason": "private_transport_closed"})

    def drain_control_stdin() -> bool:
        nonlocal running
        while True:
            try:
                chunk = os.read(ctrl_fd, 256)
            except BlockingIOError:
                return True
            except OSError:
                return False
            if not chunk:
                return False
            ctrl_buf.extend(chunk)
            while b"\n" in ctrl_buf:
                idx = ctrl_buf.index(b"\n")
                raw_cmd = bytes(ctrl_buf[:idx]).strip().decode("utf-8", errors="ignore")
                del ctrl_buf[:idx + 1]
                cmd = raw_cmd.lower()
                if cmd == "pause":
                    set_host_paused(True)
                elif cmd == "resume":
                    set_host_paused(False)
                elif cmd == "check_auth":
                    if terminal_auth_paused:
                        refresh_terminal_auth(force=True)
                elif cmd == "reload_keymap":
                    reload_keymap()
                elif (cmd == "check_policy" or cmd.startswith("check_policy ")) and hyprland_bus:
                    parts = raw_cmd.split(None, 1)
                    nonce = parts[1].strip() if len(parts) > 1 else ""
                    if nonce and not re.fullmatch(r"[A-Za-z0-9_-]{1,64}", nonce):
                        nonce = ""
                    emit_socket2_policy(force=False, nonce=nonce)
                elif cmd.startswith("key ") and hyprland_bus and not host_paused:
                    parts = cmd.split()
                    if len(parts) >= 3:
                        try:
                            ev_code = int(parts[1])
                            ev_val = int(parts[2])
                        except ValueError:
                            continue
                        if 0 <= ev_code < 0x300 and ev_val in (0, 1, 2):
                            process_event(bus_info, 1, EV_KEY, ev_code, ev_val, time.monotonic())
                elif cmd in ("stop", "quit"):
                    running = False
                    return False

    last_probe = time.monotonic()
    last_boot_offset = boottime_offset()
    exit_code = 0

    try:
        while running:
            if start_ppid > 1 and os.getppid() != start_ppid:
                break
            fd_map = {} if (hyprland_bus or use_helper or host_paused) else {info["fd"]: info for info in devices.values()}
            watch_fds = [stop_rfd]
            if ctrl_fd >= 0:
                watch_fds.append(ctrl_fd)
            if hyprland_bus and fifo_rfd >= 0:
                watch_fds.append(fifo_rfd)
            if use_helper and helper_proc and helper_proc.stdout and not helper_proc.stdout.closed:
                helper_out_fd = helper_proc.stdout.fileno()
                watch_fds.append(helper_out_fd)
            else:
                helper_out_fd = -1
                watch_fds.extend(fd_map.keys())

            try:
                if hyprland_bus and fifo_rfd >= 0 and not fifo_ready:
                    wait_s = 0.5
                elif terminal_auth_paused:
                    wait_s = 0.25
                else:
                    wait_s = 5.0
                readable, _, _ = select.select(watch_fds, [], [], wait_s)
            except InterruptedError:
                continue
            except (ValueError, OSError):
                if not running:
                    break
                if not hyprland_bus and not use_helper and not host_paused:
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

            if ctrl_fd >= 0 and ctrl_fd in readable:
                if not drain_control_stdin():
                    break

            if hyprland_bus and fifo_rfd >= 0 and fifo_rfd in readable:
                drain_private_fifo()

            if hyprland_bus and fifo_rfd >= 0 and not fifo_ready and fifo_created_at > 0.0:
                if (time.monotonic() - fifo_created_at) >= 5.0:
                    close_private_fifo()
                    policy_sig = ""
                    emit({"type": "socket2_policy", "safe": False, "reason": "transport_handshake_timeout"})

            if helper_out_fd >= 0 and helper_out_fd in readable:
                while True:
                    try:
                        raw_h = os.read(helper_out_fd, 4096)
                    except BlockingIOError:
                        break
                    except OSError:
                        raw_h = b""
                        break
                    if not raw_h:
                        rc = helper_proc.poll() if helper_proc else None
                        if not helper_ready:
                            emit({
                                "type": "status",
                                "ok": False,
                                "reason": "auth_cancelled",
                                "detail": "Authorization was cancelled or denied. Casting stopped.",
                                "code": rc,
                            })
                        else:
                            emit({
                                "type": "status",
                                "ok": False,
                                "reason": "helper_exited",
                                "detail": "Capture helper exited unexpectedly. Returning to shortcuts-only mode.",
                                "code": rc,
                            })
                        exit_code = 1
                        running = False
                        break
                    helper_buf.extend(raw_h)
                if not running or not drain_helper_frames():
                    break

            cur_boot_offset = boottime_offset()
            if (
                cur_boot_offset is not None
                and last_boot_offset is not None
                and (cur_boot_offset - last_boot_offset) > 1.5
            ):
                last_boot_offset = cur_boot_offset
                _KEYMAP_SAFETY_CACHE.clear()
                clear_input_state()
                if not hyprland_bus and not use_helper and not host_paused:
                    probed_paths.clear()
                    devices, _, _ = probe_devices(
                        evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                    )
                elif hyprland_bus and not host_paused:
                    emit_socket2_policy(force=True)
                if not host_paused:
                    refresh_terminal_auth(force=True)
                fd_map = {} if (hyprland_bus or use_helper or host_paused) else {info["fd"]: info for info in devices.values()}
                readable = [rfd for rfd in readable if rfd in fd_map]
            elif cur_boot_offset is not None:
                last_boot_offset = cur_boot_offset

            if not readable and terminal_auth_paused:
                refresh_terminal_auth(force=True)

            if not hyprland_bus and not use_helper and not host_paused:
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
                            process_event(info, rfd, ev_type, code, value, now_mono)

            now = time.monotonic()
            if running and not hyprland_bus and not use_helper and not host_paused and now - last_probe >= 5.0:
                last_probe = now
                devices, _, _ = probe_devices(
                    evdev, devices, probed_paths=probed_paths, include_mouse=enable_mouse
                )
                if len(last_hotkey_seen) > 32:
                    last_hotkey_seen = {
                        k: v for k, v in last_hotkey_seen.items() if (now - v[0]) <= 1.0
                    }
    finally:
        close_private_fifo()
        stop_helper(helper_proc)
        for pipe_fd in (stop_rfd, stop_wfd):
            try:
                os.close(pipe_fd)
            except OSError:
                pass
        close_direct_devices(devices, probed_paths)
        if base_xkb_state:
            xkb.xkb_state_unref(base_xkb_state)
        if xkb_state:
            xkb.xkb_state_unref(xkb_state)
        if keymap:
            xkb.xkb_keymap_unref(keymap)
        if ctx:
            xkb.xkb_context_unref(ctx)

    return exit_code


if __name__ == "__main__":
    sys.exit(main())
