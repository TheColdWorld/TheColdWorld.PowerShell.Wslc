function Stop-WslcSession {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Stops and disposes WSL container sessions.

    .DESCRIPTION
        Terminates and disposes the specified sessions and removes them from the process
        registry. With no arguments, stops the default session. Stopping an already stopped
        session has no effect.

    .PARAMETER Session
        The names of the sessions to stop. When omitted, the default session is stopped.

    .PARAMETER All
        Stops every session tracked by the current process.

    .EXAMPLE
        Stop-WslcSession

    .EXAMPLE
        Stop-WslcSession -Session build, test

    .EXAMPLE
        Stop-WslcSession -All

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Session', SupportsShouldProcess)]
    param(
        [Parameter(ParameterSetName = 'Session', Position = 0)]
        [string[]]$Session,
        [Parameter(ParameterSetName = 'All', Mandatory)]
        [switch]$All
    )

    Initialize-WslcRuntime
    $registry = Get-WslcSessionRegistry
    $targets = [System.Collections.Generic.List[object]]::new()

    if ($All) {
        foreach ($liveSession in (Get-WslcLiveSessions)) {
            $targets.Add($liveSession)
        }
    }
    elseif ($null -eq $Session -or $Session.Count -eq 0) {
        if ($null -ne $script:DefaultSession -and -not $script:DefaultSession.IsDisposed) {
            $targets.Add($script:DefaultSession)
        }
    }
    else {
        foreach ($sessionName in $Session) {
            $registered = $registry.Values | Where-Object { $_.Name -eq $sessionName -and -not $_.IsDisposed }
            foreach ($registeredSession in $registered) {
                $targets.Add($registeredSession)
            }
        }
    }

    $failures = [System.Collections.Generic.List[string]]::new()
    foreach ($target in $targets) {
        if (-not $PSCmdlet.ShouldProcess($target.Name, 'Stop session')) {
            continue
        }
        try {
            Clear-WslSessionContainers -SessionName $target.Name
        }
        catch {
            Write-Warning ($script:LocalizedData.ContainerCleanupFailed -f $target.Name, $_.Exception.Message)
        }
        try {
            if (-not $target.IsDisposed) {
                $target.Terminate()
            }
        }
        catch {
            $failures.Add($_.Exception.Message)
        }
        finally {
            try {
                $target.Dispose()
            }
            catch {
                $failures.Add($_.Exception.Message)
            }

            $removed = $null
            [void]$registry.TryRemove($target.Name, [ref]$removed)
            if ($null -ne $script:DefaultSession -and [object]::ReferenceEquals($script:DefaultSession, $target)) {
                $script:DefaultSession = $null
            }
        }
    }

    if ($failures.Count -gt 0) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.SessionStopFailed -f ($failures -join '; '))
        )
    }
}
