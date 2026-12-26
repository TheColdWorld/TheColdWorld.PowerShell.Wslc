function Merge-WslContainerEnvironment {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter()]
        [hashtable]$Environment,
        [Parameter()]
        [hashtable]$ProxyEnvironment
    )

    $merged = @{}
    if ($null -ne $ProxyEnvironment) {
        foreach ($key in $ProxyEnvironment.Keys) {
            $merged[[string]$key] = [string]$ProxyEnvironment[$key]
        }
    }
    if ($null -ne $Environment) {
        foreach ($key in $Environment.Keys) {
            $merged[[string]$key] = [string]$Environment[$key]
        }
    }
    return $merged
}

function Get-WslContainerImageReference {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Image
    )

    $defaultRepository = Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri $Session.DefaultRepositoryUri
    $normalized = ConvertTo-WslcImageReference -Image $Image -DefaultRepositoryUri $defaultRepository
    $images = Get-WslcSdkImages -Session $Session
    $matchedImage = Find-WslcImageInfo -Images $images -Name $Image.Trim()
    if ($null -eq $matchedImage -and $normalized -ne $Image.Trim()) {
        $matchedImage = Find-WslcImageInfo -Images $images -Name $normalized
    }
    if ($null -ne $matchedImage) {
        return [pscustomobject]@{
            ImageReference = [string]$matchedImage.Name
            Exists         = $true
        }
    }
    return [pscustomobject]@{
        ImageReference = $normalized
        Exists         = $false
    }
}

function ConvertTo-WslContainerPortMapping {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Value
    )

    $text = $Value.Trim()
    if ($text.Length -eq 0) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
    }

    $protocolName = 'TCP'
    $protocolSeparator = $text.LastIndexOf('/')
    if ($protocolSeparator -ge 0) {
        $protocolName = $text.Substring($protocolSeparator + 1).ToUpperInvariant()
        $text = $text.Substring(0, $protocolSeparator)
    }
    if ($protocolName -notin @('TCP', 'UDP')) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
    }

    $hostAddress = $null
    if ($text.StartsWith('[')) {
        $closingBracket = $text.IndexOf(']')
        if ($closingBracket -lt 0) {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
        }
        $hostAddress = $text.Substring(1, $closingBracket - 1)
        $remainder = $text.Substring($closingBracket + 1)
        if (-not $remainder.StartsWith(':')) {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
        }
        $parts = $remainder.Substring(1).Split(':')
        if ($parts.Count -ne 2) {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
        }
        $windowsPortText = $parts[0]
        $containerPortText = $parts[1]
    }
    else {
        $parts = $text.Split(':')
        if ($parts.Count -eq 2) {
            $windowsPortText = $parts[0]
            $containerPortText = $parts[1]
        }
        elseif ($parts.Count -eq 3) {
            $hostAddress = $parts[0]
            $windowsPortText = $parts[1]
            $containerPortText = $parts[2]
        }
        else {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($hostAddress)) {
        $ipAddress = $null
        if (-not [System.Net.IPAddress]::TryParse($hostAddress, [ref]$ipAddress)) {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
        }
    }

    $windowsPort = 0
    $containerPort = 0
    if (-not [int]::TryParse($windowsPortText, [ref]$windowsPort) -or
        -not [int]::TryParse($containerPortText, [ref]$containerPort) -or
        $windowsPort -lt 1 -or $windowsPort -gt 65535 -or
        $containerPort -lt 1 -or $containerPort -gt 65535) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerPortMappingInvalid -f $Value))
    }

    $protocol = [System.Enum]::Parse([type]'Microsoft.WSL.Containers.PortProtocol', $protocolName, $true)
    $mapping = [Microsoft.WSL.Containers.ContainerPortMapping]::new(
        [uint16]$windowsPort,
        [uint16]$containerPort,
        $protocol
    )
    if (-not [string]::IsNullOrWhiteSpace($hostAddress)) {
        $mapping.WindowsAddress = [Windows.Networking.HostName]::new($hostAddress)
    }
    return $mapping
}

function ConvertTo-WslContainerVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Value
    )

    $text = $Value.Trim()
    $readOnly = $false
    if ($text -match ':(ro|rw)$') {
        $readOnly = $Matches[1] -eq 'ro'
        $text = $text.Substring(0, $text.Length - 3)
    }
    $match = [regex]::Match($text, '^(?<host>.+):(?<container>/.*)$')
    if (-not $match.Success) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerVolumeInvalid -f $Value))
    }
    $hostPath = $match.Groups['host'].Value
    $containerPath = $match.Groups['container'].Value
    if ($hostPath.StartsWith('"') -and $hostPath.EndsWith('"') -and $hostPath.Length -ge 2) {
        $hostPath = $hostPath.Substring(1, $hostPath.Length - 2)
    }
    try {
        $hostPath = [System.IO.Path]::GetFullPath($hostPath)
    }
    catch {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerVolumeInvalid -f $Value), $_.Exception)
    }
    return [Microsoft.WSL.Containers.ContainerVolume]::new($hostPath, $containerPath, $readOnly)
}

