extends Node

signal taskbar_visibility_changed(is_hidden: bool)

var is_taskbar_hidden: bool = false

var _pid: int = -1
var _stdio: FileAccess = null
var _stderr: FileAccess = null
var _read_buf: String = ""

const WATCHER_SCRIPT_TEMPLATE: String = """
$ErrorActionPreference = 'SilentlyContinue'
$parentPid = %d
$cx = %d
$cy = %d

$code = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class TaskbarWatcher {
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int L, T, R, B; }

    [StructLayout(LayoutKind.Sequential)]
    public struct MONITORINFO {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public int dwFlags;
    }

    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr hWnd, uint dwFlags);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr hMon, ref MONITORINFO lpmi);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr hWnd, int nIndex);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Auto)] static extern int GetClassName(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr hWnd, int attr, out int pvAttr, int cbAttr);
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int state);

    const uint MONITOR_DEFAULTTONEAREST = 2;
    const int GWL_EXSTYLE = -20;
    const int WS_EX_TRANSPARENT = 0x20;
    const int DWMWA_CLOAKED = 14;
    const int QUNS_RUNNING_D3D_FULL_SCREEN = 3;

    static bool IsTaskbarClass(string cls) {
        return cls == "Shell_TrayWnd" || cls == "Shell_SecondaryTrayWnd";
    }

    static bool IsDesktopShellClass(string cls) {
        return cls == "Progman" || cls == "WorkerW" || IsTaskbarClass(cls);
    }

    static bool IsCloaked(IntPtr hWnd) {
        int cloaked = 0;
        int hr = DwmGetWindowAttribute(hWnd, DWMWA_CLOAKED, out cloaked, 4);
        return hr == 0 && cloaked != 0;
    }

    public static bool CheckHidden(int parentPid, int cx, int cy) {
        POINT pt;
        pt.X = cx;
        pt.Y = cy;
        IntPtr hMon = MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
        if (hMon == IntPtr.Zero) return false;

        MONITORINFO mi = new MONITORINFO();
        mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
        if (!GetMonitorInfo(hMon, ref mi)) return false;
        RECT mon = mi.rcMonitor;

        int quns = 0;
        if (SHQueryUserNotificationState(out quns) == 0 && quns == QUNS_RUNNING_D3D_FULL_SCREEN) {
            IntPtr fg = GetForegroundWindow();
            if (fg != IntPtr.Zero) {
                uint fgPid = 0;
                GetWindowThreadProcessId(fg, out fgPid);
                if (fgPid != (uint)parentPid && MonitorFromWindow(fg, MONITOR_DEFAULTTONEAREST) == hMon) {
                    return true;
                }
            }
        }

        bool foundVisibleTaskbar = false;
        bool taskbarOffScreen = false;
        bool coveredByFullscreen = false;
        bool reachedTaskbar = false;

        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            if (!IsWindowVisible(hWnd) || IsIconic(hWnd)) return true;

            StringBuilder sb = new StringBuilder(64);
            GetClassName(hWnd, sb, 64);
            string cls = sb.ToString();

            if (IsTaskbarClass(cls)) {
                if (MonitorFromWindow(hWnd, MONITOR_DEFAULTTONEAREST) == hMon) {
                    reachedTaskbar = true;
                    foundVisibleTaskbar = true;
                    RECT tr;
                    if (GetWindowRect(hWnd, out tr)) {
                        if (tr.T >= mon.B - 4 || tr.B <= mon.T + 4 || tr.L >= mon.R - 4 || tr.R <= mon.L + 4) {
                            taskbarOffScreen = true;
                        }
                    }
                    return false;
                }
                return true;
            }

            if (reachedTaskbar || IsDesktopShellClass(cls)) return true;

            uint wPid = 0;
            GetWindowThreadProcessId(hWnd, out wPid);
            if (wPid == (uint)parentPid) return true;

            int exStyle = GetWindowLong(hWnd, GWL_EXSTYLE);
            if ((exStyle & WS_EX_TRANSPARENT) != 0) return true;

            if (IsCloaked(hWnd)) return true;

            RECT wr;
            if (!GetWindowRect(hWnd, out wr)) return true;
            if (wr.L <= mon.L + 2 && wr.T <= mon.T + 2 && wr.R >= mon.R - 2 && wr.B >= mon.B - 2) {
                if (MonitorFromWindow(hWnd, MONITOR_DEFAULTTONEAREST) == hMon) {
                    coveredByFullscreen = true;
                    return false;
                }
            }
            return true;
        }, IntPtr.Zero);

        if (coveredByFullscreen) return true;
        if (!foundVisibleTaskbar) return true;
        return taskbarOffScreen;
    }

    public static void RunLoop(int parentPid, int cx, int cy) {
        int lastState = -1;
        while (true) {
            try {
                Process p = Process.GetProcessById(parentPid);
                if (p == null || p.HasExited) return;
            } catch {
                return;
            }

            bool hidden = false;
            try {
                hidden = CheckHidden(parentPid, cx, cy);
            } catch {
                hidden = false;
            }

            int cur = hidden ? 1 : 0;
            if (cur != lastState) {
                lastState = cur;
                Console.Out.WriteLine(hidden ? "HIDDEN" : "VISIBLE");
                Console.Out.Flush();
            }
            Thread.Sleep(350);
        }
    }
}
'@

Add-Type -TypeDefinition $code
[TaskbarWatcher]::RunLoop($parentPid, $cx, $cy)
"""

