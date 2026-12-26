function Get-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Gets containers tracked for a WSL container session.

    .DESCRIPTION
        Returns container objects for the specified session. The containers include those
        enumerated when the session was created and those created or registered by this
        module during the session.

        The returned objects can be filtered through the PowerShell pipeline, for example
        with Where-Object.

        With Inspect, the container inspect objects returned by the WSLC SDK are output
        instead of the session container list. Inspect requires Name and preserves the
        order of the requested names.

    .PARAMETER Name
        Returns only containers whose name matches a value or whose ID matches a full ID or
        unique ID prefix.

    .PARAMETER Session
        The name of the session to query. When omitted, the default session is used.

    .PARAMETER Inspect
        Returns detailed container information from the WSLC SDK Inspect method instead of
        the session container list. Requires Name.

    .EXAMPLE
        Get-WslContainer

    .EXAMPLE
        Get-WslContainer -Session build

    .EXAMPLE
        Get-WslContainer | Where-Object { $_.State -eq 'Running' }

    .EXAMPLE
        Get-WslContainer -Name demo -Inspect

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'List')]
    [OutputType('WslContainer')]
    param(
        [Parameter(Position = 0, ParameterSetName = 'List')]
        [Parameter(ParameterSetName = 'Inspect', Mandatory)]
        [string[]]$Name,
        [Parameter(ParameterSetName = 'List')]
        [Parameter(ParameterSetName = 'Inspect')]
        [string]$Session,
        [Parameter(ParameterSetName = 'Inspect', Mandatory)]
        [switch]$Inspect
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($Inspect) {
        $inspected = foreach ($candidate in $Name) {
            $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $candidate
            try {
                $inspectJson = $container.SdkContainer.Inspect()
            }
            catch {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ContainerInspectFailed -f $candidate, $targetSession.Name, $_.Exception.Message),
                    $_.Exception
                )
            }
            ConvertFrom-Json -InputObject $inspectJson
        }
        return $inspected
    }

    $containers = @(Get-WslLiveContainers -SessionName $targetSession.Name)
    if ($null -ne $Name -and $Name.Count -gt 0) {
        $containers = @($containers | Where-Object {
                $container = $_
                $matched = $false
                foreach ($candidate in $Name) {
                    if ([string]::IsNullOrWhiteSpace($candidate)) {
                        continue
                    }
                    if ($container.Name -ieq $candidate -or
                        $container.Id -ieq $candidate -or
                        $container.Id.StartsWith($candidate, [System.StringComparison]::OrdinalIgnoreCase)) {
                        $matched = $true
                        break
                    }
                }
                $matched
            })
    }

    return @($containers | Sort-Object -Property Name)
}
