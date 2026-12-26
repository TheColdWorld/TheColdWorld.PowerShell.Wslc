function Export-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Saves an image to a local archive.

    .DESCRIPTION
        Saves an image known to a WSL container session as a local tar archive and returns
        the archive file object. An existing archive at the destination is replaced only
        after the export succeeds.

    .PARAMETER Image
        The image reference or image object to save. Image objects received from the
        pipeline are matched by their Name property.

    .PARAMETER Path
        The destination archive path.

    .PARAMETER Session
        The name of the session that contains the image. When omitted, the default session is used.

    .EXAMPLE
        Export-WslcImage -Image alpine:3.20 -Path ./alpine.tar

    .EXAMPLE
        Export-WslcImage -Session build -Image alpine:3.20 -Path ./alpine.tar

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. Image export uses the wslc CLI found on PATH.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType([System.IO.FileInfo])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Image,
        [Parameter(Mandatory, Position = 1)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Path,
        [Parameter()]
        [string]$Session
    )

    process {
        Initialize-WslcRuntime
        $targetSession = Resolve-WslcTargetSession -Session $Session
        Assert-WslcSessionStarted -Session $targetSession
        if (-not $PSCmdlet.ShouldProcess($Path, 'Export image {0}' -f $Image)) {
            return
        }
        return Export-WslcImageFile -Session $targetSession -Image $Image -Path $Path
    }
}
