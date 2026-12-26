function Get-WslcDefaultMemorySizeInMB {
    [CmdletBinding()]
    [OutputType([uint32])]
    param()

    try {
        $computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.SessionMemoryDetectionFailed -f $_.Exception.Message),
            $_.Exception
        )
    }

    $halfInMB = [math]::Floor(([double]$computer.TotalPhysicalMemory / 1MB) / 2)
    if ($halfInMB -lt 1) {
        return [uint32]1
    }
    if ($halfInMB -gt [uint32]::MaxValue) {
        return [uint32]::MaxValue
    }
    return [uint32]$halfInMB
}

function New-WslcSdkSessionSettings {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter(Mandatory)]
        [string]$StoragePath,
        [Parameter(Mandatory)]
        [uint32]$CpuCount,
        [Parameter(Mandatory)]
        [uint32]$MemorySizeInMB,
        [Parameter(Mandatory)]
        [timespan]$Timeout,
        [Parameter(Mandatory)]
        [bool]$EnableGpu,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$HostLoopback,
        [uint64]$MaxStorageSize = 0
    )

    if ([string]::IsNullOrWhiteSpace($Name)) {
        throw [System.ArgumentException]::new($script:LocalizedData.SessionNameInvalid)
    }
    if ([string]::IsNullOrWhiteSpace($StoragePath)) {
        throw [System.ArgumentException]::new($script:LocalizedData.SessionStoragePathInvalid)
    }
    if ($Timeout -le [System.TimeSpan]::Zero -or $Timeout.TotalMilliseconds -gt [uint32]::MaxValue) {
        throw [System.ArgumentOutOfRangeException]::new('Timeout', $script:LocalizedData.SessionTimeoutInvalid)
    }

    if ($CpuCount -eq 0) {
        $CpuCount = [uint32][System.Environment]::ProcessorCount
    }
    if ($MemorySizeInMB -eq 0) {
        $MemorySizeInMB = Get-WslcDefaultMemorySizeInMB
    }

    $settings = [Microsoft.WSL.Containers.SessionSettings]::new($Name, $StoragePath)
    $settings.CpuCount = $CpuCount
    $settings.MemorySizeInMB = $MemorySizeInMB
    $settings.Timeout = $Timeout
    $settings.EnableGpu = $EnableGpu
    if ($HostLoopback -ieq 'none') {
        $settings.HostLoopback = ''
    }
    else {
        $settings.HostLoopback = $HostLoopback
    }

    $vhdSizeBytes = if ($MaxStorageSize -eq 0) { [uint64]64GB } else { $MaxStorageSize }
    $vhdOptions = [Microsoft.WSL.Containers.VhdOptions]::new(
        $Name,
        $vhdSizeBytes,
        [Microsoft.WSL.Containers.VhdType]::Dynamic
    )
    $settings.VhdRequirements = $vhdOptions

    return $settings
}

function New-WslcSdkSession {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [object]$Settings
    )

    return [Microsoft.WSL.Containers.Session]::new($Settings)
}

