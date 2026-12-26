function Import-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Pulls an image from a registry or loads an image from a local archive.

    .DESCRIPTION
        Pulls a repository image into a WSL container session, or loads an image archive
        into the session. Repository references without a registry are resolved with the
        session, module, or environment default repository before pulling. Repository pulls
        always use the crane helper, which receives proxy settings as environment variables
        and reads registry credentials from Docker's config file; loading a local archive
        uses the WSLC SDK.

    .PARAMETER Image
        The repository image reference to pull.

    .PARAMETER Path
        The path of the local image archive to load.

    .PARAMETER ImageName
        The image name to assign when importing an archive. When omitted, the archive metadata
        is loaded as-is.

    .PARAMETER Session
        The name of the session that receives the image. When omitted, the default session is used.

    .PARAMETER SavePath
        The path to which the pulled image is saved as an archive after a successful pull.

    .PARAMETER Proxy
        The HTTP or HTTPS proxy address used to pull the image. Overrides system proxy settings
        and is passed to the crane helper as environment variables.

    .PARAMETER NoProxy
        Forces image pulls to bypass proxy settings, including system proxy settings.

    .PARAMETER PassThru
        Returns the image object after the import completes.

    .EXAMPLE
        Import-WslcImage -Image alpine:3.20

    .EXAMPLE
        Import-WslcImage -Image alpine:3.20 -SavePath ./alpine.tar

    .EXAMPLE
        Import-WslcImage -Path ./alpine.tar -ImageName alpine:3.20

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. Pulling from a registry requires network access and
        always uses the crane helper defined in dependencies.psd1, which is downloaded to
        the module cache when it is not present. Registry credentials are read from Docker's
        config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to log in.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Repository', SupportsShouldProcess)]
    param(
        [Parameter(ParameterSetName = 'Repository', Mandatory, Position = 0)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Image,
        [Parameter(ParameterSetName = 'Archive', Mandatory, Position = 0)]
        [Alias('ArchivePath')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Path,
        [Parameter(ParameterSetName = 'Archive')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$ImageName,
        [Parameter()]
        [string]$Session,
        [Parameter(ParameterSetName = 'Repository')]
        [string]$SavePath,
        [Parameter(ParameterSetName = 'Repository')]
        [string]$Proxy,
        [Parameter(ParameterSetName = 'Repository')]
        [switch]$NoProxy,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    if ($PSCmdlet.ParameterSetName -eq 'Archive') {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
        if (-not [System.IO.File]::Exists($fullPath)) {
            throw [System.IO.FileNotFoundException]::new(($script:LocalizedData.ImageArchiveNotFound -f $fullPath), $fullPath)
        }
        if (-not $PSCmdlet.ShouldProcess($fullPath, 'Import image archive')) {
            return
        }
        try {
            if (-not [string]::IsNullOrWhiteSpace($ImageName)) {
                $targetSession.SdkSession.ImportImage($fullPath, $ImageName)
            }
            else {
                $targetSession.SdkSession.LoadImage($fullPath)
            }
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ImageImportFailed -f $fullPath, $_.Exception.Message),
                $_.Exception
            )
        }

        if ($PassThru) {
            $images = Get-WslcSdkImages -Session $targetSession
            if (-not [string]::IsNullOrWhiteSpace($ImageName)) {
                return Find-WslcImageInfo -Images $images -Name $ImageName
            }
            return $images
        }
        return
    }

    $defaultRepository = Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri $targetSession.DefaultRepositoryUri
    $imageReference = ConvertTo-WslcImageReference -Image $Image -DefaultRepositoryUri $defaultRepository
    if (-not $PSCmdlet.ShouldProcess($imageReference, 'Pull image')) {
        return
    }
    Invoke-WslcCranePull -Session $targetSession -ImageReference $imageReference -Proxy $Proxy -NoProxy:$NoProxy

    if (-not [string]::IsNullOrWhiteSpace($SavePath)) {
        [void](Export-WslcImageFile -Session $targetSession -Image $imageReference -Path $SavePath)
    }

    if ($PassThru) {
        $images = Get-WslcSdkImages -Session $targetSession
        return Find-WslcImageInfo -Images $images -Name $imageReference
    }
}
