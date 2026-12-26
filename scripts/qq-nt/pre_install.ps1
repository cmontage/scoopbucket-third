$scoopFunctions = 'cache_path', 'check_hash', 'Start-Download'
if (@(Get-Command $scoopFunctions -ErrorAction SilentlyContinue).Count -lt 3) {
    throw 'This script must be run inside Scoop.'
}
. (Join-Path $PSScriptRoot 'common.ps1')
$ProgressPreference = 'SilentlyContinue'

$archLabelMap = @{ '64bit' = '64-bit'; '32bit' = '32-bit'; 'arm64' = 'ARM64' }
$archFileMap = @{ '64bit' = '_x64_'; '32bit' = '_x86_'; 'arm64' = '_arm64_' }
$archLabel = $archLabelMap[$ProcessorArchitecture]
$archFileTag = $archFileMap[$ProcessorArchitecture]
$notesLines = @($manifest.notes)

$hashPattern = '^' + [regex]::Escape($archLabel) + ' SHA-256: ([a-f0-9]{64})$'
$urlLine = $notesLines |
Where-Object { $_ -like 'http*://*' -and $_ -like "*$archFileTag*" } |
Select-Object -First 1
$hashLine = $notesLines |
Where-Object { $_ -match $hashPattern } |
Select-Object -First 1
if (!$urlLine -or !$hashLine) {
    throw "QQ NT $ProcessorArchitecture installer URL/hash is missing from manifest notes."
}
$hashMatch = [regex]::Match($hashLine, $hashPattern)
$expectedHash = $hashMatch.Groups[1].Value.ToLowerInvariant()

$downloadUrl = $urlLine.Trim()
$cacheKey = "$downloadUrl#/$expectedHash.7z"
$cachedFile = cache_path $app $version $cacheKey
$archivePath = Join-Path $dir 'dl.7z'
$url = $downloadUrl

if (!(Test-Path -LiteralPath $cachedFile) -or !$use_cache) {
    ensure $cachedir | Out-Null
    $signedUrl = Get-SignedQQUrl $downloadUrl
    Start-Download $signedUrl "$cachedFile.download" $null | Out-Null
    Move-Item "$cachedFile.download" $cachedFile -Force
    $url = $signedUrl
}

if ($check_hash -ne $false) {
    $ok, $err = check_hash $cachedFile $expectedHash $app
    if (!$ok) {
        Remove-Item -LiteralPath $cachedFile -Force -ErrorAction SilentlyContinue
        throw $err
    }
}

Copy-Item -LiteralPath $cachedFile -Destination $archivePath -Force
Expand-7zipArchive -Path $archivePath -DestinationPath $dir -ExtractDir 'Files'
Remove-Item -LiteralPath $archivePath -Force -ErrorAction SilentlyContinue
Remove-Item -LiteralPath (Join-Path $dir 'download.json') -Force -ErrorAction SilentlyContinue
