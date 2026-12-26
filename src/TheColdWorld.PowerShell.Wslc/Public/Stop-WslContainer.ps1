function Stop-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Stops a container tracked by a WSL container session.

    .DESCRIPTION
        Stops one or more containers. With Remove, each container is also deleted and
        removed from the session tracking list after it stops. Containers that are already
        stopped are left unchanged.

    .PARAMETER Name
        The names or IDs of the containers to stop.

    .PARAMETER Session
        The name of the session that contains the containers. When omitted, the default
        session is used.

    .PARAMETER InputObject
        One or more WslContainer objects received from the pipeline.

    .PARAMETER Signal
        The signal sent to the container init process. The default is SIGTERM.

    .PARAMETER Timeout
        The time to wait for the container to stop. The default is ten seconds.

    .PARAMETER Remove
        Deletes the container after it stops.

    .PARAMETER PassThru
        Returns the container objects that were not deleted.

    .EXAMPLE
        Stop-WslContainer -Name demo

    .EXAMPLE
        Stop-WslContainer -Name demo -Remove

    .EXAMPLE
        Get-WslContainer | Where-Object { $_.State -eq 'Running' } | Stop-WslContainer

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
        [string]$Signal = 'SIGTERM',
        [Parameter()]
        [timespan]$Timeout = [timespan]::FromSeconds(10),
        [Parameter()]
        [switch]$Remove,
        [Parameter()]
        [switch]$PassThru
    )

    process {
        Initialize-WslcRuntime
        $targets = [System.Collections.Generic.List[object]]::new()
        if ($PSCmdlet.ParameterSetName -eq 'ByObject') {
            foreach ($item in $InputObject) {
                $targets.Add((Resolve-WslContainerInputObject -InputObject $item))
            }
        }
        else {
            $targetSession = Resolve-WslcTargetSession -Session $Session
            Assert-WslcSessionStarted -Session $targetSession
            foreach ($containerName in $Name) {
                $targets.Add((Find-WslContainer -SessionName $targetSession.Name -NameOrId $containerName))
            }
        }

        $failures = [System.Collections.Generic.List[string]]::new()
        foreach ($container in $targets) {
            $action = if ($Remove) { 'Stop and remove container' } else { 'Stop container' }
            if (-not $PSCmdlet.ShouldProcess($container.Name, $action)) {
                continue
            }

            $wasRemoved = $false
            try {
                if (-not $container.IsDisposed) {
                    $container.RefreshState()
                    if ($container.State -eq 'Running') {
                        $container.Stop($Signal, $Timeout)
                    }
                }
                if ($Remove) {
                    $container.RefreshState()
                    if ($container.State -ne 'Deleted') {
                        $container.Delete()
                    }
                }
                $container.RefreshState()
                if ($container.State -eq 'Deleted') {
                    $wasRemoved = $true
                }
            }
            catch {
                $failures.Add($_.Exception.Message)
                continue
            }

            if ($wasRemoved) {
                [void](Remove-WslContainerRegistration -Container $container)
                $container.Dispose()
            }
            elseif ($PassThru -and -not $container.IsDisposed) {
                $container
            }
        }

        if ($failures.Count -gt 0) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ContainerOperationFailed -f ($failures -join '; '))
            )
        }
    }
}
