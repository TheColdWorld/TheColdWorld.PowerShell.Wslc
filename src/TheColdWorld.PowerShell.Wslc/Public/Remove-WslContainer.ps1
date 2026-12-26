function Remove-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Deletes a container tracked by a WSL container session.

    .DESCRIPTION
        Deletes one or more containers and removes them from the session tracking list. A
        running container must be stopped first unless Force is specified.

    .PARAMETER Name
        The names or IDs of the containers to delete.

    .PARAMETER Session
        The name of the session that contains the containers. When omitted, the default
        session is used.

    .PARAMETER InputObject
        One or more WslContainer objects received from the pipeline.

    .PARAMETER Force
        Deletes a running container.

    .EXAMPLE
        Remove-WslContainer -Name demo

    .EXAMPLE
        Remove-WslContainer -Name demo -Force

    .EXAMPLE
        Get-WslContainer | Where-Object { $_.State -eq 'Exited' } | Remove-WslContainer

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ByName', SupportsShouldProcess)]
    param(
        [Parameter(ParameterSetName = 'ByName', Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('ContainerName')]
        [string[]]$Name,
        [Parameter(ParameterSetName = 'ByName')]
        [string]$Session,
        [Parameter(ParameterSetName = 'ByObject', Mandatory, ValueFromPipeline)]
        [object[]]$InputObject,
        [Parameter()]
        [switch]$Force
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
            if (-not $PSCmdlet.ShouldProcess($container.Name, 'Remove container')) {
                continue
            }
            try {
                if (-not $container.IsDisposed) {
                    $container.Delete($Force.IsPresent)
                }
                $container.RefreshState()
                if ($container.State -eq 'Deleted') {
                    [void](Remove-WslContainerRegistration -Container $container)
                    $container.Dispose()
                }
            }
            catch {
                $failures.Add($_.Exception.Message)
            }
        }

        if ($failures.Count -gt 0) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ContainerOperationFailed -f ($failures -join '; '))
            )
        }
    }
}
