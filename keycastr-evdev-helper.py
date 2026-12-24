#!/usr/bin/env python3
"""
Minimal session-scoped read-only evdev relay for OmaKeyCastr.

Invoked via pkexec only when the user explicitly starts casting and the
unprivileged reader lacks read access to /dev/input/event*.

Security properties:
- Standard library only; no network, no subprocesses, no disk writes, no env reads.
- Opens only keyboard, mouse, touchpad, and touchscreen character devices under
  /dev/input/event* strictly with O_RDONLY | O_NONBLOCK.
- Closes every /dev/input/event* file descriptor immediately on pause ('P') so
  no events are read or kernel-buffered while paused, and exits immediately on
  quit ('Q'), stdin EOF, SIGTERM, or SIGINT.
"""

from __future__ import annotations

import errno
import fcntl
import glob
import os
import select
import signal
import stat
import struct
import sys
import time

INPUT_EVENT = struct.Struct("llHHI")

EV_KEY = 0x01
EV_REL = 0x02
EV_ABS = 0x03

ABS_X = 0x00
ABS_Y = 0x01
ABS_MT_POSITION_X = 0x35
ABS_MT_POSITION_Y = 0x36

# ioctl helpers (Linux generic _IOR / _IOC)
def _ior(ioc_type: str, nr: int, size: int) -> int:
    return (2 << 30) | (ord(ioc_type) << 8) | nr | (size << 16)

EVIOCGBIT_EV = _ior("E", 0x20, 4)
def _eviocgbit(ev_type: int, length: int) -> int:
    return _ior("E", 0x20 + ev_type, length)

def _eviocgabs(axis: int) -> int:
    return _ior("E", 0x40 + axis, 24)  # struct input_absinfo: 6 x int32

KEY_MAX = 0x2FF
KEY_BITS_LEN = (KEY_MAX + 8) // 8
ABS_MAX = 0x3F
ABS_BITS_LEN = (ABS_MAX + 8) // 8
REL_BITS_LEN = 4

KEY_ESC = 1
KEY_1 = 2
KEY_ENTER = 28
KEY_LEFTCTRL = 29
KEY_A = 30
KEY_SPACE = 57
KEY_F1 = 59
KEY_KP0 = 82
KEY_UP = 103
KEY_MUTE = 113
KEY_VOLUMEDOWN = 114
KEY_VOLUMEUP = 115
KEY_LEFTMETA = 125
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

BTN_LEFT = 0x110
BTN_RIGHT = 0x111
BTN_MIDDLE = 0x112
BTN_TOOL_FINGER = 0x145
BTN_TOUCH = 0x14A
BTN_TOOL_DOUBLETAP = 0x14D
BTN_TOOL_TRIPLETAP = 0x14E

REL_X = 0x00
REL_Y = 0x01

INPUT_PROP_DIRECT = 0x01
EVIOCGPROP = _ior("E", 0x09, 4)

FRAME_DEVICE = struct.Struct("<cHBBBii")
FRAME_EVENT = struct.Struct(f"<cH{INPUT_EVENT.size}s")
FRAME_DEV_ID = struct.Struct("<cH")


def _test_bit(buf: bytes, bit: int) -> bool:
    idx = bit // 8
    return idx < len(buf) and bool(buf[idx] & (1 << (bit % 8)))


def _abs_span(fd: int, axis: int, mt_axis: int) -> int:
    for code in (mt_axis, axis):
        buf = bytearray(24)
        try:
            fcntl.ioctl(fd, _eviocgabs(code), buf, True)
            _val, minimum, maximum, _fuzz, _flat, _res = struct.unpack("6i", buf)
            if maximum > minimum:
                return max(1, maximum - minimum)
        except OSError:
            continue
    return 1


