function Push-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Pushes an image from a WSL container session to a registry.

    .DESCRIPTION
        Pushes an image known to a WSL container session to its registry through the crane
        helper. The image is saved to a temporary archive with wslc save before the push and
        the archive is removed afterward. Proxy settings follow explicit parameters, then
        PowerShell environment variables, then the Windows system proxy, then no proxy; they
        are passed to crane as environment variables. Registry credentials are read from
        Docker's config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to
        log in.

    .PARAMETER Image
        The image reference or image object to push. Image objects received from the
        pipeline are matched by their Name property.

    .PARAMETER Session
        The name of the session that contains the image. When omitted, the default session
        is used.

    .PARAMETER Proxy
        The HTTP or HTTPS proxy address used to push the image. Overrides system proxy
        settings.

    .PARAMETER NoProxy
        Forces the push to bypass proxy settings, including system proxy settings.

    .EXAMPLE
        Push-WslcImage -Image myapp:latest

    .EXAMPLE
        Push-WslcImage -Session build -Image registry.example.com/myapp:1.0 -Proxy http://proxy:8080

    .EXAMPLE
        Get-WslcImage | Push-WslcImage -WhatIf

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. Pushing to a registry requires network access and
        always uses the crane helper defined in dependencies.psd1, which is downloaded to
        the module cache when it is not present. Registry credentials are read from Docker's
        config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to log in.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Image,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy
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
        $imageReference = [string]$matchedImage.Name
        if (-not $PSCmdlet.ShouldProcess($imageReference, 'Push image')) {
            return
        }
        Invoke-WslcCranePush -Session $targetSession -ImageReference $imageReference -Proxy $Proxy -NoProxy:$NoProxy
    }
}
