"""Windows QA launcher. Run only the passed executable on a new, never-switched desktop."""
import ctypes as c
from ctypes import wintypes as w
import subprocess
import sys
import uuid


class Startup(c.Structure):
    _fields_ = [("cb", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR)] + [(v, w.DWORD) for v in ("x", "y", "sx", "sy", "cx", "cy", "fill", "flags")] + [("show", w.WORD), ("r2", w.WORD), ("p2", c.c_void_p)] + [(s, w.HANDLE) for s in ("stdin", "stdout", "stderr")]


class Proc(c.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]


u = c.WinDLL("user32", use_last_error=True)
k = c.WinDLL("kernel32", use_last_error=True)
u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, c.c_void_p, w.DWORD, w.DWORD, c.c_void_p]
u.CreateDesktopW.restype = w.HANDLE
u.CloseDesktop.argtypes = [w.HANDLE]
k.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, c.c_void_p, c.c_void_p, w.BOOL, w.DWORD, c.c_void_p, w.LPCWSTR, c.POINTER(Startup), c.POINTER(Proc)]
k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
k.GetExitCodeProcess.argtypes = [w.HANDLE, c.POINTER(w.DWORD)]
k.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
k.CloseHandle.argtypes = [w.HANDLE]
name = "starsea_qa_" + uuid.uuid4().hex
handle = u.CreateDesktopW(name, None, None, 0, 0x01ff, None)
if not handle:
    raise c.WinError(c.get_last_error())
try:
    si, pi = Startup(), Proc()
    si.cb = c.sizeof(si)
    si.desktop = name
    args = c.create_unicode_buffer(subprocess.list2cmdline(sys.argv[1:]))
    if not k.CreateProcessW(sys.argv[1], args, None, None, False, 0, None, None, c.byref(si), c.byref(pi)):
        raise c.WinError(c.get_last_error())
    try:
        if k.WaitForSingleObject(pi.process, 150000):
            k.TerminateProcess(pi.process, 124)
            k.WaitForSingleObject(pi.process, 5000)
            sys.exit(124)
        exit_code = w.DWORD()
        if not k.GetExitCodeProcess(pi.process, c.byref(exit_code)):
            raise c.WinError(c.get_last_error())
        sys.exit(exit_code.value)
    finally:
        k.CloseHandle(pi.thread)
        k.CloseHandle(pi.process)
finally:
    u.CloseDesktop(handle)
