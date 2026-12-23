#requires -Version 7.2
# Exercise the shipped renderer, without the editor, on our own hidden desktop.
[CmdletBinding()]
param(
    [string]$Game = (Join-Path $PSScriptRoot '../exports/dlc.exe'),
    [ValidateRange(12,28800)][int]$Seconds = 12,
    [ValidateSet('default','opengl3','opengl3_angle')][string]$Driver = 'default',
    [string]$Results = [IO.Path]::GetTempPath()
)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Windows 실행 파일에서 핸들 수를 검사한다.' }
$pack = Get-Item -LiteralPath $Game
if ($pack.Name -ne 'dlc.exe' -or $pack.PSIsContainer) { throw '검사할 dlc.exe를 지정한다.' }
. (Join-Path $PSScriptRoot 'render_pass.ps1')

$folder = Join-Path (Get-Item -LiteralPath $Results).FullName ('dlc-handles-' + [guid]::NewGuid().ToString('N'))
$log = Join-Path $folder 'windows.log'
$samples = [uint32[]]::new($Seconds + 1)
$options = @('--position','-3000,-3000','--audio-driver','Dummy','--max-fps','60','--log-file',$log)
if ($Driver -ne 'default') { $options += @('--rendering-driver',$Driver) }

$roam = $env:APPDATA
$local = $env:LOCALAPPDATA
Push-Location -LiteralPath $pack.Directory.FullName
try {
    $env:APPDATA = [IO.Directory]::CreateDirectory((Join-Path $folder 'profile')).FullName
    $env:LOCALAPPDATA = [IO.Directory]::CreateDirectory((Join-Path $folder 'local')).FullName
    Write-Host "Windows 핸들 기록  $folder"
    Invoke-DlcRenderPass {
        Invoke-DlcHidden $pack.FullName $options -TimeoutMs 30000 -CloseGame -HandleSamples $samples | Out-Null
        if ($LASTEXITCODE -eq -2) { throw '검사 중 창이 닫혔거나 정상 종료를 요청할 수 없다.' }
        if ($LASTEXITCODE -eq -1) { throw '실행 파일이 제한 시간 안에 종료되지 않았다.' }
        if ($LASTEXITCODE) { throw "실행 파일 종료 코드 $LASTEXITCODE" }
    }
} finally {
    Pop-Location
    $env:APPDATA = $roam
    $env:LOCALAPPDATA = $local
}

$samples | Set-Content -LiteralPath (Join-Path $folder 'handles.txt') -Encoding ascii
$run = Get-Content -LiteralPath $log -Encoding utf8
$renderer = $run | Where-Object { $_ -match '^OpenGL API' } | Select-Object -First 1
if (!$renderer -or !($run -match '^Godot Engine') -or ($run -match 'ERROR:|WARNING:')) {
    throw "Windows 실행 기록을 확인한다. $log"
}
Write-Host $renderer
$expectsAngle = $Driver -in @('default','opengl3_angle')
if ($expectsAngle -ne ($renderer -match '\bANGLE\b')) {
    throw "요청한 Windows 출력 경로와 실제 실행 기록이 다르다. $Driver  $log"
}
if ($samples -contains 0) { throw '핸들 측정 구간이 비었다.' }

# The observed fault adds ~120 handles/second at 60 FPS. Ignore a one-off
# shader cache or worker startup burst. Check the whole run, not just its end.
for ($i = 12; $i -lt $samples.Length; $i++) {
    if ([long]$samples[$i] - $samples[$i-4] -ge 32 -and
        [long]$samples[$i-4] - $samples[$i-8] -ge 32 -and
        [long]$samples[$i-8] - $samples[$i-12] -ge 32) {
        throw "핸들이 4초마다 32개 이상 3회 연속 증가했다. 구간 $($i-12)~$i 초. $folder"
    }
}
Write-Host "PASS Windows x64  $Seconds s  handles $($samples[0]) -> $($samples[-1])"
