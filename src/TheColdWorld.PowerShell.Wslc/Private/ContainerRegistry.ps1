function Get-WslContainerRegistry {
    [CmdletBinding()]
    [OutputType([object])]
    param()

    $registry = [AppDomain]::CurrentDomain.GetData($script:ContainerRegistryKey)
    if ($null -eq $registry) {
        $registry = [System.Collections.Concurrent.ConcurrentDictionary[string, object]]::new(
            [System.StringComparer]::OrdinalIgnoreCase
        )
        [AppDomain]::CurrentDomain.SetData($script:ContainerRegistryKey, $registry)
    }
    return $registry
}

function Get-WslLiveContainers {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$SessionName
    )

    $registry = Get-WslContainerRegistry
    $containers = [System.Collections.Generic.List[object]]::new()
    foreach ($key in @($registry.Keys)) {
        $container = $null
        if (-not $registry.TryGetValue($key, [ref]$container) -or $null -eq $container) {
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($SessionName) -and $container.SessionName -ne $SessionName) {
            continue
        }

        if ($null -ne $container.PSObject.Properties['IsContainerRecord'] -and [bool]$container.IsContainerRecord) {
            $session = $null
            try {
                $session = Find-WslcSession -Name $container.SessionName
            }
            catch {
                $session = $null
            }
            if ($null -eq $session) {
                $removed = $null
                [void]$registry.TryRemove($key, [ref]$removed)
                continue
            }
            try {
                $sdkContainer = Open-WslcSdkContainer -Session $session -NameOrId $container.Id
                $wrapper = [WslContainer]::new(
                    $container.Name,
                    $container.Id,
                    $container.SessionName,
                    $sdkContainer,
                    $container.OwnerModuleInstanceId,
                    [string]$sdkContainer.State
                )
                $registry[$key] = $wrapper
                $container = $wrapper
            }
            catch {
                Write-Verbose ('Failed to open container {0}: {1}' -f $container.Name, $_.Exception.Message)
                $removed = $null
                [void]$registry.TryRemove($key, [ref]$removed)
                continue
            }
        }

        $container.RefreshState()
        if ($container.IsDisposed -or $container.State -eq 'Deleted') {
            if (-not $container.IsDisposed) {
                try {
                    $container.Dispose()
                }
                catch {
                    Write-Verbose ('Failed to dispose deleted container {0}: {1}' -f $container.Name, $_.Exception.Message)
                }
            }
            $removed = $null
            [void]$registry.TryRemove($key, [ref]$removed)
            continue
        }
        $containers.Add($container)
    }
    return $containers
}

function Test-WslContainerNameInUse {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName,
        [Parameter(Mandatory)]
        [string]$Name
    )

    $registry = Get-WslContainerRegistry
    foreach ($key in @($registry.Keys)) {
        $container = $null
        if (-not $registry.TryGetValue($key, [ref]$container) -or $null -eq $container) {
            continue
        }
        if ($container.SessionName -ine $SessionName) {
            continue
        }
        if ([bool]$container.IsDisposed -or $container.State -eq 'Deleted') {
            continue
        }
        if ($container.Name -ieq $Name) {
            return $true
        }
    }
    return $false
}

function Get-WslContainerName {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName,
        [Parameter()]
        [string]$Name
    )

    if ([string]::IsNullOrWhiteSpace($Name)) {
        do {
            $Name = 'wslc-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        } while (Test-WslContainerNameInUse -SessionName $SessionName -Name $Name)
        return $Name
    }

    $trimmed = $Name.Trim()
    if ($trimmed -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerNameInvalid -f $Name))
    }
    if (Test-WslContainerNameInUse -SessionName $SessionName -Name $trimmed) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerNameExists -f $trimmed, $SessionName)
        )
    }
    return $trimmed
}

function Find-WslContainer {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName,
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$NameOrId
    )

    $containers = @(Get-WslLiveContainers -SessionName $SessionName)

    $nameMatches = @($containers | Where-Object { $_.Name -ieq $NameOrId })
    if ($nameMatches.Count -eq 1) {
        return $nameMatches[0]
    }
    if ($nameMatches.Count -gt 1) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerAmbiguous -f $NameOrId, $SessionName)
        )
    }

    $idMatches = @($containers | Where-Object { $_.Id -ieq $NameOrId })
    if ($idMatches.Count -eq 1) {
        return $idMatches[0]
    }

    $prefixMatches = @($containers | Where-Object { $_.Id.StartsWith($NameOrId, [System.StringComparison]::OrdinalIgnoreCase) })
    if ($prefixMatches.Count -eq 1) {
        return $prefixMatches[0]
    }
    if ($prefixMatches.Count -gt 1) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerAmbiguous -f $NameOrId, $SessionName)
        )
    }

    throw [System.Collections.Generic.KeyNotFoundException]::new(
        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
    )
}

