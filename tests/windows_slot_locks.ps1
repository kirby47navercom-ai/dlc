#requires -Version 7.2
# Run with a prepared Godot project, or pass -Pack <path to an exported dlc.exe>.
param([string]$Godot = 'godot', [string]$Pack)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw '이 검사는 Windows의 파일 공유 모드를 사용한다.' }
$engine = (Get-Command $Godot -CommandType Application).Source
$root = Split-Path -Parent $PSScriptRoot
$source = if ($Pack) { @('--main-pack', (Resolve-Path -LiteralPath $Pack).Path) } else { @('--path', $root) }
$script = Join-Path $PSScriptRoot 'windows_slot_locks.gd'
$work = Join-Path ([IO.Path]::GetTempPath()) ('dlc-locks-' + [guid]::NewGuid().ToString('N'))
$before = $env:APPDATA
$local = $env:LOCALAPPDATA
$handles = [Collections.Generic.List[IO.FileStream]]::new()
$readOnly = [Collections.Generic.List[string]]::new()
$cases = @{}
$locks = [ordered]@{
    primary=''; backup='.bak'; temporary='.tmp'; backup_stage='.bak.tmp'; primary_read=''; backup_read='.bak'
    primary_shared=''; backup_shared='.bak'; primary_readonly=''; backup_readonly='.bak'
}
$alley = '{"format":"dlc.journal","version":2,"time":100,"seconds":10,"first":{"version":1,"stage":1,"evidence":1,"solved":0,"x":750},"city":{}}'
$city = '{"format":"dlc.journal","version":2,"time":200,"seconds":20,"first":{"version":1,"stage":6,"evidence":31,"solved":7,"x":4400},"city":{"version":1,"level":1,"zone":1,"flags":{}}}'

function Invoke-DlcLockCheck([string]$Phase, [int]$Checks) {
    # A GUI build of Godot returns immediately unless PowerShell drains a pipeline.
    $result = & $engine @source --headless --script $script --quit-after 60 -- $work.Replace('\','/') $Phase 2>&1 |
        ForEach-Object { "$_" }
    $result | Write-Output
    if ($LASTEXITCODE -or ($result -match 'ERROR:|WARNING:|^FAIL ') -or
            !($result -match "^Slot locks $Phase . $Checks checks, 0 failures$")) { throw "저장 잠금 검사 실패 $Phase" }
}

$null = New-Item -ItemType Directory -Path $work
try {
    $env:APPDATA = (New-Item -ItemType Directory -Path "$work/profile").FullName
    $env:LOCALAPPDATA = (New-Item -ItemType Directory -Path "$work/local").FullName
    $null = New-Item -ItemType File -Path "$work/sandbox.marker"
    foreach ($kind in 'auto','quick','manual_01','preferences') {
        if ($kind -eq 'preferences') {
            $first = '{"version":2,"options":{"music":65}}'
            $previous = '{"version":2,"options":{"music":25}}'
            $next = '{"version":2,"options":{"music":35}}'
        } else {
            $first = $alley
            $previous = $alley.Replace('"x":750','"x":700')
            $next = $city
        }
        [IO.File]::WriteAllText("$work/${kind}_target.json", $next)
        foreach ($name in $locks.Keys) {
            $path = Join-Path $work "${kind}_$name.json"
            [IO.File]::WriteAllText($path, $first)
            [IO.File]::WriteAllText("$path.bak", $previous)
            [IO.File]::WriteAllText("$path.city", $city)
            [IO.File]::WriteAllText("$path.city.bak", $alley)
            $cases[$path] = @($first, $previous)
            $held = $path + $locks[$name]
            if ($held.EndsWith('.tmp')) { [IO.File]::WriteAllText($held, 'pending') }
            if ($name.EndsWith('_readonly')) {
                [IO.File]::SetAttributes($held, [IO.FileAttributes]::ReadOnly)
                $readOnly.Add($held)
                continue
            }
            $share = if ($name -in 'primary','backup') { [IO.FileShare]::None }
                elseif ($name.EndsWith('_shared')) { [IO.FileShare]::ReadWrite }
                else { [IO.FileShare]::Read }
            $handles.Add([IO.File]::Open($held, [IO.FileMode]::Open, [IO.FileAccess]::Read, $share))
        }
    }
    # An arrival and F5 plus both directions of queued and synchronous paired saves.
    $singleWrites = 2
    $pairedWrites = 4
    $checkpointChecks = $locks.Count * ($singleWrites + $pairedWrites * 3)
    Invoke-DlcLockCheck 'held' ($cases.Count * 5 + $checkpointChecks)
    foreach ($stream in $handles) { $stream.Dispose() }
    $handles.Clear()
    foreach ($file in $readOnly) { [IO.File]::SetAttributes($file, [IO.FileAttributes]::Normal) }
    $readOnly.Clear()
    foreach ($path in $cases.Keys) {
        if ([IO.File]::ReadAllText($path) -cne $cases[$path][0] -or
                [IO.File]::ReadAllText("$path.bak") -cne $cases[$path][1] -or
                [IO.File]::ReadAllText("$path.city") -cne $city -or
                [IO.File]::ReadAllText("$path.city.bak") -cne $alley) { throw "기존 기록 변경 $path" }
    }
    # Read back the previously locked destination after every successful retry.
    Invoke-DlcLockCheck 'retry' ($cases.Count * 6 + $checkpointChecks + $locks.Count * ($singleWrites + $pairedWrites))
    foreach ($path in $cases.Keys) {
        if ([IO.File]::ReadAllText("$path.bak") -cne $cases[$path][0]) { throw "직전 기록 유실 $path" }
    }
    Invoke-DlcLockCheck 'erase' ($cases.Count * 2)
    if (Get-ChildItem -LiteralPath $work -File -Filter '*.json*' | Where-Object Name -NotLike '*_target.json') {
        throw '삭제 재시도 후 기록이 남았다.'
    }
    "PASS $($cases.Count) Windows save locks and retries"
} finally {
    foreach ($stream in $handles) { $stream.Dispose() }
    foreach ($file in $readOnly) {
        if ([IO.File]::Exists($file)) { [IO.File]::SetAttributes($file, [IO.FileAttributes]::Normal) }
    }
    $env:APPDATA = $before
    $env:LOCALAPPDATA = $local
    $folder = Get-Item -LiteralPath $work
    if ($folder.FullName -ceq [IO.Path]::GetFullPath($work) -and $folder.Name -match '^dlc-locks-[0-9a-f]{32}$' -and
            $folder.Parent.FullName -eq [IO.Path]::GetTempPath().TrimEnd('\') -and
            !($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) -and
            !(Get-ChildItem -LiteralPath $work -Recurse -Force -Attributes ReparsePoint)) {
        Remove-Item -LiteralPath $folder.FullName -Recurse -Force
    }
}
