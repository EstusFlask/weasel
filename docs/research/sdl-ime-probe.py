"""Exercise Windows IME in a standalone SDL3 window using a local x64 SDL3.dll."""

import argparse
import ctypes as c
import time
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("dll", type=Path)
parser.add_argument("mode", choices=["none", "composition", "candidates", "composition,candidates"])
parser.add_argument("log", type=Path)
parser.add_argument("--no-area", action="store_true")
parser.add_argument("--fullscreen", action="store_true")
args = parser.parse_args()

SDL_INIT_VIDEO = 0x20
SDL_HINT_OVERRIDE = 2
SDL_EVENT_QUIT = 0x100
SDL_EVENT_TEXT_EDITING = 0x302
SDL_EVENT_TEXT_INPUT = 0x303
SDL_EVENT_TEXT_EDITING_CANDIDATES = 0x307
LOAD_LIBRARY_SEARCH_SYSTEM32 = 0x800


class Rect(c.Structure):
    _fields_ = [("x", c.c_int), ("y", c.c_int), ("w", c.c_int), ("h", c.c_int)]

common_fields = [
    ("type", c.c_uint32), ("reserved", c.c_uint32), ("timestamp", c.c_uint64),
    ("window_id", c.c_uint32),
]


class TextEvent(c.Structure):
    _fields_ = common_fields + [("text", c.c_char_p)]


class CandidateEvent(c.Structure):
    _fields_ = common_fields + [("candidates", c.POINTER(c.c_char_p)), ("count", c.c_int32)]


class Event(c.Union):
    _fields_ = [("type", c.c_uint32), ("text", TextEvent),
                ("candidates", CandidateEvent), ("padding", c.c_byte * 128)]

sdl = c.CDLL(str(args.dll.resolve(strict=True)))
imm = c.WinDLL("imm32", winmode=LOAD_LIBRARY_SEARCH_SYSTEM32)


def bind(lib, name, result, *arguments):
    function = getattr(lib, name)
    function.argtypes = arguments
    function.restype = result
    return function


def sdl_api(name, result, *arguments):
    return bind(sdl, "SDL_" + name, result, *arguments)

ptr = c.c_void_p
get_error = sdl_api("GetError", c.c_char_p)
get_version = sdl_api("GetVersion", c.c_int)
get_revision = sdl_api("GetRevision", c.c_char_p)


def check(result):
    if not result:
        raise RuntimeError(get_error().decode("utf-8", "replace"))
    return result


with args.log.open("w", encoding="utf-8", buffering=1) as log:
    def record(message):
        print(message, file=log)

    record(f"mode={args.mode} build={get_version()} revision={get_revision()!r}")
    check(sdl_api("SetHintWithPriority", c.c_bool, c.c_char_p, c.c_char_p, c.c_int)(
        b"SDL_IME_IMPLEMENTED_UI", args.mode.encode("ascii"), SDL_HINT_OVERRIDE))
    check(sdl_api("Init", c.c_bool, c.c_uint32)(SDL_INIT_VIDEO))
    window = check(sdl_api("CreateWindow", ptr, c.c_char_p, c.c_int, c.c_int, c.c_uint64)(
        f"SDL IME probe - {args.mode}".encode("ascii"), 730, 340, 0))
    try:
        if args.fullscreen:
            check(sdl_api("SetWindowFullscreen", c.c_bool, ptr, c.c_bool)(window, True))
            check(sdl_api("SyncWindow", c.c_bool, ptr)(window))
        x, y = c.c_int(), c.c_int()
        check(sdl_api("GetWindowPosition", c.c_bool, ptr, c.POINTER(c.c_int), c.POINTER(c.c_int))(
            window, c.byref(x), c.byref(y)))
        record(f"window position=({x.value}, {y.value}) fullscreen={args.fullscreen} no_area={args.no_area}")
        check(sdl_api("RaiseWindow", c.c_bool, ptr)(window))
        check(sdl_api("StartTextInput", c.c_bool, ptr)(window))
        set_input_area = sdl_api("SetTextInputArea", c.c_bool, ptr, c.POINTER(Rect), c.c_int)
        if not args.no_area:
            check(set_input_area(window, c.byref(Rect(112, 146, 460, 28)), 0))
        properties = check(sdl_api("GetWindowProperties", c.c_uint32, ptr)(window))
        hwnd = check(sdl_api("GetPointerProperty", ptr, c.c_uint32, c.c_char_p, ptr)(
            properties, b"SDL.window.win32.hwnd", None))
        get_context = bind(imm, "ImmGetContext", ptr, ptr)
        release_context = bind(imm, "ImmReleaseContext", c.c_int, ptr, ptr)
        get_candidate_bytes = bind(imm, "ImmGetCandidateListW", c.c_uint32,
                                   ptr, c.c_uint32, ptr, c.c_uint32)
        wait_event = sdl_api("WaitEventTimeout", c.c_bool, c.POINTER(Event), c.c_int32)
        event = Event()
        previous_bytes = None
        recent_input = ""
        record("ready")
        deadline = time.monotonic() + 150
        while time.monotonic() < deadline:
            if wait_event(c.byref(event), 40):
                if event.type == SDL_EVENT_QUIT:
                    break
                if event.type == SDL_EVENT_TEXT_EDITING:
                    record(f"SDL editing length={len((event.text.text or b'').decode('utf-8'))}")
                elif event.type == SDL_EVENT_TEXT_EDITING_CANDIDATES:
                    record(f"SDL candidates count={event.candidates.count}")
                elif event.type == SDL_EVENT_TEXT_INPUT:
                    entered = (event.text.text or b"").decode("utf-8")
                    # Native composition can deliver one character per event.
                    recent_input = (recent_input + entered)[-2:]
                    expected = recent_input == "\u4f60\u597d"
                    record(f"SDL commit length={len(entered)} ends_with_test_word={expected}")
            context = get_context(hwnd)
            size = 0
            if context:
                try:
                    size = get_candidate_bytes(context, 0, None, 0)
                finally:
                    release_context(hwnd, context)
            if size != previous_bytes:
                record(f"IMM candidate bytes={size}")
                previous_bytes = size
    finally:
        sdl_api("DestroyWindow", None, ptr)(window)
        sdl_api("Quit", None)()

