function Start-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Starts a container tracked by a WSL container session.

    .DESCRIPTION
        Starts one or more containers that were created without starting them. A container
        that is already running is left unchanged. Containers can be selected by name, ID,
        or by piping WslContainer objects from Get-WslContainer or New-WslContainer.

    .PARAMETER Name
        The names or IDs of the containers to start.

    .PARAMETER Session
        The name of the session that contains the containers. When omitted, the default
        session is used.

    .PARAMETER InputObject
        One or more WslContainer objects received from the pipeline.

    .PARAMETER PassThru
        Returns the container objects after they are started.

    .EXAMPLE
        Start-WslContainer -Name demo

    .EXAMPLE
        New-WslContainer -Image alpine:3.20 -NoStart | Start-WslContainer

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ByName', SupportsShouldProcess)]
    [OutputType('WslContainer')]
    param(
        [Parameter(ParameterSetName = 'ByName', Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('ContainerName')]
        [string[]]$Name,
        [Parameter(ParameterSetName = 'ByName')]
        [string]$Session,
        [Parameter(ParameterSetName = 'ByObject', Mandatory, ValueFromPipeline)]
        [object[]]$InputObject,
        [Parameter()]
        [switch]$PassThru
    )

    process {
        Initialize-WslcRuntime
        if ($PSCmdlet.ParameterSetName -eq 'ByObject') {
            foreach ($item in $InputObject) {
                $container = Resolve-WslContainerInputObject -InputObject $item
                if (-not $PSCmdlet.ShouldProcess($container.Name, 'Start container')) {
                    continue
                }
                $container.Start()
                if ($PassThru) {
                    $container
                }
            }
        }
        else {
            $targetSession = Resolve-WslcTargetSession -Session $Session
            Assert-WslcSessionStarted -Session $targetSession
            foreach ($containerName in $Name) {
                $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $containerName
                if (-not $PSCmdlet.ShouldProcess($container.Name, 'Start container')) {
                    continue
                }
                $container.Start()
                if ($PassThru) {
                    $container
                }
            }
        }
    }
}
