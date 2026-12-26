function New-WslContainer {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Creates a container in a WSL container session.

    .DESCRIPTION
        Creates a container from an image and starts it by default. The container is tracked
        by the session and can be managed with Get-WslContainer, Start-WslContainer,
        Stop-WslContainer, and Remove-WslContainer.

        By default, the WSLC SDK is used. When raw wslc options are supplied with
        -ArgumentList, or when image options cannot be represented by the SDK, the wslc
        CLI creates the container and the SDK opens the result for management.

        -Privileged is not supported on the CLI creation path. It throws an error with
        the localized message ID ContainerPrivilegedCliUnsupported when combined with
        -ArgumentList or -Interactive, or when the CLI path is selected automatically
        (for example, -Environment or -WorkingDirectory without -Command or -Entrypoint).

        Proxy settings follow explicit parameters, then PowerShell environment variables,
        then the Windows system proxy, then no proxy. When a loopback proxy is used, the
        session HostLoopback value is required to make the proxy reachable from the
        container. Without HostLoopback, the loopback proxy is disabled for the container
        and a warning is written; non-loopback proxies remain usable.

    .PARAMETER Image
        The image reference or image object used to create the container. Image objects
        received from the pipeline are matched by their Name property.

    .PARAMETER Name
        The container name. When omitted, a unique name is generated.

    .PARAMETER Session
        The name of the session that receives the container. When omitted, the default
        session is used.

    .PARAMETER Command
        The command and arguments passed to the container init process. When omitted, the
        image default command is used.

    .PARAMETER Entrypoint
        The container init process executable. When omitted, the image default entrypoint
        is used.

    .PARAMETER Environment
        Environment variables for the container init process, as a hashtable of names and
        values.

    .PARAMETER WorkingDirectory
        The working directory of the container init process.

    .PARAMETER Port
        Port mappings in the form [hostAddress:]hostPort:containerPort[/tcp|udp].

    .PARAMETER Volume
        Host bind mounts in the form hostPath:containerPath[:ro|rw].

    .PARAMETER NamedVolume
        Session named volume mounts in the form volumeName:containerPath[:ro|rw].

    .PARAMETER HostName
        The container host name.

    .PARAMETER DomainName
        The container domain name.

    .PARAMETER NetworkingMode
        The container networking mode: None or Bridged. Do not combine with Network.

    .PARAMETER Network
        One or more session network names. The first network is the primary network. Do not
        combine with NetworkingMode.

    .PARAMETER NetworkAlias
        Network aliases applied to the container. Requires Network.

    .PARAMETER IpAddress
        The IPv4 address assigned to the primary network. Requires Network.

    .PARAMETER CapabilityAdd
        Linux capabilities added to the container.

    .PARAMETER CapabilityDrop
        Linux capabilities removed from the container.

    .PARAMETER Gpu
        Enables GPU access for the container.

    .PARAMETER Privileged
        Enables privileged mode for the container. Not supported on the CLI creation
        path: it throws an error with the localized message ID
        ContainerPrivilegedCliUnsupported when combined with -ArgumentList or
        -Interactive, or when the CLI path is selected automatically (for example,
        -Environment or -WorkingDirectory without -Command or -Entrypoint).

    .PARAMETER Remove
        Automatically removes the container after it stops.

    .PARAMETER Proxy
        The HTTP or HTTPS proxy used for the image pull and for the container. Overrides
        environment and system proxy settings.

    .PARAMETER NoProxy
        Disables proxy detection for the container and its image pull.

    .PARAMETER ArgumentList
        Additional options passed to wslc create or wslc run. This selects the CLI creation
        path.

    .PARAMETER NoStart
        Creates the container without starting it. Can be combined with AsJob.

    .PARAMETER AsJob
        Creates and starts the container in a PowerShell thread job and returns the job. The
        job result is a container descriptor; use Get-WslContainer, or pass the descriptor
        to Start-WslContainer, Stop-WslContainer, or Remove-WslContainer, to obtain and
        manage the container in the calling thread.

    .PARAMETER Interactive
        Runs the container with wslc run -it and inherits the current console. The container
        is registered after the interactive session exits if it still exists.

    .EXAMPLE
        New-WslContainer -Image alpine:3.20

    .EXAMPLE
        New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'

    .EXAMPLE
        New-WslContainer -Image alpine:3.20 -Name demo -Port '8080:80' -Volume 'C:\data:/data'

    .EXAMPLE
        New-WslContainer -Image alpine:3.20 -Name demo -NoStart

    .EXAMPLE
        New-WslContainer -Image alpine:3.20 -Name demo -ArgumentList '--memory', '512m'

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
        container support on the host.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Start', SupportsShouldProcess)]
    [OutputType('WslContainer')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [object]$Image,
        [Parameter()]
        [string]$Name,
        [Parameter()]
        [string]$Session,
        [Parameter()]
        [string[]]$Command,
        [Parameter()]
        [string]$Entrypoint,
        [Parameter()]
        [hashtable]$Environment,
        [Parameter()]
        [string]$WorkingDirectory,
        [Parameter()]
        [string[]]$Port,
        [Parameter()]
        [string[]]$Volume,
        [Parameter()]
        [string[]]$NamedVolume,
        [Parameter()]
        [string]$HostName,
        [Parameter()]
        [string]$DomainName,
        [Parameter()]
        [ValidateSet('None', 'Bridged')]
        [string]$NetworkingMode,
        [Parameter()]
        [string[]]$Network,
        [Parameter()]
        [string[]]$NetworkAlias,
        [Parameter()]
        [string]$IpAddress,
        [Parameter()]
        [string[]]$CapabilityAdd,
        [Parameter()]
        [string[]]$CapabilityDrop,
        [Parameter()]
        [switch]$Gpu,
        [Parameter()]
        [switch]$Privileged,
        [Parameter()]
        [switch]$Remove,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy,
        [Parameter()]
        [string[]]$ArgumentList,
        [Parameter(ParameterSetName = 'NoStart', Mandatory)]
        [Parameter(ParameterSetName = 'AsJob')]
        [switch]$NoStart,
        [Parameter(ParameterSetName = 'AsJob', Mandatory)]
        [switch]$AsJob,
        [Parameter(ParameterSetName = 'Interactive', Mandatory)]
        [switch]$Interactive
    )

    process {
        $imageName = Resolve-WslcImageObjectName -InputObject $Image
        Initialize-WslcRuntime
        $targetSession = Resolve-WslcTargetSession -Session $Session
        Assert-WslcSessionStarted -Session $targetSession
        $containerName = Get-WslContainerName -SessionName $targetSession.Name -Name $Name

        if (-not [string]::IsNullOrWhiteSpace($NetworkingMode) -and $null -ne $Network -and $Network.Count -gt 0) {
            throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkConflict)
        }
        if ($null -ne $NetworkAlias -and $NetworkAlias.Count -gt 0 -and ($null -eq $Network -or $Network.Count -eq 0)) {
            throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkAliasRequiresNetwork)
        }
        if (-not [string]::IsNullOrWhiteSpace($IpAddress) -and ($null -eq $Network -or $Network.Count -eq 0)) {
            throw [System.ArgumentException]::new($script:LocalizedData.ContainerIpAddressRequiresNetwork)
        }
        if ($Privileged -and (($null -ne $ArgumentList -and $ArgumentList.Count -gt 0) -or $Interactive)) {
            throw [System.ArgumentException]::new($script:LocalizedData.ContainerPrivilegedCliUnsupported)
        }

        if (-not $PSCmdlet.ShouldProcess($containerName, ('Create container from image {0}' -f $imageName))) {
            return
        }

        if ($PSCmdlet.ParameterSetName -eq 'AsJob') {
            $excludedParameters = @(
                'AsJob'
                'Interactive'
                'WhatIf'
                'Confirm'
                'Verbose'
                'Debug'
                'ErrorAction'
                'WarningAction'
                'InformationAction'
                'ErrorVariable'
                'WarningVariable'
                'InformationVariable'
                'OutVariable'
                'OutBuffer'
                'PipelineVariable'
                'ProgressAction'
            )
            $jobArguments = @{}
            foreach ($parameterName in $PSBoundParameters.Keys) {
                if ($parameterName -notin $excludedParameters) {
                    $jobArguments[$parameterName] = $PSBoundParameters[$parameterName]
                }
            }
            $jobArguments['Session'] = $targetSession.Name
            $jobArguments['Name'] = $containerName
            $jobArguments['Image'] = $imageName
            return New-WslContainerJob -Arguments $jobArguments -Name ('New-WslContainer_{0}' -f $containerName)
        }

        $imageInfo = Get-WslContainerImageReference -Session $targetSession -Image $imageName
        $registryUri = Get-WslcImageRegistryUri -ImageReference $imageInfo.ImageReference
        $proxyContext = Resolve-WslContainerProxyContext -Session $targetSession -TargetUrl $registryUri.AbsoluteUri -Proxy $Proxy -NoProxy:$NoProxy
        $containerEnvironment = Merge-WslContainerEnvironment -Environment $Environment -ProxyEnvironment $proxyContext.ContainerEnvironment

        if ($PSCmdlet.ParameterSetName -eq 'Interactive') {
            if ($Privileged) {
                throw [System.ArgumentException]::new($script:LocalizedData.ContainerPrivilegedCliUnsupported)
            }
            if (-not $imageInfo.Exists) {
                Invoke-WslcCranePull -Session $targetSession -ImageReference $imageInfo.ImageReference -Proxy $Proxy -NoProxy:$NoProxy
            }

            $cliArguments = ConvertTo-WslContainerCliArgumentList -SessionName $targetSession.Name -CommandName 'run' -ImageReference $imageInfo.ImageReference -Name $containerName -Interactive -Command $Command -Entrypoint $Entrypoint -Environment $containerEnvironment -WorkingDirectory $WorkingDirectory -Port $Port -Volume $Volume -NamedVolume $NamedVolume -HostName $HostName -DomainName $DomainName -NetworkingMode $NetworkingMode -Network $Network -NetworkAlias $NetworkAlias -IpAddress $IpAddress -CapabilityAdd $CapabilityAdd -CapabilityDrop $CapabilityDrop -Gpu:$Gpu -Privileged:$Privileged -Remove:$Remove -ArgumentList $ArgumentList
            $wslcPath = Get-WslcExecutablePath
            $result = Invoke-WslcNativeProcessAttached -FilePath $wslcPath -ArgumentList $cliArguments -Environment $proxyContext.HostEnvironment

            $sdkContainer = $null
            try {
                $sdkContainer = Open-WslcSdkContainer -Session $targetSession -NameOrId $containerName
            }
            catch {
                $sdkContainer = $null
            }

            $container = $null
            if ($null -ne $sdkContainer) {
                $container = [WslContainer]::new(
                    $containerName,
                    [string]$sdkContainer.Id,
                    $targetSession.Name,
                    $sdkContainer,
                    [string]$targetSession.OwnerModuleInstanceId,
                    [string]$sdkContainer.State
                )
                if (-not (Add-WslContainerRegistration -Container $container)) {
                    $container.Dispose()
                    $container = $null
                }
            }

            if ($result.ExitCode -ne 0) {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ContainerInteractiveFailed -f $containerName, $result.ExitCode)
                )
            }
            if ($null -ne $container) {
                return $container
            }
            return
        }

        $hasExplicitCommand = ($null -ne $Command -and $Command.Count -gt 0) -or -not [string]::IsNullOrWhiteSpace($Entrypoint)
        $useCli = $null -ne $ArgumentList -and $ArgumentList.Count -gt 0
        if (-not $hasExplicitCommand -and
            ($containerEnvironment.Count -gt 0 -or -not [string]::IsNullOrWhiteSpace($WorkingDirectory))) {
            $useCli = $true
        }
        if ($useCli -and $Privileged) {
            throw [System.ArgumentException]::new($script:LocalizedData.ContainerPrivilegedCliUnsupported)
        }

        if (-not $imageInfo.Exists) {
            Invoke-WslcCranePull -Session $targetSession -ImageReference $imageInfo.ImageReference -Proxy $Proxy -NoProxy:$NoProxy
        }

        if ($useCli) {
            $cliArguments = ConvertTo-WslContainerCliArgumentList -SessionName $targetSession.Name -CommandName 'create' -ImageReference $imageInfo.ImageReference -Name $containerName -Command $Command -Entrypoint $Entrypoint -Environment $containerEnvironment -WorkingDirectory $WorkingDirectory -Port $Port -Volume $Volume -NamedVolume $NamedVolume -HostName $HostName -DomainName $DomainName -NetworkingMode $NetworkingMode -Network $Network -NetworkAlias $NetworkAlias -IpAddress $IpAddress -CapabilityAdd $CapabilityAdd -CapabilityDrop $CapabilityDrop -Gpu:$Gpu -Privileged:$Privileged -Remove:$Remove -ArgumentList $ArgumentList
            $wslcPath = Get-WslcExecutablePath
            $result = Invoke-WslcNativeProcess -FilePath $wslcPath -ArgumentList $cliArguments -Environment $proxyContext.HostEnvironment
            if ($result.ExitCode -ne 0) {
                $detail = $result.StandardError.Trim()
                if ([string]::IsNullOrWhiteSpace($detail)) {
                    $detail = $result.StandardOutput.Trim()
                }
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ContainerCreateFailed -f $containerName, $targetSession.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
                )
            }
            $sdkContainer = Open-WslcSdkContainer -Session $targetSession -NameOrId $containerName
        }
        else {
            $settings = New-WslcSdkContainerSettings -ImageReference $imageInfo.ImageReference -Name $containerName -Command $Command -Entrypoint $Entrypoint -Environment $containerEnvironment -WorkingDirectory $WorkingDirectory -Port $Port -Volume $Volume -NamedVolume $NamedVolume -HostName $HostName -DomainName $DomainName -NetworkingMode $NetworkingMode -Network $Network -NetworkAlias $NetworkAlias -IpAddress $IpAddress -CapabilityAdd $CapabilityAdd -CapabilityDrop $CapabilityDrop -Gpu:$Gpu -Privileged:$Privileged -Remove:$Remove
            try {
                $sdkContainer = $targetSession.SdkSession.CreateContainer($settings)
            }
            catch {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.ContainerCreateFailed -f $containerName, $targetSession.Name, $_.Exception.Message),
                    $_.Exception
                )
            }
        }

        $container = [WslContainer]::new(
            $containerName,
            [string]$sdkContainer.Id,
            $targetSession.Name,
            $sdkContainer,
            [string]$targetSession.OwnerModuleInstanceId,
            [string]$sdkContainer.State
        )
        if (-not (Add-WslContainerRegistration -Container $container)) {
            $container.Dispose()
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.ContainerNameExists -f $containerName, $targetSession.Name)
            )
        }

        if ($NoStart) {
            return $container
        }

        try {
            $container.Start()
        }
        catch {
            $startError = $_
            try {
                if ($container.State -ne 'Deleted') {
                    $container.Delete()
                }
            }
            catch {
                Write-Verbose ('Failed to remove container {0} after start failure: {1}' -f $containerName, $_.Exception.Message)
            }
            [void](Remove-WslContainerRegistration -Container $container)
            $container.Dispose()
            throw $startError
        }
        return $container
    }
}
