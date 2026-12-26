function Assert-WslcDownloadUrlTemplate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Template,
        [Parameter(Mandatory)]
        [string]$DependencyName
    )

    $candidate = $Template.Replace('{Version}', '0.0.0').Replace('{Architecture}', 'win-x64')
    $uri = $null
    if (-not [System.Uri]::TryCreate($candidate, [System.UriKind]::Absolute, [ref]$uri)) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.DependencyDownloadUrlInvalid -f $DependencyName, $Template)
        )
    }
}

function Get-WslcDependencies {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    $dependencyPath = Join-Path -Path $script:ModuleRoot -ChildPath 'dependencies.psd1'
    if (-not [System.IO.File]::Exists($dependencyPath)) {
        throw [System.IO.FileNotFoundException]::new(
            ($script:LocalizedData.DependencyFileNotFound -f $dependencyPath),
            $dependencyPath
        )
    }

    try {
        $data = Import-PowerShellDataFile -LiteralPath $dependencyPath -ErrorAction Stop
    }
    catch {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.DependencyFileInvalid -f $dependencyPath, $_.Exception.Message),
            $_.Exception
        )
    }

    foreach ($sectionName in @('Packages', 'Helpers')) {
        $section = $data[$sectionName]
        if ($null -eq $section) {
            continue
        }
        foreach ($entryName in $section.Keys) {
            $entry = $section[$entryName]
            if ($entry -isnot [hashtable] -or -not $entry.ContainsKey('Version')) {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.DependencyEntryInvalid -f $entryName)
                )
            }
            if ([string]::IsNullOrWhiteSpace([string]$entry['Version'])) {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.DependencyVersionMissing -f $entryName)
                )
            }
            if ($sectionName -eq 'Packages') {
                $sha512 = $entry['Sha512']
                if ($sha512 -isnot [string] -or [string]::IsNullOrWhiteSpace($sha512)) {
                    throw [System.IO.InvalidDataException]::new(
                        ($script:LocalizedData.DependencySha512Missing -f $entryName)
                    )
                }
                if ($sha512 -notmatch '^[0-9a-f]{128}$') {
                    throw [System.IO.InvalidDataException]::new(
                        ($script:LocalizedData.DependencySha512Invalid -f $entryName)
                    )
                }
            }
            if ($entry.ContainsKey('DownloadUrl') -and -not [string]::IsNullOrWhiteSpace([string]$entry['DownloadUrl'])) {
                Assert-WslcDownloadUrlTemplate -Template ([string]$entry['DownloadUrl']) -DependencyName $entryName
            }
            if ($entry.ContainsKey('ChecksumsUrl') -and -not [string]::IsNullOrWhiteSpace([string]$entry['ChecksumsUrl'])) {
                Assert-WslcDownloadUrlTemplate -Template ([string]$entry['ChecksumsUrl']) -DependencyName $entryName
            }
            if ($entry.ContainsKey('DownloadUrls')) {
                $platformUrls = $entry['DownloadUrls']
                if ($platformUrls -isnot [hashtable]) {
                    throw [System.IO.InvalidDataException]::new(
                        ($script:LocalizedData.DependencyEntryInvalid -f $entryName)
                    )
                }
                foreach ($platformName in $platformUrls.Keys) {
                    Assert-WslcDownloadUrlTemplate -Template ([string]$platformUrls[$platformName]) -DependencyName $entryName
                }
            }
        }
    }

    return $data
}

function Get-WslcPackageInfo {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$PackageName
    )

    $dependencies = Get-WslcDependencies
    if (-not $dependencies.Packages.ContainsKey($PackageName)) {
        throw [System.Collections.Generic.KeyNotFoundException]::new(
            ($script:LocalizedData.DependencyEntryMissing -f $PackageName)
        )
    }

    $entry = $dependencies.Packages[$PackageName]
    $version = [string]$entry['Version']
    $downloadUri = $null
    if ($entry.ContainsKey('DownloadUrl') -and -not [string]::IsNullOrWhiteSpace([string]$entry['DownloadUrl'])) {
        $downloadUri = [System.Uri]::new([string]$entry['DownloadUrl'])
    }
    else {
        $packageId = $PackageName.ToLowerInvariant()
        $packageVersion = $version.ToLowerInvariant()
        $downloadUri = [System.Uri]::new(
            ('https://api.nuget.org/v3-flatcontainer/{0}/{1}/{0}.{1}.nupkg' -f $packageId, $packageVersion)
        )
    }

    return [pscustomobject]@{
        Name    = $PackageName
        Version = $version
        Uri     = $downloadUri
        Sha512  = [string]$entry['Sha512']
    }
}

function Get-WslcHelperInfo {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$HelperName
    )

    $dependencies = Get-WslcDependencies
    if (-not $dependencies.Helpers.ContainsKey($HelperName)) {
        throw [System.Collections.Generic.KeyNotFoundException]::new(
            ($script:LocalizedData.DependencyEntryMissing -f $HelperName)
        )
    }

    $entry = $dependencies.Helpers[$HelperName]
    $downloadUrl = $null
    if ($entry.ContainsKey('DownloadUrl') -and -not [string]::IsNullOrWhiteSpace([string]$entry['DownloadUrl'])) {
        $downloadUrl = [string]$entry['DownloadUrl']
    }
    $downloadUrls = $null
    if ($entry.ContainsKey('DownloadUrls')) {
        $downloadUrls = $entry['DownloadUrls']
    }
    $checksumsUrl = $null
    if ($entry.ContainsKey('ChecksumsUrl') -and -not [string]::IsNullOrWhiteSpace([string]$entry['ChecksumsUrl'])) {
        $checksumsUrl = [string]$entry['ChecksumsUrl']
    }

    return [pscustomobject]@{
        Name         = $HelperName
        Version      = [string]$entry['Version']
        DownloadUrl  = $downloadUrl
        DownloadUrls = $downloadUrls
        ChecksumsUrl = $checksumsUrl
    }
}
