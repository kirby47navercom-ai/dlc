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
