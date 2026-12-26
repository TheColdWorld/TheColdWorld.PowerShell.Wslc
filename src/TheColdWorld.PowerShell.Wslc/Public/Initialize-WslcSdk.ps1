function Initialize-WslcSdk {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Loads the WSLC SDK.

    .DESCRIPTION
        Downloads the configured WSLC SDK packages when they are not cached, writes only the
        required runtime assemblies to the cache, and loads them into the current process.

        Loading the SDK injects the WSLC SDK assemblies into the current PowerShell process.
        This operation is irreversible: the assemblies cannot be unloaded for the lifetime of
        the process.

    .PARAMETER CacheDirectory
        The cache directory for WSLC SDK assemblies. When omitted, the module setting,
        WSLC_CACHE_DIRECTORY environment variable, or the default temporary directory is used.

    .EXAMPLE
        Initialize-WslcSdk

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. Network access is required unless the packages are
        already cached. The SDK assemblies are injected into the current process and cannot
        be unloaded.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter()]
        [string]$CacheDirectory
    )

    $target = $CacheDirectory
    if ([string]::IsNullOrWhiteSpace($target)) {
        if ($null -ne $script:CacheDirectory) { $target = [string]$script:CacheDirectory }
        elseif (-not [string]::IsNullOrWhiteSpace($env:WSLC_CACHE_DIRECTORY)) { $target = $env:WSLC_CACHE_DIRECTORY }
        else { $target = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath 'TheColdWorld' | Join-Path -ChildPath 'Wslc' }
    }
    if (-not $PSCmdlet.ShouldProcess($target, 'Load the WSLC SDK')) {
        return
    }

    Initialize-WslcSdkInternal -CacheDirectory $CacheDirectory
}
