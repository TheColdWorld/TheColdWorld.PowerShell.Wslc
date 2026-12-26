function Remove-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Deletes images from a WSL container session.

    .DESCRIPTION
        Deletes one or more images known to a WSL container session through the WSLC SDK.
        Missing images and failed deletions are collected and reported together after the
        remaining images are processed.

    .PARAMETER Image
        The image references or image objects to delete. Image objects received from the
        pipeline are matched by their Name property.

    .PARAMETER Session
        The name of the session that contains the images. When omitted, the default session
        is used.

    .EXAMPLE
        Remove-WslcImage -Image alpine:3.20

    .EXAMPLE
        Remove-WslcImage -Image alpine:3.20, busybox:latest -Session build

    .EXAMPLE
        Get-WslcImage | Remove-WslcImage -WhatIf

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [ValidateNotNullOrWhiteSpace()]
        [string[]]$Image,
        [Parameter()]
        [string]$Session
    )

    process {
        Initialize-WslcRuntime
        $targetSession = Resolve-WslcTargetSession -Session $Session
        Assert-WslcSessionStarted -Session $targetSession
        $images = Get-WslcSdkImages -Session $targetSession
        $failures = [System.Collections.Generic.List[string]]::new()
        foreach ($imageName in $Image) {
            $matchedImage = Find-WslcImageInfo -Images $images -Name $imageName
            if ($null -eq $matchedImage) {
                $failures.Add(($script:LocalizedData.ImageNotFound -f $imageName, $targetSession.Name))
                continue
            }
            $matchedName = [string]$matchedImage.Name
            if (-not $PSCmdlet.ShouldProcess($matchedName, 'Remove image')) {
                continue
            }
            try {
                Invoke-WslcSdkImageDelete -Session $targetSession -ImageReference $matchedName
            }
            catch {
                $failures.Add($_.Exception.Message)
            }
        }

        if ($failures.Count -gt 0) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImageOperationFailed -f ($failures -join '; '))
            )
        }
    }
}
