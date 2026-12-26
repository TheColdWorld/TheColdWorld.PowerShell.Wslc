function Test-WslcWindowsPlatform {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return [bool]$IsWindows
}

function Test-Wslc64BitPlatform {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return [bool]([System.Environment]::Is64BitOperatingSystem -and [System.Environment]::Is64BitProcess)
}

function Assert-WslcPlatform {
    [CmdletBinding()]
    param()

    if (-not (Test-WslcWindowsPlatform)) {
        throw [System.PlatformNotSupportedException]::new($script:LocalizedData.PlatformWindowsOnly)
    }
    if (-not (Test-Wslc64BitPlatform)) {
        throw [System.PlatformNotSupportedException]::new($script:LocalizedData.Platform64BitOnly)
    }
}

function Get-WslcArchitecture {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $architecture = [System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture
    switch ($architecture) {
        ([System.Runtime.InteropServices.Architecture]::X64) { return 'win-x64' }
        ([System.Runtime.InteropServices.Architecture]::Arm64) { return 'win-arm64' }
        default {
            throw [System.PlatformNotSupportedException]::new(
                ($script:LocalizedData.ArchitectureUnsupported -f $architecture)
            )
        }
    }
}

function Resolve-WslcCacheDirectory {
    [CmdletBinding()]
    [OutputType([System.IO.DirectoryInfo])]
    param(
        [Parameter()]
        [string]$Path
    )

    if (-not [string]::IsNullOrWhiteSpace($Path)) {
        $resolvedPath = $Path
    }
    elseif ($null -ne $script:CacheDirectory) {
        if ($script:CacheDirectory -is [System.IO.DirectoryInfo]) {
            $resolvedPath = $script:CacheDirectory.FullName
        }
        else {
            $resolvedPath = [string]$script:CacheDirectory
        }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($env:WSLC_CACHE_DIRECTORY)) {
        $resolvedPath = $env:WSLC_CACHE_DIRECTORY
    }
    else {
        $resolvedPath = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath 'TheColdWorld' | Join-Path -ChildPath 'Wslc'
    }

    $fullPath = [System.IO.Path]::GetFullPath($resolvedPath)
    [void][System.IO.Directory]::CreateDirectory($fullPath)
    return [System.IO.DirectoryInfo]::new($fullPath)
}