def _classify_fd(fd: int, include_mouse: bool) -> tuple[bool, bool, bool, int, int] | None:
    ev_buf = bytearray(4)
    try:
        fcntl.ioctl(fd, EVIOCGBIT_EV, ev_buf, True)
    except OSError:
        return None
    if not _test_bit(ev_buf, EV_KEY):
        return None

    key_buf = bytearray(KEY_BITS_LEN)
    try:
        fcntl.ioctl(fd, _eviocgbit(EV_KEY, KEY_BITS_LEN), key_buf, True)
    except OSError:
        return None

    has_kbd = any(_test_bit(key_buf, code) for code in KBD_PROBE_CODES)

    is_mouse = False
    is_touchpad = False
    is_touchscreen = False
    x_span = 1
    y_span = 1

    if include_mouse:
        has_btn_left = _test_bit(key_buf, BTN_LEFT)
        has_btn_mouse = has_btn_left or _test_bit(key_buf, BTN_RIGHT) or _test_bit(key_buf, BTN_MIDDLE)
        has_rel = False
        if _test_bit(ev_buf, EV_REL):
            rel_buf = bytearray(REL_BITS_LEN)
            try:
                fcntl.ioctl(fd, _eviocgbit(EV_REL, REL_BITS_LEN), rel_buf, True)
                has_rel = _test_bit(rel_buf, REL_X) and _test_bit(rel_buf, REL_Y)
            except OSError:
                pass

        has_abs_xy = False
        if _test_bit(ev_buf, EV_ABS):
            abs_buf = bytearray(ABS_BITS_LEN)
            try:
                fcntl.ioctl(fd, _eviocgbit(EV_ABS, ABS_BITS_LEN), abs_buf, True)
                has_abs_xy = (
                    (_test_bit(abs_buf, ABS_X) and _test_bit(abs_buf, ABS_Y))
                    or (_test_bit(abs_buf, ABS_MT_POSITION_X) and _test_bit(abs_buf, ABS_MT_POSITION_Y))
                )
            except OSError:
                pass

        prop_buf = bytearray(4)
        is_direct = False
        try:
            fcntl.ioctl(fd, EVIOCGPROP, prop_buf, True)
            is_direct = _test_bit(prop_buf, INPUT_PROP_DIRECT)
        except OSError:
            pass

        has_touch = _test_bit(key_buf, BTN_TOUCH)
        has_finger = (
            _test_bit(key_buf, BTN_TOOL_FINGER)
            or _test_bit(key_buf, BTN_TOOL_DOUBLETAP)
            or _test_bit(key_buf, BTN_TOOL_TRIPLETAP)
        )

        if has_abs_xy and has_touch and is_direct:
            is_touchscreen = True
            is_mouse = True
            x_span = _abs_span(fd, ABS_X, ABS_MT_POSITION_X)
            y_span = _abs_span(fd, ABS_Y, ABS_MT_POSITION_Y)
        elif has_abs_xy and has_touch and (has_finger or has_btn_left):
            is_touchpad = True
            is_mouse = True
            x_span = _abs_span(fd, ABS_X, ABS_MT_POSITION_X)
            y_span = _abs_span(fd, ABS_Y, ABS_MT_POSITION_Y)
        elif has_btn_mouse and has_rel:
            is_mouse = True

    if not has_kbd and not is_mouse:
        return None
    return is_mouse, is_touchpad, is_touchscreen, x_span, y_span


def _write_all(out_fd: int, data: bytes) -> bool:
    view = memoryview(data)
    written = 0
    while written < len(view):
        try:
            n = os.write(out_fd, view[written:])
            if n <= 0:
                return False
            written += n
        except BrokenPipeError:
            return False
        except InterruptedError:
            continue
        except OSError as exc:
            if exc.errno in (errno.EAGAIN, errno.EWOULDBLOCK):
                _, writable, _ = select.select([], [out_fd], [], 0.25)
                if not writable:
                    return False
                continue
            return False
    return True


def _open_devices(
    devices: dict[str, dict],
    probed_paths: set[str],
    next_id: int,
    include_mouse: bool,
    out_fd: int,
) -> int:
    for path in sorted(glob.glob("/dev/input/event*")):
        if path in devices or path in probed_paths:
            continue
        try:
            st = os.lstat(path)
        except OSError:
            continue
        if not stat.S_ISCHR(st.st_mode):
            probed_paths.add(path)
            continue
        try:
            fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
        except OSError:
            probed_paths.add(path)
            continue
        info = _classify_fd(fd, include_mouse)
        if info is None:
            try:
                os.close(fd)
            except OSError:
                pass
            probed_paths.add(path)
            continue
        is_mouse, is_touchpad, is_touchscreen, x_span, y_span = info
        dev_id = next_id
        next_id = (next_id + 1) & 0xFFFF or 1
        devices[path] = {"fd": fd, "id": dev_id, "path": path}
        _write_all(
            out_fd,
            FRAME_DEVICE.pack(
                b"D",
                dev_id,
                1 if is_mouse else 0,
                1 if is_touchpad else 0,
                1 if is_touchscreen else 0,
                int(x_span),
                int(y_span),
            ),
        )
    return next_id