func _ready() -> void:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	_start_watcher()

func _start_watcher() -> void:
	var screen_idx := DisplayServer.window_get_current_screen()
	var sp := DisplayServer.screen_get_position(screen_idx)
	var ss := DisplayServer.screen_get_size(screen_idx)
	var cx: int = sp.x + int(floor(float(ss.x) * 0.5))
	var cy: int = sp.y + int(floor(float(ss.y) * 0.5))
	var parent_pid := OS.get_process_id()

	var ps_script := WATCHER_SCRIPT_TEMPLATE % [parent_pid, cx, cy]
	var encoded := Marshalls.raw_to_base64(ps_script.to_utf16_buffer())

	var proc := OS.execute_with_pipe(
		"powershell.exe",
		["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-EncodedCommand", encoded],
		false
	)
	if proc.is_empty():
		return

	_pid = int(proc.get("pid", -1))
	_stdio = proc.get("stdio", null)
	_stderr = proc.get("stderr", null)

func _process(_delta: float) -> void:
	if _pid == -1:
		return
	if not OS.is_process_running(_pid):
		_close_pipes()
		_pid = -1
		return
	if _stdio == null or not _stdio.is_open():
		return

	var chunk := _stdio.get_buffer(256)
	if chunk.size() <= 0:
		return

	_read_buf += chunk.get_string_from_utf8()
	while true:
		var nl := _read_buf.find("\n")
		if nl < 0:
			break
		var line := _read_buf.substr(0, nl).strip_edges()
		_read_buf = _read_buf.substr(nl + 1)
		if line == "HIDDEN":
			_apply_state(true)
		elif line == "VISIBLE":
			_apply_state(false)

func _apply_state(hidden: bool) -> void:
	if is_taskbar_hidden == hidden:
		return
	is_taskbar_hidden = hidden
	taskbar_visibility_changed.emit(hidden)

func _close_pipes() -> void:
	if _stdio != null and _stdio.is_open():
		_stdio.close()
	_stdio = null
	if _stderr != null and _stderr.is_open():
		_stderr.close()
	_stderr = null

func _stop_watcher() -> void:
	_close_pipes()
	if _pid != -1:
		if OS.is_process_running(_pid):
			OS.kill(_pid)
		_pid = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_stop_watcher()

func _exit_tree() -> void:
	_stop_watcher()
