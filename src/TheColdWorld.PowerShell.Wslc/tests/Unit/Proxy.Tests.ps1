BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Loopback proxy handling' {
        It 'detects loopback proxy hosts' {
            Test-WslcLoopbackProxyAddress -Address 'http://localhost:8080' | Should -BeTrue
            Test-WslcLoopbackProxyAddress -Address 'http://127.0.0.1:8080' | Should -BeTrue
            Test-WslcLoopbackProxyAddress -Address 'http://127.5.6.7:8080' | Should -BeTrue
            Test-WslcLoopbackProxyAddress -Address 'http://[::1]:8080' | Should -BeTrue
        }

        It 'does not treat a non-loopback proxy host as loopback' {
            Test-WslcLoopbackProxyAddress -Address 'http://proxy.example.com:8080' | Should -BeFalse
            Test-WslcLoopbackProxyAddress -Address 'http://192.0.2.10:8080' | Should -BeFalse
        }

        It 'rewrites a loopback proxy with the session HostLoopback' {
            ConvertTo-WslContainerProxyAddress -Address 'http://127.0.0.1:7890' -HostLoopback 'host.wslc.internal' |
                Should -Be 'http://host.wslc.internal:7890'
            ConvertTo-WslContainerProxyAddress -Address 'http://[::1]:7890' -HostLoopback 'host.wslc.internal' |
                Should -Be 'http://host.wslc.internal:7890'
        }

        It 'does not rewrite a non-loopback proxy' {
            ConvertTo-WslContainerProxyAddress -Address 'http://proxy.example.com:7890' -HostLoopback 'host.wslc.internal' |
                Should -Be 'http://proxy.example.com:7890'
        }
    }

    Describe 'Get-WslcProxyEnvironment' {
        It 'keeps loopback proxies for host processes' {
            $settings = [pscustomobject]@{
                Enabled    = $true
                HttpProxy  = 'http://127.0.0.1:7890'
                HttpsProxy = 'http://127.0.0.1:7890'
                NoProxy    = '<local>'
            }

            $variables = Get-WslcProxyEnvironment -ProxySettings $settings

            $variables['HTTP_PROXY'] | Should -Be 'http://127.0.0.1:7890'
            $variables['NO_PROXY'] | Should -Be '127.0.0.1,::1'
        }

        It 'rewrites and expands proxy variables for containers' {
            $settings = [pscustomobject]@{
                Enabled    = $true
                HttpProxy  = 'http://127.0.0.1:7890'
                HttpsProxy = 'http://127.0.0.1:7890'
                NoProxy    = '<local>;*.example.com'
            }

            $variables = Get-WslcProxyEnvironment -ProxySettings $settings -ForContainer -HostLoopback 'host.wslc.internal'

            $variables['HTTP_PROXY'] | Should -Be 'http://host.wslc.internal:7890'
            $variables['HTTPS_PROXY'] | Should -Be 'http://host.wslc.internal:7890'
            $variables['NO_PROXY'] | Should -Match 'host\.wslc\.internal'
            $variables['NO_PROXY'] | Should -Match 'localhost'
            $variables['NO_PROXY'] | Should -Match '\*\.example\.com'
        }

        It 'disables a loopback proxy inside a container without HostLoopback' {
            $settings = [pscustomobject]@{
                Enabled    = $true
                HttpProxy  = 'http://127.0.0.1:7890'
                HttpsProxy = 'http://127.0.0.1:7890'
                NoProxy    = $null
            }

            $variables = Get-WslcProxyEnvironment -ProxySettings $settings -ForContainer -HostLoopback ''

            $variables.ContainsKey('HTTP_PROXY') | Should -BeFalse
            $variables.ContainsKey('HTTPS_PROXY') | Should -BeFalse
        }

        It 'keeps a non-loopback proxy inside a container without HostLoopback' {
            $settings = [pscustomobject]@{
                Enabled    = $true
                HttpProxy  = 'http://proxy.example.com:8080'
                HttpsProxy = 'http://proxy.example.com:8080'
                NoProxy    = $null
            }

            $variables = Get-WslcProxyEnvironment -ProxySettings $settings -ForContainer -HostLoopback ''

            $variables['HTTP_PROXY'] | Should -Be 'http://proxy.example.com:8080'
            $variables['HTTPS_PROXY'] | Should -Be 'http://proxy.example.com:8080'
        }
    }

    Describe 'Resolve-WslContainerProxyContext' {
        BeforeEach {
            $script:ProxyContextSession = [pscustomobject]@{
                Name     = 'proxy-session'
                Settings = [pscustomobject]@{ HostLoopback = '' }
            }
        }

        It 'warns when a loopback proxy is used without HostLoopback' {
            Mock Resolve-WslcProxy {
                [pscustomobject]@{
                    Enabled    = $true
                    Source     = 'Explicit'
                    HttpProxy  = 'http://127.0.0.1:7890'
                    HttpsProxy = 'http://127.0.0.1:7890'
                    NoProxy    = $null
                }
            }
            Mock Write-Warning {}

            $context = Resolve-WslContainerProxyContext -Session $script:ProxyContextSession

            $context.LoopbackProxy | Should -Be 'http://127.0.0.1:7890'
            $context.ContainerEnvironment.ContainsKey('HTTP_PROXY') | Should -BeFalse
            Should -Invoke Write-Warning -Times 1
        }

        It 'does not warn for a non-loopback proxy' {
            Mock Resolve-WslcProxy {
                [pscustomobject]@{
                    Enabled    = $true
                    Source     = 'Explicit'
                    HttpProxy  = 'http://proxy.example.com:8080'
                    HttpsProxy = 'http://proxy.example.com:8080'
                    NoProxy    = $null
                }
            }
            Mock Write-Warning {}

            $context = Resolve-WslContainerProxyContext -Session $script:ProxyContextSession

            $context.LoopbackProxy | Should -BeNullOrEmpty
            $context.ContainerEnvironment['HTTP_PROXY'] | Should -Be 'http://proxy.example.com:8080'
            Should -Invoke Write-Warning -Times 0
        }

        It 'uses HostLoopback without a warning when the session provides it' {
            $script:ProxyContextSession.Settings.HostLoopback = 'host.wslc.internal'
            Mock Resolve-WslcProxy {
                [pscustomobject]@{
                    Enabled    = $true
                    Source     = 'Explicit'
                    HttpProxy  = 'http://127.0.0.1:7890'
                    HttpsProxy = 'http://127.0.0.1:7890'
                    NoProxy    = $null
                }
            }
            Mock Write-Warning {}

            $context = Resolve-WslContainerProxyContext -Session $script:ProxyContextSession

            $context.ContainerEnvironment['HTTP_PROXY'] | Should -Be 'http://host.wslc.internal:7890'
            Should -Invoke Write-Warning -Times 0
        }
    }
}