function Add-WslContainerRegistration {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [object]$Container
    )

    $registry = Get-WslContainerRegistry
    $key = [string]$Container.Id
    if ([string]::IsNullOrWhiteSpace($key)) {
        $key = '{0}/{1}' -f $Container.SessionName, $Container.Name
    }
    return $registry.TryAdd($key, $Container)
}

function Remove-WslContainerRegistration {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [object]$Container
    )

    $registry = Get-WslContainerRegistry
    foreach ($key in @($registry.Keys)) {
        $registered = $null
        if (-not $registry.TryGetValue($key, [ref]$registered) -or $null -eq $registered) {
            continue
        }
        if ([object]::ReferenceEquals($registered, $Container) -or
            (-not [string]::IsNullOrWhiteSpace($Container.Id) -and $registered.Id -ieq $Container.Id)) {
            $removed = $null
            return $registry.TryRemove($key, [ref]$removed)
        }
    }
    return $false
}

function Clear-WslSessionContainers {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName
    )

    foreach ($container in @(Get-WslLiveContainers -SessionName $SessionName)) {
        try {
            if (-not $container.IsDisposed) {
                $container.RefreshState()
                if ($container.State -eq 'Running') {
                    $container.Stop()
                }
            }
        }
        catch {
            Write-Warning ($script:LocalizedData.ContainerCleanupFailed -f $container.Name, $_.Exception.Message)
        }

        try {
            if (-not $container.IsDisposed) {
                $container.Dispose()
            }
        }
        catch {
            Write-Warning ($script:LocalizedData.ContainerCleanupFailed -f $container.Name, $_.Exception.Message)
        }

        [void](Remove-WslContainerRegistration -Container $container)
    }
}

function ConvertFrom-WslContainerListJson {
    [CmdletBinding()]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Text
    )

    $trimmed = $Text.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) {
        return @()
    }

    $items = [System.Collections.Generic.List[object]]::new()
    if ($trimmed.StartsWith('[')) {
        $parsed = ConvertFrom-Json -InputObject $trimmed -ErrorAction Stop
        foreach ($item in @($parsed)) {
            $items.Add($item)
        }
    }
    else {
        $parsedLine = $false
        foreach ($line in ($trimmed -split '\r?\n')) {
            $lineText = $line.Trim()
            if ($lineText.Length -eq 0) {
                continue
            }
            if (-not ($lineText.StartsWith('{') -or $lineText.StartsWith('['))) {
                continue
            }
            $parsed = ConvertFrom-Json -InputObject $lineText -ErrorAction Stop
            foreach ($item in @($parsed)) {
                $items.Add($item)
            }
            $parsedLine = $true
        }
        if (-not $parsedLine) {
            $parsed = ConvertFrom-Json -InputObject $trimmed -ErrorAction Stop
            foreach ($item in @($parsed)) {
                $items.Add($item)
            }
        }
    }

    $expanded = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $items) {
        if ($null -eq $item) {
            continue
        }
        $containersProperty = $item.PSObject.Properties['Containers']
        if ($null -ne $containersProperty -and $null -ne $containersProperty.Value -and
            $null -eq $item.PSObject.Properties['Id'] -and $null -eq $item.PSObject.Properties['ID']) {
            foreach ($child in @($containersProperty.Value)) {
                $expanded.Add($child)
            }
            continue
        }
        $expanded.Add($item)
    }

    $result = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $expanded) {
        $id = $null
        foreach ($propertyName in @('Id', 'ID', 'id')) {
            $property = $item.PSObject.Properties[$propertyName]
            if ($null -ne $property -and -not [string]::IsNullOrWhiteSpace([string]$property.Value)) {
                $id = [string]$property.Value
                break
            }
        }

        $name = $null
        foreach ($propertyName in @('Name', 'Names', 'name', 'names')) {
            $property = $item.PSObject.Properties[$propertyName]
            if ($null -eq $property -or $null -eq $property.Value) {
                continue
            }
            $value = $property.Value
            if ($value -is [string]) {
                if (-not [string]::IsNullOrWhiteSpace($value)) {
                    $name = $value
                }
            }
            else {
                foreach ($candidate in @($value)) {
                    if (-not [string]::IsNullOrWhiteSpace([string]$candidate)) {
                        $name = [string]$candidate
                        break
                    }
                }
            }
            if (-not [string]::IsNullOrWhiteSpace($name)) {
                break
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($name)) {
            $name = $name.TrimStart('/')
        }

        $state = $null
        foreach ($propertyName in @('State', 'Status', 'state', 'status')) {
            $property = $item.PSObject.Properties[$propertyName]
            if ($null -ne $property -and -not [string]::IsNullOrWhiteSpace([string]$property.Value)) {
                $state = [string]$property.Value
                break
            }
        }

        if ([string]::IsNullOrWhiteSpace($id) -and [string]::IsNullOrWhiteSpace($name)) {
            continue
        }
        $result.Add([pscustomobject]@{
                Id    = $id
                Name  = $name
                State = $state
            })
    }
    return $result
}

