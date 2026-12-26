function ConvertFrom-WslcCliJson {
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter()]
        [AllowEmptyString()]
        [string]$Text
    )

    $trimmed = $Text.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) {
        return @()
    }

    $items = [System.Collections.Generic.List[object]]::new()
    $parsedWhole = $false
    if ($trimmed.StartsWith('[') -or $trimmed.StartsWith('{')) {
        try {
            $parsed = ConvertFrom-Json -InputObject $trimmed -ErrorAction Stop
            foreach ($item in @($parsed)) {
                $items.Add($item)
            }
            $parsedWhole = $true
        }
        catch {
            $parsedWhole = $false
        }
    }

    if (-not $parsedWhole) {
        $parsedLine = $false
        foreach ($line in ($trimmed -split '\r?\n')) {
            $lineText = $line.Trim()
            if ($lineText.Length -eq 0) {
                continue
            }
            if (-not ($lineText.StartsWith('{') -or $lineText.StartsWith('['))) {
                continue
            }
            $parsed = ConvertFrom-Json -InputObject $lineText -ErrorAction Stop
            foreach ($item in @($parsed)) {
                $items.Add($item)
            }
            $parsedLine = $true
        }
        if (-not $parsedLine) {
            $parsed = ConvertFrom-Json -InputObject $trimmed -ErrorAction Stop
            foreach ($item in @($parsed)) {
                $items.Add($item)
            }
        }
    }

    $result = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $items) {
        if ($null -eq $item) {
            continue
        }
        $result.Add($item)
    }
    return $result.ToArray()
}

function Get-WslcSdkNetworks {
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory)]
        [object]$Session
    )

    try {
        $networks = $Session.SdkSession.GetNetworks()
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkListFailed -f $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
    if ($null -eq $networks) {
        return @()
    }
    return @($networks)
}

function Find-WslcNetworkInfo {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter()]
        [object[]]$Networks,
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter(Mandatory)]
        [string]$SessionName
    )

    if ([string]::IsNullOrWhiteSpace($Name)) {
        return $null
    }

    $nameMatches = @($Networks | Where-Object { $null -ne $_ -and [string]$_.Name -ieq $Name })
    if ($nameMatches.Count -eq 1) {
        return $nameMatches[0]
    }
    if ($nameMatches.Count -gt 1) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkAmbiguous -f $Name, $SessionName)
        )
    }

    $idMatches = @($Networks | Where-Object { $null -ne $_ -and [string]$_.Id -ieq $Name })
    if ($idMatches.Count -eq 1) {
        return $idMatches[0]
    }
    if ($idMatches.Count -gt 1) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkAmbiguous -f $Name, $SessionName)
        )
    }

    $prefixMatches = @($Networks | Where-Object {
            $null -ne $_ -and
            -not [string]::IsNullOrEmpty([string]$_.Id) -and
            ([string]$_.Id).StartsWith($Name, [System.StringComparison]::OrdinalIgnoreCase)
        })
    if ($prefixMatches.Count -eq 1) {
        return $prefixMatches[0]
    }
    if ($prefixMatches.Count -gt 1) {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkAmbiguous -f $Name, $SessionName)
        )
    }

    return $null
}

function New-WslcSdkNetworkSettings {
    [CmdletBinding()]
    [OutputType('Microsoft.WSL.Containers.NetworkSettings')]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name,
        [Parameter()]
        [string]$Subnet,
        [Parameter()]
        [string]$Gateway,
        [Parameter()]
        [switch]$EnableIPv6,
        [Parameter()]
        [switch]$Internal
    )

    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]*$') {
        throw [System.ArgumentException]::new(($script:LocalizedData.NetworkNameInvalid -f $Name), 'Name')
    }

    $enableIPv6Flag = [bool]$EnableIPv6
    $subnetAddress = $null
    $subnetPrefix = 0
    $gatewayAddress = $null

    if (-not [string]::IsNullOrWhiteSpace($Subnet)) {
        $segments = $Subnet.Trim().Split('/')
        if ($segments.Count -ne 2) {
            throw [System.ArgumentException]::new(($script:LocalizedData.NetworkSubnetInvalid -f $Subnet), 'Subnet')
        }
        $addressText = $segments[0].Trim()
        $prefixText = $segments[1].Trim()
        $address = $null
        $prefix = 0
        if (-not [System.Net.IPAddress]::TryParse($addressText, [ref]$address) -or
            $prefixText -notmatch '^\d+$' -or
            -not [int]::TryParse($prefixText, [ref]$prefix)) {
            throw [System.ArgumentException]::new(($script:LocalizedData.NetworkSubnetInvalid -f $Subnet), 'Subnet')
        }
        $maxPrefix = 128
        if ($address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
            $maxPrefix = 32
        }
        elseif ($address.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetworkV6) {
            throw [System.ArgumentException]::new(($script:LocalizedData.NetworkSubnetInvalid -f $Subnet), 'Subnet')
        }
        if ($prefix -lt 0 -or $prefix -gt $maxPrefix) {
            throw [System.ArgumentException]::new(($script:LocalizedData.NetworkSubnetInvalid -f $Subnet), 'Subnet')
        }
        $subnetAddress = $addressText
        $subnetPrefix = [byte]$prefix
        if ($address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6) {
            $enableIPv6Flag = $true
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($Gateway)) {
        $gatewayText = $Gateway.Trim()
        $parsedGateway = $null
        if (-not [System.Net.IPAddress]::TryParse($gatewayText, [ref]$parsedGateway)) {
            throw [System.ArgumentException]::new(($script:LocalizedData.NetworkGatewayInvalid -f $Gateway), 'Gateway')
        }
        $gatewayAddress = $gatewayText
    }

    $settings = [Microsoft.WSL.Containers.NetworkSettings]::new($Name)
    if ($null -ne $subnetAddress) {
        $settings.Subnet = [Windows.Networking.HostName]::new($subnetAddress)
        $settings.SubnetPrefixLength = $subnetPrefix
    }
    if ($null -ne $gatewayAddress) {
        $settings.Gateway = [Windows.Networking.HostName]::new($gatewayAddress)
    }

    $flags = [Microsoft.WSL.Containers.NetworkFlags]::EnableIPv4
    if ($enableIPv6Flag) {
        $flags = $flags -bor [Microsoft.WSL.Containers.NetworkFlags]::EnableIPv6
    }
    if ($Internal) {
        $flags = $flags -bor [Microsoft.WSL.Containers.NetworkFlags]::Internal
    }
    $settings.Flags = $flags
    return $settings
}

