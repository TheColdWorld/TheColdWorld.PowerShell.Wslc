function Enter-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Attaches to a running container.

    .DESCRIPTION
        Attaches the current console to an existing container through the wslc CLI. The
        container is resolved to its full ID before the wslc command is built. Output is
        not captured, so the session remains attached until it exits.

        A non-zero exit code throws an error with the localized message ID
        ContainerAttachFailed.

    .PARAMETER Name
        The name or ID of the container. The container is resolved to its full ID before
        the wslc command is built.

    .PARAMETER Session
        The name of the session that contains the container. When omitted, the default
        session is used.

    .EXAMPLE
        Enter-WslContainer -Name demo

    .EXAMPLE
        Enter-WslContainer -Name demo -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. This command uses the wslc CLI found on PATH.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Name,
        [Parameter()]
        [string]$Session
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession
    $container = Find-WslContainer -SessionName $targetSession.Name -NameOrId $Name

    if (-not $PSCmdlet.ShouldProcess($container.Name, 'Attach to container')) {
        return
    }

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($targetSession.Name)
    $arguments.Add('container')
    $arguments.Add('attach')
    $arguments.Add([string]$container.Id)

    $wslcPath = Get-WslcExecutablePath
    $attachedResult = Invoke-WslcNativeProcessAttached -FilePath $wslcPath -ArgumentList $arguments.ToArray()
    if ($attachedResult.ExitCode -ne 0) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerAttachFailed -f $Name, $targetSession.Name, ('wslc exited with code {0}' -f $attachedResult.ExitCode))
        )
    }
}
