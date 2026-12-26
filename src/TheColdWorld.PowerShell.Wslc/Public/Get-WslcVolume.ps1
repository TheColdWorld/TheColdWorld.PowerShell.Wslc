function Get-WslcVolume {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Lists volumes in a WSL container session.

    .DESCRIPTION
        Returns the volume objects reported by wslc volume list for the specified
        session. With no arguments, the default session is used. When Name is specified,
        only volumes matching the provided names are returned; names that do not match
        are omitted.

        With Inspect, the wslc CLI volume inspect output is returned for the specified
        names.

    .PARAMETER Name
        The volume names to return. Matches are case-insensitive. Required with Inspect.

    .PARAMETER Session
        The name of the session to query. When omitted, the default session is used.

    .PARAMETER Inspect
        Returns detailed volume information from wslc volume inspect instead of the
        volume list. Requires Name.

    .EXAMPLE
        Get-WslcVolume

    .EXAMPLE
        Get-WslcVolume -Session build

    .EXAMPLE
        Get-WslcVolume -Name data

    .EXAMPLE
        Get-WslcVolume -Name data -Inspect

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
            throw [System.ArgumentNullException]::new('Name', $script:LocalizedData.VolumeNameRequired)
        }
        foreach ($candidate in $Name) {
            if ([string]::IsNullOrWhiteSpace($candidate)) {
                throw [System.ArgumentException]::new($script:LocalizedData.VolumeNameRequired, 'Name')
            }
        }
        return (Get-WslcCliVolumeInspect -Session $targetSession -Name $Name)
    }

    $volumes = @(Get-WslcCliVolumeList -Session $targetSession)
    if ($null -ne $Name -and $Name.Count -gt 0) {
        $requestedNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($candidate in $Name) {
            if (-not [string]::IsNullOrWhiteSpace($candidate)) {
                [void]$requestedNames.Add($candidate)
            }
        }
        $volumes = @($volumes | Where-Object { $requestedNames.Contains([string]$_.Name) })
    }

    return @($volumes | Sort-Object -Property Name)
}
