function Disconnect-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Disconnects a container from a network in a WSL container session.

    .DESCRIPTION
        Disconnects a container from a session network by invoking wslc network
        disconnect. The container and network must already exist in the session.

    .PARAMETER Name
        The name of the network to disconnect from.

    .PARAMETER Container
        The name or ID of the container to disconnect.

    .PARAMETER Session
        The name of the session that contains the container and network. When omitted, the
        default session is used.

    .PARAMETER PassThru
        Returns the network object after the container is disconnected.

    .EXAMPLE
        Disconnect-WslcNetwork -Name demo -Container app

    .EXAMPLE
        Disconnect-WslcNetwork -Name demo -Container app -Session build

    .EXAMPLE
        Disconnect-WslcNetwork -Name demo -Container app -PassThru

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,
        [Parameter(Mandatory, Position = 1)]
        [string]$Container,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($PSCmdlet.ShouldProcess(('{0} -> {1}' -f $Container, $Name), 'Disconnect container from network')) {
        Invoke-WslcNetworkDisconnect -Session $targetSession -NetworkName $Name -Container $Container
        if ($PassThru) {
            $networks = @(Get-WslcSdkNetworks -Session $targetSession)
            $network = Find-WslcNetworkInfo -Networks $networks -Name $Name -SessionName $targetSession.Name
            if ($null -ne $network) {
                $network
            }
        }
    }
}
