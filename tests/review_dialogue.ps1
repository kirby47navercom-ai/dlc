#requires -Version 7.2
# Pull only the playable dialogue. Use the project's existing local conversation.
[CmdletBinding()]
param([string]$Godot = "godot")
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
$job = Join-Path $plan ('review-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
[System.IO.Directory]::CreateDirectory($job) | Out-Null
$prompt = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'dialogue_review.txt') -Raw -Encoding utf8
$inventory = & $Godot --headless --path $project --script res://tests/dialogue_inventory.gd '--' '--json' 2>&1 |
    ForEach-Object { "$_" }
if ($LASTEXITCODE -ne 0 -or ($inventory | Select-String '^(SCRIPT )?ERROR:|^WARNING:')) {
    $inventory | Where-Object { $_ -notlike 'DIALOGUE_JSON=*' } | Write-Host
    throw '대사를 추출하지 못했다.'
}
$payload = ($inventory | Where-Object { $_ -like 'DIALOGUE_JSON=*' }) -replace '^DIALOGUE_JSON=',''
$rows = @($payload | ConvertFrom-Json)
if (!$rows.Count -or !$payload) { throw "대사 목록이 비어 있다." }
$payload | Set-Content -LiteralPath (Join-Path $job 'inventory.json') -Encoding utf8
# Preserve the order of the lines in each exchange. Bound the Windows command length.
$bundles = @(0,1,2,3,4,5,6,7,8,9 | ForEach-Object { ,([Collections.Generic.List[object]]::new()) })
foreach ($row in $rows) {
    $group = switch -Regex ($row.id) {
        '^(First|Story|Post|Station)\.' { 0; break }
        '^(Foundry|Greenhouse|Press|Canal|Tower|City)\.' { 1; break }
        '^(Machine|Letter\d+)\.' { 2; break }
        '^(Case|Roof)[0-1]\.' { 4; break }
        '^(Case|Roof)[2-3]\.' { 5; break }
        '^(Case|Roof)[4-6]\.' { 6; break }
        '^Investigation[0-3]\.' { 7; break }
        '^Investigation[4-8]\.' { 8; break }
        '^(Crossing[0-4]|Backup)\.' { 9; break }
        default { 3 }
    }
    $bundles[$group].Add($row)
}
$total = 0
$changes = 0
foreach ($i in 0..($bundles.Count-1)) {
    $part = $bundles[$i]
    if (!$part.Count) { continue }
    $seq = $i + 1
    $lines = foreach ($line in $part) { '{0} {1}|{2}' -f $line.id,$line.speaker,$line.line }
    $request = $prompt.Trim() + [char]10 + "묶음 ${seq}/$($bundles.Count) ($($part.Count)줄)" + [char]10 + ($lines -join [char]10)
    if ($request.Length -gt 28500) { throw "대사를 장면 단위로 더 나누어야 한다." }
    $source = Join-Path $job "ask-$seq.txt"
    $reply = Join-Path $job "reply-$seq.json"
    $log = Join-Path $job "status-$seq.log"
    $request | Set-Content -LiteralPath $source -Encoding utf8 -NoNewline
    & $agy --mode plan --conversation $thread --output-format json --print-timeout 420s --print $request 1> $reply 2> $log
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
            !$edit[1] -or $edit[1] -match '[\n\r|]') {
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