function New-WslcSdkNetwork {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Name,
        [Parameter()]
        [string]$Subnet,
        [Parameter()]
        [string]$Gateway,
        [Parameter()]
        [switch]$EnableIPv6,
        [Parameter()]
        [switch]$Internal
    )

    $settings = New-WslcSdkNetworkSettings -Name $Name -Subnet $Subnet -Gateway $Gateway -EnableIPv6:$EnableIPv6 -Internal:$Internal
    try {
        return $Session.SdkSession.CreateNetwork($settings)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkCreateFailed -f $Name, $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Remove-WslcSdkNetwork {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$Name
    )

    try {
        $Session.SdkSession.DeleteNetwork($Name)
    }
    catch {
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkDeleteFailed -f $Name, $Session.Name, $_.Exception.Message),
            $_.Exception
        )
    }
}

function Get-WslcNetworkInspect {
    [CmdletBinding()]
    [OutputType([object[]])]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string[]]$Name
    )

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($Session.Name)
    $arguments.Add('network')
    $arguments.Add('inspect')
    foreach ($networkName in $Name) {
        $arguments.Add($networkName)
    }
    $arguments.Add('--format')
    $arguments.Add('json')

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList $arguments.ToArray()
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkInspectFailed -f ($Name -join ', '), $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
    return (ConvertFrom-WslcCliJson -Text $result.StandardOutput)
}

function Invoke-WslcNetworkConnect {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$NetworkName,
        [Parameter(Mandatory)]
        [string]$Container,
        [Parameter()]
        [string[]]$NetworkAlias,
        [Parameter()]
        [string]$IpAddress,
        [Parameter()]
        [string[]]$DriverOpt,
        [Parameter()]
        [string[]]$Link,
        [Parameter()]
        [string[]]$LinkLocalIP
    )

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($Session.Name)
    $arguments.Add('network')
    $arguments.Add('connect')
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
    if ($null -ne $DriverOpt) {
        foreach ($option in $DriverOpt) {
            $arguments.Add('--driver-opt')
            $arguments.Add($option)
        }
    }
    if ($null -ne $Link) {
        foreach ($linkValue in $Link) {
            $arguments.Add('--link')
            $arguments.Add($linkValue)
        }
    }
    if ($null -ne $LinkLocalIP) {
        foreach ($address in $LinkLocalIP) {
            $arguments.Add('--link-local-ip')
            $arguments.Add($address)
        }
    }
    $arguments.Add($NetworkName)
    $arguments.Add($Container)

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList $arguments.ToArray()
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkConnectFailed -f $Container, $NetworkName, $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}

function Invoke-WslcNetworkDisconnect {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter(Mandatory)]
        [string]$NetworkName,
        [Parameter(Mandatory)]
        [string]$Container
    )

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList @(
        '--session',
        $Session.Name,
        'network',
        'disconnect',
        $NetworkName,
        $Container
    )
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkDisconnectFailed -f $Container, $NetworkName, $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}

function Invoke-WslcNetworkPrune {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object]$Session,
        [Parameter()]
        [string[]]$Filter
    )

    $arguments = [System.Collections.Generic.List[string]]::new()
    $arguments.Add('--session')
    $arguments.Add($Session.Name)
    $arguments.Add('network')
    $arguments.Add('prune')
    $arguments.Add('--force')
    if ($null -ne $Filter) {
        foreach ($filterValue in $Filter) {
            $arguments.Add('--filter')
            $arguments.Add($filterValue)
        }
    }

    $result = Invoke-WslcNativeProcess -FilePath (Get-WslcExecutablePath) -ArgumentList $arguments.ToArray()
    if ($result.ExitCode -ne 0) {
        $detail = $result.StandardError.Trim()
        if ([string]::IsNullOrWhiteSpace($detail)) {
            $detail = $result.StandardOutput.Trim()
        }
        throw [System.InvalidOperationException]::new(
            ($script:LocalizedData.NetworkPruneFailed -f $Session.Name, ('wslc exited with code {0}: {1}' -f $result.ExitCode, $detail))
        )
    }
}
