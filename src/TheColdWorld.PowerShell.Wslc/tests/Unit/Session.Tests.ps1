BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Session commands' {
        BeforeAll {
        function New-WslcFakeSdkSession {
            param(
                [switch]$FailStart
            )
    
            $state = [pscustomobject]@{
                IsStarted    = $false
                TerminateCalls = 0
                DisposeCalls = 0
            }
            $session = [pscustomobject]@{
                State = $state
                FailStart = [bool]$FailStart
            }
            $session | Add-Member -MemberType ScriptMethod -Name Start -Value {
                if ($this.FailStart) {
                    throw 'start failed'
                }
                $this.State.IsStarted = $true
            }
            $session | Add-Member -MemberType ScriptMethod -Name Terminate -Value {
                $this.State.TerminateCalls++
                $this.State.IsStarted = $false
            }
            $session | Add-Member -MemberType ScriptMethod -Name Dispose -Value {
                $this.State.DisposeCalls++
            }
            return $session
        }
        }

        BeforeEach {
            $script:CacheDirectory = [System.IO.DirectoryInfo]::new($TestDrive)
            $script:DefaultSettingsStorageRoot = Join-Path -Path $TestDrive -ChildPath 'settings'
            Mock Initialize-WslcRuntime {}
            Mock Sync-WslSessionContainers {}
            Mock Read-WslcSessionSettings {
                [pscustomobject]@{
                    CpuCount       = 2
                    MemorySizeInMB = 1024
                    MaxStorageSize = [uint64]1GB
                    StoragePath    = $script:DefaultSettingsStorageRoot
                    HostLoopback   = 'host.wslc.internal'
                    IdleTimeout    = [System.TimeSpan]::FromSeconds(30)
                }
            }
            Mock New-WslcSdkSessionSettings {
                [pscustomobject]@{
                    Name           = $Name
                    StoragePath    = $StoragePath
                    CpuCount       = $CpuCount
                    MemorySizeInMB = $MemorySizeInMB
                    Timeout        = $Timeout
                    EnableGpu      = $EnableGpu
                    HostLoopback   = $HostLoopback
                }
            }
            $script:NextSdkSession = New-WslcFakeSdkSession
            Mock New-WslcSdkSession { return $script:NextSdkSession }
        }

        AfterEach {
            Stop-WslcSession -All -ErrorAction SilentlyContinue
            $script:DefaultSession = $null
            if ($null -eq $script:ExitEventSubscriptionId) {
                Register-WslcProcessExitHandler
            }
        }

        It 'creates, starts, and registers a session' {
            $session = New-WslcSession -Name 'build' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'build') -MemorySizeInMB 1024

            $session.Name | Should -Be 'build'
            $session.GetSessionId() | Should -Be 'build'
            $session.IsStarted | Should -BeTrue
            $session.IsDisposed | Should -BeFalse
            (Get-WslcSession).Name | Should -Contain 'build'
            Get-WslcSessionId | Should -Be 'build'
        }

        It 'keeps the first session as the default session' {
            $null = New-WslcSession -Name 'first' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'first')
            $null = New-WslcSession -Name 'second' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'second')

            Get-WslcSessionId | Should -Be 'first'
            Get-WslcSessionId -Session 'second' | Should -Be 'second'
        }

        It 'rejects a duplicate session name' {
            $null = New-WslcSession -Name 'duplicate' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'duplicate')

            {
                New-WslcSession -Name 'duplicate' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'duplicate-2')
            } | Should -Throw
        }

        It 'filters sessions by name' {
            $null = New-WslcSession -Name 'one' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'one')
            $null = New-WslcSession -Name 'two' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'two')

            (Get-WslcSession -Name 'two').Name | Should -Be 'two'
        }

        It 'terminates and disposes the default session when stopped' {
            $session = New-WslcSession -Name 'default' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'default')
            $fake = $session.SdkSession

            Stop-WslcSession

            $session.IsDisposed | Should -BeTrue
            $session.IsStarted | Should -BeFalse
            $fake.State.TerminateCalls | Should -Be 1
            $fake.State.DisposeCalls | Should -Be 1
            @(Get-WslcSession) | Should -BeNullOrEmpty

            $defaultName = Get-WslcDefaultSessionName
            Get-WslcSessionId | Should -Be $defaultName
            @(Get-WslcSession).Count | Should -Be 1
        }

        It 'treats a repeated stop as a no-op' {
            $session = New-WslcSession -Name 'repeat' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'repeat')
            $fake = $session.SdkSession

            Stop-WslcSession -Session 'repeat'
            { Stop-WslcSession -Session 'repeat' } | Should -Not -Throw

            $fake.State.TerminateCalls | Should -Be 1
            $fake.State.DisposeCalls | Should -Be 1
        }

        It 'stops every tracked session with -All' {
            $null = New-WslcSession -Name 'all-one' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'all-one')
            $null = New-WslcSession -Name 'all-two' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'all-two')

            Stop-WslcSession -All

            @(Get-WslcSession) | Should -BeNullOrEmpty

            $defaultName = Get-WslcDefaultSessionName
            Get-WslcSessionId | Should -Be $defaultName
            @(Get-WslcSession).Count | Should -Be 1
        }

        It 'disposes a session when starting it fails' {
            $script:NextSdkSession = New-WslcFakeSdkSession -FailStart

            {
                New-WslcSession -Name 'broken' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'broken')
            } | Should -Throw

            $script:NextSdkSession.State.DisposeCalls | Should -Be 1
            @(Get-WslcSession) | Should -BeNullOrEmpty
        }


        It 'stores a normalized session default repository' {
            $session = New-WslcSession -Name 'repository' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'repository') -DefaultRepositoryUri 'https://registry.example.com/team'

            $session.DefaultRepositoryUri | Should -Be 'registry.example.com/team'
        }

        It 'enumerates existing containers once after creating the session' {
            $null = New-WslcSession -Name 'enumerated' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'enumerated')

            Should -Invoke Sync-WslSessionContainers -Times 1 -ParameterFilter {
                $Session.Name -eq 'enumerated'
            }
        }

        It 'keeps the session HostLoopback value available to callers' {
            $session = New-WslcSession -Name 'host-loopback' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'host-loopback') -HostLoopback 'host.wslc.internal'

            $session.HostLoopback | Should -Be 'host.wslc.internal'
        }

        It 'defaults HostLoopback to disabled when the parameter is omitted' {
            $session = New-WslcSession -Name 'no-host-loopback' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'no-host-loopback')

            $session.HostLoopback | Should -BeNullOrEmpty
        }

        It 'cleans up sessions owned by the module instance' {
            $session = New-WslcSession -Name 'owned' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'owned')
            $fake = $session.SdkSession

            Clear-WslcModuleState

            $session.IsDisposed | Should -BeTrue
            $fake.State.TerminateCalls | Should -Be 1
            @(Get-WslcSession) | Should -BeNullOrEmpty
        }

        It 'auto-creates the default session on the first session-dependent command' {
            $script:DefaultSession = $null
            $defaultName = Get-WslcDefaultSessionName

            $sessionId = Get-WslcSessionId

            $sessionId | Should -Be $defaultName
            @(Get-WslcSession).Name | Should -Contain $defaultName
            $session = Get-WslcSession -Name $defaultName
            $expectedStoragePath = [System.IO.Path]::GetFullPath(
                (Join-Path (Join-Path (Join-Path $script:DefaultSettingsStorageRoot 'wslc') 'sessions') $defaultName)
            )
            $session.StoragePath | Should -Be $expectedStoragePath
            Should -Invoke Read-WslcSessionSettings -Times 1
            Should -Invoke New-WslcSdkSessionSettings -Times 1 -ParameterFilter {
                $HostLoopback -eq 'host.wslc.internal' -and $MaxStorageSize -eq [uint64]1GB
            }
        }

        It 'reuses a live default session instead of creating another' {
            $script:DefaultSession = $null

            $firstSessionId = Get-WslcSessionId
            $secondSessionId = Get-WslcSessionId

            $firstSessionId | Should -Be $secondSessionId
            @(Get-WslcSession).Count | Should -Be 1
            Should -Invoke Read-WslcSessionSettings -Times 1
        }

        It 'does not create a session when Get-WslcSession is called' {
            $script:DefaultSession = $null

            $result = @(Get-WslcSession)

            $result | Should -BeNullOrEmpty
            $script:DefaultSession | Should -BeNullOrEmpty
            Should -Invoke New-WslcSdkSessionSettings -Times 0
            Should -Invoke Read-WslcSessionSettings -Times 0
        }

        It 'does not create a session when Stop-WslcSession is called with no target' {
            $script:DefaultSession = $null

            Stop-WslcSession

            @(Get-WslcSession) | Should -BeNullOrEmpty
            $script:DefaultSession | Should -BeNullOrEmpty
            Should -Invoke New-WslcSdkSessionSettings -Times 0
        }

        It 'requires StoragePath when creating a session' {
            { New-WslcSession -Name 'missing-storage' } | Should -Throw

            @(Get-WslcSession) | Should -BeNullOrEmpty
        }

        It 'does not auto-create a session for an unknown session name' {
            $script:DefaultSession = $null

            { Get-WslcSessionId -Session 'missing' } | Should -Throw

            @(Get-WslcSession) | Should -BeNullOrEmpty
            Should -Invoke New-WslcSdkSessionSettings -Times 0
        }

        It 'does not create a session when WhatIf is used' {
            Mock New-WslcSessionCore {}

            New-WslcSession -Name 'whatif-session' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'whatif-session') -WhatIf

            Should -Invoke New-WslcSessionCore -Times 0
            @(Get-WslcSession -Name 'whatif-session') | Should -BeNullOrEmpty
        }

        It 'does not terminate a session when WhatIf is used' {
            $session = New-WslcSession -Name 'stop-whatif' -StoragePath (Join-Path -Path $TestDrive -ChildPath 'stop-whatif')
            $fake = $session.SdkSession

            Stop-WslcSession -Session 'stop-whatif' -WhatIf

            $fake.State.TerminateCalls | Should -Be 0
            $fake.State.DisposeCalls | Should -Be 0
            (Get-WslcSession -Name 'stop-whatif').Name | Should -Be 'stop-whatif'
        }
    }
}
