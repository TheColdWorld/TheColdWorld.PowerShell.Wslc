function Get-WslcSdkImages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    try {
        $images = $Session.SdkSession.GetImages()
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ImageListFailed -f $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
    if ($null -eq $images) {
        return @()
    }
    return @($images)
}

function Get-WslcImageMatchNames {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $candidates = [System.Collections.Generic.List[string]]::new()
    $trimmed = $Name.Trim()
    $candidates.Add($trimmed)

    $lastColon = $trimmed.LastIndexOf(':')
    $lastSlash = $trimmed.LastIndexOf('/')
    $hasTag = $lastColon -gt $lastSlash
    if (-not $hasTag) {
        $candidates.Add($trimmed + ':latest')
    }

    foreach ($prefix in @('docker.io/library/', 'docker.io/', 'library/')) {
        if ($trimmed.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            $shortName = $trimmed.Substring($prefix.Length)
            $candidates.Add($shortName)
            if (-not $hasTag) {
                $candidates.Add($shortName + ':latest')
            }
        }
    }

    return $candidates.ToArray()
}

function Find-WslcImageInfo {
    [CmdletBinding()]
    param(
        [Parameter()]
        [object[]]$Images,
        [Parameter(Mandatory)]
        [string]$Name
    )

    $candidates = Get-WslcImageMatchNames -Name $Name
    foreach ($image in @($Images)) {
        if ($null -eq $image) { continue }
        if ($candidates -contains ([string]$image.Name)) {
            return $image
        }
    }
    return $null
}

function Resolve-WslcSessionImageReference {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Image
    )

    $defaultRepository = Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri $Session.DefaultRepositoryUri
    $normalized = ConvertTo-WslcImageReference -Image $Image -DefaultRepositoryUri $defaultRepository
    $images = Get-WslcSdkImages -Session $Session
    $matchedImage = Find-WslcImageInfo -Images $images -Name $Image.Trim()
    if ($null -ne $matchedImage) {
        return [string]$matchedImage.Name
    }
    return $normalized
}

function Export-WslcImageFile {
    [CmdletBinding()]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Image,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ImagePathInvalid, 'Path')
    }
    $imageReference = Resolve-WslcSessionImageReference -Session $Session -Image $Image
    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $parentDirectory = [System.IO.Path]::GetDirectoryName($fullPath)
    if (-not [string]::IsNullOrWhiteSpace($parentDirectory)) {
        [void][System.IO.Directory]::CreateDirectory($parentDirectory)
    }

    $wslcPath = Get-WslcExecutablePath
    $temporaryPath = $fullPath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    try {
        $result = Invoke-WslcNativeProcess -FilePath $wslcPath -ArgumentList @(
            '--session',
            $Session.Name,
            'save',
            $imageReference,
            '-o',
            $temporaryPath
        )
        if ($result.ExitCode -ne 0) {
            $detail = $result.StandardError.Trim()
            if ([string]::IsNullOrWhiteSpace($detail)) { $detail = $result.StandardOutput.Trim() }
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImageExportFailed -f $imageReference, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
            )
        }
        if (-not [System.IO.File]::Exists($temporaryPath)) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImageExportFailed -f $imageReference, $script:LocalizedData.ImageExportFileMissing)
            )
        }
        [System.IO.File]::Move($temporaryPath, $fullPath, $true)
    }
    finally {
        if ([System.IO.File]::Exists($temporaryPath)) {
            try {
                [System.IO.File]::Delete($temporaryPath)
            }
            catch {
                Write-Verbose ('Failed to delete temporary export file {0}: {1}' -f $temporaryPath, $_.Exception.Message)
            }
        }
    }
    return [System.IO.FileInfo]::new($fullPath)
}

function Resolve-WslcImageObjectName {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowNull()]
        [object]$InputObject
    )

    if ($InputObject -is [string]) {
        $name = $InputObject.Trim()
    }
    else {
        $property = $null
        if ($null -ne $InputObject) {
            $property = $InputObject.PSObject.Properties['Name']
        }
        if ($null -eq $property -or [string]::IsNullOrWhiteSpace([string]$property.Value)) {
            throw [System.ArgumentException]::new($script:LocalizedData.ImageObjectInvalid, 'InputObject')
        }
        $name = ([string]$property.Value).Trim()
    }

    if ([string]::IsNullOrWhiteSpace($name)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ImageReferenceInvalid -f $InputObject), 'InputObject')
    }
    return $name
}

function Invoke-WslcSdkImageDelete {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$ImageReference
    )

    try {
        $Session.SdkSession.DeleteImage($ImageReference)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ImageRemoveFailed -f $ImageReference, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Invoke-WslcSdkImageTag {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$ImageReference,
        [Parameter(Mandatory)]
        [string]$Repository,
        [Parameter(Mandatory)]
        [string]$Tag
    )

    $options = [Microsoft.WSL.Containers.TagImageOptions]::new($ImageReference, $Repository, $Tag)
    try {
        $Session.SdkSession.TagImage($options)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ImageTagFailed -f $ImageReference, ($Repository + ':' + $Tag), $_.Exception.Message),
            $_.Exception
        )
    }
}

