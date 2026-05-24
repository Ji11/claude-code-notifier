$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ClaudeDir = "$env:USERPROFILE\.claude"

Write-Host "Claude Code Notifier Setup" -ForegroundColor Cyan
Write-Host "=========================="

# 1. Copy scripts
Write-Host "[1/4] Copying scripts to $ClaudeDir..."
@("toast-auth.ps1", "toast-idle.ps1", "toast-switch.ps1", "toast-switch.vbs") | ForEach-Object {
    Copy-Item "$ScriptDir\$_" "$ClaudeDir\$_" -Force
    Write-Host "  $_"
}

# 2. Compile toast-switch.dll
Write-Host "[2/4] Compiling toast-switch.dll..."
$dllPath = "$ClaudeDir\toast-switch.dll"
Add-Type -TypeDefinition @"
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
"@ -OutputAssembly $dllPath -OutputType Library -ErrorAction Stop
Write-Host "  toast-switch.dll compiled"

# 3. Register claudecode:// protocol handler
Write-Host "[3/4] Registering claudecode:// protocol..."
New-Item -Path "HKCU:\Software\Classes\claudecode" -Force | Out-Null
Set-ItemProperty -Path "HKCU:\Software\Classes\claudecode" -Name "(Default)" -Value "URL:Claude Code" -ErrorAction SilentlyContinue
Set-ItemProperty -Path "HKCU:\Software\Classes\claudecode" -Name "URL Protocol" -Value "" -ErrorAction SilentlyContinue
New-Item -Path "HKCU:\Software\Classes\claudecode\shell\open\command" -Force | Out-Null
Set-ItemProperty -Path "HKCU:\Software\Classes\claudecode\shell\open\command" -Name "(Default)" -Value "wscript.exe `"$ClaudeDir\toast-switch.vbs`""
Write-Host "  Protocol handler registered"

# 4. Merge hooks into settings.local.json
Write-Host "[4/4] Merging hooks into settings.local.json..."
$settingsPath = "$ClaudeDir\settings.local.json"
if (Test-Path $settingsPath) {
    $settings = Get-Content $settingsPath -Raw | ConvertFrom-Json
} else {
    $settings = @{}
}

$hooksJson = @"
{
  "hooks": {
    "Notification": [
      {
        "matcher": "permission_prompt",
        "hooks": [
          {
            "type": "command",
            "command": "powershell -NoProfile -WindowStyle Hidden -File $($ClaudeDir -replace '\\','/')\toast-auth.ps1"
          }
        ]
      },
      {
        "matcher": "idle_prompt",
        "hooks": [
          {
            "type": "command",
            "command": "powershell -NoProfile -WindowStyle Hidden -File $($ClaudeDir -replace '\\','/')\toast-idle.ps1"
          }
        ]
      }
    ]
  }
}
"@ | ConvertFrom-Json

$settings | Add-Member -Name "hooks" -Value $hooksJson.hooks -MemberType NoteProperty -Force
$settings | ConvertTo-Json -Depth 10 | Set-Content $settingsPath -Encoding UTF8
Write-Host "  Hooks merged into settings.local.json"

Write-Host ""
Write-Host "Setup complete. Restart Claude Code for hooks to take effect." -ForegroundColor Green