function ConvertTo-WslContainerNamedVolume {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Value
    )

    $text = $Value.Trim()
    $readOnly = $false
    if ($text -match ':(ro|rw)$') {
        $readOnly = $Matches[1] -eq 'ro'
        $text = $text.Substring(0, $text.Length - 3)
    }
    $match = [regex]::Match($text, '^(?<name>[A-Za-z0-9][A-Za-z0-9_.-]*):(?<container>/.*)$')
    if (-not $match.Success) {
        throw [System.ArgumentException]::new(($script:LocalizedData.ContainerNamedVolumeInvalid -f $Value))
    }
    return [Microsoft.WSL.Containers.ContainerNamedVolume]::new(
        $match.Groups['name'].Value,
        $match.Groups['container'].Value,
        $readOnly
    )
}

function New-WslcSdkProcessSettings {
    [CmdletBinding()]
    [OutputType('Microsoft.WSL.Containers.ProcessSettings')]
    param(
        [Parameter(Mandatory)]
        [string[]]$Command,
        [Parameter()]
        [hashtable]$Environment,
        [Parameter()]
        [string]$WorkingDirectory
    )

    $settings = [Microsoft.WSL.Containers.ProcessSettings]::new()
    $commandLine = [System.Collections.Generic.List[string]]::new()
    foreach ($commandPart in $Command) {
        $commandLine.Add([string]$commandPart)
    }
    $settings.CommandLine = $commandLine
    if ($null -ne $Environment -and $Environment.Count -gt 0) {
        $environmentValues = [System.Collections.Generic.Dictionary[string, string]]::new(
            [System.StringComparer]::OrdinalIgnoreCase
        )
        foreach ($key in $Environment.Keys) {
            $environmentValues[[string]$key] = [string]$Environment[$key]
        }
        $settings.EnvironmentVariables = $environmentValues
    }
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
        $settings.WorkingDirectory = $WorkingDirectory
    }
    $settings.OutputMode = [Microsoft.WSL.Containers.ProcessOutputMode]::Stream
    return $settings
}

