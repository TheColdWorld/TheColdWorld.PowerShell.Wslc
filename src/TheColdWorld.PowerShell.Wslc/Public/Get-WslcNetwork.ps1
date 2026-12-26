function Get-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Lists networks in a WSL container session.

    .DESCRIPTION
        Returns the network objects reported by the WSLC SDK for the specified session.
        With no arguments, the default session is used. When Name is specified, only
        networks matching the provided names or IDs are returned; names that do not match
        are omitted.

        With Inspect, the wslc CLI network inspect output is returned for the specified
        names.

    .PARAMETER Name
        The network names or IDs to return. Matches are case-insensitive and may use a
        full ID or a unique ID prefix. Required with Inspect.

    .PARAMETER Session
        The name of the session to query. When omitted, the default session is used.

    .PARAMETER Inspect
        Returns detailed network information from wslc network inspect instead of the
        session network list. Requires Name.

    .EXAMPLE
        Get-WslcNetwork

    .EXAMPLE
        Get-WslcNetwork -Session build

    .EXAMPLE
        Get-WslcNetwork -Name demo

    .EXAMPLE
        Get-WslcNetwork -Name demo -Inspect

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'List')]
    [OutputType([object[]])]
    param(
        [Parameter(Position = 0)]
        [string[]]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$Inspect
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($Inspect) {
        if ($null -eq $Name -or $Name.Count -eq 0) {
            throw [System.ArgumentNullException]::new('Name', $script:LocalizedData.NetworkNameRequired)
        }
        foreach ($candidate in $Name) {
            if ([string]::IsNullOrWhiteSpace($candidate)) {
                throw [System.ArgumentException]::new($script:LocalizedData.NetworkNameRequired, 'Name')
            }
        }
        return (Get-WslcNetworkInspect -Session $targetSession -Name $Name)
    }

    $networks = @(Get-WslcSdkNetworks -Session $targetSession)
    if ($null -ne $Name -and $Name.Count -gt 0) {
        $matched = [System.Collections.Generic.List[object]]::new()
        foreach ($candidate in $Name) {
            if ([string]::IsNullOrWhiteSpace($candidate)) {
                continue
            }
            $network = Find-WslcNetworkInfo -Networks $networks -Name $candidate -SessionName $targetSession.Name
            if ($null -ne $network -and -not $matched.Contains($network)) {
                $matched.Add($network)
            }
        }
        $networks = @($matched)
    }

    return @($networks | Sort-Object -Property Name)
}