function Invoke-WslcCranePull {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$ImageReference,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
    )

    $registryUri = Get-WslcImageRegistryUri -ImageReference $ImageReference
    $proxySettings = Resolve-WslcProxy -TargetUrl $registryUri.AbsoluteUri -Proxy $Proxy -NoProxy:$NoProxy
    $architecture = Get-WslcArchitecture
    $platform = Get-WslcCranePlatform -Architecture $architecture
    $cranePath = Get-WslcCraneExecutable -ProxySettings $proxySettings
    $cache = Resolve-WslcCacheDirectory
    $temporaryDirectory = Join-Path -Path $cache.FullName -ChildPath 'temp' |
        Join-Path -ChildPath ([Guid]::NewGuid().ToString('N'))
    [void][System.IO.Directory]::CreateDirectory($temporaryDirectory)
    $archivePath = Join-Path -Path $temporaryDirectory -ChildPath 'image.tar'
    try {
        $environment = Get-WslcProxyEnvironment -ProxySettings $proxySettings
        $result = Invoke-WslcNativeProcess -FilePath $cranePath -ArgumentList @(
            'pull',
            '--platform',
            $platform,
            $ImageReference,
            $archivePath
        ) -Environment $environment
        if ($result.ExitCode -ne 0) {
            $detail = $result.StandardError.Trim()
            if ([string]::IsNullOrWhiteSpace($detail)) { $detail = $result.StandardOutput.Trim() }
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImagePullFailed -f $ImageReference, ('crane exited with code {0}: {1}' -f $result.ExitCode, $detail))
            )
        }

        try {
            $Session.SdkSession.LoadImage($archivePath)
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImagePullFailed -f $ImageReference, $_.Exception.Message),
                $_.Exception
            )
        }
    }
    finally {
        try {
            [System.IO.Directory]::Delete($temporaryDirectory, $true)
        }
        catch {
            Write-Verbose ('Failed to delete temporary directory {0}: {1}' -f $temporaryDirectory, $_.Exception.Message)
        }
    }
}

function Invoke-WslcCranePush {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$ImageReference,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
    )

    $registryUri = Get-WslcImageRegistryUri -ImageReference $ImageReference
    $proxySettings = Resolve-WslcProxy -TargetUrl $registryUri.AbsoluteUri -Proxy $Proxy -NoProxy:$NoProxy
    $cranePath = Get-WslcCraneExecutable -ProxySettings $proxySettings
    $environment = Get-WslcProxyEnvironment -ProxySettings $proxySettings
    $cache = Resolve-WslcCacheDirectory
    $temporaryDirectory = Join-Path -Path $cache.FullName -ChildPath 'temp' |
        Join-Path -ChildPath ([Guid]::NewGuid().ToString('N'))
    [void][System.IO.Directory]::CreateDirectory($temporaryDirectory)
    $archivePath = Join-Path -Path $temporaryDirectory -ChildPath 'image.tar'
    try {
        [void](Export-WslcImageFile -Session $Session -Image $ImageReference -Path $archivePath)
        $result = Invoke-WslcNativeProcess -FilePath $cranePath -ArgumentList @(
            'push',
            $archivePath,
            $ImageReference
        ) -Environment $environment
        if ($result.ExitCode -ne 0) {
            $detail = $result.StandardError.Trim()
            if ([string]::IsNullOrWhiteSpace($detail)) { $detail = $result.StandardOutput.Trim() }
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImagePushFailed -f $ImageReference, ('crane exited with code {0}: {1}' -f $result.ExitCode, $detail))
            )
        }
    }
    finally {
        try {
            [System.IO.Directory]::Delete($temporaryDirectory, $true)
        }
        catch {
            Write-Verbose ('Failed to delete temporary directory {0}: {1}' -f $temporaryDirectory, $_.Exception.Message)
        }
    }
}

function ConvertTo-WslcImageTagParts {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Reference
    )

    $lastColon = $Reference.LastIndexOf(':')
    $lastSlash = $Reference.LastIndexOf('/')
    if ($lastColon -gt $lastSlash) {
        $repository = $Reference.Substring(0, $lastColon)
        $tag = $Reference.Substring($lastColon + 1)
    }
    else {
        $repository = $Reference
        $tag = 'latest'
    }
    if ([string]::IsNullOrWhiteSpace($repository) -or [string]::IsNullOrWhiteSpace($tag)) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ImageReferenceInvalid -f $Reference), 'Reference')
    }

    return [pscustomobject]@{
        Repository = $repository
        Tag        = $tag
    }
}
