function New-WslcVolume {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Creates a volume in a WSL container session.

    .DESCRIPTION
        Creates a volume in the specified session and returns the created volume object.
        Guest volumes are created with wslc volume create. VHD volumes are created
        through the WSLC SDK and require SizeBytes.

    .PARAMETER Name
        The volume name.

    .PARAMETER Driver
        The volume driver: guest or vhd. Defaults to guest.

    .PARAMETER SizeBytes
        The volume size in bytes. Required for vhd volumes and not allowed for guest
        volumes.

    .PARAMETER Type
        The VHD volume type: Dynamic or Fixed. Defaults to Dynamic and can be used only
        with the vhd driver.

    .PARAMETER Session
        The name of the session that receives the volume. When omitted, the default
        session is used.

    .EXAMPLE
        New-WslcVolume -Name data

    .EXAMPLE
        New-WslcVolume -Name data -Driver vhd -SizeBytes 1073741824

    .EXAMPLE
        New-WslcVolume -Name data -Driver vhd -SizeBytes 1073741824 -Type Fixed -Session build

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object])]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,
        [Parameter()]
        [ValidateSet('guest', 'vhd')]
        [string]$Driver = 'guest',
        [Parameter()]
        [uint64]$SizeBytes,
        [Parameter()]
        [ValidateSet('Dynamic', 'Fixed')]
        [string]$Type = 'Dynamic',
        [Parameter()]
        [string]$Session
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    Assert-WslcVolumeName -Name $Name
    $sizeBytesSpecified = $PSBoundParameters.ContainsKey('SizeBytes')
    $typeSpecified = $PSBoundParameters.ContainsKey('Type')
    if ($Driver -eq 'vhd') {
        if (-not $sizeBytesSpecified) {
            throw [System.ArgumentNullException]::new('SizeBytes', $script:LocalizedData.VolumeSizeBytesRequired)
        }
        if ($SizeBytes -eq 0) {
            throw [System.ArgumentOutOfRangeException]::new('SizeBytes', ($script:LocalizedData.VolumeSizeBytesInvalid -f $SizeBytes))
        }
    }
    else {
        if ($sizeBytesSpecified) {
            throw [System.ArgumentException]::new(($script:LocalizedData.VolumeSizeBytesNotAllowed -f $Driver), 'SizeBytes')
        }
        if ($typeSpecified) {
            throw [System.ArgumentException]::new($script:LocalizedData.VolumeTypeNotAllowed, 'Type')
        }
    }

    if (-not $PSCmdlet.ShouldProcess($Name, ('Create {0} volume' -f $Driver))) {
        return
    }
    if ($Driver -eq 'vhd') {
        New-WslcSdkVhdVolume -Session $targetSession -Name $Name -SizeBytes $SizeBytes -Type $Type
    }
    else {
        New-WslcCliVolume -Session $targetSession -Name $Name
    }

    $created = @(Get-WslcCliVolumeInspect -Session $targetSession -Name @($Name))
    if ($created.Count -gt 0) {
        return $created[0]
    }
}
