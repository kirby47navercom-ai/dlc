#requires -Version 7.2
# Repackage a verified build without changing the embedded pack. Keep the ZIP
# compatible with Windows Explorer and verify each member before publishing it.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string[]]$Files,
    [Parameter(Mandatory)][string]$Archive
)
$ErrorActionPreference = 'Stop'
$names = @('dlc.exe', 'Font-LICENSES.txt', 'Godot-LICENSE.txt')
$sources = foreach ($path in $Files) { Get-Item -LiteralPath $path -ErrorAction Stop }
if ($sources.Count -ne $names.Count -or (Compare-Object $names $sources.Name -CaseSensitive)) {
    throw '실행 파일과 두 라이선스 파일이 모두 필요하다.'
}
foreach ($item in $sources) {
    if ($item.PSIsContainer -or !$item.Length) { throw "비어 있는 배포 파일 $($item.Name)" }
}

$writer = [IO.Compression.ZipFile]::Open($Archive, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($item in $sources) {
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $writer, $item.FullName, $item.Name, [IO.Compression.CompressionLevel]::SmallestSize)
    }
} finally { $writer.Dispose() }

$zip = [IO.Compression.ZipFile]::OpenRead($Archive)
try {
    if ($zip.Entries.Count -ne $sources.Count) { throw 'ZIP 항목 수 불일치' }
    foreach ($item in $sources) {
        $entry = $zip.GetEntry($item.Name)
        if (!$entry -or $entry.Length -ne $item.Length) { throw "ZIP 항목 확인 실패 $($item.Name)" }
        $stream = $entry.Open()
        try { $actual = (Get-FileHash -InputStream $stream).Hash } finally { $stream.Dispose() }
        if ($actual -ne (Get-FileHash -LiteralPath $item.FullName).Hash) { throw "ZIP 검증 실패 $($item.Name)" }
    }
} finally { $zip.Dispose() }
