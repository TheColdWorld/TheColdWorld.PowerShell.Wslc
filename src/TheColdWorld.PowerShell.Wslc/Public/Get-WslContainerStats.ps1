function Get-WslContainerStats {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Gets resource statistics for containers.

    .DESCRIPTION
        Returns container resource statistics from the wslc CLI as parsed JSON objects.
        Each requested container is resolved to its full ID before the wslc command is
        built. When Name is omitted, statistics for all containers in the session are
        requested.

        A non-zero exit code throws an error with the localized message ID
        ContainerStatsFailed. Standard error lines are written as non-terminating errors
        when the command succeeds.

    .PARAMETER Name
        The names or IDs of the containers to query. Each container is resolved to its
        full ID before the wslc command is built.

    .PARAMETER Session
        The name of the session that contains the containers. When omitted, the default
        session is used.

    .PARAMETER All
        Includes stopped containers with --all.

    .PARAMETER NoTrunc
        Disables value truncation with --no-trunc.

    .EXAMPLE
        Get-WslContainerStats -Name demo

    .EXAMPLE
        Get-WslContainerStats -Session build -All

    .EXAMPLE
        Get-WslContainerStats -Name demo, api -NoTrunc

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the wslc CLI found on PATH.
    #>
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter(Position = 0)]
        [string[]]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$All,
        [Parameter()]
        [switch]$NoTrunc
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $containerIds = [System.Collections.Generic.List[string]]::new()
    if ($null -ne $Name) {
        foreach ($candidate in $Name) {
            $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $candidate
            $containerIds.Add([string]$container.Id)
        }
    }

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($targetSession.Name)
    $arguments.Add('container')
    $arguments.Add('stats')
    $arguments.Add('--format')
    $arguments.Add('json')
    if ($All) {
        $arguments.Add('--all')
    }
    if ($NoTrunc) {
        $arguments.Add('--no-trunc')
    }
    foreach ($containerId in $containerIds) {
        $arguments.Add($containerId)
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
            ($script:LocalizedData.ContainerStatsFailed -f $targetSession.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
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
