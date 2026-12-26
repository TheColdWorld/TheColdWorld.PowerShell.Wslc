function Get-WslcSessionRegistry {
    [CmdletBinding()]
    [OutputType([object])]
    param()

    $registry = [AppDomain]::CurrentDomain.GetData($script:SessionRegistryKey)
    if ($null -eq $registry) {
        $registry = [System.Collections.Concurrent.ConcurrentDictionary[string, object]]::new(
            [System.StringComparer]::OrdinalIgnoreCase
        )
        [AppDomain]::CurrentDomain.SetData($script:SessionRegistryKey, $registry)
    }
    return $registry
}

function Get-WslcLiveSessions {
    [CmdletBinding()]
    param()

    $registry = Get-WslcSessionRegistry
    $sessions = [System.Collections.Generic.List[object]]::new()
    foreach ($session in @($registry.Values)) {
        if ($session.IsDisposed) {
            $removed = $null
            [void]$registry.TryRemove($session.Name, [ref]$removed)
            continue
        }
        $sessions.Add($session)
    }
    return $sessions
}

function Find-WslcSession {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $registry = Get-WslcSessionRegistry
    $session = $null
    if (-not $registry.TryGetValue($Name, [ref]$session) -or $null -eq $session) {
        throw [System.Collections.Generic.KeyNotFoundException]::new(
            ($script:LocalizedData.SessionNotFound -f $Name)
        )
    }
    if ($session.IsDisposed) {
        $removed = $null
        [void]$registry.TryRemove($Name, [ref]$removed)
        throw [System.Collections.Generic.KeyNotFoundException]::new(
            ($script:LocalizedData.SessionNotFound -f $Name)
        )
    }
    return $session
}

function Register-WslcProcessExitHandler {
    [CmdletBinding()]
    param()

    if ($null -ne $script:ExitEventSubscriptionId) {
        return
    }

    [void](Register-EngineEvent -SourceIdentifier PowerShell.Exiting -Action {
            try {
                $containerRegistry = [System.AppDomain]::CurrentDomain.GetData('TheColdWorld.PowerShell.Wslc.ContainerRegistry')
                if ($null -ne $containerRegistry) {
                    foreach ($containerKey in @($containerRegistry.Keys)) {
                        $container = $null
                        if (-not $containerRegistry.TryGetValue($containerKey, [ref]$container) -or $null -eq $container) {
                            continue
                        }
                        if ($null -ne $container.PSObject.Properties['IsContainerRecord'] -and [bool]$container.IsContainerRecord) {
                            continue
                        }
                        try {
                            if (-not $container.IsDisposed -and $container.State -eq 'Running') {
                                $container.Stop()
                            }
                        }
                        catch {
                            Write-Verbose ('Failed to stop container {0} during process exit: {1}' -f $container.Name, $_.Exception.Message)
                        }
                        try {
                            if (-not $container.IsDisposed) {
                                $container.Dispose()
                            }
                        }
                        catch {
                            Write-Verbose ('Failed to dispose container {0} during process exit: {1}' -f $container.Name, $_.Exception.Message)
                        }
                    }
                }
                $registry = [System.AppDomain]::CurrentDomain.GetData('TheColdWorld.PowerShell.Wslc.SessionRegistry')
                if ($null -eq $registry) {
                    return
                }
                foreach ($session in @($registry.Values)) {
                    try {
                        if (-not $session.IsDisposed -and $session.IsStarted) {
                            $session.Terminate()
                        }
                    }
                    catch {
                        Write-Verbose ('Failed to terminate session {0} during process exit: {1}' -f $session.Name, $_.Exception.Message)
                    }
                    try {
                        if (-not $session.IsDisposed) {
                            $session.Dispose()
                        }
                    }
                    catch {
                        Write-Verbose ('Failed to dispose session {0} during process exit: {1}' -f $session.Name, $_.Exception.Message)
                    }
                }
            }
            catch {
                Write-Verbose ('Failed to clean up sessions during process exit: {0}' -f $_.Exception.Message)
            }
        } -SupportEvent -ErrorAction Stop)

    $subscriber = Get-EventSubscriber -SourceIdentifier 'PowerShell.Exiting' -Force |
        Sort-Object -Property SubscriptionId -Descending |
        Select-Object -First 1
    $script:ExitEventSubscriptionId = $subscriber.SubscriptionId
}

function Unregister-WslcProcessExitHandler {
    [CmdletBinding()]
    param()

    if ($null -eq $script:ExitEventSubscriptionId) {
        return
    }

    $subscriptionId = $script:ExitEventSubscriptionId
    $script:ExitEventSubscriptionId = $null
    Unregister-Event -SubscriptionId $subscriptionId -Force -ErrorAction SilentlyContinue
}

function Clear-WslcModuleState {
    [CmdletBinding()]
    param()

    $registry = Get-WslcSessionRegistry
    foreach ($session in @($registry.Values)) {
        if ($session.OwnerModuleInstanceId -ne $script:ModuleInstanceId) {
            continue
        }

        try {
            Clear-WslSessionContainers -SessionName $session.Name
        }
        catch {
            Write-Verbose ('Failed to clean up containers for session {0} during module removal: {1}' -f $session.Name, $_.Exception.Message)
        }
        try {
            if (-not $session.IsDisposed -and $session.IsStarted) {
                $session.Terminate()
            }
        }
        catch {
            Write-Verbose ('Failed to terminate session {0} during module removal: {1}' -f $session.Name, $_.Exception.Message)
        }
        try {
            if (-not $session.IsDisposed) {
                $session.Dispose()
            }
        }
        catch {
            Write-Verbose ('Failed to dispose session {0} during module removal: {1}' -f $session.Name, $_.Exception.Message)
        }

        $removed = $null
        [void]$registry.TryRemove($session.Name, [ref]$removed)
    }

    if ($null -ne $script:DefaultSession -and $script:DefaultSession.OwnerModuleInstanceId -eq $script:ModuleInstanceId) {
        $script:DefaultSession = $null
    }
    Unregister-WslcProcessExitHandler
}
