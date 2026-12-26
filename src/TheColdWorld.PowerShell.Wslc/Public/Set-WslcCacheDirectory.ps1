function Set-WslcCacheDirectory {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Sets the module cache directory for the current process.

    .DESCRIPTION
        Sets the directory used for WSLC SDK assemblies and helper executables. The setting
        applies to the current process and takes precedence over the WSLC_CACHE_DIRECTORY
        environment variable.

    .PARAMETER Path
        The cache directory path.

    .PARAMETER PassThru
        Returns the resolved cache directory.

    .EXAMPLE
        Set-WslcCacheDirectory -Path C:\Temp\WslcCache

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([System.IO.DirectoryInfo])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('CacheDirectory', 'FullName')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Path,
        [Parameter()]
        [switch]$PassThru
    )

    process {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
        if ($PSCmdlet.ShouldProcess($fullPath, 'Set WSLC cache directory')) {
            [void][System.IO.Directory]::CreateDirectory($fullPath)
            $script:CacheDirectory = [System.IO.DirectoryInfo]::new($fullPath)
            if ($PassThru) {
                $script:CacheDirectory
            }
        }
    }
}
