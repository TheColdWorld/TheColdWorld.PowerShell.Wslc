BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Build-WslcImage' {
        BeforeEach {
            $script:OriginalBuildDefaultSession = $script:DefaultSession
            $script:OriginalBuildDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalBuildEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null

            $script:BuildSdkSession = [pscustomobject]@{ Images = @() }
            $script:BuildSdkSession | Add-Member -MemberType ScriptMethod -Name GetImages -Value {
                return @($this.Images)
            }
            $script:BuildSession = [pscustomobject]@{
                Name                  = 'build-session'
                IsStarted             = $true
                IsDisposed            = $false
                DefaultRepositoryUri  = ''
                OwnerModuleInstanceId = $script:ModuleInstanceId
                Settings              = [pscustomobject]@{ HostLoopback = '' }
                SdkSession            = $script:BuildSdkSession
            }
            $script:DefaultSession = $script:BuildSession
            $script:BuildContextPath = Join-Path -Path $TestDrive -ChildPath 'context'
            [void][System.IO.Directory]::CreateDirectory($script:BuildContextPath)

            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Resolve-WslContainerProxyContext {
                return [pscustomobject]@{
                    ProxySettings        = [pscustomobject]@{ Enabled = $false; Source = 'None'; HttpProxy = $null; HttpsProxy = $null; NoProxy = $null }
                    HostEnvironment      = @{}
                    ContainerEnvironment = @{}
                    HostLoopback         = ''
                    LoopbackProxy        = $null
                }
            }
            Mock Invoke-WslcNativeProcessAttached {
                return [pscustomobject]@{ ExitCode = 0 }
            }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalBuildDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalBuildDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalBuildEnvironmentRepository
        }

        It 'passes proxy settings and build options to wslc build' {
            Mock Resolve-WslContainerProxyContext {
                return [pscustomobject]@{
                    ProxySettings        = [pscustomobject]@{ Enabled = $true; Source = 'Explicit'; HttpProxy = 'http://127.0.0.1:7890'; HttpsProxy = 'http://127.0.0.1:7890'; NoProxy = $null }
                    HostEnvironment      = @{ HTTP_PROXY = 'http://127.0.0.1:7890' }
                    ContainerEnvironment = @{ HTTP_PROXY = 'http://host.wslc.internal:7890' }
                    HostLoopback         = 'host.wslc.internal'
                    LoopbackProxy        = $null
                }
            }

            Build-WslcImage -Context $script:BuildContextPath -Image 'myapp:latest' -BuildArgument @{ VERSION = '1.2.3' } -Label @{ org = 'example' } -Target 'release' -NoCache -Progress 'plain' -Output 'type=local,dest=out'

            Should -Invoke Invoke-WslcNativeProcessAttached -Times 1 -ParameterFilter {
                $ArgumentList -contains '--session' -and
                $ArgumentList -contains 'build-session' -and
                $ArgumentList -contains 'build' -and
                $ArgumentList -contains '--tag' -and
                $ArgumentList -contains 'docker.io/library/myapp:latest' -and
                $ArgumentList -contains 'VERSION=1.2.3' -and
                $ArgumentList -contains 'HTTP_PROXY=http://host.wslc.internal:7890' -and
                $ArgumentList -contains 'org=example' -and
                $ArgumentList -contains '--no-cache' -and
                $ArgumentList -contains '--target' -and
                $ArgumentList -contains 'release' -and
                $ArgumentList -contains '--progress' -and
                $ArgumentList -contains 'plain' -and
                $ArgumentList -contains '--output' -and
                $ArgumentList -contains 'type=local,dest=out' -and
                $ArgumentList -contains $script:BuildContextPath -and
                $Environment['HTTP_PROXY'] -eq 'http://127.0.0.1:7890'
            }
        }

        It 'keeps an explicit build argument over the proxy default' {
            Mock Resolve-WslContainerProxyContext {
                return [pscustomobject]@{
                    ProxySettings        = [pscustomobject]@{ Enabled = $true; Source = 'Explicit'; HttpProxy = 'http://127.0.0.1:7890'; HttpsProxy = 'http://127.0.0.1:7890'; NoProxy = $null }
                    HostEnvironment      = @{}
                    ContainerEnvironment = @{ HTTP_PROXY = 'http://host.wslc.internal:7890' }
                    HostLoopback         = 'host.wslc.internal'
                    LoopbackProxy        = $null
                }
            }

            Build-WslcImage -Context $script:BuildContextPath -Image 'myapp:latest' -BuildArgument @{ HTTP_PROXY = 'http://custom.example.com:8080' }

            Should -Invoke Invoke-WslcNativeProcessAttached -Times 1 -ParameterFilter {
                $ArgumentList -contains 'HTTP_PROXY=http://custom.example.com:8080' -and
                -not ($ArgumentList -contains 'HTTP_PROXY=http://host.wslc.internal:7890')
            }
        }

        It 'fails when wslc build exits with an error' {
            Mock Invoke-WslcNativeProcessAttached {
                return [pscustomobject]@{ ExitCode = 1 }
            }

            { Build-WslcImage -Context $script:BuildContextPath -Image 'myapp:latest' } | Should -Throw
        }

        It 'rejects a missing build context before invoking wslc' {
            $missingPath = Join-Path -Path $TestDrive -ChildPath 'missing-context'

            { Build-WslcImage -Context $missingPath -Image 'myapp:latest' } | Should -Throw

            Should -Invoke Invoke-WslcNativeProcessAttached -Times 0
        }

        It 'returns the built image when PassThru is used' {
            $script:BuildSdkSession.Images = @(
                [pscustomobject]@{ Name = 'docker.io/library/myapp:latest' }
            )

            $image = Build-WslcImage -Context $script:BuildContextPath -Image 'myapp:latest' -PassThru

            $image.Name | Should -Be 'docker.io/library/myapp:latest'
        }

        It 'does not invoke wslc when WhatIf is used' {
            Build-WslcImage -Context $script:BuildContextPath -Image 'myapp:latest' -WhatIf

            Should -Invoke Invoke-WslcNativeProcessAttached -Times 0
        }
    }
}
