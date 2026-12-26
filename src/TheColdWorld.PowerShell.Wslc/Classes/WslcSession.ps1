class WslcSession : System.IDisposable {
    [string]$Name
    [string]$StoragePath
    [object]$Settings
    [object]$SdkSession
    [bool]$IsStarted
    [bool]$IsDisposed
    [string]$OwnerModuleInstanceId
    [string]$DefaultRepositoryUri
    [string]$HostLoopback

    WslcSession(
        [string]$name,
        [string]$storagePath,
        [object]$settings,
        [object]$sdkSession,
        [string]$ownerModuleInstanceId,
        [string]$defaultRepositoryUri
    ) {
        $this.Name = $name
        $this.StoragePath = $storagePath
        $this.Settings = $settings
        $this.SdkSession = $sdkSession
        $this.IsStarted = $false
        $this.IsDisposed = $false
        $this.OwnerModuleInstanceId = $ownerModuleInstanceId
        $this.DefaultRepositoryUri = $defaultRepositoryUri
        $this.HostLoopback = [string]$settings.HostLoopback
    }

    [string] GetSessionId() {
        return $this.Name
    }

    [void] Start() {
        if ($this.IsDisposed) {
            throw [System.ObjectDisposedException]::new(
                $this.Name,
                ($script:LocalizedData.SessionDisposed -f $this.Name)
            )
        }
        if ($this.IsStarted) {
            return
        }

        try {
            $this.SdkSession.Start()
            $this.IsStarted = $true
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SessionStartFailed -f $this.Name, $_.Exception.Message),
                $_.Exception
            )
        }
    }

    [void] Terminate() {
        if ($this.IsDisposed) {
            throw [System.ObjectDisposedException]::new(
                $this.Name,
                ($script:LocalizedData.SessionDisposed -f $this.Name)
            )
        }
        if (-not $this.IsStarted) {
            return
        }

        try {
            $this.SdkSession.Terminate()
            $this.IsStarted = $false
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SessionTerminateFailed -f $this.Name, $_.Exception.Message),
                $_.Exception
            )
        }
    }

    [void] Dispose() {
        if ($this.IsDisposed) {
            return
        }
        $this.IsDisposed = $true

        $underlyingSession = $this.SdkSession
        if ($null -eq $underlyingSession) {
            return
        }

        if ($this.IsStarted) {
            try {
                $underlyingSession.Terminate()
            }
            catch {
                Write-Warning ($script:LocalizedData.SessionTerminateFailed -f $this.Name, $_.Exception.Message)
            }
        }
        $this.IsStarted = $false

        try {
            $underlyingSession.Dispose()
        }
        catch {
            Write-Warning ($script:LocalizedData.SessionDisposeFailed -f $this.Name, $_.Exception.Message)
        }
        finally {
            $this.SdkSession = $null
        }
    }
}
