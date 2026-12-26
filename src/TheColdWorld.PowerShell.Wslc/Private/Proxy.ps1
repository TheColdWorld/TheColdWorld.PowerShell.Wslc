function ConvertTo-WslcProxyUri {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Proxy
    )

    if ([string]::IsNullOrWhiteSpace($Proxy)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ProxyAddressInvalid)
    }

    $trimmed = $Proxy.Trim()
    if ($trimmed -match '[\r\n\s]') {
        throw [System.ArgumentException]::new(($script:LocalizedData.ProxyAddressInvalid -f $Proxy))
    }

    $candidate = $trimmed
    if ($candidate -notmatch '^[A-Za-z][A-Za-z0-9+.\-]*://') {
        $candidate = 'http://' + $candidate
    }

    $uri = $null
    if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref]$uri)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ProxyAddressInvalid -f $Proxy))
    }
    if ($uri.Scheme -notin @('http', 'https')) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ProxySchemeUnsupported -f $uri.Scheme))
    }
    if ([string]::IsNullOrWhiteSpace($uri.Host) -or
        -not [string]::IsNullOrEmpty($uri.UserInfo) -or
        -not [string]::IsNullOrEmpty($uri.Query) -or
        -not [string]::IsNullOrEmpty($uri.Fragment)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ProxyAddressInvalid -f $Proxy))
    }

    return $uri.AbsoluteUri.TrimEnd('/')
}

function Get-WslcEnvironmentVariable {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string[]]$Name
    )

    foreach ($variableName in $Name) {
        $value = [System.Environment]::GetEnvironmentVariable($variableName)
        if (-not [string]::IsNullOrWhiteSpace($value)) {
            return $value
        }
    }
    return $null
}

function Get-WslcSystemProxy {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$TargetUrl
    )

    $http = $null
    $https = $null
    $noProxy = $null
    $source = 'System'

    $environmentHttp = Get-WslcEnvironmentVariable -Name @('HTTP_PROXY', 'http_proxy')
    $environmentHttps = Get-WslcEnvironmentVariable -Name @('HTTPS_PROXY', 'https_proxy')
    $environmentNoProxy = Get-WslcEnvironmentVariable -Name @('NO_PROXY', 'no_proxy')
    if (-not [string]::IsNullOrWhiteSpace($environmentHttp)) {
        $http = ConvertTo-WslcProxyUri -Proxy $environmentHttp
        $source = 'Environment'
    }
    if (-not [string]::IsNullOrWhiteSpace($environmentHttps)) {
        $https = ConvertTo-WslcProxyUri -Proxy $environmentHttps
        $source = 'Environment'
    }
    if (-not [string]::IsNullOrWhiteSpace($environmentNoProxy)) {
        $noProxy = $environmentNoProxy
    }

    if ($null -eq $http -and $null -eq $https) {
        $internetSettings = $null
        try {
            $internetSettings = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
        }
        catch {
            $internetSettings = $null
        }

        if ($null -ne $internetSettings) {
            if ([string]::IsNullOrWhiteSpace($noProxy) -and -not [string]::IsNullOrWhiteSpace([string]$internetSettings.ProxyOverride)) {
                $noProxy = [string]$internetSettings.ProxyOverride
            }
            $proxyEnable = 0
            if ($null -ne $internetSettings.ProxyEnable) {
                $proxyEnable = [int]$internetSettings.ProxyEnable
            }
            $proxyServer = [string]$internetSettings.ProxyServer
            if ($proxyEnable -eq 1 -and -not [string]::IsNullOrWhiteSpace($proxyServer)) {
                if ($proxyServer.Contains('=')) {
                    foreach ($part in ($proxyServer -split ';')) {
                        $pair = $part.Split('=', 2)
                        if ($pair.Count -ne 2 -or [string]::IsNullOrWhiteSpace($pair[1])) {
                            continue
                        }
                        switch ($pair[0].Trim().ToLowerInvariant()) {
                            'http' { $http = ConvertTo-WslcProxyUri -Proxy $pair[1] }
                            'https' { $https = ConvertTo-WslcProxyUri -Proxy $pair[1] }
                        }
                    }
                }
                else {
                    $parsed = ConvertTo-WslcProxyUri -Proxy $proxyServer
                    $http = $parsed
                    $https = $parsed
                }
            }
        }

        if ($null -eq $http -and $null -eq $https) {
            try {
                if ([string]::IsNullOrWhiteSpace($TargetUrl)) {
                    $TargetUrl = 'https://registry-1.docker.io/v2/'
                }
                $targetUri = [System.Uri]::new($TargetUrl)
                $systemProxy = [System.Net.WebRequest]::GetSystemWebProxy()
                foreach ($scheme in @('http', 'https')) {
                    $builder = [System.UriBuilder]::new($targetUri)
                    $builder.Scheme = $scheme
                    $resolved = $systemProxy.GetProxy($builder.Uri)
                    if ($null -eq $resolved -or $resolved.AbsoluteUri -eq $builder.Uri.AbsoluteUri) {
                        continue
                    }
                    $parsed = ConvertTo-WslcProxyUri -Proxy $resolved.AbsoluteUri
                    if ($scheme -eq 'http') { $http = $parsed } else { $https = $parsed }
                }
            }
            catch {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ProxyResolveFailed -f $_.Exception.Message),
                    $_.Exception
                )
            }
        }
    }

    if ($null -eq $https -and $null -ne $http) { $https = $http }
    if ($null -eq $http -and $null -ne $https) { $http = $https }
    if ($null -eq $http -and $null -eq $https) {
        $source = 'None'
    }

    return [pscustomobject]@{
        Enabled     = ($null -ne $http -or $null -ne $https)
        Source      = $source
        HttpProxy   = $http
        HttpsProxy  = $https
        NoProxy     = $noProxy
    }
}

