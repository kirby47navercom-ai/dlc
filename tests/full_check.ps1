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
$tests = @(
    'tests/cast_scale'
    'tests/walkers'
    'tests/portraits'
    'tests/campaign_continuity'
    'tests/growth_routes'
    'tests/growth_loop'
    'tests/growth_economy'
    'growth/ui/test_workshop'
    'growth/challenges/test_challenges'
    'city/book/test_hud'
    'tests/movement_test'
    'tests/case_test'
    'tests/window_close'
    'city/book/test_book'
    'city/machines/test_record'
    'city/machines/test_devices'
    'audio/city/test_soundscape'
    'tests/playthrough'
    'tests/city_platforms'
    'tests/city_revisit'
    'tests/city_play'
    'tests/automation'
    'tests/save_recovery'
    'tests/chain_fx'
    'tests/motion_feel'
    'tests/world_art'
    'tests/footwork'
    'tests/scrapbook_resources'
    'tests/companion_motion'
    'tests/turning'
    'tests/transitions'
    'tests/mirrored_motion'
    'tests/resident_motion'
    'tests/film_recovery'
    'tests/redaction'
    'tests/press'
    'tests/film_comparison'
    'tests/dialogue_inventory'
    'tests/field_effects'
    'tests/graphic_previews'
    'tests/page_turn'
    'tests/insight'
    'tests/return_mail'
    'tests/command_keys'
    'tests/scene_soak'
)
$realTime = @('tests/window_close','audio/city/test_soundscape','city/book/test_book','city/machines/test_record')
$motion = @('tests/mirrored_motion','tests/transitions','tests/turning','tests/footwork','tests/motion_feel','tests/insight')

function Invoke-GameCheck {
    param([string]$Name, [string[]]$Options, [string]$Expected)
    $path = Join-Path $work ($Name.Replace('/','_') + '.log')
    $log = & $Godot --path $project @Options 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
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
    $options = @('--headless','--script',"res://$test.gd",'--quit-after','34000')
    if ($test -notin $realTime) { $options += @('--fixed-fps','60') }
    Invoke-GameCheck $test $options 'PASS|\b0 failures| OK |World art:'
    if ($test -in $motion) {
        foreach ($hz in 30,144) {
            Invoke-GameCheck "$test-$hz" @('--headless','--fixed-fps',$hz,'--script',"res://$test.gd",'--quit-after','10000') 'PASS|\b0 failures'
        }
    }
}

# Use a real offscreen-positioned GL window. The headless dummy renderer cannot check these pixels.
$gl = @('--position','-3000,-3000','--audio-driver','Dummy','--disable-vsync',
        '--rendering-method','gl_compatibility','--fixed-fps','60','--quit-after','3500','--script')
Invoke-GameCheck 'pixels' ($gl + 'res://tests/pixel_layer_test.gd') 'PASS pixel layer'
Invoke-GameCheck 'outlines' ($gl + 'res://tests/field_outline.gd') 'Field outline failures: 0'
$capture = '--capture-dir=' + $work.Replace('\','/')
Invoke-GameCheck 'effects' ($gl + @('res://tests/field_effects.gd','--',$capture)) '18 rendered frames, 0 failures'
if (@(Get-ChildItem -LiteralPath $work -Filter 'fx_*.png').Count -ne 18) { $failed.Add('captures') }
Invoke-GameCheck 'previews' ($gl + @('res://tests/graphic_previews.gd','--',$capture)) '14 rendered frames, 0 failures'
if (@(Get-ChildItem -LiteralPath $work -Filter '*_study.png').Count -ne 14) { $failed.Add('previews') }

Invoke-GameCheck 'paper' ($gl + @('res://tests/page_turn.gd','--',$capture)) '38 rendered frames, 0 failures'
Invoke-GameCheck 'insight' ($gl + @('res://tests/insight.gd','--',$capture)) '12 rendered frames, 0 failures'
Invoke-GameCheck 'return-mail' ($gl + @('res://tests/return_mail.gd','--',$capture)) '16 rendered frames, 0 failures'
Invoke-GameCheck 'commands' ($gl + @('res://tests/command_keys.gd','--',$capture)) '12 rendered frames, 0 failures'
if (@(Get-ChildItem -LiteralPath $work -Filter 'insight_*.png').Count -ne 12) { $failed.Add('insight') }
if (@(Get-ChildItem -LiteralPath $work -Filter 'post_*.png').Count -ne 16) { $failed.Add('return-mail') }
if (@(Get-ChildItem -LiteralPath $work -Filter 'keys_*.png').Count -ne 12) { $failed.Add('commands') }
if (@(Get-ChildItem -LiteralPath $work -Filter 'leaf_*.png').Count -ne 38) { $failed.Add('paper') }

$checker = Join-Path $HOME '.codex/skills/godot-shaders-vfx/scripts/shader_check.py'
if (Test-Path -LiteralPath $checker) {
    $oldGodot = $env:GODOT_EXE
    $oldUtf8 = $env:PYTHONUTF8
    try {
        $env:GODOT_EXE = (Get-Command $Godot -CommandType Application).Source
        $env:PYTHONUTF8 = '1'
        & python $checker --project $project 2>&1 | Tee-Object -FilePath (Join-Path $work 'shaders.log')
        if ($LASTEXITCODE -ne 0) { $failed.Add('shaders') }
    } finally {
        $env:GODOT_EXE = $oldGodot
        $env:PYTHONUTF8 = $oldUtf8
    }
} else { Write-Warning '외부 셰이더 검사 도구를 찾지 못해 실제 렌더링 검사만 실행했다.' }

if ($failed.Count) { throw "전체 검사 미완료  $($failed -join ', ')" }
Write-Host "자동 검사 통과  $($tests.Count)종, 동작 추가 $($motion.Count * 2)회, 실제 렌더링 8종"
Write-Host '마지막으로 대사 제안과 캡처를 장면별로 대조한다.'
