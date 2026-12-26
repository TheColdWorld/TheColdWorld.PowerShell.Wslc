function Resolve-WslcHelperUrl {
    [CmdletBinding()]
    [OutputType([System.Uri])]
    param(
        [Parameter(Mandatory)]
        [object]$HelperInfo,
        [Parameter(Mandatory)]
        [string]$Architecture,
        [Parameter(Mandatory)]
        [ValidateSet('Asset', 'Checksums')]
        [string]$Kind
    )

    $template = $null
    if ($Kind -eq 'Asset') {
        if ($null -ne $HelperInfo.DownloadUrls -and $HelperInfo.DownloadUrls.ContainsKey($Architecture)) {
            $template = [string]$HelperInfo.DownloadUrls[$Architecture]
        }
        elseif (-not [string]::IsNullOrWhiteSpace($HelperInfo.DownloadUrl)) {
            $template = [string]$HelperInfo.DownloadUrl
        }
        else {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.HelperDownloadUrlMissing -f $HelperInfo.Name, $Architecture)
            )
        }
    }
    else {
        if ([string]::IsNullOrWhiteSpace($HelperInfo.ChecksumsUrl)) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.HelperChecksumsUrlMissing -f $HelperInfo.Name)
            )
        }
        $template = [string]$HelperInfo.ChecksumsUrl
    }

    $expanded = $template.Replace('{Version}', $HelperInfo.Version).Replace('{Architecture}', $Architecture)
    $uri = $null
    if (-not [System.Uri]::TryCreate($expanded, [System.UriKind]::Absolute, [ref]$uri)) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.HelperUrlInvalid -f $HelperInfo.Name, $expanded)
        )
    }
    return $uri
}

function Get-WslcCranePlatform {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$Architecture
    )

    switch ($Architecture) {
        'win-x64' { return 'linux/amd64' }
        'win-arm64' { return 'linux/arm64' }
        default {
            throw [System.PlatformNotSupportedException]::new(
                ($script:LocalizedData.ArchitectureUnsupported -f $Architecture)
            )
        }
    }
}

function Get-WslcCraneExecutable {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [object]$ProxySettings
    )

    $architecture = Get-WslcArchitecture
    $helperInfo = Get-WslcHelperInfo -HelperName 'crane'
    $cache = Resolve-WslcCacheDirectory
    $executableDirectory = Join-Path -Path $cache.FullName -ChildPath 'helpers' |
        Join-Path -ChildPath 'crane' |
        Join-Path -ChildPath $helperInfo.Version |
        Join-Path -ChildPath $architecture
    $executablePath = Join-Path -Path $executableDirectory -ChildPath 'crane.exe'
    if ([System.IO.File]::Exists($executablePath)) {
        return $executablePath
    }

    $assetUri = Resolve-WslcHelperUrl -HelperInfo $helperInfo -Architecture $architecture -Kind Asset
    $checksumsUri = Resolve-WslcHelperUrl -HelperInfo $helperInfo -Architecture $architecture -Kind Checksums
    $assetName = [System.IO.Path]::GetFileName($assetUri.AbsolutePath)

    $checksumsBytes = Get-WslcWebBytes -Uri $checksumsUri -ProxySettings $ProxySettings
    $checksumsText = [System.Text.Encoding]::UTF8.GetString($checksumsBytes)
    $expectedHash = $null
    foreach ($line in ($checksumsText -split '\r?\n')) {
        if ($line -match '^([0-9a-fA-F]{64})\s+\*?(.+)$') {
            if ($Matches[2].Trim() -eq $assetName) {
                $expectedHash = $Matches[1].ToLowerInvariant()
                break
            }
        }
    }
    if ($null -eq $expectedHash) {
        throw [System.InvalidOperationException]::new(($script:LocalizedData.HelperChecksumMissing -f $assetName))
    }

    $assetBytes = Get-WslcWebBytes -Uri $assetUri -ProxySettings $ProxySettings
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    try {
        $actualHash = ([System.BitConverter]::ToString($sha256.ComputeHash($assetBytes))).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $sha256.Dispose()
    }
    if ($actualHash -ne $expectedHash) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.HelperChecksumFailed -f $assetName, $expectedHash, $actualHash)
        )
    }

    [void][System.IO.Directory]::CreateDirectory($executableDirectory)
    $temporaryPath = $executablePath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
    $memory = [System.IO.MemoryStream]::new($assetBytes, $false)
    $gzip = $null
    $reader = $null
    try {
        $gzip = [System.IO.Compression.GZipStream]::new($memory, [System.IO.Compression.CompressionMode]::Decompress)
        $reader = [System.Formats.Tar.TarReader]::new($gzip)
        $found = $false
        while ($null -ne ($entry = $reader.GetNextEntry())) {
            if ($entry.Name -match '(^|/)crane\.exe$') {
                $entry.ExtractToFile($temporaryPath, $true)
                $found = $true
                break
            }
        }
        if (-not $found) {
            throw [System.InvalidOperationException]::new(($script:LocalizedData.HelperExtractFailed -f $assetName))
        }
        [System.IO.File]::Move($temporaryPath, $executablePath, $true)
    }
    catch {
        if ([System.IO.File]::Exists($temporaryPath)) {
            [System.IO.File]::Delete($temporaryPath)
        }
        if ($_.Exception -is [System.InvalidOperationException]) {
            throw
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.HelperExtractFailed -f $assetName, $_.Exception.Message),
            $_.Exception
        )
    }
    finally {
        if ($null -ne $reader) { $reader.Dispose() }
        if ($null -ne $gzip) { $gzip.Dispose() }
        $memory.Dispose()
    }
    return $executablePath
}