function New-WslcSdkContainerSettings {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ImageReference,
        [Parameter(Mandatory)]
        [string]$Name,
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
        [switch]$Remove
    )

    if (-not [string]::IsNullOrWhiteSpace($NetworkingMode) -and $null -ne $Network -and $Network.Count -gt 0) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkConflict)
    }
    if ($null -ne $NetworkAlias -and $NetworkAlias.Count -gt 0 -and ($null -eq $Network -or $Network.Count -eq 0)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkAliasRequiresNetwork)
    }
    if (-not [string]::IsNullOrWhiteSpace($IpAddress) -and ($null -eq $Network -or $Network.Count -eq 0)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerIpAddressRequiresNetwork)
    }
    if (-not [string]::IsNullOrWhiteSpace($IpAddress)) {
        $parsedAddress = $null
        if (-not [System.Net.IPAddress]::TryParse($IpAddress, [ref]$parsedAddress) -or
            $parsedAddress.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) {
            throw [System.ArgumentException]::new(($script:LocalizedData.ContainerIpAddressInvalid -f $IpAddress))
        }
    }

    $settings = [Microsoft.WSL.Containers.ContainerSettings]::new($ImageReference)
    $settings.Name = $Name
    $settings.EnableAutoRemove = [bool]$Remove
    $settings.EnableGpu = [bool]$Gpu
    $settings.Privileged = [bool]$Privileged
    if (-not [string]::IsNullOrWhiteSpace($HostName)) {
        $settings.HostName = $HostName
    }
    if (-not [string]::IsNullOrWhiteSpace($DomainName)) {
        $settings.DomainName = $DomainName
    }

    if ($null -ne $Network -and $Network.Count -gt 0) {
        $networkList = [System.Collections.Generic.List[Microsoft.WSL.Containers.ContainerNetwork]]::new()
        $aliasList = $null
        if ($null -ne $NetworkAlias -and $NetworkAlias.Count -gt 0) {
            $aliasList = [System.Collections.Generic.List[string]]::new()
            foreach ($alias in $NetworkAlias) {
                if (-not [string]::IsNullOrWhiteSpace($alias)) {
                    $aliasList.Add($alias)
                }
            }
        }
        $first = $true
        foreach ($networkName in $Network) {
            $networkObject = [Microsoft.WSL.Containers.ContainerNetwork]::new($networkName)
            if ($null -ne $aliasList -and $aliasList.Count -gt 0) {
                $networkObject.Aliases = $aliasList
            }
            if ($first -and -not [string]::IsNullOrWhiteSpace($IpAddress)) {
                $networkObject.IPv4Address = [Windows.Networking.HostName]::new($IpAddress)
            }
            $networkList.Add($networkObject)
            $first = $false
        }
        $settings.Networks = $networkList
    }
    else {
        $mode = if ([string]::IsNullOrWhiteSpace($NetworkingMode)) { 'Bridged' } else { $NetworkingMode }
        $settings.NetworkingMode = [System.Enum]::Parse(
            [type]'Microsoft.WSL.Containers.ContainerNetworkingMode',
            $mode,
            $true
        )
    }

    if ($null -ne $Port -and $Port.Count -gt 0) {
        $portList = [System.Collections.Generic.List[Microsoft.WSL.Containers.ContainerPortMapping]]::new()
        foreach ($portValue in $Port) {
            $portList.Add((ConvertTo-WslContainerPortMapping -Value $portValue))
        }
        $settings.PortMappings = $portList
    }

    if ($null -ne $Volume -and $Volume.Count -gt 0) {
        $volumeList = [System.Collections.Generic.List[Microsoft.WSL.Containers.ContainerVolume]]::new()
        foreach ($volumeValue in $Volume) {
            $volumeList.Add((ConvertTo-WslContainerVolume -Value $volumeValue))
        }
        $settings.Volumes = $volumeList
    }

    if ($null -ne $NamedVolume -and $NamedVolume.Count -gt 0) {
        $namedVolumeList = [System.Collections.Generic.List[Microsoft.WSL.Containers.ContainerNamedVolume]]::new()
        foreach ($namedVolumeValue in $NamedVolume) {
            $namedVolumeList.Add((ConvertTo-WslContainerNamedVolume -Value $namedVolumeValue))
        }
        $settings.NamedVolumes = $namedVolumeList
    }

    if ($null -ne $CapabilityAdd -and $CapabilityAdd.Count -gt 0) {
        $capabilityList = [System.Collections.Generic.List[string]]::new()
        foreach ($capability in $CapabilityAdd) {
            $capabilityList.Add($capability)
        }
        $settings.CapabilityAdditions = $capabilityList
    }

    if ($null -ne $CapabilityDrop -and $CapabilityDrop.Count -gt 0) {
        $capabilityList = [System.Collections.Generic.List[string]]::new()
        foreach ($capability in $CapabilityDrop) {
            $capabilityList.Add($capability)
        }
        $settings.CapabilityDrops = $capabilityList
    }

    $commandLine = [System.Collections.Generic.List[string]]::new()
    if (-not [string]::IsNullOrWhiteSpace($Entrypoint)) {
        $commandLine.Add($Entrypoint)
    }
    if ($null -ne $Command) {
        foreach ($commandPart in $Command) {
            $commandLine.Add($commandPart)
        }
    }
    $hasEnvironment = $null -ne $Environment -and $Environment.Count -gt 0
    $hasWorkingDirectory = -not [string]::IsNullOrWhiteSpace($WorkingDirectory)
    if ($commandLine.Count -eq 0 -and ($hasEnvironment -or $hasWorkingDirectory)) {
        throw [System.InvalidOperationException]::new($script:LocalizedData.ContainerCommandRequired)
    }
    if ($commandLine.Count -gt 0 -or $hasEnvironment -or $hasWorkingDirectory) {
        $processSettings = [Microsoft.WSL.Containers.ProcessSettings]::new()
        if ($commandLine.Count -gt 0) {
            $processSettings.CommandLine = $commandLine
        }
        if ($hasEnvironment) {
            $environmentValues = [System.Collections.Generic.Dictionary[string, string]]::new(
                [System.StringComparer]::OrdinalIgnoreCase
            )
            foreach ($key in $Environment.Keys) {
                $environmentValues[[string]$key] = [string]$Environment[$key]
            }
            $processSettings.EnvironmentVariables = $environmentValues
        }
        if ($hasWorkingDirectory) {
            $processSettings.WorkingDirectory = $WorkingDirectory
        }
        $processSettings.OutputMode = [Microsoft.WSL.Containers.ProcessOutputMode]::Discard
        $settings.InitProcess = $processSettings
    }

    return $settings
}