function Resolve-WslcProxy {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$TargetUrl,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
    )

    if ($NoProxy -and -not [string]::IsNullOrWhiteSpace($Proxy)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ProxyParametersConflict)
    }
    if ($NoProxy) {
        return [pscustomobject]@{
            Enabled     = $false
            Source      = 'NoProxy'
            HttpProxy   = $null
            HttpsProxy  = $null
            NoProxy     = $null
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($Proxy)) {
        $proxyUri = ConvertTo-WslcProxyUri -Proxy $Proxy
        return [pscustomobject]@{
            Enabled     = $true
            Source      = 'Explicit'
            HttpProxy   = $proxyUri
            HttpsProxy  = $proxyUri
            NoProxy     = $null
        }
    }

    return Get-WslcSystemProxy -TargetUrl $TargetUrl
}

function Test-WslcLoopbackProxyAddress {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$Address
    )

    $uri = $null
    if (-not [System.Uri]::TryCreate($Address, [System.UriKind]::Absolute, [ref]$uri)) {
        return $false
    }
    if ($uri.Host -ieq 'localhost') {
        return $true
    }

    $hostText = $uri.Host.Trim('[', ']')
    $addressValue = $null
    if ([System.Net.IPAddress]::TryParse($hostText, [ref]$addressValue)) {
        return [System.Net.IPAddress]::IsLoopback($addressValue)
    }
    return $false
}

function ConvertTo-WslContainerProxyAddress {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Address,
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$HostLoopback
    )

    if (-not (Test-WslcLoopbackProxyAddress -Address $Address)) {
        return $Address
    }

    $builder = [System.UriBuilder]::new([System.Uri]$Address)
    $builder.Host = $HostLoopback
    return $builder.Uri.AbsoluteUri.TrimEnd('/')
}

function Get-WslcLoopbackProxyAddress {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [object]$ProxySettings
    )

    if ($null -eq $ProxySettings -or -not $ProxySettings.Enabled) {
        return $null
    }
    foreach ($address in @($ProxySettings.HttpProxy, $ProxySettings.HttpsProxy)) {
        if (-not [string]::IsNullOrWhiteSpace([string]$address) -and
            (Test-WslcLoopbackProxyAddress -Address ([string]$address))) {
            return [string]$address
        }
    }
    return $null
}

function Get-WslcSessionHostLoopback {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    if ($null -eq $Session.Settings -or $null -eq $Session.Settings.HostLoopback) {
        return ''
    }
    return [string]$Session.Settings.HostLoopback
}

