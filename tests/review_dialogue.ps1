#requires -Version 7.2
# Pull only the playable dialogue. Use the project's existing local conversation.
[CmdletBinding()]
param([string]$Godot = "godot", [switch]$English)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$gitDir = git -C $project rev-parse --absolute-git-dir
if ($LASTEXITCODE -ne 0) { throw "프로젝트 Git 디렉터리를 찾을 수 없다." }
$plan = Join-Path $gitDir 'planning'
$idPath = Join-Path $plan 'conversation-id.txt'
$cliPath = Join-Path $plan 'cli-path.txt'
if (!(Test-Path -LiteralPath $idPath) -or !(Test-Path -LiteralPath $cliPath)) {
    throw "기존 대화 설정이 없어 대사 검수를 진행하지 못했다. 새 대화는 만들지 않는다."
}
$thread = (Get-Content -LiteralPath $idPath -Raw -Encoding UTF8).Trim()
$agy = (Get-Content -LiteralPath $cliPath -Raw -Encoding UTF8).Trim()
if ($thread -notmatch '^[a-zA-Z0-9_-]{10,128}$' -or !(Test-Path -LiteralPath $agy -PathType Leaf)) {
    throw "기존 대화 식별자와 Antigravity CLI 경로를 확인해야 한다."
}
$prefix = if ($English) { 'review-en-' } else { 'review-' }
$job = Join-Path $plan ($prefix + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
[System.IO.Directory]::CreateDirectory($job) | Out-Null
$rules = if ($English) { 'dialogue_review_en.txt' } else { 'dialogue_review.txt' }
$prompt = Get-Content -LiteralPath (Join-Path $PSScriptRoot $rules) -Raw -Encoding utf8
$flags = @('--','--json')
if ($English) { $flags += '--english' }
$inventory = & $Godot --headless --path $project --script res://tests/dialogue_inventory.gd @flags 2>&1 |
    ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0 -or ($inventory | Select-String '^(SCRIPT )?ERROR:|^WARNING:')) {
    $inventory | Where-Object { $_ -notlike 'DIALOGUE_JSON=*' } | Write-Host
    throw '대사를 추출하지 못했다.'
}
$payload = ($inventory | Where-Object { $_ -like 'DIALOGUE_JSON=*' }) -replace '^DIALOGUE_JSON=',''
$rows = @($payload | ConvertFrom-Json)
if (!$rows.Count -or !$payload) { throw "대사 목록이 비어 있다." }
$payload | Set-Content -LiteralPath (Join-Path $job 'inventory.json') -Encoding utf8
# 현장 단서와 수첩 추리, 재연을 같은 사건 안에서 읽는다. 대화 안의 순서는 유지한다.
$bundles = @(0..9 | ForEach-Object { ,([Collections.Generic.List[object]]::new()) })
foreach ($row in $rows) {
    if ($null -eq $row.chapter -or $row.chapter -lt -1 -or $row.chapter -gt 6) {
        throw "대사의 사건 번호를 확인한다. $($row.id)"
    }
    $group = if ($row.chapter -ge 0) { [int]$row.chapter }
        elseif ($row.id -match '^(Story|Backup)\.') { 7 }
        elseif ($row.id -match '^(Machine|Letter\d+)\.') { 8 }
        else { 9 }
    $bundles[$group].Add($row)
}
if ($English) {
    # 원문과 번역을 함께 보낼 때 장면의 질문과 대답이 서로 다른 요청으로 갈라지지 않게 한다.
    $parts = [Collections.Generic.List[object]]::new()
    foreach ($chapter in $bundles) {
        $part = [Collections.Generic.List[object]]::new()
        $scene = ''
        foreach ($line in $chapter) {
            $key = $line.id -replace '(\.\d+)+$',''
            if ($part.Count -ge 65 -and $key -cne $scene) {
                $parts.Add($part)
                $part = [Collections.Generic.List[object]]::new()
            }
            $part.Add($line)
            $scene = $key
        }
        if ($part.Count) { $parts.Add($part) }
    }
    $bundles = $parts
}
$total = 0
$changes = 0
foreach ($i in 0..($bundles.Count-1)) {
    $part = $bundles[$i]
    if (!$part.Count) { continue }
    $seq = $i + 1
    $lines = foreach ($line in $part) {
        $text = '{0} {1}|{2}' -f $line.id,$line.speaker,$line.line
        if ($English) { $text += '|' + $line.english }
        $text
    }
    $request = $prompt.Trim() + [char]10 + "묶음 ${seq}/$($bundles.Count) ($($part.Count)줄)" + [char]10 + ($lines -join [char]10)
    if ($request.Length -gt 28500) { throw "대사를 장면 단위로 더 나누어야 한다." }
    $source = Join-Path $job "ask-$seq.txt"
    $reply = Join-Path $job "reply-$seq.json"
    $log = Join-Path $job "status-$seq.log"
    $request | Set-Content -LiteralPath $source -Encoding utf8 -NoNewline
    & $agy --mode plan --conversation $thread --output-format json --print-timeout 420s --log-file (Join-Path $job "cli-$seq.log") --print $request 1> $reply 2> $log
    if ($LASTEXITCODE -ne 0) { throw "대사 검수 $seq 실패. 로그는 $log 에 남겼다." }
    $record = Get-Content -Raw -LiteralPath $reply -Encoding utf8 | ConvertFrom-Json
    if ($record.conversation_id -cne $thread -or $record.status -ine 'SUCCESS') {
        throw "기존 대화의 응답을 확인할 수 없다. 답변 파일은 $reply 에 있다."
    }
    $answer = ($record.response.Trim() -replace '^```(?:json)?\s*','' -replace '\s*```$','') | ConvertFrom-Json
    if ($answer.reviewed -ne $part.Count -or $null -eq $answer.changes) {
        throw "검수 분량이나 응답 형식을 확인해야 한다. $reply"
    }
    $seen = @{}
    foreach ($edit in $answer.changes) {
        if ($edit.Count -ne 3 -or $edit[0] -cnotin $part.id -or $seen.ContainsKey($edit[0]) -or
            !$edit[1] -or $edit[1] -match '[\n\r|]' -or ($English -and $edit[1] -match '[가-힣]')) {
            throw "검수 결과에 중복되거나 잘못된 행이 있다. $reply"
        }
        $seen[$edit[0]] = $true
    }
    $answer | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $job "review-$seq.json") -Encoding utf8
    $total += $part.Count
    $changes += $seen.Count
    Write-Host "Antigravity $seq  $($part.Count)줄, 제안 $($seen.Count)건  $($answer.check)"
}
if ($total -ne $rows.Count) { throw "빠진 대사가 있다." }
Write-Host "대사 ${total}줄 검수, 제안 ${changes}건. 결과 폴더는 $job 이다."
if ($changes -gt 0) { Write-Warning "제안된 대사를 앞뒤 대화와 대조한다. 원문은 자동으로 덮어쓰지 않는다." }