function New-WslcSessionCore {
    [CmdletBinding()]
    [OutputType('WslcSession')]
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter(Mandatory)]
        [string]$StoragePath,
        [Parameter()]
        [uint32]$CpuCount = 0,
        [Parameter()]
        [uint32]$MemorySizeInMB = 0,
        [Parameter()]
        [timespan]$Timeout = [System.TimeSpan]::FromHours(6),
        [Parameter()]
        [bool]$EnableGpu = $false,
        [Parameter()]
        [AllowEmptyString()]
        [string]$HostLoopback = '',
        [Parameter()]
        [AllowEmptyString()]
        [string]$DefaultRepositoryUri = '',
        [Parameter()]
        [uint64]$MaxStorageSize = 0
    )

    $registry = Get-WslcSessionRegistry
    if ($registry.ContainsKey($Name)) {
        throw [System.InvalidOperationException]::new(($script:LocalizedData.SessionNameExists -f $Name))
    }

    $StoragePath = [System.IO.Path]::GetFullPath($StoragePath)
    try {
        [void][System.IO.Directory]::CreateDirectory($StoragePath)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.SessionStoragePathCreateFailed -f $StoragePath, $_.Exception.Message),
            $_.Exception
        )
    }

    $settings = New-WslcSdkSessionSettings -Name $Name -StoragePath $StoragePath -CpuCount $CpuCount -MemorySizeInMB $MemorySizeInMB -Timeout $Timeout -EnableGpu $EnableGpu -HostLoopback $HostLoopback -MaxStorageSize $MaxStorageSize
    try {
        $sdkSession = New-WslcSdkSession -Settings $settings
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.SessionCreateFailed -f $Name, $_.Exception.Message),
            $_.Exception
        )
    }

    $session = [WslcSession]::new($Name, $StoragePath, $settings, $sdkSession, $script:ModuleInstanceId, $DefaultRepositoryUri)
    try {
        $session.Start()
        if (-not $registry.TryAdd($Name, $session)) {
            throw [System.InvalidOperationException]::new(($script:LocalizedData.SessionNameExists -f $Name))
        }
    }
    catch {
        $session.Dispose()
        throw
    }

    if ($null -eq $script:DefaultSession -or $script:DefaultSession.IsDisposed) {
        $script:DefaultSession = $session
    }

    try {
        Sync-WslSessionContainers -Session $session
    }
    catch {
        Write-Warning ($script:LocalizedData.ContainerEnumerateFailed -f $session.Name, $_.Exception.Message)
    }
    return $session
}

function Get-WslcDefaultSessionName {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $userName = [System.Environment]::UserName
    if ([string]::IsNullOrWhiteSpace($userName)) {
        $userName = $env:USERNAME
    }
    if ([string]::IsNullOrWhiteSpace($userName)) {
        throw [System.InvalidOperationException]::new('The current user name could not be determined for the default session name.')
    }
    return 'wslc-powershell-extension-default-' + $userName
}

function Get-WslcDefaultSessionStoragePath {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName,
        [Parameter(Mandatory)]
        [object]$Settings
    )

    # The wslc default-session layout nests sessions under the configured storage path.
    $relativePath = Join-Path -Path 'wslc\sessions' -ChildPath $SessionName
    return [System.IO.Path]::GetFullPath((Join-Path -Path $Settings.StoragePath -ChildPath $relativePath))
}

function New-WslcDefaultSession {
    [CmdletBinding()]
    [OutputType('WslcSession')]
    param()

    $name = Get-WslcDefaultSessionName
    $registry = Get-WslcSessionRegistry
    $existing = $null
    if ($registry.TryGetValue($name, [ref]$existing) -and $null -ne $existing) {
        if (-not $existing.IsDisposed) {
            return $existing
        }
        $removed = $null
        [void]$registry.TryRemove($name, [ref]$removed)
    }

    $settings = Read-WslcSessionSettings
    $storagePath = Get-WslcDefaultSessionStoragePath -SessionName $name -Settings $settings
    try {
        return New-WslcSessionCore -Name $name -StoragePath $storagePath -CpuCount $settings.CpuCount -MemorySizeInMB $settings.MemorySizeInMB -Timeout $settings.IdleTimeout -EnableGpu $false -HostLoopback $settings.HostLoopback -MaxStorageSize $settings.MaxStorageSize
    }
    catch {
        $failure = $_

        # A concurrent in-process caller may have won the race and registered the
        # session after the initial lookup.
        $existing = $null
        if ($registry.TryGetValue($name, [ref]$existing) -and $null -ne $existing -and -not $existing.IsDisposed) {
            return $existing
        }

        # The SDK has no OpenSession API, so a same-name session owned by another
        # process can only be reported as a conflict.
        $isConflict = $false
        $current = $failure.Exception
        while ($null -ne $current) {
            if ($current.HResult -eq 183 -or $current.HResult -eq -2147024713 -or
                $current.Message -imatch 'already exists' -or
                $current.Message -imatch 'ERROR_ALREADY_EXISTS') {
                $isConflict = $true
                break
            }
            $current = $current.InnerException
        }
        if ($isConflict) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SessionDefaultNameConflict -f $name),
                $failure.Exception
            )
        }
        throw
    }
}
