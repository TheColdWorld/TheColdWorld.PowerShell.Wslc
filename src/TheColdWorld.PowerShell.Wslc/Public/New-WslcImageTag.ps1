function New-WslcImageTag {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Adds a tag to an image in a WSL container session.

    .DESCRIPTION
        Creates an additional tag for an existing image through the WSLC SDK. The target
        reference is resolved with the session, module, or environment default repository
        before tagging.

    .PARAMETER Image
        The source image reference or image object to tag. Image objects received from the
        pipeline are matched by their Name property.

    .PARAMETER Tag
        The target image reference, such as repo/app:tag. When no tag is given, latest is
        used.

    .PARAMETER Session
        The name of the session that contains the image. When omitted, the default session
        is used.

    .EXAMPLE
        New-WslcImageTag -Image alpine:3.20 -Tag myapp:latest

    .EXAMPLE
        New-WslcImageTag -Session build -Image alpine:3.20 -Tag registry.example.com/myapp:1.0

    .EXAMPLE
        Get-WslcImage -Session build | New-WslcImageTag -Tag myapp:latest -WhatIf

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Image,
        [Parameter(Mandatory, Position = 1)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Tag,
        [Parameter()]
        [string]$Session
    )

    process {
        Initialize-WslcRuntime
        $targetSession = Resolve-WslcTargetSession -Session $Session
        Assert-WslcSessionStarted -Session $targetSession
        $images = Get-WslcSdkImages -Session $targetSession
        $matchedImage = Find-WslcImageInfo -Images $images -Name $Image
        if ($null -eq $matchedImage) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImageNotFound -f $Image, $targetSession.Name)
            )
        }
        $sourceName = [string]$matchedImage.Name
        $defaultRepository = Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri $targetSession.DefaultRepositoryUri
        $targetReference = ConvertTo-WslcImageReference -Image $Tag -DefaultRepositoryUri $defaultRepository
        $parts = ConvertTo-WslcImageTagParts -Reference $targetReference
        if (-not $PSCmdlet.ShouldProcess($targetReference, ('Tag image {0}' -f $sourceName))) {
            return
        }
        Invoke-WslcSdkImageTag -Session $targetSession -ImageReference $sourceName -Repository $parts.Repository -Tag $parts.Tag
    }
}
