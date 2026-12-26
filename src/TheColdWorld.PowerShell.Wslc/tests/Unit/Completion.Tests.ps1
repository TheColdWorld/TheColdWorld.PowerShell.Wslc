BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Argument completers' {
        BeforeAll {
            function Add-WslcCompletionTestSession {
                param(
                    [Parameter(Mandatory)]
                    [string]$Name,
                    [Parameter()]
                    [string]$DefaultRepositoryUri = ''
                )

                $registry = Get-WslcSessionRegistry
                $session = [pscustomobject]@{
                    Name                 = $Name
                    IsDisposed           = $false
                    IsStarted            = $true
                    DefaultRepositoryUri = $DefaultRepositoryUri
                }
                [void]$registry.TryAdd($Name, $session)
                $script:CompletionTestSessionNames.Add($Name)
                return $session
            }

            function Add-WslcCompletionTestContainer {
                param(
                    [Parameter(Mandatory)]
                    [string]$Name,
                    [Parameter(Mandatory)]
                    [string]$SessionName,
                    [Parameter()]
                    [switch]$Disposed
                )

                $registry = Get-WslContainerRegistry
                $key = 'completion-test-' + [Guid]::NewGuid().ToString('N')
                $record = [pscustomobject]@{
                    Name        = $Name
                    SessionName = $SessionName
                    IsDisposed  = [bool]$Disposed
                }
                [void]$registry.TryAdd($key, $record)
                $script:CompletionTestContainerKeys.Add($key)
                return $record
            }
        }

        BeforeEach {
            $script:CompletionTestSessionNames = [System.Collections.Generic.List[string]]::new()
            $script:CompletionTestContainerKeys = [System.Collections.Generic.List[string]]::new()
            $script:CompletionOriginalDefaultSession = $script:DefaultSession
            $script:CompletionOriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:CompletionOriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = $null
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
        }

        AfterEach {
            $sessionRegistry = Get-WslcSessionRegistry
            foreach ($name in $script:CompletionTestSessionNames) {
                $removed = $null
                [void]$sessionRegistry.TryRemove($name, [ref]$removed)
            }
            $containerRegistry = Get-WslContainerRegistry
            foreach ($key in $script:CompletionTestContainerKeys) {
                $removed = $null
                [void]$containerRegistry.TryRemove($key, [ref]$removed)
            }
            $script:DefaultSession = $script:CompletionOriginalDefaultSession
            $script:DefaultRepositoryUri = $script:CompletionOriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:CompletionOriginalEnvironmentRepository
        }

        Context 'Session candidates' {
            It 'returns registered live sessions filtered by prefix' {
                [void](Add-WslcCompletionTestSession -Name 'completion-alpha-one')
                [void](Add-WslcCompletionTestSession -Name 'completion-alpha-two')
                [void](Add-WslcCompletionTestSession -Name 'completion-beta')

                $candidates = @(Get-WslcCompletionCandidates -Kind Session -WordToComplete 'completion-alpha')

                $candidates | Should -Contain 'completion-alpha-one'
                $candidates | Should -Contain 'completion-alpha-two'
                $candidates | Should -Not -Contain 'completion-beta'
            }
        }

        Context 'Container candidates' {
            It 'filters by the bound session and skips disposed entries' {
                [void](Add-WslcCompletionTestContainer -Name 'completion-web' -SessionName 'session-a')
                [void](Add-WslcCompletionTestContainer -Name 'completion-api' -SessionName 'session-a')
                [void](Add-WslcCompletionTestContainer -Name 'completion-db' -SessionName 'session-b')
                [void](Add-WslcCompletionTestContainer -Name 'completion-old' -SessionName 'session-a' -Disposed)

                $candidates = @(Get-WslcCompletionCandidates -Kind Container -WordToComplete 'completion' -BoundParameters @{ Session = 'session-a' })

                $candidates | Should -Contain 'completion-web'
                $candidates | Should -Contain 'completion-api'
                $candidates | Should -Not -Contain 'completion-db'
                $candidates | Should -Not -Contain 'completion-old'
            }

            It 'uses the default session when no session parameter is bound' {
                $script:DefaultSession = Add-WslcCompletionTestSession -Name 'session-default'
                [void](Add-WslcCompletionTestContainer -Name 'completion-default' -SessionName 'session-default')

                $candidates = @(Get-WslcCompletionCandidates -Kind Container -WordToComplete 'completion')

                $candidates | Should -Contain 'completion-default'
            }
        }

        Context 'Image candidates' {
            It 'returns nothing and does not query the SDK when the SDK is not loaded' {
                $session = Add-WslcCompletionTestSession -Name 'completion-image-session'
                Mock Test-WslcSdkLoaded { return $false }
                Mock Get-WslcSdkImages { return @([pscustomobject]@{ Name = 'alpine:3.20' }) }

                $candidates = @(Get-WslcCompletionCandidates -Kind Image -WordToComplete '' -BoundParameters @{ Session = $session.Name })

                $candidates | Should -BeNullOrEmpty
                Should -Invoke Get-WslcSdkImages -Times 0
            }

            It 'returns image names when the SDK is loaded' {
                $session = Add-WslcCompletionTestSession -Name 'completion-image-session'
                Mock Test-WslcSdkLoaded { return $true }
                Mock Get-WslcSdkImages {
                    return @(
                        [pscustomobject]@{ Name = 'alpine:3.20' }
                        [pscustomobject]@{ Name = 'busybox:latest' }
                    )
                }

                $candidates = @(Get-WslcCompletionCandidates -Kind Image -WordToComplete '' -BoundParameters @{ Session = $session.Name })

                $candidates | Should -Contain 'alpine:3.20'
                $candidates | Should -Contain 'busybox:latest'
                Should -Invoke Get-WslcSdkImages -Times 1 -ParameterFilter { $Session.Name -eq 'completion-image-session' }
            }

            It 'returns nothing when no session resolves' {
                Mock Test-WslcSdkLoaded { return $true }
                Mock Get-WslcSdkImages { return @([pscustomobject]@{ Name = 'alpine:3.20' }) }

                $candidates = @(Get-WslcCompletionCandidates -Kind Image -WordToComplete '')

                $candidates | Should -BeNullOrEmpty
                Should -Invoke Get-WslcSdkImages -Times 0
            }
        }

        Context 'Network candidates' {
            It 'returns nothing and does not query the SDK when the SDK is not loaded' {
                $session = Add-WslcCompletionTestSession -Name 'completion-network-session'
                Mock Initialize-WslcRuntime { throw 'Initialize-WslcRuntime must not be called' }
                Mock Initialize-WslcSdk { throw 'Initialize-WslcSdk must not be called' }
                Mock Test-WslcSdkLoaded { return $false }
                Mock Get-WslcSdkNetworks { return @([pscustomobject]@{ Name = 'completion-net-alpha' }) }

                $candidates = @(Get-WslcCompletionCandidates -Kind Network -WordToComplete '' -BoundParameters @{ Session = $session.Name })

                $candidates | Should -BeNullOrEmpty
                Should -Invoke Get-WslcSdkNetworks -Times 0
                Should -Invoke Initialize-WslcRuntime -Times 0
                Should -Invoke Initialize-WslcSdk -Times 0
            }

            It 'returns network names from the SDK filtered by prefix' {
                $session = Add-WslcCompletionTestSession -Name 'completion-network-session'
                Mock Test-WslcSdkLoaded { return $true }
                Mock Get-WslcSdkNetworks {
                    return @(
                        [pscustomobject]@{ Name = 'completion-net-alpha' }
                        [pscustomobject]@{ Name = 'completion-net-beta' }
                        [pscustomobject]@{ Name = 'completion-other' }
                    )
                }

                $candidates = @(Get-WslcCompletionCandidates -Kind Network -WordToComplete 'completion-net' -BoundParameters @{ Session = $session.Name })

                $candidates | Should -Contain 'completion-net-alpha'
                $candidates | Should -Contain 'completion-net-beta'
                $candidates | Should -Not -Contain 'completion-other'
                Should -Invoke Get-WslcSdkNetworks -Times 1 -ParameterFilter { $Session.Name -eq 'completion-network-session' }
            }
        }

        Context 'Volume candidates' {
            It 'returns volume names for the bound session filtered by prefix' {
                $boundSession = Add-WslcCompletionTestSession -Name 'completion-volume-bound'
                $script:DefaultSession = Add-WslcCompletionTestSession -Name 'completion-volume-default'
                Mock Get-WslcCliVolumeList {
                    if ($Session.Name -eq 'completion-volume-bound') {
                        return @(
                            [pscustomobject]@{ Name = 'completion-data' }
                            [pscustomobject]@{ Name = 'completion-logs' }
                        )
                    }
                    return @([pscustomobject]@{ Name = 'completion-default' })
                }

                $candidates = @(Get-WslcCompletionCandidates -Kind Volume -WordToComplete 'completion-d' -BoundParameters @{ Session = $boundSession.Name })

                $candidates | Should -Contain 'completion-data'
                $candidates | Should -Not -Contain 'completion-logs'
                $candidates | Should -Not -Contain 'completion-default'
                Should -Invoke Get-WslcCliVolumeList -Times 1 -ParameterFilter { $Session.Name -eq 'completion-volume-bound' }
            }

            It 'returns all volume names when no prefix is provided' {
                $session = Add-WslcCompletionTestSession -Name 'completion-volume-session'
                Mock Get-WslcCliVolumeList {
                    return @(
                        [pscustomobject]@{ Name = 'completion-data' }
                        [pscustomobject]@{ Name = 'completion-logs' }
                    )
                }

                $candidates = @(Get-WslcCompletionCandidates -Kind Volume -WordToComplete '' -BoundParameters @{ Session = $session.Name })

                $candidates | Should -Contain 'completion-data'
                $candidates | Should -Contain 'completion-logs'
            }
        }

        Context 'Repository URI candidates' {
            It 'includes configured values and common registries, deduplicated' {
                $script:DefaultRepositoryUri = 'registry.example.com/team'
                $env:WSLC_DEFAULT_REPOSITORY_URI = 'env.example.com'
                [void](Add-WslcCompletionTestSession -Name 'completion-repo-session' -DefaultRepositoryUri 'session.example.com')
                [void](Add-WslcCompletionTestSession -Name 'completion-repo-duplicate' -DefaultRepositoryUri 'docker.io')

                $candidates = @(Get-WslcCompletionCandidates -Kind RepositoryUri -WordToComplete '')

                $candidates | Should -Contain 'registry.example.com/team'
                $candidates | Should -Contain 'env.example.com'
                $candidates | Should -Contain 'session.example.com'
                $candidates | Should -Contain 'docker.io'
                $candidates | Should -Contain 'ghcr.io'
                $candidates | Should -Contain 'mcr.microsoft.com'
                $candidates | Should -Contain 'quay.io'
                $candidates | Should -Contain 'gcr.io'
                @($candidates | Where-Object { $_ -ieq 'docker.io' }).Count | Should -Be 1
            }

            It 'filters candidates by case-insensitive prefix' {
                $script:DefaultRepositoryUri = 'registry.example.com/team'

                $candidates = @(Get-WslcCompletionCandidates -Kind RepositoryUri -WordToComplete 'GH')

                $candidates | Should -Contain 'ghcr.io'
                $candidates | Should -Not -Contain 'docker.io'
                $candidates | Should -Not -Contain 'registry.example.com/team'
            }
        }

        Context 'Runtime and SDK loading' {
            It 'never initializes the runtime or loads the SDK during completion' {
                $session = Add-WslcCompletionTestSession -Name 'completion-no-init' -DefaultRepositoryUri 'session.example.com'
                $script:DefaultSession = $session
                [void](Add-WslcCompletionTestContainer -Name 'completion-no-init-container' -SessionName $session.Name)
                Mock Initialize-WslcRuntime { throw 'Initialize-WslcRuntime must not be called' }
                Mock Initialize-WslcSdk { throw 'Initialize-WslcSdk must not be called' }
                Mock Test-WslcSdkLoaded { return $false }
                Mock Get-WslcSdkImages { return @() }
                Mock Get-WslcSdkNetworks { return @() }
                Mock Get-WslcCliVolumeList { return @() }

                foreach ($kind in @('Session', 'Container', 'Image', 'Network', 'Volume', 'RepositoryUri')) {
                    [void](@(Get-WslcCompletionCandidates -Kind $kind -WordToComplete ''))
                }
                [void](@(Get-WslcCompletionCandidates -Kind Container -WordToComplete '' -BoundParameters @{ Session = $session.Name }))
                [void](@(Get-WslcCompletionCandidates -Kind Image -WordToComplete '' -BoundParameters @{ Session = $session.Name }))
                [void](@(Get-WslcCompletionCandidates -Kind Network -WordToComplete '' -BoundParameters @{ Session = $session.Name }))
                [void](@(Get-WslcCompletionCandidates -Kind Volume -WordToComplete '' -BoundParameters @{ Session = $session.Name }))

                Should -Invoke Initialize-WslcRuntime -Times 0
                Should -Invoke Initialize-WslcSdk -Times 0
            }
        }

        Context 'Registered completers' {
            It 'completes session names for Get-WslcSession -Name' {
                [void](Add-WslcCompletionTestSession -Name 'my-completion-session')
                [void](Add-WslcCompletionTestSession -Name 'other-completion-session')

                $line = 'Get-WslcSession -Name my'
                $result = TabExpansion2 -inputScript $line -cursorColumn $line.Length

                $result.CompletionMatches.CompletionText | Should -Contain 'my-completion-session'
                $result.CompletionMatches.CompletionText | Should -Not -Contain 'other-completion-session'
            }

            It 'registers Network and Volume completion kinds for the new commands' {
                foreach ($commandName in @(
                        'Get-WslcNetwork',
                        'New-WslcNetwork',
                        'Remove-WslcNetwork',
                        'Connect-WslcNetwork',
                        'Disconnect-WslcNetwork',
                        'Clear-WslcNetwork',
                        'Get-WslcVolume',
                        'New-WslcVolume',
                        'Remove-WslcVolume',
                        'Clear-WslcVolume'
                    )) {
                    Get-WslcCompletionKind -CommandName $commandName -ParameterName 'Session' | Should -Be 'Session'
                }

                Get-WslcCompletionKind -CommandName 'Get-WslcNetwork' -ParameterName 'Name' | Should -Be 'Network'
                Get-WslcCompletionKind -CommandName 'Remove-WslcNetwork' -ParameterName 'Name' | Should -Be 'Network'
                Get-WslcCompletionKind -CommandName 'Connect-WslcNetwork' -ParameterName 'Name' | Should -Be 'Network'
                Get-WslcCompletionKind -CommandName 'Disconnect-WslcNetwork' -ParameterName 'Name' | Should -Be 'Network'
                Get-WslcCompletionKind -CommandName 'New-WslContainer' -ParameterName 'Network' | Should -Be 'Network'
                Get-WslcCompletionKind -CommandName 'Get-WslcVolume' -ParameterName 'Name' | Should -Be 'Volume'
                Get-WslcCompletionKind -CommandName 'Remove-WslcVolume' -ParameterName 'Name' | Should -Be 'Volume'
                Get-WslcCompletionKind -CommandName 'New-WslContainer' -ParameterName 'NamedVolume' | Should -Be 'Volume'
                Get-WslcCompletionKind -CommandName 'Connect-WslcNetwork' -ParameterName 'Container' | Should -Be 'Container'
                Get-WslcCompletionKind -CommandName 'Disconnect-WslcNetwork' -ParameterName 'Container' | Should -Be 'Container'
            }
        }
    }
}
