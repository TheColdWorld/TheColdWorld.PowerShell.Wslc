function Invoke-WslContainerCommand {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Executes a command in a container.

    .DESCRIPTION
        Runs a command inside an existing container. By default the command runs through
        the WSLC SDK Container.CreateProcess API. When User, Detach, or Interactive is
        specified, the command falls back to the wslc CLI container exec command.
        Standard output lines are written to the success stream, and standard error lines
        are written as non-terminating errors when the command succeeds. A non-zero exit
        code throws an error with the localized message ID ContainerExecFailed.

        With Interactive, the command runs attached to the current console and no output
        is captured. With Detach, the command runs in the background and no output is
        returned. Interactive cannot be combined with Detach or PassThru.

    .PARAMETER Name
        The name or ID of the container. The container is resolved to its full ID before
        the wslc command is built.

    .PARAMETER Command
        The command and its arguments. Each element is passed to wslc as a separate
        argument.

    .PARAMETER Environment
        Environment variables passed with --env, as a hashtable of names and values.

    .PARAMETER WorkingDirectory
        The working directory inside the container, passed with --workdir.

    .PARAMETER User
        The user inside the container, passed with --user. Requires the wslc CLI path.

    .PARAMETER Interactive
        Runs the command attached to the current console with --interactive and --tty.
        Requires the wslc CLI path. Cannot be combined with Detach or PassThru.

    .PARAMETER Detach
        Runs the command in the background with --detach. Cannot be combined with
        Interactive. Requires the wslc CLI path.

    .PARAMETER Session
        The name of the session that contains the container. When omitted, the default
        session is used.

    .PARAMETER PassThru
        Returns an object with ExitCode, StandardOutput, and StandardError instead of
        writing output lines or stderr errors. A non-zero exit code is not thrown.
        Cannot be combined with Interactive.

    .EXAMPLE
        Invoke-WslContainerCommand -Name demo -Command '/bin/echo', 'hello'

    .EXAMPLE
        Invoke-WslContainerCommand -Name demo -Command '/bin/sh', '-c', 'env' -Environment @{ FOO = 'bar' }

    .EXAMPLE
        $result = Invoke-WslContainerCommand -Name demo -Command '/bin/echo', 'hello' -PassThru

    .EXAMPLE
        Invoke-WslContainerCommand -Name demo -Command '/bin/sh' -Interactive

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the WSLC SDK
        Container.CreateProcess API by default, and falls back to the wslc CLI found on
        PATH when User, Detach, or Interactive is specified.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Name,
        [Parameter(Mandatory, Position = 1)]
        [string[]]$Command,
        [Parameter()]
        [hashtable]$Environment,
        [Parameter()]
        [string]$WorkingDirectory,
        [Parameter()]
        [string]$User,
        [Parameter()]
        [switch]$Interactive,
        [Parameter()]
        [switch]$Detach,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    if ($Interactive -and ($Detach -or $PassThru)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerExecOptionsConflict)
    }

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession
    $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $Name

    $containerName = [string]$container.Name
    if ([string]::IsNullOrWhiteSpace($containerName)) {
        $containerName = $Name
    }

    if (-not $PSCmdlet.ShouldProcess($containerName, 'Execute command in container')) {
        return
    }

    $useCliPath = $Interactive -or $Detach -or (-not [string]::IsNullOrWhiteSpace($User))
    if ($useCliPath) {
        $arguments = [System.Collections.Generic.List[string]]::new()
        $arguments.Add('--session')
        $arguments.Add($targetSession.Name)
        $arguments.Add('container')
        $arguments.Add('exec')
        if ($Detach) {
            $arguments.Add('--detach')
        }
        if ($Interactive) {
            $arguments.Add('--interactive')
            $arguments.Add('--tty')
        }
        if ($null -ne $Environment) {
            foreach ($key in @($Environment.Keys | Sort-Object)) {
                $arguments.Add('--env')
                $arguments.Add(('{0}={1}' -f [string]$key, [string]$Environment[$key]))
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
            $arguments.Add('--workdir')
            $arguments.Add($WorkingDirectory)
        }
        if (-not [string]::IsNullOrWhiteSpace($User)) {
            $arguments.Add('--user')
            $arguments.Add($User)
        }
        $arguments.Add([string]$container.Id)
        foreach ($commandPart in $Command) {
            $arguments.Add([string]$commandPart)
        }

        $wslcPath = Get-WslcExecutablePath
        if ($Interactive) {
            $attachedResult = Invoke-WslcNativeProcessAttached -FilePath $wslcPath -ArgumentList $arguments.ToArray()
            if ($attachedResult.ExitCode -ne 0) {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ContainerExecFailed -f $containerName, $targetSession.Name, ('wslc exited with code {0}' -f $attachedResult.ExitCode))
                )
            }
            return
        }

        $result = Invoke-WslcNativeProcess -FilePath $wslcPath -ArgumentList $arguments.ToArray()
        $exitCodeFormat = 'wslc exited with code {0}: {1}'
    }
    else {
        $settings = New-WslcSdkProcessSettings -Command $Command -Environment $Environment -WorkingDirectory $WorkingDirectory

        $process = $null
        try {
            $process = $container.SdkContainer.CreateProcess($settings)
            $process.Start()
            $result = Get-WslcSdkProcessResult -Process $process
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ContainerExecFailed -f $containerName, $targetSession.Name, $_.Exception.Message),
                $_.Exception
            )
        }
        finally {
            if ($null -ne $process) {
                $process.Dispose()
            }
        }
        $exitCodeFormat = 'process exited with code {0}: {1}'
    }

    $standardOutput = [string]$result.StandardOutput
    $standardError = [string]$result.StandardError

    if ($PassThru) {
        return [pscustomobject]@{
            ExitCode       = [int]$result.ExitCode
            StandardOutput = $standardOutput
            StandardError  = $standardError
        }
    }

    if ($result.ExitCode -ne 0) {
        $detail = $standardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $standardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerExecFailed -f $containerName, $targetSession.Name, ($exitCodeFormat -f $result.ExitCode, $detail))
        )
    }

    if ($Detach) {
        return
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
