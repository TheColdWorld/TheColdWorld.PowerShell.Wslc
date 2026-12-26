function Build-WslcImage {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Builds a WSL container image from a Dockerfile.

    .DESCRIPTION
        Builds an image in a WSL container session using the wslc CLI. The image tag is
        resolved with the session, module, or environment default repository before the
        build.

        Proxy settings follow explicit parameters, then PowerShell environment variables,
        then the Windows system proxy, then no proxy. Proxy values are passed to the wslc
        process and, when a loopback proxy is used, are rewritten with the session
        HostLoopback for the build steps. Without HostLoopback, loopback proxy build
        arguments are omitted and a warning is written; non-loopback proxies remain usable.

    .PARAMETER Context
        The build context directory.

    .PARAMETER Image
        The image tag produced by the build.

    .PARAMETER Dockerfile
        The Dockerfile path. When omitted, the image default Dockerfile location is used.

    .PARAMETER BuildArgument
        Build-time variables as a hashtable of names and values.

    .PARAMETER Label
        Image labels as a hashtable of names and values.

    .PARAMETER Target
        The build stage to produce.

    .PARAMETER NoCache
        Disables the build cache.

    .PARAMETER Pull
        Always attempts to pull newer base images.

    .PARAMETER Progress
        The build progress output mode: auto, tty, plain, or quiet.

    .PARAMETER Output
        The build output specification passed to wslc build.

    .PARAMETER Proxy
        The HTTP or HTTPS proxy used for the build. Overrides environment and system proxy
        settings.

    .PARAMETER NoProxy
        Disables proxy detection for the build.

    .PARAMETER Session
        The name of the session that performs the build. When omitted, the default session
        is used.

    .PARAMETER PassThru
        Returns the built image object.

    .EXAMPLE
        Build-WslcImage -Context . -Image myapp:latest

    .EXAMPLE
        Build-WslcImage -Context . -Dockerfile ./container/Dockerfile -Image myapp:latest -NoCache

    .EXAMPLE
        Build-WslcImage -Context . -Image myapp:latest -BuildArgument @{ VERSION = '1.2.3' }

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host. The wslc CLI must be available on PATH.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType('Microsoft.WSL.Containers.ImageInfo')]
    param(
        [Parameter(Mandatory, Position = 0)]
        [Alias('Path')]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Context,
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$Image,
        [Parameter()]
        [Alias('File')]
        [string]$Dockerfile,
        [Parameter()]
        [Alias('BuildArg', 'BuildArgs')]
        [hashtable]$BuildArgument,
        [Parameter()]
        [hashtable]$Label,
        [Parameter()]
        [string]$Target,
        [Parameter()]
        [switch]$NoCache,
        [Parameter()]
        [switch]$Pull,
        [Parameter()]
        [ValidateSet('auto', 'tty', 'plain', 'quiet')]
        [string]$Progress,
        [Parameter()]
        [string]$Output,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [switch]$PassThru
    )

    Initialize-WslcRuntime
    $targetSession = Resolve-WslcTargetSession -Session $Session
    Assert-WslcSessionStarted -Session $targetSession

    $contextPath = [System.IO.Path]::GetFullPath($Context)
    if (-not [System.IO.Directory]::Exists($contextPath)) {
        throw [System.IO.DirectoryNotFoundException]::new(
            ($script:LocalizedData.ImageBuildContextNotFound -f $contextPath),
            $contextPath
        )
    }

    $dockerfilePath = $null
    if (-not [string]::IsNullOrWhiteSpace($Dockerfile)) {
        $dockerfilePath = [System.IO.Path]::GetFullPath($Dockerfile)
        if (-not [System.IO.File]::Exists($dockerfilePath)) {
            throw [System.IO.FileNotFoundException]::new(
                ($script:LocalizedData.ImageBuildDockerfileNotFound -f $dockerfilePath),
                $dockerfilePath
            )
        }
    }

    $defaultRepository = Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri $targetSession.DefaultRepositoryUri
    $imageReference = ConvertTo-WslcImageReference -Image $Image -DefaultRepositoryUri $defaultRepository
    if (-not $PSCmdlet.ShouldProcess($imageReference, ('Build image from context {0}' -f $contextPath))) {
        return
    }

    $registryUri = Get-WslcImageRegistryUri -ImageReference $imageReference
    $proxyContext = Resolve-WslContainerProxyContext -Session $targetSession -TargetUrl $registryUri.AbsoluteUri -Proxy $Proxy -NoProxy:$NoProxy

    $buildArguments = @{}
    if ($null -ne $BuildArgument) {
        foreach ($key in $BuildArgument.Keys) {
            $buildArguments[[string]$key] = [string]$BuildArgument[$key]
        }
    }
    foreach ($key in $proxyContext.ContainerEnvironment.Keys) {
        if (-not $buildArguments.ContainsKey([string]$key)) {
            $buildArguments[[string]$key] = [string]$proxyContext.ContainerEnvironment[$key]
        }
    }

    $cliArguments = [System.Collections.Generic.List[string]]::new()
    $cliArguments.Add('--session')
    $cliArguments.Add($targetSession.Name)
    $cliArguments.Add('build')
    $cliArguments.Add('--tag')
    $cliArguments.Add($imageReference)
    if (-not [string]::IsNullOrWhiteSpace($dockerfilePath)) {
        $cliArguments.Add('--file')
        $cliArguments.Add($dockerfilePath)
    }
    foreach ($key in @($buildArguments.Keys | Sort-Object)) {
        $cliArguments.Add('--build-arg')
        $cliArguments.Add(('{0}={1}' -f [string]$key, [string]$buildArguments[$key]))
    }
    if ($null -ne $Label) {
        foreach ($key in @($Label.Keys | Sort-Object)) {
            $cliArguments.Add('--label')
            $cliArguments.Add(('{0}={1}' -f [string]$key, [string]$Label[$key]))
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($Target)) {
        $cliArguments.Add('--target')
        $cliArguments.Add($Target)
    }
    if ($NoCache) {
        $cliArguments.Add('--no-cache')
    }
    if ($Pull) {
        $cliArguments.Add('--pull')
    }
    if (-not [string]::IsNullOrWhiteSpace($Progress)) {
        $cliArguments.Add('--progress')
        $cliArguments.Add($Progress)
    }
    if (-not [string]::IsNullOrWhiteSpace($Output)) {
        $cliArguments.Add('--output')
        $cliArguments.Add($Output)
    }
    $cliArguments.Add($contextPath)

    $wslcPath = Get-WslcExecutablePath
    $result = Invoke-WslcNativeProcessAttached -FilePath $wslcPath -ArgumentList $cliArguments.ToArray() -Environment $proxyContext.HostEnvironment
    if ($result.ExitCode -ne 0) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ImageBuildFailed -f $imageReference, ('wslc exited with code {0}' -f $result.ExitCode))
        )
    }

    if ($PassThru) {
        $images = Get-WslcSdkImages -Session $targetSession
        return Find-WslcImageInfo -Images $images -Name $imageReference
    }
}
