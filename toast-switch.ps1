$dll = "$PSScriptRoot\toast-switch.dll"

if (-not (Test-Path $dll)) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
using System.Diagnostics;
using System.Collections.Generic;

public class WindowFinder {
    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, IntPtr lpdwProcessId);

    [DllImport("kernel32.dll")]
    private static extern uint GetCurrentThreadId();

    private static List<IntPtr> titleMatches = new List<IntPtr>();
    private static List<IntPtr> procMatches = new List<IntPtr>();

    private static bool Callback(IntPtr hWnd, IntPtr lParam) {
        if (!IsWindowVisible(hWnd)) return true;

        uint pid;
        GetWindowThreadProcessId(hWnd, out pid);
        if (pid == 0) return true;

        StringBuilder sb = new StringBuilder(256);
        GetWindowText(hWnd, sb, 256);
        string title = sb.ToString();

        if (title.IndexOf("Claude Code", StringComparison.OrdinalIgnoreCase) >= 0 && title.Length > 0) {
            titleMatches.Add(hWnd);
            return true;
        }

        try {
            using (Process p = Process.GetProcessById((int)pid)) {
                string name = p.ProcessName.ToLower();
                if (name.Contains("windowsterminal") || name.Contains("conhost") || name.Contains("claude")) {
                    procMatches.Add(hWnd);
                }
            }
        } catch {}

        return true;
    }

    public static IntPtr FindClaudeWindow() {
        titleMatches.Clear();
        procMatches.Clear();
        EnumWindows(new EnumWindowsProc(Callback), IntPtr.Zero);

        if (titleMatches.Count > 0) return titleMatches[0];
        if (procMatches.Count > 0) return procMatches[0];
        return IntPtr.Zero;
    }

    public static void FocusWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return;
        if (IsIconic(hWnd)) ShowWindow(hWnd, 9);

        uint targetThreadId = GetWindowThreadProcessId(hWnd, IntPtr.Zero);
        uint currentThreadId = GetCurrentThreadId();

        if (targetThreadId != currentThreadId) {
            AttachThreadInput(targetThreadId, currentThreadId, true);
            SetForegroundWindow(hWnd);
            AttachThreadInput(targetThreadId, currentThreadId, false);
        } else {
            SetForegroundWindow(hWnd);
        }
    }
}
"@ -OutputAssembly $dll -OutputType Library
}

Add-Type -Path $dll

$hwnd = [WindowFinder]::FindClaudeWindow()
if ($hwnd -ne [IntPtr]::Zero) {
    [WindowFinder]::FocusWindow($hwnd)
}
