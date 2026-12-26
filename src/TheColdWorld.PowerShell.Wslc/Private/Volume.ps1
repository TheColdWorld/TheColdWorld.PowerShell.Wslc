function Assert-WslcVolumeName {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name
    )

    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') {
        throw [System.ArgumentException]::new(($script:LocalizedData.VolumeNameInvalid -f $Name), 'Name')
    }
}

function Get-WslcCliVolumeList {
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList @(
        '--session',
        $Session.Name,
        'volume',
        'list',
        '--format',
        'json'
    )
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeListFailed -f $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
    return (ConvertFrom-WslcCliJson -Text $result.StandardOutput)
}

function Get-WslcCliVolumeInspect {
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string[]]$Name
    )

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($Session.Name)
    $arguments.Add('volume')
    $arguments.Add('inspect')
    foreach ($volumeName in $Name) {
        $arguments.Add($volumeName)
    }
    $arguments.Add('--format')
    $arguments.Add('json')

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList $arguments.ToArray()
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeInspectFailed -f ($Name -join ', '), $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
    return (ConvertFrom-WslcCliJson -Text $result.StandardOutput)
}

function New-WslcCliVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Name
    )

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList @(
        '--session',
        $Session.Name,
        'volume',
        'create',
        $Name
    )
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeCreateFailed -f $Name, $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}

function New-WslcSdkVhdVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name,
        [Parameter(Mandatory)]
        [uint64]$SizeBytes,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Type
    )

    Assert-WslcVolumeName -Name $Name
    if ($SizeBytes -eq 0) {
        throw [System.ArgumentOutOfRangeException]::new(
            'SizeBytes',
            ($script:LocalizedData.VolumeSizeBytesInvalid -f $SizeBytes)
        )
    }
    try {
        $vhdType = [System.Enum]::Parse([type]'Microsoft.WSL.Containers.VhdType', $Type, $true)
    }
    catch {
        throw [System.ArgumentException]::new(($script:LocalizedData.VolumeTypeInvalid -f $Type), 'Type')
    }

    $options = [Microsoft.WSL.Containers.VhdOptions]::new($Name, $SizeBytes, $vhdType)
    try {
        $Session.SdkSession.CreateVhdVolume($options)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeCreateFailed -f $Name, $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Remove-WslcSdkVhdVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Name
    )

    try {
        $Session.SdkSession.DeleteVhdVolume($Name)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeDeleteFailed -f $Name, $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Remove-WslcCliVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Name
    )

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList @(
        '--session',
        $Session.Name,
        'volume',
        'remove',
        $Name
    )
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeDeleteFailed -f $Name, $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}

function Invoke-WslcVolumePrune {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter()]
        [switch]$All,
        [Parameter()]
        [string[]]$Filter
    )

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($Session.Name)
    $arguments.Add('volume')
    $arguments.Add('prune')
    $arguments.Add('--force')
    if ($All) {
        $arguments.Add('--all')
    }
    if ($null -ne $Filter) {
        foreach ($filterValue in $Filter) {
            $arguments.Add('--filter')
            $arguments.Add($filterValue)
        }
    }

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList $arguments.ToArray()
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumePruneFailed -f $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}
