function Get-WslcSessionId {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Gets a session name or the default session name.

    .DESCRIPTION
        Returns the session identifier for the specified session. With no arguments, returns
        the identifier of the module instance default session. When no live default session
        exists yet, the default session is created on demand and its identifier is returned.

        When -Session is specified, the command looks up that tracked session and does not
        create a session. An unknown session name raises a SessionNotFound error.

    .PARAMETER Session
        The name of the tracked session to query. When omitted, the default session is used,
        creating it on demand if it does not exist yet.

    .EXAMPLE
        Get-WslcSessionId

    .EXAMPLE
        Get-WslcSessionId -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Position = 0)]
        [Alias('Name')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Session
    )

    Initialize-WslcRuntime

    return (Resolve-WslcTargetSession -Session $Session).GetSessionId()
}