function ConvertTo-WslContainerCliArgumentList {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$SessionName,
        [Parameter(Mandatory)]
        [ValidateSet('create', 'run')]
        [string]$CommandName,
        [Parameter(Mandatory)]
        [string]$ImageReference,
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter()]
        [switch]$Interactive,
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
        [string[]]$ArgumentList
    )

    if ($Privileged) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerPrivilegedCliUnsupported)
    }
    if (-not [string]::IsNullOrWhiteSpace($NetworkingMode) -and $null -ne $Network -and $Network.Count -gt 0) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkConflict)
    }
    if ($null -ne $NetworkAlias -and $NetworkAlias.Count -gt 0 -and ($null -eq $Network -or $Network.Count -eq 0)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerNetworkAliasRequiresNetwork)
    }
    if (-not [string]::IsNullOrWhiteSpace($IpAddress) -and ($null -eq $Network -or $Network.Count -eq 0)) {
        throw [System.ArgumentException]::new($script:LocalizedData.ContainerIpAddressRequiresNetwork)
    }

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($SessionName)
    $arguments.Add($CommandName)
    if ($Interactive) {
        $arguments.Add('--interactive')
        $arguments.Add('--tty')
    }
    $arguments.Add('--name')
    $arguments.Add($Name)
    if ($Remove) { $arguments.Add('--rm') }
    if (-not [string]::IsNullOrWhiteSpace($HostName)) {
        $arguments.Add('--hostname')
        $arguments.Add($HostName)
    }
    if (-not [string]::IsNullOrWhiteSpace($DomainName)) {
        $arguments.Add('--domainname')
        $arguments.Add($DomainName)
    }
    if ($Gpu) {
        $arguments.Add('--gpus')
        $arguments.Add('all')
    }
    if ($null -ne $Network -and $Network.Count -gt 0) {
        foreach ($networkName in $Network) {
            $arguments.Add('--network')
            $arguments.Add($networkName)
        }
        if ($null -ne $NetworkAlias) {
            foreach ($alias in $NetworkAlias) {
                $arguments.Add('--network-alias')
                $arguments.Add($alias)
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($IpAddress)) {
            $arguments.Add('--ip')
            $arguments.Add($IpAddress)
        }
    }
    elseif (-not [string]::IsNullOrWhiteSpace($NetworkingMode)) {
        $arguments.Add('--network')
        $arguments.Add($(if ($NetworkingMode -ieq 'None') { 'none' } else { 'bridge' }))
    }
    if ($null -ne $Port) {
        foreach ($portValue in $Port) {
            $arguments.Add('--publish')
            $arguments.Add($portValue)
        }
    }
    if ($null -ne $Volume) {
        foreach ($volumeValue in $Volume) {
            $arguments.Add('--volume')
            $arguments.Add($volumeValue)
        }
    }
    if ($null -ne $NamedVolume) {
        foreach ($namedVolumeValue in $NamedVolume) {
            $arguments.Add('--volume')
            $arguments.Add($namedVolumeValue)
        }
    }
    if ($null -ne $Environment) {
        foreach ($key in @($Environment.Keys | Sort-Object)) {
            $arguments.Add('--env')
            $arguments.Add(('{0}={1}' -f [string]$key, [string]$Environment[$key]))
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) {
        $arguments.Add('--workdir')
        $arguments.Add($WorkingDirectory)
    }
    if (-not [string]::IsNullOrWhiteSpace($Entrypoint)) {
        $arguments.Add('--entrypoint')
        $arguments.Add($Entrypoint)
    }
    if ($null -ne $CapabilityAdd) {
        foreach ($capability in $CapabilityAdd) {
            $arguments.Add('--cap-add')
            $arguments.Add($capability)
        }
    }
    if ($null -ne $CapabilityDrop) {
        foreach ($capability in $CapabilityDrop) {
            $arguments.Add('--cap-drop')
            $arguments.Add($capability)
        }
    }
    if ($null -ne $ArgumentList) {
        foreach ($argument in $ArgumentList) {
            $arguments.Add([string]$argument)
        }
    }
    $arguments.Add($ImageReference)
    if ($null -ne $Command) {
        foreach ($commandPart in $Command) {
            $arguments.Add($commandPart)
        }
    }
    return $arguments.ToArray()
}

function Open-WslcSdkContainer {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$NameOrId
    )

    try {
        return $Session.SdkSession.OpenContainer(
            $NameOrId,
            'Discard'
        )
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.ContainerOpenFailed -f $NameOrId, $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Get-WslcSdkProcessResult {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [object]$Process
    )

    # The SDK output streams reject InputStreamOptions.Partial, so read directly
    # through IInputStream.ReadAsync with InputStreamOptions.None.
    $readMethod = [Windows.Storage.Streams.IInputStream].GetMethod('ReadAsync')
    $bufferSize = 81920
    $optionsNone = [Windows.Storage.Streams.InputStreamOptions]::None
    $states = @{}
    $operations = @{}
    try {
        $states['StandardOutput'] = @{
            Input  = $Process.GetOutputStream([Microsoft.WSL.Containers.ProcessOutputHandle]::StandardOutput)
            Memory = $null
            Done   = $false
        }
        $states['StandardError'] = @{
            Input  = $Process.GetOutputStream([Microsoft.WSL.Containers.ProcessOutputHandle]::StandardError)
            Memory = $null
            Done   = $false
        }
        foreach ($name in @($states.Keys)) {
            $states[$name].Memory = [System.IO.MemoryStream]::new()
        }
        foreach ($name in @($states.Keys)) {
            $operations[$name] = $readMethod.Invoke(
                $states[$name].Input,
                [object[]]@([Windows.Storage.Streams.Buffer]::new([uint32]$bufferSize), [uint32]$bufferSize, $optionsNone)
            )
        }

        while ($true) {
            $waiting = $false
            foreach ($name in @($states.Keys)) {
                $state = $states[$name]
                if ($state.Done) {
                    continue
                }
                $operation = $operations[$name]
                $status = $operation.Status
                if ($status -eq [Windows.Foundation.AsyncStatus]::Completed) {
                    $buffer = $operation.GetResults()
                    $operation.Close()
                    $operations[$name] = $null
                    $bytes = [System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions]::ToArray($buffer)
                    if ($bytes.Length -eq 0) {
                        $state.Done = $true
                        continue
                    }
                    $state.Memory.Write($bytes, 0, $bytes.Length)
                    $operations[$name] = $readMethod.Invoke(
                        $state.Input,
                        [object[]]@([Windows.Storage.Streams.Buffer]::new([uint32]$bufferSize), [uint32]$bufferSize, $optionsNone)
                    )
                    $waiting = $true
                    continue
                }
                if ($status -eq [Windows.Foundation.AsyncStatus]::Error) {
                    throw [System.InvalidOperationException]::new(
                        ('Reading WSLC process {0} failed: {1}' -f $name, $operation.ErrorCode)
                    )
                }
                if ($status -eq [Windows.Foundation.AsyncStatus]::Canceled) {
                    throw [System.InvalidOperationException]::new(
                        ('Reading WSLC process {0} was canceled.' -f $name)
                    )
                }
                $waiting = $true
            }
            if (-not $waiting) {
                break
            }
            Start-Sleep -Milliseconds 5
        }

        while ($Process.State -ne [Microsoft.WSL.Containers.ProcessState]::Exited) {
            Start-Sleep -Milliseconds 5
        }

        return [pscustomobject]@{
            ExitCode       = [int]$Process.ExitCode
            StandardOutput = [System.Text.Encoding]::UTF8.GetString($states['StandardOutput'].Memory.ToArray())
            StandardError  = [System.Text.Encoding]::UTF8.GetString($states['StandardError'].Memory.ToArray())
        }
    }
    finally {
        foreach ($name in @($operations.Keys)) {
            $operation = $operations[$name]
            if ($null -ne $operation) { $operation.Close() }
        }
        foreach ($name in @($states.Keys)) {
            # The SDK process owns the output stream wrappers; it is disposed by the caller.
            $memory = $states[$name].Memory
            if ($null -ne $memory) { $memory.Dispose() }
        }
    }
}

function New-WslContainerJob {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Arguments,
        [Parameter(Mandatory)]
        [string]$Name
    )

    if ($null -eq (Get-Command -Name 'Start-ThreadJob' -ErrorAction SilentlyContinue)) {
        throw [System.InvalidOperationException]::new($script:LocalizedData.ContainerJobUnavailable)
    }

    $manifestPath = Join-Path -Path $script:ModuleRoot -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    $scriptBlock = {
        param(
            [string]$ManifestPath,
            [hashtable]$ContainerArguments
        )
        Import-Module -Name $ManifestPath -Force -ErrorAction Stop
        & (Get-Module -Name 'TheColdWorld.PowerShell.Wslc') { Unregister-WslcProcessExitHandler }
        $container = New-WslContainer @ContainerArguments
        & (Get-Module -Name 'TheColdWorld.PowerShell.Wslc') {
            param($CreatedContainer)
            ConvertTo-WslContainerRecord -Container $CreatedContainer
        } $container
    }
    return Start-ThreadJob -ScriptBlock $scriptBlock -ArgumentList @($manifestPath, $Arguments) -Name $Name
}
