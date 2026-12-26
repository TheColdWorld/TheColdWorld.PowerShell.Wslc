function Get-WslContainerLog {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Reads log output from a container.

    .DESCRIPTION
        Returns the log lines of an existing container through the wslc CLI. The container
        is resolved to its full ID before the wslc command is built. Logs can be read for
        both running and stopped containers.

        Standard output lines are written to the success stream, and standard error lines
        are written as non-terminating errors when the command succeeds. A non-zero exit
        code throws an error with the localized message ID ContainerLogFailed.

        With Follow, wslc keeps streaming new log lines until it is interrupted.

    .PARAMETER Name
        The name or ID of the container. The container is resolved to its full ID before
        the wslc command is built.

    .PARAMETER Session
        The name of the session that contains the container. When omitted, the default
        session is used.

    .PARAMETER Follow
        Streams new log lines with --follow until the command is interrupted.

    .PARAMETER Tail
        Returns only the last number of lines with --tail. The value must not be negative.

    .PARAMETER Timestamps
        Adds timestamps to each log line with --timestamps.

    .PARAMETER Since
        Returns logs after the specified time with --since.

    .PARAMETER Until
        Returns logs before the specified time with --until.

    .PARAMETER Details
        Adds extra log detail with --details.

    .EXAMPLE
        Get-WslContainerLog -Name demo

    .EXAMPLE
        Get-WslContainerLog -Name demo -Tail 100 -Timestamps

    .EXAMPLE
        Get-WslContainerLog -Name demo -Follow -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the wslc CLI found on PATH.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$Follow,
        [Parameter()]
        [ValidateRange(0, [int]::MaxValue)]
        [Nullable[int]]$Tail,
        [Parameter()]
        [switch]$Timestamps,
        [Parameter()]
        [string]$Since,
        [Parameter()]
        [string]$Until,
        [Parameter()]
        [switch]$Details
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession
    $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $Name

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($targetSession.Name)
    $arguments.Add('container')
    $arguments.Add('logs')
    if ($Follow) {
        $arguments.Add('--follow')
    }
    if ($PSBoundParameters.ContainsKey('Tail')) {
        $arguments.Add('--tail')
        $arguments.Add([string][int]$Tail)
    }
    if ($Timestamps) {
        $arguments.Add('--timestamps')
    }
    if (-not [string]::IsNullOrWhiteSpace($Since)) {
        $arguments.Add('--since')
        $arguments.Add($Since)
    }
    if (-not [string]::IsNullOrWhiteSpace($Until)) {
        $arguments.Add('--until')
        $arguments.Add($Until)
    }
    if ($Details) {
        $arguments.Add('--details')
    }
    $arguments.Add([string]$container.Id)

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
            ($script:LocalizedData.ContainerLogFailed -f $Name, $targetSession.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }

    if (-not [string]::IsNullOrEmpty($standardOutput)) {
        $outputLines = [regex]::Split($standardOutput, '\r\n|\n')
        $lineCount = $outputLines.Count
        while ($lineCount -gt 0 -and $outputLines[$lineCount - 1] -eq '') {
            $lineCount--
        }
        for ($index = 0; $index -lt $lineCount; $index++) {
            $outputLines[$index]
        }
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
}
