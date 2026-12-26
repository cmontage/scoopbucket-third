if (!(Get-Command Start-Download -ErrorAction SilentlyContinue) -or !$json -or !$cachedir) {
    throw 'This script must be run inside Scoop checkver.'
}
. (Join-Path $PSScriptRoot 'common.ps1')
$ProgressPreference = 'SilentlyContinue'

$releaseInfo = Get-QQRelease
if (!$ForceUpdate -and (!$Update -or $releaseInfo.Version -eq $expected_ver)) {
    return @{ Version = $releaseInfo.Version; Matches = @{} }
}

ensure $cachedir | Out-Null
$hashes = @{}
foreach ($architecture in @('64bit', '32bit', 'arm64')) {
    $downloadUrl = $releaseInfo.Urls[$architecture]
    $archivePath = Join-Path $cachedir "qq-nt.$([guid]::NewGuid()).download"
    try {
        Start-Download (Get-SignedQQUrl $downloadUrl) $archivePath $null | Out-Null
        $hashResult = Get-FileHash -LiteralPath $archivePath -Algorithm SHA256 -ErrorAction Stop
        $fileHash = $hashResult.Hash.ToLowerInvariant()
        $cachePath = cache_path $app $releaseInfo.Version "$downloadUrl#/$fileHash.7z"
        Move-Item -LiteralPath $archivePath -Destination $cachePath -Force -ErrorAction Stop
        $hashes[$architecture] = $fileHash
    } catch {
        Remove-Item -LiteralPath $archivePath -Force -ErrorAction SilentlyContinue
        throw
    }
}

return @{
    Version = $releaseInfo.Version
    Matches = @{
        url64     = $releaseInfo.Urls['64bit']
        url32     = $releaseInfo.Urls['32bit']
        urlarm64  = $releaseInfo.Urls['arm64']
        hash64    = $hashes['64bit']
        hash32    = $hashes['32bit']
        hasharm64 = $hashes['arm64']
    }
}