function Sync-WslSessionContainers {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    try {
        $wslcPath = Get-WslcExecutablePath
        $result = Invoke-WslcNativeProcess -FilePath $wslcPath -ArgumentList @(
            '--session',
            $Session.Name,
            'list',
            '--all',
            '--format',
            'json',
            '--no-trunc'
        )
        if ($result.ExitCode -ne 0) {
            $detail = $result.StandardError.Trim()
            if ([string]::IsNullOrWhiteSpace($detail)) {
                $detail = $result.StandardOutput.Trim()
            }
            throw [System.InvalidOperationException]::new(
                ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail)
            )
        }

        $containerInfos = ConvertFrom-WslContainerListJson -Text $result.StandardOutput
        $registry = Get-WslContainerRegistry
        foreach ($info in @($containerInfos)) {
            if ([string]::IsNullOrWhiteSpace([string]$info.Id) -and [string]::IsNullOrWhiteSpace([string]$info.Name)) {
                continue
            }
            if (-not [string]::IsNullOrWhiteSpace([string]$info.State) -and $info.State -ieq 'Deleted') {
                continue
            }
            if (-not [string]::IsNullOrWhiteSpace([string]$info.Id) -and $registry.ContainsKey([string]$info.Id)) {
                continue
            }
            $lookup = if (-not [string]::IsNullOrWhiteSpace([string]$info.Id)) { [string]$info.Id } else { [string]$info.Name }
            try {
                $sdkContainer = $Session.SdkSession.OpenContainer(
                    $lookup,
                    'Discard'
                )
                $containerId = [string]$sdkContainer.Id
                if ([string]::IsNullOrWhiteSpace($containerId)) {
                    $containerId = [string]$info.Id
                }
                $containerName = [string]$info.Name
                if ([string]::IsNullOrWhiteSpace($containerName)) {
                    $containerName = $lookup
                }
                if (Test-WslContainerNameInUse -SessionName $Session.Name -Name $containerName) {
                    $sdkContainer.Dispose()
                    continue
                }
                $container = [WslContainer]::new(
                    $containerName,
                    $containerId,
                    $Session.Name,
                    $sdkContainer,
                    [string]$Session.OwnerModuleInstanceId,
                    [string]$sdkContainer.State
                )
                [void](Add-WslContainerRegistration -Container $container)
            }
            catch {
                Write-Warning ($script:LocalizedData.ContainerEnumerateItemFailed -f $Session.Name, $lookup, $_.Exception.Message)
            }
        }
    }
    catch {
        Write-Warning ($script:LocalizedData.ContainerEnumerateFailed -f $Session.Name, $_.Exception.Message)
    }
}

function Assert-WslContainerInputObject {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [object]$InputObject
    )

    if ($null -eq $InputObject.PSObject.Properties['Name'] -or
        $null -eq $InputObject.PSObject.Properties['SessionName'] -or
        $null -eq $InputObject.PSObject.Properties['SdkContainer']) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerObjectInvalid)
    }
    return $InputObject
}

function ConvertTo-WslContainerRecord {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [object]$Container
    )

    $record = [pscustomobject]@{
        Name                  = $Container.Name
        Id                    = $Container.Id
        SessionName           = $Container.SessionName
        SdkContainer          = $null
        OwnerModuleInstanceId = $Container.OwnerModuleInstanceId
        IsDisposed            = $false
        State                 = $Container.State
        IsContainerRecord     = $true
    }
    [void](Remove-WslContainerRegistration -Container $Container)
    $Container.Dispose()
    if (-not (Add-WslContainerRegistration -Container $record)) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerNameExists -f $record.Name, $record.SessionName)
        )
    }
    return $record
}

function Resolve-WslContainerInputObject {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [object]$InputObject
    )

    $container = Assert-WslContainerInputObject -InputObject $InputObject
    if ($null -ne $container.PSObject.Properties['IsContainerRecord'] -and [bool]$container.IsContainerRecord) {
        foreach ($candidate in @(Get-WslLiveContainers -SessionName $container.SessionName)) {
            if ($candidate.Id -ieq $container.Id) {
                return $candidate
            }
        }
        throw [System.Collections.Generic.KeyNotFoundException]::new(
            ($script:LocalizedData.ContainerNotFound -f $container.Name, $container.SessionName)
        )
    }
    return $container
}
