function Remove-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Deletes networks from a WSL container session.

    .DESCRIPTION
        Deletes one or more networks through the WSLC SDK. Each name may match a network
        name, a full network ID, or a unique network ID prefix. Missing networks are
        collected and reported together after the remaining networks are processed.

    .PARAMETER Name
        The names or IDs of the networks to delete.

    .PARAMETER Session
        The name of the session that contains the networks. When omitted, the default
        session is used.

    .PARAMETER PassThru
        Returns the network objects as they existed before deletion.

    .EXAMPLE
        Remove-WslcNetwork -Name demo

    .EXAMPLE
        Remove-WslcNetwork -Name demo, test -Session build

    .EXAMPLE
        Remove-WslcNetwork -Name demo -PassThru

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string[]]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $networks = @(Get-WslcSdkNetworks -Session $targetSession)
    $failures = [System.Collections.Generic.List[string]]::new()
    foreach ($networkName in $Name) {
        $network = Find-WslcNetworkInfo -Networks $networks -Name $networkName -SessionName $targetSession.Name
        if ($null -eq $network) {
            $failures.Add(($script:LocalizedData.NetworkNotFound -f $networkName, $targetSession.Name))
            continue
        }
        if (-not $PSCmdlet.ShouldProcess($network.Name, 'Remove network')) {
            continue
        }
        try {
            Remove-WslcSdkNetwork -Session $targetSession -Name $network.Name
            if ($PassThru) {
                $network
            }
        }
        catch {
            $failures.Add($_.Exception.Message)
        }
    }

    if ($failures.Count -gt 0) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkOperationFailed -f ($failures -join '; '))
        )
    }
}
