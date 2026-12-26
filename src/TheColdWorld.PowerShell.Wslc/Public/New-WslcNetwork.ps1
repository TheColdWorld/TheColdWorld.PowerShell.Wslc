function New-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Creates a network in a WSL container session.

    .DESCRIPTION
        Creates a network through the WSLC SDK for the specified session and returns the
        created network object. With no arguments beyond Name, the default session is used
        and the network is configured with IPv4 only.

    .PARAMETER Name
        The network name.

    .PARAMETER Subnet
        The optional network subnet in CIDR notation, such as 10.10.0.0/24. An IPv6 subnet
        enables IPv6 for the network.

    .PARAMETER Gateway
        The optional network gateway address as an IPv4 or IPv6 address.

    .PARAMETER EnableIPv6
        Enables IPv6 for the network.

    .PARAMETER Internal
        Creates an internal network that is not connected to the host network.

    .PARAMETER Session
        The name of the session that receives the network. When omitted, the default
        session is used.

    .EXAMPLE
        New-WslcNetwork -Name demo

    .EXAMPLE
        New-WslcNetwork -Name demo -Subnet 10.10.0.0/24 -Gateway 10.10.0.1

    .EXAMPLE
        New-WslcNetwork -Name demo -Internal -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType('Microsoft.WSL.Containers.NetworkInfo')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,
        [Parameter()]
        [string]$Subnet,
        [Parameter()]
        [string]$Gateway,
        [Parameter()]
        [switch]$EnableIPv6,
        [Parameter()]
        [switch]$Internal,
        [Parameter()]
        [string]$Session
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($PSCmdlet.ShouldProcess($Name, 'Create network')) {
        return (New-WslcSdkNetwork -Session $targetSession -Name $Name -Subnet $Subnet -Gateway $Gateway -EnableIPv6:$EnableIPv6 -Internal:$Internal)
    }
}
