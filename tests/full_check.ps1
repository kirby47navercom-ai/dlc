#requires -Version 7.2
# Run explicitly for a full game review. Output and Antigravity history stay in the local Git directory.
[CmdletBinding()]
param([string]$Godot = 'godot')

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$gitDir = git -C $project rev-parse --absolute-git-dir
if ($LASTEXITCODE -ne 0) { throw 'Git 작업 폴더를 찾을 수 없다.' }
$work = Join-Path $gitDir ('planning/check-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
[System.IO.Directory]::CreateDirectory($work) | Out-Null
$failed = [Collections.Generic.List[string]]::new()
$checks = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'checks.psd1')
$tests = $checks.tests
$realTime = $checks.realTime
$motion = $checks.motion
$profile = Join-Path $work 'profile'
$localProfile = Join-Path $work 'local'
[IO.Directory]::CreateDirectory($profile) | Out-Null
[IO.Directory]::CreateDirectory($localProfile) | Out-Null

function Invoke-GameCheck {
    param([string]$Name, [string[]]$Options, [string]$Expected, [switch]$Hidden)
    $path = Join-Path $work ($Name.Replace('/','_') + '.log')
    # Isolate play and display tests even if a fixture forgets to override
    # user://. Keep the editor import and dialogue client on their usual paths.
    $oldData = $env:APPDATA
    $oldLocal = $env:LOCALAPPDATA
    try {
        if ($Name -ne 'import') {
            $env:APPDATA = $profile
            $env:LOCALAPPDATA = $localProfile
        }
        $log = if ($Hidden) { Invoke-DlcHidden $Godot (@('--path',$project) + $Options) }
            else { & $Godot --path $project @Options 2>&1 | ForEach-Object { "$_" } }
        $code = $LASTEXITCODE
    } finally {
        $env:APPDATA = $oldData
        $env:LOCALAPPDATA = $oldLocal
    }
    $log | Set-Content -LiteralPath $path -Encoding utf8
    if ($code -ne 0 -or ($log | Select-String 'ERROR:|WARNING:|FAIL |SCRIPT ERROR') -or
        ($Expected -and !($log | Select-String $Expected))) {
        $failed.Add($Name)
        Write-Warning "실패 $Name (exit $code) $path"
        $log | Select-Object -Last 8 | Write-Host
    } else {
        Write-Host "PASS $Name"
    }
}

Write-Host "검사 기록 및 효과 캡처 폴더  $work"
Invoke-GameCheck -Name 'import' -Options @('--headless','--import')
if ($failed.Count) { throw 'Godot 리소스 등록에 실패했다.' }
try {
    & (Join-Path $PSScriptRoot 'review_dialogue.ps1') -Godot $Godot
} catch {
    $failed.Add('Antigravity')
    Write-Warning $_.Exception.Message
}

foreach ($test in $tests) {
    $options = @('--headless','--script',"res://$test.gd",'--quit-after','150000')
    if ($test -notin $realTime) { $options += @('--fixed-fps','60') }
    Invoke-GameCheck $test $options 'PASS|\b0 failures| OK |World art:'
    if ($test -in $motion) {
        foreach ($hz in 30,144) {
            Invoke-GameCheck "$test-$hz" @('--headless','--fixed-fps',$hz,'--script',"res://$test.gd",'--quit-after','40000') 'PASS|\b0 failures'
        }
    }
}

# Use a real GL window on a hidden desktop. The headless dummy renderer cannot check these pixels.
. (Join-Path $PSScriptRoot 'render_pass.ps1')
Invoke-DlcRenderPass {
    $gl = @('--position','-3000,-3000','--audio-driver','Dummy','--disable-vsync',
            '--rendering-method','gl_compatibility','--fixed-fps','60','--quit-after','15000','--script')
    $capture = '--capture-dir=' + $work.Replace('\','/')
    foreach ($item in $checks.rendered.GetEnumerator() | Sort-Object Key) {
        $scene = $item.Key
        $renderArgs = $gl.Clone()
        if ($checks.renderFrameLimits.ContainsKey($scene)) {
            $renderArgs[$renderArgs.IndexOf('--quit-after') + 1] = $checks.renderFrameLimits[$scene]
        }
        Invoke-GameCheck "render_$scene" ($renderArgs + @("res://$scene.gd",'--',$capture)) $item.Value -Hidden
    }
}
$images = $checks.captures
foreach ($set in $images.GetEnumerator()) {
    if (@(Get-ChildItem -LiteralPath $work -Filter ($set.Key + '.png')).Count -ne $set.Value) {
        $failed.Add('captures ' + $set.Key)
    }
}

$checker = Join-Path $HOME '.codex/skills/godot-shaders-vfx/scripts/shader_check.py'
if (Test-Path -LiteralPath $checker) {
    $oldGodot = $env:GODOT_EXE
    $oldUtf8 = $env:PYTHONUTF8
    try {
        $env:GODOT_EXE = (Get-Command $Godot -CommandType Application).Source
        $env:PYTHONUTF8 = '1'
        # Keep ignored checkouts, exports and imported caches out of the shader set.
        # Include new shaders during development, before they are added to the index.
        $files = @(git -C $project -c core.quotePath=false ls-files --cached --others --exclude-standard -- '*.gdshader')
        if ($LASTEXITCODE -or !$files.Count) { throw '게임 셰이더 목록을 읽지 못했다.' }
        $shaders = @($files | ForEach-Object { "res://$_" })
        & python $checker --project $project @shaders 2>&1 | Tee-Object -FilePath (Join-Path $work 'shaders.log')
        if ($LASTEXITCODE -ne 0) { $failed.Add('shaders') }
    } finally {
        $env:GODOT_EXE = $oldGodot
        $env:PYTHONUTF8 = $oldUtf8
    }
} else { Write-Warning '외부 셰이더 검사 도구를 찾지 못해 실제 렌더링 검사만 실행했다.' }

if ($failed.Count) { throw "전체 검사 미완료  $($failed -join ', ')" }
Write-Host "자동 검사 통과  $($tests.Count)종, 동작 추가 $($motion.Count * 2)회, 실제 렌더링 $($checks.rendered.Count)종"
Write-Host '마지막으로 대사 제안과 캡처를 장면별로 대조한다.'
