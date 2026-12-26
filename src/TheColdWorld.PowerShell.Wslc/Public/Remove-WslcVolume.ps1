function Remove-WslcVolume {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Deletes volumes from a WSL container session.

    .DESCRIPTION
        Deletes one or more volumes. Guest volumes are deleted with wslc volume remove;
        VHD volumes are deleted through the WSLC SDK. Missing volumes are collected and
        reported together after the remaining volumes are processed.

    .PARAMETER Name
        The names of the volumes to delete.

    .PARAMETER Session
        The name of the session that contains the volumes. When omitted, the default
        session is used.

    .PARAMETER PassThru
        Returns the volume objects as they existed before deletion.

    .EXAMPLE
        Remove-WslcVolume -Name data

    .EXAMPLE
        Remove-WslcVolume -Name data, logs -Session build

    .EXAMPLE
        Remove-WslcVolume -Name data -PassThru

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string[]]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $volumes = @(Get-WslcCliVolumeList -Session $targetSession)
    $failures = [System.Collections.Generic.List[string]]::new()
    foreach ($volumeName in $Name) {
        $volume = $volumes |
            Where-Object { [string]::Equals([string]$_.Name, $volumeName, [System.StringComparison]::OrdinalIgnoreCase) } |
            Select-Object -First 1
        if ($null -eq $volume) {
            $failures.Add(($script:LocalizedData.VolumeNotFound -f $volumeName, $targetSession.Name))
            continue
        }
        if (-not $PSCmdlet.ShouldProcess($volume.Name, 'Remove volume')) {
            continue
        }
        try {
            if ($volume.Driver -ieq 'vhd') {
                Remove-WslcSdkVhdVolume -Session $targetSession -Name $volume.Name
            }
            else {
                Remove-WslcCliVolume -Session $targetSession -Name $volume.Name
            }
            if ($PassThru) {
                $volume
            }
        }
        catch {
            $failures.Add($_.Exception.Message)
        }
    }

    if ($failures.Count -gt 0) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.VolumeOperationFailed -f ($failures -join '; '))
        )
    }
}
