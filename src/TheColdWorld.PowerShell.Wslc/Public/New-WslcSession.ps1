function New-WslcSession {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Creates and starts a WSL container session.

    .DESCRIPTION
        Creates a WSL container session, starts it, registers it for the current process,
        and returns the session object. The first session created by the module instance
        becomes its default session when no default session exists.

        Explicit sessions do not read the wslc settings file at
        %LOCALAPPDATA%\wslc\settings.yaml; only the automatically created default session
        does. Session-dependent commands create that default session on demand when they
        are invoked without -Session and no live default session exists. Call this command
        to create a session with explicit settings instead of the default session layout.

    .PARAMETER Name
        The session name. When omitted, a unique name is generated.

    .PARAMETER StoragePath
        The session storage directory. This parameter is mandatory; the module does not
        fall back to the module cache directory when it is omitted.

    .PARAMETER CpuCount
        The number of CPUs assigned to the session. Zero uses the processor count of the host.

    .PARAMETER MemorySizeInMB
        The session memory size in MB. Zero uses half of the host physical memory.

    .PARAMETER Timeout
        The session timeout. The default is six hours.

    .PARAMETER EnableGpu
        Enables GPU access for the session.

    .PARAMETER HostLoopback
        The host loopback address reported to the session. The default is empty, which
        disables host loopback for the explicit session.

    .PARAMETER DefaultRepositoryUri
        The default image repository for the session. When omitted, the module setting,
        WSLC_DEFAULT_REPOSITORY_URI environment variable, or docker.io is used.

    .EXAMPLE
        New-WslcSession -Name build -StoragePath ./sessions/build -MemorySizeInMB 4096

    .EXAMPLE
        New-WslcSession -Name build -StoragePath ./sessions/build -HostLoopback host.wslc.internal

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType('WslcSession')]
    param(
        [Parameter(Position = 0)]
        [string]$Name,
        [Parameter(Mandatory, Position = 1)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$StoragePath,
        [Parameter()]
        [uint32]$CpuCount = 0,
        [Parameter()]
        [uint32]$MemorySizeInMB = 0,
        [Parameter()]
        [timespan]$Timeout = [System.TimeSpan]::FromHours(6),
        [Parameter()]
        [switch]$EnableGpu,
        [Parameter()]
        [AllowEmptyString()]
        [string]$HostLoopback = '',
        [Parameter()]
        [string]$DefaultRepositoryUri
    )

    Initialize-WslcRuntime

    $normalizedDefaultRepositoryUri = ''
    if (-not [string]::IsNullOrWhiteSpace($DefaultRepositoryUri)) {
        $normalizedDefaultRepositoryUri = ConvertTo-WslcRepositoryPrefix -Value $DefaultRepositoryUri
    }

    $registry = Get-WslcSessionRegistry
    if ([string]::IsNullOrWhiteSpace($Name)) {
        do {
            $Name = 'wslc-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        } while ($registry.ContainsKey($Name))
    }

    if ($Name.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        throw [System.ArgumentException]::new(($script:LocalizedData.SessionNameInvalidFileName -f $Name))
    }
    if ($registry.ContainsKey($Name)) {
        throw [System.InvalidOperationException]::new(($script:LocalizedData.SessionNameExists -f $Name))
    }
    if (-not $PSCmdlet.ShouldProcess($Name, 'Create session')) {
        return
    }

    return New-WslcSessionCore -Name $Name -StoragePath $StoragePath -CpuCount $CpuCount -MemorySizeInMB $MemorySizeInMB -Timeout $Timeout -EnableGpu ([bool]$EnableGpu) -HostLoopback $HostLoopback -DefaultRepositoryUri $normalizedDefaultRepositoryUri -MaxStorageSize 0
}
