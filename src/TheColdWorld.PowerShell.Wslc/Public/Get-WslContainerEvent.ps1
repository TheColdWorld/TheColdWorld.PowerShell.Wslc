function Get-WslContainerEvent {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Reads system events for a WSL container session.

    .DESCRIPTION
        Returns session and system events from the wslc CLI as parsed JSON objects. The
        events are read from the session event stream, not from a single container.

        Without Until, the wslc event stream may continue until the command is interrupted.
        A non-zero exit code throws an error with the localized message ID
        ContainerEventFailed. Standard error lines are written as non-terminating errors
        when the command succeeds.

    .PARAMETER Session
        The name of the session to read events for. When omitted, the default session is
        used.

    .PARAMETER Since
        Returns events after the specified time with --since.

    .PARAMETER Until
        Returns events before the specified time with --until. Without this parameter, the
        event stream may run until interrupted.

    .PARAMETER Filter
        Restricts events with one --filter argument per value.

    .EXAMPLE
        Get-WslContainerEvent -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z'

    .EXAMPLE
        Get-WslContainerEvent -Session build -Filter 'type=container'

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the wslc CLI found on PATH.
    #>
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [string]$Since,
        [Parameter()]
        [string]$Until,
        [Parameter()]
        [string[]]$Filter
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($targetSession.Name)
    $arguments.Add('system')
    $arguments.Add('events')
    $arguments.Add('--format')
    $arguments.Add('json')
    if (-not [string]::IsNullOrWhiteSpace($Since)) {
        $arguments.Add('--since')
        $arguments.Add($Since)
    }
    if (-not [string]::IsNullOrWhiteSpace($Until)) {
        $arguments.Add('--until')
        $arguments.Add($Until)
    }
    if ($null -ne $Filter) {
        foreach ($filterValue in $Filter) {
            if ([string]::IsNullOrWhiteSpace($filterValue)) {
                continue
            }
            $arguments.Add('--filter')
            $arguments.Add($filterValue)
        }
    }

    $wslcPath = Get-WslcExecutablePath
    $result = Invoke-WslcNativeProcess -FilePath $wslcPath -ArgumentList $arguments.ToArray()
    $standardOutput = [string]$result.StandardOutput
    $standardError = [string]$result.StandardError

    if ($result.ExitCode -ne 0) {
        $detail = $standardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $standardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerEventFailed -f $targetSession.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }

    if (-not [string]::IsNullOrEmpty($standardError)) {
        $errorLines = [regex]::Split($standardError, '\r\n|\n')
        $lineCount = $errorLines.Count
        while ($lineCount -gt 0 -and $errorLines[$lineCount - 1] -eq '') {
            $lineCount--
        }
        for ($index = 0; $index -lt $lineCount; $index++) {
            Write-Error -Message $errorLines[$index]
        }
    }

    return (ConvertFrom-WslcCliJson -Text $standardOutput)
}
