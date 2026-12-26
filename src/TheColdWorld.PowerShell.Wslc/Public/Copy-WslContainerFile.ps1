function Copy-WslContainerFile {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Copies files between the host and a container.

    .DESCRIPTION
        Copies a file or directory to or from a container through the wslc CLI. An operand
        written as container:path is resolved to the container's full ID before the wslc
        command is built, so the container name can be used instead of its ID.

        Standard output lines are written to the success stream, and standard error lines
        are written as non-terminating errors when the command succeeds. A non-zero exit
        code throws an error with the localized message ID ContainerCopyFailed.

    .PARAMETER Source
        The source path. Use container:path to copy from a container, or a host path to
        copy from the host.

    .PARAMETER Destination
        The destination path. Use container:path to copy into a container, or a host path
        to copy to the host.

    .PARAMETER Session
        The name of the session that contains the container operands. When omitted, the
        default session is used.

    .PARAMETER Archive
        Preserves file modes and ownership with --archive.

    .PARAMETER FollowLink
        Follows symbolic links in the source with --follow-link.

    .PARAMETER Quiet
        Suppresses progress output with --quiet.

    .EXAMPLE
        Copy-WslContainerFile -Source ./app.conf -Destination 'demo:/etc/app.conf'

    .EXAMPLE
        Copy-WslContainerFile -Source 'demo:/var/log/app.log' -Destination ./app.log

    .EXAMPLE
        Copy-WslContainerFile -Source ./data -Destination 'demo:/data' -Archive -Quiet

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the wslc CLI found on PATH.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Source,
        [Parameter(Mandatory, Position = 1)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Destination,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$Archive,
        [Parameter()]
        [switch]$FollowLink,
        [Parameter()]
        [switch]$Quiet
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $sourceOperand = $Source
    if ($sourceOperand -match '^(?<container>[^:]+):(?<path>/.*)$') {
        $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $Matches.container
        $sourceOperand = '{0}:{1}' -f [string]$container.Id, $Matches.path
    }

    $destinationOperand = $Destination
    if ($destinationOperand -match '^(?<container>[^:]+):(?<path>/.*)$') {
        $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $Matches.container
        $destinationOperand = '{0}:{1}' -f [string]$container.Id, $Matches.path
    }

    if (-not $PSCmdlet.ShouldProcess(('{0} -> {1}' -f $Source, $Destination), 'Copy file to or from container')) {
        return
    }

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($targetSession.Name)
    $arguments.Add('container')
    $arguments.Add('cp')
    if ($Archive) {
        $arguments.Add('--archive')
    }
    if ($FollowLink) {
        $arguments.Add('--follow-link')
    }
    if ($Quiet) {
        $arguments.Add('--quiet')
    }
    $arguments.Add($sourceOperand)
    $arguments.Add($destinationOperand)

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
            ($script:LocalizedData.ContainerCopyFailed -f $Source, $Destination, $targetSession.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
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
