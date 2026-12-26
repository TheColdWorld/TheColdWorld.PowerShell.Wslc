function ConvertTo-WslcRepositoryPrefix {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    if ([string]::IsNullOrWhiteSpace($Value)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.RepositoryUriInvalid -f $Value), 'Value')
    }

    $trimmed = $Value.Trim()
    if ($trimmed -match '\s') {
        throw [System.ArgumentException]::new(($script:LocalizedData.RepositoryUriInvalid -f $Value), 'Value')
    }

    $candidate = $trimmed
    if ($candidate -notmatch '^[A-Za-z][A-Za-z0-9+.\-]*://') {
        $candidate = 'https://' + $candidate
    }

    $uri = $null
    if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref]$uri) -or
        $uri.Scheme -notin @('http', 'https') -or
        [string]::IsNullOrWhiteSpace($uri.Host) -or
        -not [string]::IsNullOrEmpty($uri.UserInfo) -or
        -not [string]::IsNullOrEmpty($uri.Query) -or
        -not [string]::IsNullOrEmpty($uri.Fragment)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.RepositoryUriInvalid -f $Value), 'Value')
    }

    $repository = $uri.Authority.ToLowerInvariant()
    $repositoryPath = $uri.AbsolutePath.Trim('/')
    if (-not [string]::IsNullOrEmpty($repositoryPath)) {
        return $repository + '/' + $repositoryPath
    }
    return $repository
}

function Resolve-WslcDefaultRepositoryUri {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [string]$SessionDefaultRepositoryUri
    )

    if (-not [string]::IsNullOrWhiteSpace($SessionDefaultRepositoryUri)) {
        return (ConvertTo-WslcRepositoryPrefix -Value $SessionDefaultRepositoryUri)
    }
    if (-not [string]::IsNullOrWhiteSpace($script:DefaultRepositoryUri)) {
        return (ConvertTo-WslcRepositoryPrefix -Value $script:DefaultRepositoryUri)
    }
    if (-not [string]::IsNullOrWhiteSpace($env:WSLC_DEFAULT_REPOSITORY_URI)) {
        return (ConvertTo-WslcRepositoryPrefix -Value $env:WSLC_DEFAULT_REPOSITORY_URI)
    }
    return 'docker.io'
}

function ConvertTo-WslcImageReference {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Image,
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$DefaultRepositoryUri
    )

    if ([string]::IsNullOrWhiteSpace($Image)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ImageReferenceInvalid, 'Image')
    }

    $reference = $Image.Trim()
    if ($reference -match '\s' -or $reference.StartsWith('/') -or $reference.EndsWith('/')) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ImageReferenceInvalid -f $Image), 'Image')
    }

    $slash = $reference.IndexOf('/')
    if ($slash -gt 0) {
        $firstSegment = $reference.Substring(0, $slash)
        if ($firstSegment.Contains('.') -or $firstSegment.Contains(':') -or $firstSegment -eq 'localhost') {
            return $reference
        }
    }

    $repository = ConvertTo-WslcRepositoryPrefix -Value $DefaultRepositoryUri
    $hostPart = ($repository -split '/', 2)[0]
    $remainder = $reference
    if ($hostPart -in @('docker.io', 'index.docker.io', 'registry-1.docker.io') -and -not $remainder.Contains('/')) {
        $remainder = 'library/' + $remainder
    }

    return $repository + '/' + $remainder
}

function Get-WslcImageRegistryUri {
    [CmdletBinding()]
    [OutputType([System.Uri])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$ImageReference
    )

    $reference = $ImageReference.Trim()
    $registry = 'registry-1.docker.io'
    $slash = $reference.IndexOf('/')
    if ($slash -gt 0) {
        $firstSegment = $reference.Substring(0, $slash)
        if ($firstSegment.Contains('.') -or $firstSegment.Contains(':') -or $firstSegment -eq 'localhost') {
            $registry = $firstSegment
            if ($registry -in @('docker.io', 'index.docker.io')) {
                $registry = 'registry-1.docker.io'
            }
        }
    }

    try {
        return [System.Uri]::new('https://' + $registry + '/v2/')
    }
    catch {
        throw [System.ArgumentException]::new(($script:LocalizedData.ImageReferenceInvalid -f $ImageReference), 'ImageReference')
    }
}

function Resolve-WslcTargetSession {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Session
    )

    if ([string]::IsNullOrWhiteSpace($Session)) {
        if ($null -eq $script:DefaultSession -or $script:DefaultSession.IsDisposed) {
            $script:DefaultSession = New-WslcDefaultSession
            if ($null -eq $script:DefaultSession -or $script:DefaultSession.IsDisposed) {
                throw [System.InvalidOperationException]::new($script:LocalizedData.SessionDefaultNotSet)
            }
        }
        return $script:DefaultSession
    }
    return Find-WslcSession -Name $Session
}

function Assert-WslcSessionStarted {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    if ($Session.IsDisposed) {
        throw [System.ObjectDisposedException]::new($Session.Name)
    }
    if (-not $Session.IsStarted) {
        throw [System.InvalidOperationException]::new(($script:LocalizedData.SessionNotStarted -f $Session.Name))
    }
}
