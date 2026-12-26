function Set-WslcDefaultRepositoryUri {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Sets the default image repository for the current process.

    .DESCRIPTION
        Sets the repository used to resolve image references that do not include a registry.
        The setting is process-scoped and is not persisted. It takes precedence over the
        WSLC_DEFAULT_REPOSITORY_URI environment variable. A session parameter takes precedence
        over this setting.

    .PARAMETER DefaultRepositoryUri
        The default repository, such as docker.io or registry.example.com/team.

    .PARAMETER PassThru
        Returns the normalized repository value.

    .EXAMPLE
        Set-WslcDefaultRepositoryUri -DefaultRepositoryUri docker.io

    .EXAMPLE
        Set-WslcDefaultRepositoryUri -DefaultRepositoryUri https://registry.example.com/team

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([string])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('RepositoryUri', 'Uri')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$DefaultRepositoryUri,
        [Parameter()]
        [switch]$PassThru
    )

    process {
        $normalized = ConvertTo-WslcRepositoryPrefix -Value $DefaultRepositoryUri
        if ($PSCmdlet.ShouldProcess($normalized, 'Set default WSLC repository')) {
            $script:DefaultRepositoryUri = $normalized
            if ($PassThru) {
                $normalized
            }
        }
    }
}
