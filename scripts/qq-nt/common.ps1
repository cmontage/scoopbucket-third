$qqConfigUrl = 'https://qq-web.cdn-go.cn/im.qq.com_new/latest/rainbow/pcConfig.json'
$qqConfigProxyUrl = 'https://im.qq.com/proxy/domain/' + ($qqConfigUrl -replace '^https://')
$qqSignApiUrl = 'https://im.qq.com/http2rpc/gotrpc/noauth/trpc.qqntv2.urlsign.UrlSign/GetSign'

function Get-QQConfig {
    $directParams = @{
        Uri             = $qqConfigUrl
        UseBasicParsing = $true
        TimeoutSec      = 30
        ErrorAction     = 'Stop'
    }
    try {
        $response = Invoke-WebRequest @directParams
        $age = @($response.Headers['Age'])[0]
        if (![string]::IsNullOrWhiteSpace($age) -and [int]$age -lt 666) {
            return ($response.Content | ConvertFrom-Json -ErrorAction Stop).Windows
        }
    } catch {}
    # Overseas tegsea nodes can serve months-old pcConfig.json without an Age header;
    # fall back to the official proxy that im.qq.com itself uses for probes/fallback.
    $proxyParams = @{
        Uri             = $qqConfigProxyUrl
        UseBasicParsing = $true
        TimeoutSec      = 30
        ErrorAction     = 'Stop'
    }
    return (Invoke-RestMethod @proxyParams).Windows
}

function Get-QQRelease {
    $windowsConfig = Get-QQConfig
    $shortVersion = $windowsConfig.version
    $buildMatch = [regex]::Match([string]$windowsConfig.ntDownloadX64Url, '_(\d{6})_x64_01\.exe$')
    if ($shortVersion -notmatch '^\d+\.\d+\.\d+$' -or !$buildMatch.Success) {
        throw 'Invalid Windows release info in QQ pcConfig.json.'
    }
    return @{
        Version = "$shortVersion.$($buildMatch.Groups[1].Value)"
        Urls    = @{
            '64bit' = [string]$windowsConfig.ntDownloadX64Url
            '32bit' = [string]$windowsConfig.ntDownloadUrl
            'arm64' = [string]$windowsConfig.ntDownloadARMUrl
        }
    }
}

function Get-SignedQQUrl($Url) {
    $signParams = @{
        Uri             = $qqSignApiUrl
        Method          = 'Post'
        Headers         = @{ 'x-oidb' = '{"uint32_command":"0x9b8e","uint32_service_type":1}' }
        Body            = (@{ url = $Url } | ConvertTo-Json -Compress)
        ContentType     = 'application/json'
        TimeoutSec      = 30
        UseBasicParsing = $true
        ErrorAction     = 'Stop'
    }
    $response = Invoke-RestMethod @signParams
    if ($response.retcode -ne 0 -or !$response.data.url) { throw "QQ URL signing failed for $Url" }
    return [string]$response.data.url
}
