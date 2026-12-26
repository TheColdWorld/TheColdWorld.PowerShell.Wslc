BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    BeforeAll {
        function New-WslcFakeNetworkVolumeSession {
            param(
                [Parameter(Mandatory)]
                [string]$Name
            )

            return [pscustomobject]@{
                Name       = $Name
                IsStarted  = $true
                IsDisposed = $false
                SdkSession = [pscustomobject]@{}
            }
        }
    }

    Describe 'Network commands' {
        BeforeEach {
            $script:OriginalNetworkDefaultSession = $script:DefaultSession
            $script:DefaultSession = New-WslcFakeNetworkVolumeSession -Name 'network-session'
            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Get-WslcSdkNetworks { return @() }
            Mock Get-WslcNetworkInspect { return @() }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalNetworkDefaultSession
        }

        It 'sorts and filters SDK networks by name, ID, and ID prefix' {
            $script:TestNetworks = @(
                [pscustomobject]@{ Name = 'zeta'; Id = 'id-zeta333' }
                [pscustomobject]@{ Name = 'alpha'; Id = 'id-alpha111' }
                [pscustomobject]@{ Name = 'beta'; Id = 'id-beta222' }
            )
            Mock Get-WslcSdkNetworks { return $script:TestNetworks }

            $listed = @(Get-WslcNetwork)

            ($listed.Name -join ',') | Should -Be 'alpha,beta,zeta'
            (Get-WslcNetwork -Name 'BETA').Name | Should -Be 'beta'
            (Get-WslcNetwork -Name 'id-al').Name | Should -Be 'alpha'
            (Get-WslcNetwork -Name 'id-beta222').Name | Should -Be 'beta'
            @(Get-WslcNetwork -Name 'missing') | Should -BeNullOrEmpty
        }

        It 'propagates network ambiguity errors' {
            $script:TestNetworks = @(
                [pscustomobject]@{ Name = 'alpha'; Id = 'deadbeef111' }
                [pscustomobject]@{ Name = 'beta'; Id = 'deadbeef222' }
            )
            Mock Get-WslcSdkNetworks { return $script:TestNetworks }
            $expected = $script:LocalizedData.NetworkAmbiguous -f 'dead', 'network-session'

            { Get-WslcNetwork -Name 'dead' } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'requires Name when Inspect is used' {
            $expected = $script:LocalizedData.NetworkNameRequired

            { Get-WslcNetwork -Inspect } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'returns CLI inspect objects when Inspect and Name are used' {
            $script:InspectedNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo'; Subnet = '10.10.0.0/24' }
            Mock Get-WslcNetworkInspect { return @($script:InspectedNetwork) }

            $result = @(Get-WslcNetwork -Name 'demo' -Inspect)

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'demo'
            Should -Invoke Get-WslcNetworkInspect -Times 1 -ParameterFilter {
                $Name -contains 'demo' -and $Session.Name -eq 'network-session'
            }
        }

        It 'does not create a network when WhatIf is used' {
            Mock New-WslcSdkNetwork { return [pscustomobject]@{ Name = 'demo' } }

            New-WslcNetwork -Name 'demo' -WhatIf

            Should -Invoke New-WslcSdkNetwork -Times 0
        }

        It 'forwards network settings to the SDK and returns the created network' {
            $script:CreatedNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo' }
            Mock New-WslcSdkNetwork { return $script:CreatedNetwork }

            $result = New-WslcNetwork -Name 'demo' -Subnet '10.10.0.0/24' -Gateway '10.10.0.1' -EnableIPv6 -Internal

            $result.Name | Should -Be 'demo'
            $result.Id | Should -Be 'id-demo'
            Should -Invoke New-WslcSdkNetwork -Times 1 -ParameterFilter {
                $Name -eq 'demo' -and
                $Subnet -eq '10.10.0.0/24' -and
                $Gateway -eq '10.10.0.1' -and
                [bool]$EnableIPv6 -and
                [bool]$Internal -and
                $Session.Name -eq 'network-session'
            }
        }

        It 'returns the pre-delete network when Remove PassThru is used' {
            $script:RemovableNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo' }
            Mock Get-WslcSdkNetworks { return @($script:RemovableNetwork) }
            Mock Remove-WslcSdkNetwork {}

            $result = Remove-WslcNetwork -Name 'demo' -PassThru

            $result.Name | Should -Be 'demo'
            Should -Invoke Remove-WslcSdkNetwork -Times 1 -ParameterFilter {
                $Name -eq 'demo' -and $Session.Name -eq 'network-session'
            }
        }

        It 'reports missing networks through the localized operation error' {
            $expected = $script:LocalizedData.NetworkOperationFailed -f (
                $script:LocalizedData.NetworkNotFound -f 'missing', 'network-session'
            )

            { Remove-WslcNetwork -Name 'missing' } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'does not delete a network when WhatIf is used' {
            $script:RemovableNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo' }
            Mock Get-WslcSdkNetworks { return @($script:RemovableNetwork) }
            Mock Remove-WslcSdkNetwork {}

            Remove-WslcNetwork -Name 'demo' -WhatIf

            Should -Invoke Remove-WslcSdkNetwork -Times 0
        }

        It 'forwards connect options to the CLI helper' {
            Mock Invoke-WslcNetworkConnect {}

            Connect-WslcNetwork -Name 'demo' -Container 'app' -NetworkAlias @('web', 'api') -IpAddress '10.10.0.5' -DriverOpt @('opt=1') -Link @('other') -LinkLocalIP @('169.254.1.1')

            Should -Invoke Invoke-WslcNetworkConnect -Times 1 -ParameterFilter {
                $NetworkName -eq 'demo' -and
                $Container -eq 'app' -and
                ($NetworkAlias -join ',') -eq 'web,api' -and
                $IpAddress -eq '10.10.0.5' -and
                ($DriverOpt -join ',') -eq 'opt=1' -and
                ($Link -join ',') -eq 'other' -and
                ($LinkLocalIP -join ',') -eq '169.254.1.1' -and
                $Session.Name -eq 'network-session'
            }
        }

        It 'does not connect a container when WhatIf is used' {
            Mock Invoke-WslcNetworkConnect {}

            Connect-WslcNetwork -Name 'demo' -Container 'app' -WhatIf

            Should -Invoke Invoke-WslcNetworkConnect -Times 0
        }

        It 'returns the network from the SDK lookup when Connect PassThru is used' {
            $script:ConnectedNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo' }
            Mock Invoke-WslcNetworkConnect {}
            Mock Get-WslcSdkNetworks { return @($script:ConnectedNetwork) }

            $result = Connect-WslcNetwork -Name 'demo' -Container 'app' -PassThru

            $result.Name | Should -Be 'demo'
        }

        It 'forwards disconnect options to the CLI helper' {
            Mock Invoke-WslcNetworkDisconnect {}

            Disconnect-WslcNetwork -Name 'demo' -Container 'app'

            Should -Invoke Invoke-WslcNetworkDisconnect -Times 1 -ParameterFilter {
                $NetworkName -eq 'demo' -and
                $Container -eq 'app' -and
                $Session.Name -eq 'network-session'
            }
        }

        It 'does not disconnect a container when WhatIf is used' {
            Mock Invoke-WslcNetworkDisconnect {}

            Disconnect-WslcNetwork -Name 'demo' -Container 'app' -WhatIf

            Should -Invoke Invoke-WslcNetworkDisconnect -Times 0
        }

        It 'returns the network from the SDK lookup when Disconnect PassThru is used' {
            $script:DisconnectedNetwork = [pscustomobject]@{ Name = 'demo'; Id = 'id-demo' }
            Mock Invoke-WslcNetworkDisconnect {}
            Mock Get-WslcSdkNetworks { return @($script:DisconnectedNetwork) }

            $result = Disconnect-WslcNetwork -Name 'demo' -Container 'app' -PassThru

            $result.Name | Should -Be 'demo'
        }

        It 'returns only networks removed by prune when Clear PassThru is used' {
            $script:ClearNetworkRemoved = [pscustomobject]@{ Name = 'old'; Id = 'id-old' }
            $script:ClearNetworkKept = [pscustomobject]@{ Name = 'keep'; Id = 'id-keep' }
            $script:ClearNetworkCalls = 0
            Mock Get-WslcSdkNetworks {
                $script:ClearNetworkCalls++
                if ($script:ClearNetworkCalls -eq 1) {
                    return @($script:ClearNetworkRemoved, $script:ClearNetworkKept)
                }
                return @($script:ClearNetworkKept)
            }
            Mock Invoke-WslcNetworkPrune {}

            $result = @(Clear-WslcNetwork -Filter 'label=test' -PassThru)

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'old'
            Should -Invoke Invoke-WslcNetworkPrune -Times 1 -ParameterFilter {
                ($Filter -join ',') -eq 'label=test' -and $Session.Name -eq 'network-session'
            }
        }

        It 'does not prune networks when WhatIf is used' {
            Mock Invoke-WslcNetworkPrune {}

            Clear-WslcNetwork -WhatIf

            Should -Invoke Invoke-WslcNetworkPrune -Times 0
        }
    }

    Describe 'Network CLI helpers' {
        BeforeEach {
            $script:NetworkHelperSession = New-WslcFakeNetworkVolumeSession -Name 'network-session'
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'builds network inspect arguments and parses JSON' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{
                    ExitCode       = 0
                    StandardOutput = '[{"Name":"demo"}]'
                    StandardError  = ''
                }
            }

            $result = @(Get-WslcNetworkInspect -Session $script:NetworkHelperSession -Name @('demo', 'other'))

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'demo'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|network-session|network|inspect|demo|other|--format|json'
            }
        }

        It 'throws a localized error when network inspect fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.NetworkInspectFailed -f 'demo', 'network-session', 'wslc exited with code 1: boom'

            { Get-WslcNetworkInspect -Session $script:NetworkHelperSession -Name @('demo') } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds network connect arguments with all options' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            Invoke-WslcNetworkConnect -Session $script:NetworkHelperSession -NetworkName 'demo' -Container 'app' -NetworkAlias @('web', 'api') -IpAddress '10.10.0.5' -DriverOpt @('opt=1') -Link @('other') -LinkLocalIP @('169.254.1.1')

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|network-session|network|connect|--network-alias|web|--network-alias|api|--ip|10.10.0.5|--driver-opt|opt=1|--link|other|--link-local-ip|169.254.1.1|demo|app'
            }
        }

        It 'throws a localized error when network connect fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.NetworkConnectFailed -f 'app', 'demo', 'network-session', 'wslc exited with code 1: boom'

            { Invoke-WslcNetworkConnect -Session $script:NetworkHelperSession -NetworkName 'demo' -Container 'app' } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds network disconnect arguments' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            Invoke-WslcNetworkDisconnect -Session $script:NetworkHelperSession -NetworkName 'demo' -Container 'app'

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|network-session|network|disconnect|demo|app'
            }
        }

        It 'throws a localized error when network disconnect fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.NetworkDisconnectFailed -f 'app', 'demo', 'network-session', 'wslc exited with code 1: boom'

            { Invoke-WslcNetworkDisconnect -Session $script:NetworkHelperSession -NetworkName 'demo' -Container 'app' } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds network prune arguments with filters' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            Invoke-WslcNetworkPrune -Session $script:NetworkHelperSession -Filter @('label=test')

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|network-session|network|prune|--force|--filter|label=test'
            }
        }

        It 'throws a localized error when network prune fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.NetworkPruneFailed -f 'network-session', 'wslc exited with code 1: boom'

            { Invoke-WslcNetworkPrune -Session $script:NetworkHelperSession -Filter @('label=test') } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }
    }

    Describe 'ConvertFrom-WslcCliJson' {
        It 'parses a JSON array' {
            $result = @(ConvertFrom-WslcCliJson -Text '[{"Name":"alpha"},{"Name":"beta"}]')

            $result.Count | Should -Be 2
            $result[0].Name | Should -Be 'alpha'
            $result[1].Name | Should -Be 'beta'
        }

        It 'parses a single JSON object' {
            $result = @(ConvertFrom-WslcCliJson -Text '{"Name":"only"}')

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'only'
        }

        It 'parses line-delimited JSON objects' {
            $text = "{`"Name`":`"first`"}`n{`"Name`":`"second`"}"
            $result = @(ConvertFrom-WslcCliJson -Text $text)

            $result.Count | Should -Be 2
            $result[0].Name | Should -Be 'first'
            $result[1].Name | Should -Be 'second'
        }

        It 'throws on malformed JSON' {
            { ConvertFrom-WslcCliJson -Text 'not json' } | Should -Throw
        }
    }

    Describe 'Volume commands' {
        BeforeEach {
            $script:OriginalVolumeDefaultSession = $script:DefaultSession
            $script:DefaultSession = New-WslcFakeNetworkVolumeSession -Name 'volume-session'
            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Get-WslcCliVolumeList { return @() }
            Mock Get-WslcCliVolumeInspect { return @() }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalVolumeDefaultSession
        }

        It 'sorts and filters volumes by name' {
            $script:TestVolumes = @(
                [pscustomobject]@{ Name = 'zeta'; Driver = 'guest' }
                [pscustomobject]@{ Name = 'alpha'; Driver = 'guest' }
                [pscustomobject]@{ Name = 'beta'; Driver = 'vhd' }
            )
            Mock Get-WslcCliVolumeList { return $script:TestVolumes }

            $listed = @(Get-WslcVolume)

            ($listed.Name -join ',') | Should -Be 'alpha,beta,zeta'
            (Get-WslcVolume -Name 'BETA').Name | Should -Be 'beta'
            @(Get-WslcVolume -Name 'missing') | Should -BeNullOrEmpty
        }

        It 'requires Name when Inspect is used' {
            $expected = $script:LocalizedData.VolumeNameRequired

            { Get-WslcVolume -Inspect } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'returns CLI inspect objects when Inspect and Name are used' {
            $script:InspectedVolume = [pscustomobject]@{ Name = 'data'; Driver = 'guest' }
            Mock Get-WslcCliVolumeInspect { return @($script:InspectedVolume) }

            $result = @(Get-WslcVolume -Name 'data' -Inspect)

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'data'
            Should -Invoke Get-WslcCliVolumeInspect -Times 1 -ParameterFilter {
                $Name -contains 'data' -and $Session.Name -eq 'volume-session'
            }
        }

        It 'creates a guest volume through the CLI and returns the inspected volume' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            $script:InspectedVolume = [pscustomobject]@{ Name = 'data'; Driver = 'guest' }
            Mock Get-WslcCliVolumeInspect { return @($script:InspectedVolume) }

            $result = New-WslcVolume -Name 'data'

            $result.Name | Should -Be 'data'
            Should -Invoke New-WslcCliVolume -Times 1 -ParameterFilter {
                $Name -eq 'data' -and $Session.Name -eq 'volume-session'
            }
            Should -Invoke New-WslcSdkVhdVolume -Times 0
            Should -Invoke Get-WslcCliVolumeInspect -Times 1 -ParameterFilter {
                $Name -contains 'data' -and $Session.Name -eq 'volume-session'
            }
        }

        It 'creates a vhd volume through the SDK and returns the inspected volume' {
            Mock New-WslcSdkVhdVolume {}
            Mock New-WslcCliVolume {}
            $script:InspectedVolume = [pscustomobject]@{ Name = 'vhddata'; Driver = 'vhd' }
            Mock Get-WslcCliVolumeInspect { return @($script:InspectedVolume) }

            $result = New-WslcVolume -Name 'vhddata' -Driver 'vhd' -SizeBytes 67108864 -Type 'Fixed'

            $result.Name | Should -Be 'vhddata'
            Should -Invoke New-WslcSdkVhdVolume -Times 1 -ParameterFilter {
                $Name -eq 'vhddata' -and
                $SizeBytes -eq [uint64]67108864 -and
                $Type -eq 'Fixed' -and
                $Session.Name -eq 'volume-session'
            }
            Should -Invoke New-WslcCliVolume -Times 0
        }

        It 'rejects SizeBytes for a guest volume' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            $expected = $script:LocalizedData.VolumeSizeBytesNotAllowed -f 'guest'

            { New-WslcVolume -Name 'data' -SizeBytes 1024 } | Should -Throw -ExpectedMessage ($expected + '*')
            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
        }

        It 'rejects Type for a guest volume' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            $expected = $script:LocalizedData.VolumeTypeNotAllowed

            { New-WslcVolume -Name 'data' -Type 'Fixed' } | Should -Throw -ExpectedMessage ($expected + '*')
            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
        }

        It 'requires SizeBytes for a vhd volume' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            $expected = $script:LocalizedData.VolumeSizeBytesRequired

            { New-WslcVolume -Name 'data' -Driver 'vhd' } | Should -Throw -ExpectedMessage ($expected + '*')
            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
        }

        It 'rejects a zero SizeBytes for a vhd volume' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            $expected = $script:LocalizedData.VolumeSizeBytesInvalid -f 0

            { New-WslcVolume -Name 'data' -Driver 'vhd' -SizeBytes 0 } | Should -Throw -ExpectedMessage ($expected + '*')
            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
        }

        It 'does not create volumes when WhatIf is used' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}

            New-WslcVolume -Name 'guestdata' -WhatIf
            New-WslcVolume -Name 'vhddata' -Driver 'vhd' -SizeBytes 1024 -WhatIf

            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
            Should -Invoke Get-WslcCliVolumeInspect -Times 0
        }

        It 'dispatches volume removal by driver and returns pre-delete objects with PassThru' {
            $script:RemovableVolumes = @(
                [pscustomobject]@{ Name = 'vhdvol'; Driver = 'vhd' }
                [pscustomobject]@{ Name = 'guestvol'; Driver = 'guest' }
            )
            Mock Get-WslcCliVolumeList { return $script:RemovableVolumes }
            Mock Remove-WslcSdkVhdVolume {}
            Mock Remove-WslcCliVolume {}

            $result = @(Remove-WslcVolume -Name @('vhdvol', 'guestvol') -PassThru)

            $result.Count | Should -Be 2
            $result.Name | Should -Contain 'vhdvol'
            $result.Name | Should -Contain 'guestvol'
            Should -Invoke Remove-WslcSdkVhdVolume -Times 1 -ParameterFilter {
                $Name -eq 'vhdvol' -and $Session.Name -eq 'volume-session'
            }
            Should -Invoke Remove-WslcCliVolume -Times 1 -ParameterFilter {
                $Name -eq 'guestvol' -and $Session.Name -eq 'volume-session'
            }
        }

        It 'aggregates missing volumes into the localized operation error' {
            $expected = $script:LocalizedData.VolumeOperationFailed -f (
                $script:LocalizedData.VolumeNotFound -f 'missing', 'volume-session'
            )

            { Remove-WslcVolume -Name 'missing' } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'does not remove volumes when WhatIf is used' {
            $script:RemovableVolumes = @(
                [pscustomobject]@{ Name = 'vhdvol'; Driver = 'vhd' }
                [pscustomobject]@{ Name = 'guestvol'; Driver = 'guest' }
            )
            Mock Get-WslcCliVolumeList { return $script:RemovableVolumes }
            Mock Remove-WslcSdkVhdVolume {}
            Mock Remove-WslcCliVolume {}

            Remove-WslcVolume -Name @('vhdvol', 'guestvol') -WhatIf

            Should -Invoke Remove-WslcSdkVhdVolume -Times 0
            Should -Invoke Remove-WslcCliVolume -Times 0
        }

        It 'forwards All and Filter to prune and returns removed volumes with PassThru' {
            $script:ClearVolumeRemoved = [pscustomobject]@{ Name = 'old'; Driver = 'guest' }
            $script:ClearVolumeKept = [pscustomobject]@{ Name = 'keep'; Driver = 'guest' }
            $script:ClearVolumeCalls = 0
            Mock Get-WslcCliVolumeList {
                $script:ClearVolumeCalls++
                if ($script:ClearVolumeCalls -eq 1) {
                    return @($script:ClearVolumeRemoved, $script:ClearVolumeKept)
                }
                return @($script:ClearVolumeKept)
            }
            Mock Invoke-WslcVolumePrune {}

            $result = @(Clear-WslcVolume -All -Filter 'label=test' -PassThru)

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'old'
            Should -Invoke Invoke-WslcVolumePrune -Times 1 -ParameterFilter {
                [bool]$All -and
                ($Filter -join ',') -eq 'label=test' -and
                $Session.Name -eq 'volume-session'
            }
        }

        It 'does not prune volumes when WhatIf is used' {
            Mock Invoke-WslcVolumePrune {}

            Clear-WslcVolume -All -WhatIf

            Should -Invoke Invoke-WslcVolumePrune -Times 0
        }
    }

    Describe 'Volume CLI helpers' {
        BeforeEach {
            $script:VolumeHelperSession = New-WslcFakeNetworkVolumeSession -Name 'volume-session'
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'builds volume list arguments and parses JSON' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{
                    ExitCode       = 0
                    StandardOutput = '[{"Name":"data"}]'
                    StandardError  = ''
                }
            }

            $result = @(Get-WslcCliVolumeList -Session $script:VolumeHelperSession)

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'data'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|volume-session|volume|list|--format|json'
            }
        }

        It 'throws a localized error when volume listing fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.VolumeListFailed -f 'volume-session', 'wslc exited with code 1: boom'

            { Get-WslcCliVolumeList -Session $script:VolumeHelperSession } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds volume inspect arguments and parses JSON' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{
                    ExitCode       = 0
                    StandardOutput = '[{"Name":"data"}]'
                    StandardError  = ''
                }
            }

            $result = @(Get-WslcCliVolumeInspect -Session $script:VolumeHelperSession -Name @('data', 'logs'))

            $result.Count | Should -Be 1
            $result[0].Name | Should -Be 'data'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|volume-session|volume|inspect|data|logs|--format|json'
            }
        }

        It 'throws a localized error when volume inspect fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.VolumeInspectFailed -f 'data, logs', 'volume-session', 'wslc exited with code 1: boom'

            { Get-WslcCliVolumeInspect -Session $script:VolumeHelperSession -Name @('data', 'logs') } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds volume create arguments' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            New-WslcCliVolume -Session $script:VolumeHelperSession -Name 'data'

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|volume-session|volume|create|data'
            }
        }

        It 'throws a localized error when volume creation fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.VolumeCreateFailed -f 'data', 'volume-session', 'wslc exited with code 1: boom'

            { New-WslcCliVolume -Session $script:VolumeHelperSession -Name 'data' } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds volume remove arguments' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            Remove-WslcCliVolume -Session $script:VolumeHelperSession -Name 'data'

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|volume-session|volume|remove|data'
            }
        }

        It 'throws a localized error when volume removal fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.VolumeDeleteFailed -f 'data', 'volume-session', 'wslc exited with code 1: boom'

            { Remove-WslcCliVolume -Session $script:VolumeHelperSession -Name 'data' } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'builds volume prune arguments with All and filters' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }

            Invoke-WslcVolumePrune -Session $script:VolumeHelperSession -All -Filter @('label=test')

            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'wslc.exe' -and
                ($ArgumentList -join '|') -eq '--session|volume-session|volume|prune|--force|--all|--filter|label=test'
            }
        }

        It 'throws a localized error when volume prune fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'boom' }
            }
            $expected = $script:LocalizedData.VolumePruneFailed -f 'volume-session', 'wslc exited with code 1: boom'

            { Invoke-WslcVolumePrune -Session $script:VolumeHelperSession -All } |
                Should -Throw -ExpectedMessage ($expected + '*')
        }
    }

    Describe 'Network and volume name validation' {
        BeforeEach {
            $script:OriginalValidationDefaultSession = $script:DefaultSession
            $script:DefaultSession = New-WslcFakeNetworkVolumeSession -Name 'validation-session'
            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalValidationDefaultSession
        }

        It 'rejects invalid network names before the SDK creates a network' {
            $expected = $script:LocalizedData.NetworkNameInvalid -f 'bad name'

            { New-WslcNetwork -Name 'bad name' } | Should -Throw -ExpectedMessage ($expected + '*')
        }

        It 'rejects invalid network settings before creating SDK network objects' {
            $expectedName = $script:LocalizedData.NetworkNameInvalid -f 'bad name'
            $expectedSubnet = $script:LocalizedData.NetworkSubnetInvalid -f '10.0.0.0'
            $expectedGateway = $script:LocalizedData.NetworkGatewayInvalid -f 'not-an-ip'

            { New-WslcSdkNetworkSettings -Name 'bad name' } | Should -Throw -ExpectedMessage ($expectedName + '*')
            { New-WslcSdkNetworkSettings -Name 'valid' -Subnet '10.0.0.0' } | Should -Throw -ExpectedMessage ($expectedSubnet + '*')
            { New-WslcSdkNetworkSettings -Name 'valid' -Gateway 'not-an-ip' } | Should -Throw -ExpectedMessage ($expectedGateway + '*')
        }

        It 'rejects invalid volume names before CLI and SDK calls' {
            Mock New-WslcCliVolume {}
            Mock New-WslcSdkVhdVolume {}
            Mock Get-WslcCliVolumeInspect {}
            $expected = $script:LocalizedData.VolumeNameInvalid -f 'bad name'

            { New-WslcVolume -Name 'bad name' } | Should -Throw -ExpectedMessage ($expected + '*')
            Should -Invoke New-WslcCliVolume -Times 0
            Should -Invoke New-WslcSdkVhdVolume -Times 0
            Should -Invoke Get-WslcCliVolumeInspect -Times 0
        }

        It 'validates volume names through Assert-WslcVolumeName' {
            $expected = $script:LocalizedData.VolumeNameInvalid -f ' invalid'

            { Assert-WslcVolumeName -Name ' invalid' } | Should -Throw -ExpectedMessage ($expected + '*')
            { Assert-WslcVolumeName -Name 'valid.name-1' } | Should -Not -Throw
        }
    }
}