function Get-WslcProxyEnvironment {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter()]
        [object]$ProxySettings,
        [Parameter()]
        [switch]$ForContainer,
        [Parameter()]
        [AllowEmptyString()]
        [string]$HostLoopback = ''
    )

    $variables = @{}
    if ($null -eq $ProxySettings -or -not $ProxySettings.Enabled) {
        return $variables
    }

    foreach ($scheme in @('Http', 'Https')) {
        $address = [string]$ProxySettings."${scheme}Proxy"
        if ([string]::IsNullOrWhiteSpace($address)) {
            continue
        }

        if ($ForContainer -and (Test-WslcLoopbackProxyAddress -Address $address)) {
            if ([string]::IsNullOrWhiteSpace($HostLoopback)) {
                continue
            }
            $address = ConvertTo-WslContainerProxyAddress -Address $address -HostLoopback $HostLoopback
        }

        $variableName = $scheme.ToUpperInvariant() + '_PROXY'
        $variables[$variableName] = $address
        $variables[$variableName.ToLowerInvariant()] = $address
    }

    $noProxyParts = [System.Collections.Generic.List[string]]::new()
    if (-not [string]::IsNullOrWhiteSpace([string]$ProxySettings.NoProxy)) {
        foreach ($part in ([string]$ProxySettings.NoProxy).Split(';')) {
            $trimmedPart = $part.Trim()
            if ($trimmedPart.Length -eq 0) {
                continue
            }
            if ($trimmedPart -eq '<local>') {
                if ($ForContainer) {
                    foreach ($localName in @('localhost', '127.0.0.1', '::1')) {
                        $noProxyParts.Add($localName)
                    }
                    if (-not [string]::IsNullOrWhiteSpace($HostLoopback)) {
                        $noProxyParts.Add($HostLoopback)
                    }
                }
                else {
                    $noProxyParts.Add('127.0.0.1,::1')
                }
                continue
            }
            $noProxyParts.Add($trimmedPart)
        }
    }

    if ($ForContainer -and -not [string]::IsNullOrWhiteSpace($HostLoopback) -and
        -not ($noProxyParts -contains $HostLoopback)) {
        $noProxyParts.Add($HostLoopback)
    }

    if ($noProxyParts.Count -gt 0) {
        $noProxyValue = [string]::Join(',', $noProxyParts)
        $variables['NO_PROXY'] = $noProxyValue
        $variables['no_proxy'] = $noProxyValue
    }
    return $variables
}

function Resolve-WslContainerProxyContext {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter()]
        [string]$TargetUrl,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
    )

    $proxySettings = Resolve-WslcProxy -TargetUrl $TargetUrl -Proxy $Proxy -NoProxy:$NoProxy
    $hostLoopback = Get-WslcSessionHostLoopback -Session $Session
    $loopbackAddress = Get-WslcLoopbackProxyAddress -ProxySettings $proxySettings
    if (-not [string]::IsNullOrWhiteSpace($loopbackAddress) -and [string]::IsNullOrWhiteSpace($hostLoopback)) {
        Write-Warning ($script:LocalizedData.ProxyLoopbackUnavailable -f $Session.Name, $loopbackAddress)
    }

    return [pscustomobject]@{
        ProxySettings        = $proxySettings
        HostEnvironment      = Get-WslcProxyEnvironment -ProxySettings $proxySettings
        ContainerEnvironment = Get-WslcProxyEnvironment -ProxySettings $proxySettings -ForContainer -HostLoopback $hostLoopback
        HostLoopback         = $hostLoopback
        LoopbackProxy        = $loopbackAddress
    }
}

function Get-WslcWebBytes {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param(
        [Parameter(Mandatory)]
        [Uri]$Uri,
        [Parameter()]
        [object]$ProxySettings
    )

    $handler = [System.Net.Http.HttpClientHandler]::new()
    $client = $null
    try {
        if ($null -ne $ProxySettings) {
            if ($ProxySettings.Enabled) {
                $proxyAddress = $ProxySettings.HttpsProxy
                if ([string]::IsNullOrWhiteSpace($proxyAddress)) { $proxyAddress = $ProxySettings.HttpProxy }
                if (-not [string]::IsNullOrWhiteSpace($proxyAddress)) {
                    $handler.Proxy = [System.Net.WebProxy]::new([System.Uri]$proxyAddress)
                    $handler.UseProxy = $true
                }
            }
            else {
                $handler.UseProxy = $false
            }
        }

        $client = [System.Net.Http.HttpClient]::new($handler)
        $client.Timeout = [System.TimeSpan]::FromMinutes(30)
        try {
            return , $client.GetByteArrayAsync($Uri).GetAwaiter().GetResult()
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.DownloadFailed -f $Uri.AbsoluteUri, $_.Exception.Message),
                $_.Exception
            )
        }
    }
    finally {
        if ($null -ne $client) { $client.Dispose() }
        $handler.Dispose()
    }
}
