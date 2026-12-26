function Connect-WslcNetwork {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Connects a container to a network in a WSL container session.

    .DESCRIPTION
        Connects an existing container to a session network by invoking wslc network
        connect. The container and network must already exist in the session.

    .PARAMETER Name
        The name of the network to connect to.

    .PARAMETER Container
        The name or ID of the container to connect.

    .PARAMETER NetworkAlias
        One or more network aliases for the container on the network.

    .PARAMETER IpAddress
        The IP address assigned to the container on the network.

    .PARAMETER DriverOpt
        One or more driver options passed to the network driver.

    .PARAMETER Link
        One or more containers to link to.

    .PARAMETER LinkLocalIP
        One or more link-local IP addresses assigned to the container on the network.

    .PARAMETER Session
        The name of the session that contains the container and network. When omitted, the
        default session is used.

    .PARAMETER PassThru
        Returns the network object after the container is connected.

    .EXAMPLE
        Connect-WslcNetwork -Name demo -Container app

    .EXAMPLE
        Connect-WslcNetwork -Name demo -Container app -NetworkAlias web -IpAddress 10.10.0.5

    .EXAMPLE
        Connect-WslcNetwork -Name demo -Container app -PassThru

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
        [string[]]$NetworkAlias,
        [Parameter()]
        [string]$IpAddress,
        [Parameter()]
        [string[]]$DriverOpt,
        [Parameter()]
        [string[]]$Link,
        [Parameter()]
        [string[]]$LinkLocalIP,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($PSCmdlet.ShouldProcess(('{0} -> {1}' -f $Container, $Name), 'Connect container to network')) {
        Invoke-WslcNetworkConnect -Session $targetSession -NetworkName $Name -Container $Container -NetworkAlias $NetworkAlias -IpAddress $IpAddress -DriverOpt $DriverOpt -Link $Link -LinkLocalIP $LinkLocalIP
        if ($PassThru) {
            $networks = @(Get-WslcSdkNetworks -Session $targetSession)
            $network = Find-WslcNetworkInfo -Networks $networks -Name $Name -SessionName $targetSession.Name
            if ($null -ne $network) {
                $network
            }
        }
    }
}
