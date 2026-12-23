#requires -Version 7.2
# A second Godot window can release a synthetic held key in another test.
# Only serialize desktop rendering. Imports, headless play and dialogue review may overlap.
function Invoke-DlcRenderPass {
    [CmdletBinding()]
    param([Parameter(Mandatory)][scriptblock]$Run)
    $gate = [System.Threading.Mutex]::new($false, 'Godot.dlc.desktop.captures')
    $owned = $false
    try {
        try {
            $owned = $gate.WaitOne(0)
            if (!$owned) {
                Write-Host '다른 dlc 화면 검사가 끝나면 이어서 캡처한다.'
                $owned = $gate.WaitOne()
            }
        } catch [System.Threading.AbandonedMutexException] {
            # The prior owner exited. WaitOne has already granted us ownership.
            $owned = $true
        }
        & $Run
    } finally {
        if ($owned) { $gate.ReleaseMutex() }
        $gate.Dispose()
    }
}

# Render on a separate, never-shown desktop of the same session. The GPU still draws,
# but no window appears, takes focus or reaches the user's input.
if (!('DlcHiddenDesktop' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class DlcHiddenDesktop {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct StartupInfo {
        public int cb; public string reserved; public string desktop; public string title;
        public int x, y, width, height, columns, rows, fill, flags;
        public short show, reserved2; public IntPtr reserved3, input, output, error;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct ProcessInfo { public IntPtr process, thread; public int pid, tid; }
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
    [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcess(string app, string command, IntPtr pa, IntPtr ta, bool inherit, int flags,
        IntPtr env, string dir, ref StartupInfo info, out ProcessInfo process);
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr handle, uint ms);
    [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr handle, out int code);
    [DllImport("kernel32.dll")] static extern bool GetProcessHandleCount(IntPtr process, out uint count);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll")] static extern bool TerminateProcess(IntPtr handle, int code);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetHandleInformation(SafeFileHandle handle, int mask, int flags);
    private delegate bool Callback(IntPtr window, IntPtr argument);
    [DllImport("user32.dll")] private static extern bool EnumDesktopWindows(IntPtr desk, Callback callback, IntPtr argument);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr window, out int pid);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern int GetWindowText(IntPtr window,System.Text.StringBuilder text,int count);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] private static extern bool PostMessage(IntPtr w,int msg,IntPtr arg,IntPtr lparam);
    const string Name = "dlc_checks";

    // Exercise the release template's normal close path with its title music
    // still playing. Only the child launched on this hidden desktop is eligible.
    static bool CloseGameWindow(IntPtr desk, ProcessInfo child) {
        bool sent = false;
        for (int i = 0; i < 40 && !sent; i++) {
            EnumDesktopWindows(desk, delegate(IntPtr window, IntPtr data) {
                int owner;
                GetWindowThreadProcessId(window, out owner);
                if (owner != child.pid || !IsWindowVisible(window)) return true;
                var title = new System.Text.StringBuilder(260);
                GetWindowText(window, title, title.Capacity);
                if (title.ToString() == "dlc")
                    sent = PostMessage(window, 0x0010, IntPtr.Zero, IntPtr.Zero); // WM_CLOSE
                return !sent;
            }, IntPtr.Zero);
            if (!sent && WaitForSingleObject(child.process, 250) != 258) break;
        }
        return sent;
    }

    // Sample only the child we just created. A missing sample stays zero so
    // the release check can fail after the normal WM_CLOSE and cleanup.
    static bool ObserveAndClose(IntPtr desk, ProcessInfo child, uint[] samples) {
        if (WaitForSingleObject(child.process, 5600) != 258) return false;
        if (samples != null) {
            for (int i = 0; i < samples.Length; ++i) {
                if (i > 0 && WaitForSingleObject(child.process, 1000) != 258) return false;
                if (!GetProcessHandleCount(child.process, out samples[i])) break;
            }
        }
        return CloseGameWindow(desk, child);
    }

    public static int Run(string command, string directory, string log, uint timeout, bool closeGame, uint[] samples = null) {
        IntPtr desk = CreateDesktop(Name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
        if (desk == IntPtr.Zero) throw new InvalidOperationException("CreateDesktop " + Marshal.GetLastWin32Error());
        try {
            using (var file = new FileStream(log, FileMode.Create, FileAccess.Write, FileShare.Read)) {
                SetHandleInformation(file.SafeFileHandle, 1, 1);
                var info = new StartupInfo();
                info.cb = Marshal.SizeOf(info);
                info.desktop = "WinSta0\\" + Name;
                info.flags = 0x100; // STARTF_USESTDHANDLES
                info.output = info.error = file.SafeFileHandle.DangerousGetHandle();
                ProcessInfo p;
                // CREATE_NO_WINDOW: the console wrapper never shows either.
                if (!CreateProcess(null, command, IntPtr.Zero, IntPtr.Zero, true, 0x08000000, IntPtr.Zero, directory, ref info, out p))
                    throw new InvalidOperationException("CreateProcess " + Marshal.GetLastWin32Error());
                int code;
                bool requested = !closeGame || ObserveAndClose(desk, p, samples);
                if (!requested || WaitForSingleObject(p.process, timeout) != 0) {
                    TerminateProcess(p.process, -1);
                    WaitForSingleObject(p.process, 5000);
                    code = requested ? -1 : -2;
                } else GetExitCodeProcess(p.process, out code);
                CloseHandle(p.thread);
                CloseHandle(p.process);
                return code;
            }
        } finally { CloseDesktop(desk); }
    }
}
'@
}

# Same contract as `& $exe @args 2>&1`: returns the output lines and sets $LASTEXITCODE.
# With -CloseGame, the timeout starts after warm-up, optional sampling and WM_CLOSE.
# A process still running after -TimeoutMs is terminated and reports exit code -1.
function Invoke-DlcHidden {
    param([Parameter(Mandatory)][string]$File, [string[]]$Arguments, [uint32]$TimeoutMs = [uint32]::MaxValue,
        [switch]$CloseGame, [uint32[]]$HandleSamples)
    if ($HandleSamples -and !$CloseGame) { throw '핸들 측정에는 -CloseGame이 필요하다.' }
    $quoted = foreach ($a in @($File) + $Arguments) {
        if ($a -and $a -notmatch '[\s"]') { $a; continue }
        # Windows argv rules: double backslashes before a quote, escape the quote.
        '"' + ($a -replace '(\\*)"','$1$1\"' -replace '(\\+)$','$1$1') + '"'
    }
    $log = [IO.Path]::GetTempFileName()
    try {
        $global:LASTEXITCODE = [DlcHiddenDesktop]::Run(($quoted -join ' '), (Get-Location).ProviderPath,
            $log, $TimeoutMs, $CloseGame.IsPresent, $HandleSamples)
        Get-Content -LiteralPath $log -Encoding utf8
    } finally {
        Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    }
}
