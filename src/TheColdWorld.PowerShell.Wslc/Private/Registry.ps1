function ConvertTo-WslcRegistryHost {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Registry
    )

    if ([string]::IsNullOrWhiteSpace($Registry)) {
        return 'index.docker.io'
    }

    $candidate = $Registry.Trim()
    if ($candidate -match '^[A-Za-z][A-Za-z0-9+.\-]*://') {
        $uri = $null
        if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref]$uri) -or
            $uri.Scheme -notin @('http', 'https') -or
            [string]::IsNullOrWhiteSpace($uri.Host)) {
            throw [System.ArgumentException]::new(($script:LocalizedData.RegistryNameInvalid -f $Registry), 'Registry')
        }
        $candidate = $uri.Authority
    }

    $slash = $candidate.IndexOf('/')
    if ($slash -ge 0) {
        $candidate = $candidate.Substring(0, $slash)
    }

    if ($candidate -notmatch '^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)*(:[0-9]{1,5})?$') {
        throw [System.ArgumentException]::new(($script:LocalizedData.RegistryNameInvalid -f $Registry), 'Registry')
    }

    $normalized = $candidate.ToLowerInvariant()
    if ($normalized -in @('docker.io', 'index.docker.io', 'registry-1.docker.io')) {
        return 'index.docker.io'
    }
    return $normalized
}

function Invoke-WslcCraneLogin {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Registry,
        [Parameter()]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$UserName,
        [Parameter()]
        [AllowNull()]
        [System.Security.SecureString]$Password,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
    )

    if ([string]::IsNullOrWhiteSpace($UserName) -or $null -eq $Password) {
        throw [System.ArgumentException]::new($script:LocalizedData.RegistryCredentialRequired)
    }

    $registryHost = ConvertTo-WslcRegistryHost -Registry $Registry
    $proxySettings = Resolve-WslcProxy -TargetUrl ('https://{0}/v2/' -f $registryHost) -Proxy $Proxy -NoProxy:$NoProxy
    $environment = Get-WslcProxyEnvironment -ProxySettings $proxySettings
    $plainPassword = $null
    try {
        $pointer = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
        try {
            $plainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringUni($pointer)
        }
        finally {
            [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
        }

        $cranePath = Get-WslcCraneExecutable -ProxySettings $proxySettings
        $result = Invoke-WslcNativeProcess -FilePath $cranePath -ArgumentList @(
            'auth',
            'login',
            $registryHost,
            '-u',
            $UserName,
            '--password-stdin'
        ) -StandardInput $plainPassword -Environment $environment
        if ($result.ExitCode -ne 0) {
            $detail = $result.StandardError.Trim()
            if ([string]::IsNullOrWhiteSpace($detail)) { $detail = $result.StandardOutput.Trim() }
            if (-not [string]::IsNullOrEmpty($plainPassword)) {
                $detail = $detail.Replace($plainPassword, '***')
            }
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.RegistryLoginFailed -f $registryHost, ('crane exited with code {0}: {1}' -f $result.ExitCode, $detail))
            )
        }
    }
    finally {
        $plainPassword = $null
    }

    return [pscustomobject]@{
        Registry = $registryHost
        UserName = $UserName
    }
}

function Invoke-WslcCraneLogout {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Registry
    )

    $registryHost = ConvertTo-WslcRegistryHost -Registry $Registry
    $cranePath = Get-WslcCraneExecutable
    $result = Invoke-WslcNativeProcess -FilePath $cranePath -ArgumentList @(
        'auth',
        'logout',
        $registryHost
    )
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) { $detail = $result.StandardOutput.Trim() }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.RegistryLogoutFailed -f $registryHost, ('crane exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
    return [pscustomobject]@{
        Registry = $registryHost
    }
}
