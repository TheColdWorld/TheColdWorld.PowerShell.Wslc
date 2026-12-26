function Clear-WslcVolume {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Removes unused volumes from a WSL container session.

    .DESCRIPTION
        Prunes unused volumes by invoking wslc volume prune. Optional filters restrict
        which volumes are pruned, and All includes volumes that are not in use.

    .PARAMETER All
        Removes all unused volumes, including those with no filter match.

    .PARAMETER Filter
        One or more wslc prune filters, for example label=value.

    .PARAMETER Session
        The name of the session whose volumes are pruned. When omitted, the default
        session is used.

    .PARAMETER PassThru
        Returns the volume objects that were removed by the prune operation.

    .EXAMPLE
        Clear-WslcVolume

    .EXAMPLE
        Clear-WslcVolume -Session build

    .EXAMPLE
        Clear-WslcVolume -Filter 'label=test' -PassThru

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([object[]])]
    param(
        [Parameter()]
        [switch]$All,
        [Parameter()]
        [string[]]$Filter,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $before = @()
    if ($PassThru) {
        $before = @(Get-WslcCliVolumeList -Session $targetSession)
    }

    if ($PSCmdlet.ShouldProcess($targetSession.Name, 'Remove unused volumes')) {
        Invoke-WslcVolumePrune -Session $targetSession -All:$All -Filter $Filter
        if ($PassThru) {
            $after = @(Get-WslcCliVolumeList -Session $targetSession)
            $afterNames = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
            foreach ($volume in $after) {
                [void]$afterNames.Add([string]$volume.Name)
            }
            foreach ($volume in $before) {
                if (-not $afterNames.Contains([string]$volume.Name)) {
                    $volume
                }
            }
        }
    }
}
