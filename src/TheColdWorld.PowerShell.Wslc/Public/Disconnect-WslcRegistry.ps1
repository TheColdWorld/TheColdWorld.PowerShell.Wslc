function Disconnect-WslcRegistry {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Logs out of a container registry.

    .DESCRIPTION
        Logs out of a container registry by invoking crane auth logout. Credentials for the
        registry are removed from Docker's config file (%USERPROFILE%\.docker\config.json),
        the same file used by docker login. Subsequent image pulls and pushes performed
        through crane no longer use the removed credentials. crane auth logout only removes
        local credentials and does not contact the registry, so this command has no proxy
        parameters.

    .PARAMETER Registry
        The registry host name, such as index.docker.io or registry.example.com. docker.io,
        index.docker.io, and registry-1.docker.io are normalized to index.docker.io. When
        omitted, index.docker.io is used.

    .PARAMETER PassThru
        Returns a summary object with the Registry property after a successful logout.

    .EXAMPLE
        Disconnect-WslcRegistry

    .EXAMPLE
        Disconnect-WslcRegistry -Registry registry.example.com

    .EXAMPLE
        Disconnect-WslcRegistry -Registry ghcr.io -WhatIf

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and the
        crane helper defined in dependencies.psd1, which is downloaded to the module cache
        when it is not present. Credentials are removed from Docker's config file
        (%USERPROFILE%\.docker\config.json) by crane auth logout, which is the same file
        used by docker login.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Position = 0)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Registry = 'index.docker.io',
        [Parameter()]
        [switch]$PassThru
    )

    Assert-WslcPlatform

    $registryHost = ConvertTo-WslcRegistryHost -Registry $Registry
    if (-not $PSCmdlet.ShouldProcess($registryHost, 'Log out of registry')) {
        return
    }

    $result = Invoke-WslcCraneLogout -Registry $registryHost
    if ($PassThru) {
        $result
    }
}
