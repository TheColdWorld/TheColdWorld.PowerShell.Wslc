function Get-WslcSession {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Gets WSL container sessions tracked by the current process.

    .DESCRIPTION
        Returns the session objects that are registered in the current process. No WSLC SDK
        session is returned after it has been stopped.

    .PARAMETER Name
        Returns only sessions with the specified names.

    .EXAMPLE
        Get-WslcSession

    .EXAMPLE
        Get-WslcSession -Name build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding()]
    [OutputType('WslcSession')]
    param(
        [Parameter(Position = 0)]
        [string[]]$Name
    )

    Initialize-WslcRuntime

    $sessions = Get-WslcLiveSessions
    if ($null -ne $Name -and $Name.Count -gt 0) {
        $sessions = @($sessions | Where-Object { $_.Name -in $Name })
    }

    return @($sessions | Sort-Object -Property Name)
}
