function Clear-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Removes unused networks from a WSL container session.

    .DESCRIPTION
        Prunes unused networks by invoking wslc network prune. Optional filters restrict
        which networks are pruned.

    .PARAMETER Filter
        One or more wslc prune filters, for example label=value.

    .PARAMETER Session
        The name of the session whose networks are pruned. When omitted, the default
        session is used.

    .PARAMETER PassThru
        Returns the network objects that were removed by the prune operation.

    .EXAMPLE
        Clear-WslcNetwork

    .EXAMPLE
        Clear-WslcNetwork -Session build

    .EXAMPLE
        Clear-WslcNetwork -Filter 'label=test' -PassThru

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object[]])]
    param(
        [Parameter()]
        [string[]]$Filter,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $before = @()
    if ($PassThru) {
        $before = @(Get-WslcSdkNetworks -Session $targetSession)
    }

    if ($PSCmdlet.ShouldProcess($targetSession.Name, 'Remove unused networks')) {
        Invoke-WslcNetworkPrune -Session $targetSession -Filter $Filter
        if ($PassThru) {
            $after = @(Get-WslcSdkNetworks -Session $targetSession)
            $afterNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            foreach ($network in $after) {
                [void]$afterNames.Add([string]$network.Name)
            }
            foreach ($network in $before) {
                if (-not $afterNames.Contains([string]$network.Name)) {
                    $network
                }
            }
        }
    }
}
