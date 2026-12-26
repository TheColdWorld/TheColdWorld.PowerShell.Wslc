function Get-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Lists images known to a WSL container session.

    .DESCRIPTION
        Returns the image objects reported by the WSLC SDK for the specified session.
        With no arguments, the default session is used.

    .PARAMETER Session
        The name of the session to query. When omitted, the default session is used.

    .EXAMPLE
        Get-WslcImage

    .EXAMPLE
        Get-WslcImage -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding()]
    [OutputType('Microsoft.WSL.Containers.ImageInfo')]
    param(
        [Parameter(Position = 0)]
        [string]$Session
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession
    $images = Get-WslcSdkImages -Session $targetSession
    return @($images | Sort-Object -Property Name)
}
