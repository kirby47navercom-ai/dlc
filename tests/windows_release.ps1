#requires -Version 7.2
# Export into staging, test only the embedded pack, then publish the verified local ZIP.
[CmdletBinding()]
param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Windows에서 실행 파일과 내장 팩을 함께 검사한다.' }
$engine = (Get-Command $Godot -CommandType Application).Source
$root = Split-Path $PSScriptRoot -Parent
$checks = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'checks.psd1')
$out = Join-Path $root 'exports'
[IO.Directory]::CreateDirectory($out) | Out-Null
$ignore = Join-Path $out '.gdignore'
if (!(Test-Path -LiteralPath $ignore)) { [IO.File]::WriteAllText($ignore, '') }
# Keep external verification scripts out of both res:// and the package.
$work = Join-Path ([IO.Path]::GetTempPath()) ('dlc-win-' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path $work 'candidate'
$pack = Join-Path $stage 'dlc.exe'
[IO.Directory]::CreateDirectory($stage) | Out-Null
Write-Host "Windows 검사 폴더  $work"

function Invoke-BuildCheck {
    param([string]$Name, [string[]]$Options, [string]$Expected, [switch]$Hidden)
    $log = if ($Hidden) { Invoke-DlcHidden $engine $Options } else { & $engine @Options 2>&1 | ForEach-Object { "$_" } }
    $code = $LASTEXITCODE
    $file = Join-Path $work ($Name.Replace('/','_') + '.log')
    [IO.File]::WriteAllLines($file, [string[]]$log, [Text.UTF8Encoding]::new($false))
    $errors = $log | Select-String 'ERROR:|WARNING:|FAIL |SCRIPT ERROR'
    if ($code -ne 0 -or $errors -or ($Expected -and !($log | Select-String $Expected))) {
        $log | Select-Object -First 10 | Write-Host
        throw "실패 $Name  $file"
    }
    Write-Host "PASS $Name"
}

Invoke-BuildCheck 'import' @('--path',$root,'--headless','--import')
Invoke-BuildCheck 'export' @('--path',$root,'--headless','--export-release','Windows Desktop',$pack)
if (!(Test-Path -LiteralPath $pack -PathType Leaf)) { throw 'Windows 실행 파일을 찾을 수 없다.' }

# Input drivers are dependencies of the campaign scripts, never stand-alone tests.
$drivers = Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter '*.gd' | ForEach-Object { 'tests/' + $_.BaseName }
$tests = @($checks.tests) + @($checks.rendered.Keys) + @($drivers)
foreach ($test in $tests | Sort-Object -Unique) {
    $dst = Join-Path $work ($test + '.gd')
    [IO.Directory]::CreateDirectory((Split-Path $dst -Parent)) | Out-Null
    $script = Get-Content -LiteralPath (Join-Path $root ($test+'.gd')) -Raw -Encoding utf8
    # The executable deliberately omits test scripts. Preserve inheritance and use
    # external paths for test-only dependencies, leaving all game paths untouched.
    $script = $script -replace '((?:extends |preload\()")res://(tests/|city/book/test_book\.gd")', ('$1' + $work.Replace('\','/') + '/$2')
    [IO.File]::WriteAllText($dst, $script, [Text.UTF8Encoding]::new($false))
}

$fonts = @(Get-ChildItem -LiteralPath (Join-Path $root 'interface/type') -Filter '*-OFL.txt' | Sort-Object Name)
if ($fonts.Count -ne 5) { throw '글꼴 고지 수와 내장 글꼴을 대조한다.' }
$fonts | ForEach-Object {
    $_.Name
    Get-Content -LiteralPath $_.FullName -Raw -Encoding utf8
} | Set-Content -LiteralPath (Join-Path $stage 'Font-LICENSES.txt') -Encoding utf8

$oldData = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
# The editor resolves missing res:// files from its current directory.
# Keep the test tree one level up, outside the candidate directory.
Push-Location -LiteralPath $stage
try {
    $env:APPDATA = Join-Path $work 'profile'
    $env:LOCALAPPDATA = Join-Path $work 'local'
    [IO.Directory]::CreateDirectory($env:APPDATA) | Out-Null
    [IO.Directory]::CreateDirectory($env:LOCALAPPDATA) | Out-Null
    $base = @('--main-pack',$pack)
    Invoke-BuildCheck 'notices' ($base + @('--headless','--script',"$work/tests/pack_notice.gd",'--quit-after','60','--',"$stage/Godot-LICENSE.txt")) 'PASS isolated'
    $layout = Join-Path $work 'control-layout.bin'
    $probe = @('--headless','--script',"$work/tests/pack_layout.gd",'--quit-after','60','--')
    Invoke-BuildCheck 'source_layout' (@('--path',$root) + $probe + @('record',$layout)) 'PASS layout record'
    Invoke-BuildCheck 'pack_layout' ($base + $probe + @('check',$layout)) 'PASS layout check'
    foreach ($test in $checks.tests) {
        $flags = @('--headless','--script',"$work/$test.gd",'--quit-after','150000')
        if ($test -notin $checks.realTime) { $flags += @('--fixed-fps','60') }
        Invoke-BuildCheck $test ($base + $flags) 'PASS|\b0 failures| OK |World art:'
    }
    . (Join-Path $PSScriptRoot 'render_pass.ps1')
    Invoke-DlcRenderPass {
        $gl = @('--position','-3000,-3000','--audio-driver','Dummy','--disable-vsync',
            '--rendering-method','gl_compatibility','--fixed-fps','60','--quit-after','15000','--script')
        foreach ($item in $checks.rendered.GetEnumerator() | Sort-Object Key) {
            $name = $item.Key
            $renderArgs = $gl.Clone()
            if ($checks.renderFrameLimits.ContainsKey($name)) {
                $renderArgs[$renderArgs.IndexOf('--quit-after') + 1] = $checks.renderFrameLimits[$name]
            }
            Invoke-BuildCheck ("render_" + $name) ($base + $renderArgs + @("$work/$name.gd",'--',('--capture-dir=' + $work.Replace('\','/')))) $item.Value -Hidden
        }

        foreach ($set in $checks.captures.GetEnumerator()) {
            $count = @(Get-ChildItem -LiteralPath $work -File -Filter ($set.Key + '.png')).Count
            if ($count -ne $set.Value) { throw "캡처 수 불일치  $($set.Key)  $count / $($set.Value)" }
        }
        Write-Host 'PASS packaged scene captures'

        # Start the actual release template, independently of the editor binary.
        $log = Join-Path $work 'windows.log'
        $argsWin = @('--position','-3000,-3000','--audio-driver','Dummy','--max-fps','60',
            '--log-file',$log)
        Invoke-DlcHidden $pack $argsWin -TimeoutMs 30000 -CloseGame | Out-Null
        if ($LASTEXITCODE -eq -2) { throw '실행한 dlc 창에 정상 종료 요청을 보낼 수 없다.' }
        if ($LASTEXITCODE -eq -1) { throw '실행 파일이 제한 시간 안에 종료되지 않았다.' }
        $run = Get-Content -LiteralPath $log -Encoding utf8
        if ($LASTEXITCODE -ne 0 -or !($run | Select-String 'Godot Engine') -or ($run | Select-String 'ERROR:|WARNING:')) {
            throw "Windows 실행 기록을 확인한다. $log"
        }
        Write-Host 'PASS Windows x64'
    }
} finally {
    Pop-Location
    $env:APPDATA = $oldData
    $env:LOCALAPPDATA = $oldLocal
}

$files = @($pack,"$stage/Font-LICENSES.txt","$stage/Godot-LICENSE.txt")
$archive = Join-Path $stage 'dlc-windows-x64.zip'
Compress-Archive -LiteralPath $files -DestinationPath $archive -CompressionLevel Fastest
$zip = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    if ($zip.Entries.Count -ne $files.Count) { throw 'ZIP 항목 수 불일치' }
    foreach ($source in $files) {
        $entry = $zip.GetEntry([IO.Path]::GetFileName($source))
        if (!$entry -or !$entry.Length) { throw "누락 $source" }
        $stream = $entry.Open()
        try { $actual = (Get-FileHash -InputStream $stream).Hash } finally { $stream.Dispose() }
        if ($actual -ne (Get-FileHash -LiteralPath $source).Hash) { throw "ZIP 검증 실패 $source" }
    }
} finally { $zip.Dispose() }
foreach ($file in $files + $archive) { Copy-Item -LiteralPath $file -Destination $out -Force }
$zipPath = Join-Path $out 'dlc-windows-x64.zip'
if ((Get-FileHash $zipPath).Hash -ne (Get-FileHash $archive).Hash) { throw '최종 ZIP 복사본 불일치' }
Write-Host "PASS Windows ZIP  $zipPath"
Get-FileHash -LiteralPath $zipPath