def _close_all(devices: dict[str, dict], probed_paths: set[str], out_fd: int, emit_close: bool) -> None:
    for path, info in list(devices.items()):
        try:
            os.close(info["fd"])
        except OSError:
            pass
        if emit_close:
            _write_all(out_fd, FRAME_DEV_ID.pack(b"X", info["id"]))
        devices.pop(path, None)
    probed_paths.clear()


def main() -> int:
    args = sys.argv[1:]
    include_mouse = "--no-mouse" not in args
    paused = "--start-paused" in args

    in_fd = sys.stdin.fileno()
    out_fd = sys.stdout.fileno()
    os.set_blocking(in_fd, False)

    stop_rfd, stop_wfd = os.pipe()
    os.set_blocking(stop_rfd, False)
    os.set_blocking(stop_wfd, False)
    running = True

    def _stop(_signum, _frame):
        nonlocal running
        running = False
        try:
            os.write(stop_wfd, b"x")
        except OSError:
            pass

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    devices: dict[str, dict] = {}
    probed_paths: set[str] = set()
    next_id = 1
    last_probe = 0.0

    try:
        if not paused:
            next_id = _open_devices(devices, probed_paths, next_id, include_mouse, out_fd)
        if not _write_all(out_fd, FRAME_DEV_ID.pack(b"S", len(devices))):
            return 0
        if paused and not _write_all(out_fd, b"P"):
            return 0

        last_probe = time.monotonic()

        while running:
            fd_map = {info["fd"]: info for info in devices.values()}
            watch = [in_fd, stop_rfd] + (list(fd_map.keys()) if not paused else [])
            try:
                readable, _, _ = select.select(watch, [], [], 5.0)
            except InterruptedError:
                continue
            except (ValueError, OSError):
                if not running:
                    break
                continue

            if not running or stop_rfd in readable:
                break

            if in_fd in readable:
                try:
                    cmd_bytes = os.read(in_fd, 64)
                except BlockingIOError:
                    cmd_bytes = b""
                except OSError:
                    break
                if not cmd_bytes:
                    break
                for b in cmd_bytes:
                    ch = bytes([b])
                    if ch == b"Q":
                        running = False
                        break
                    if ch == b"P":
                        if not paused:
                            paused = True
                            _close_all(devices, probed_paths, out_fd, emit_close=True)
                        if not _write_all(out_fd, b"P"):
                            running = False
                            break
                    elif ch == b"R":
                        if paused:
                            paused = False
                            next_id = _open_devices(devices, probed_paths, next_id, include_mouse, out_fd)
                            last_probe = time.monotonic()
                        if not _write_all(out_fd, b"R") or not _write_all(out_fd, FRAME_DEV_ID.pack(b"S", len(devices))):
                            running = False
                            break
                if not running:
                    break

            if not paused:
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
                            path = info["path"]
                            devices.pop(path, None)
                            probed_paths.discard(path)
                            try:
                                os.close(rfd)
                            except OSError:
                                pass
                            _write_all(out_fd, FRAME_DEV_ID.pack(b"X", info["id"]))
                            break
                        if not raw:
                            break
                        usable = len(raw) - (len(raw) % INPUT_EVENT.size)
                        for off in range(0, usable, INPUT_EVENT.size):
                            chunk = raw[off:off + INPUT_EVENT.size]
                            if not _write_all(out_fd, FRAME_EVENT.pack(b"E", info["id"], chunk)):
                                running = False
                                break
                        if not running:
                            break
                    if not running:
                        break

                now = time.monotonic()
                if running and (now - last_probe) >= 5.0:
                    last_probe = now
                    next_id = _open_devices(devices, probed_paths, next_id, include_mouse, out_fd)
    finally:
        _close_all(devices, probed_paths, out_fd, emit_close=False)
        for pfd in (stop_rfd, stop_wfd):
            try:
                os.close(pfd)
            except OSError:
                pass

    return 0


if __name__ == "__main__":
    sys.exit(main())
