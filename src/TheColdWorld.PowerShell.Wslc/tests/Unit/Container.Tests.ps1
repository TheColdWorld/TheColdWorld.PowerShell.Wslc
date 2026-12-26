BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    BeforeAll {
        function New-WslcFakeContainer {
            param(
                [string]$Id = '0123456789abcdef',
                [string]$State = 'Created',
                [switch]$FailStart
            )

            $trace = [pscustomobject]@{
                StartCalls    = 0
                StopCalls     = 0
                DeleteCalls   = 0
                DisposeCalls  = 0
                LastSignal    = $null
                LastTimeout   = $null
                DeleteOptions = [System.Collections.Generic.List[object]]::new()
            }
            $container = [pscustomobject]@{
                Id        = $Id
                State     = $State
                Trace     = $trace
                FailStart = [bool]$FailStart
            }
            $container | Add-Member -MemberType ScriptMethod -Name Start -Value {
                if ($this.FailStart) {
                    throw 'start failed'
                }
                $this.State = 'Running'
                $this.Trace.StartCalls++
            }
            $container | Add-Member -MemberType ScriptMethod -Name Stop -Value {
                $this.Trace.StopCalls++
                $this.Trace.LastSignal = [string]$args[0]
                $this.Trace.LastTimeout = $args[1]
                $this.State = 'Exited'
            }
            $container | Add-Member -MemberType ScriptMethod -Name Delete -Value {
                $this.Trace.DeleteCalls++
                $this.Trace.DeleteOptions.Add($args[0])
                $this.State = 'Deleted'
            }
            $container | Add-Member -MemberType ScriptMethod -Name Dispose -Value {
                $this.Trace.DisposeCalls++
            }
            return $container
        }

        function New-WslcFakeContainerSdkSession {
            param(
                [Parameter(Mandatory)]
                [object]$Container
            )

            $sdkSession = [pscustomobject]@{
                Container = $Container
                Images    = @()
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name GetImages -Value {
                return @($this.Images)
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name CreateContainer -Value {
                return $this.Container
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name OpenContainer -Value {
                return $this.Container
            }
            return $sdkSession
        }

        function New-WslcFakeContainerSession {
            param(
                [Parameter(Mandatory)]
                [object]$Container,
                [string]$HostLoopback = ''
            )

            return [pscustomobject]@{
                Name                  = 'container-session'
                IsStarted             = $true
                IsDisposed            = $false
                DefaultRepositoryUri  = ''
                OwnerModuleInstanceId = $script:ModuleInstanceId
                Settings              = [pscustomobject]@{ HostLoopback = $HostLoopback }
                SdkSession            = New-WslcFakeContainerSdkSession -Container $Container
            }
        }
    }

    Describe 'Container commands' {
        BeforeEach {
            $script:OriginalContainerDefaultSession = $script:DefaultSession
            [void](Get-WslContainerRegistry).Clear()
            $script:TestContainer = New-WslcFakeContainer
            $script:TestSession = New-WslcFakeContainerSession -Container $script:TestContainer
            $script:DefaultSession = $script:TestSession
            Mock Initialize-WslcRuntime {}
            Mock Get-WslContainerImageReference {
                return [pscustomobject]@{
                    ImageReference = 'docker.io/library/alpine:3.20'
                    Exists         = $true
                }
            }
            Mock Resolve-WslContainerProxyContext {
                return [pscustomobject]@{
                    ProxySettings        = [pscustomobject]@{ Enabled = $false; Source = 'None'; HttpProxy = $null; HttpsProxy = $null; NoProxy = $null }
                    HostEnvironment      = @{}
                    ContainerEnvironment = @{}
                    HostLoopback         = ''
                    LoopbackProxy        = $null
                }
            }
            Mock New-WslcSdkContainerSettings {
                return [pscustomobject]@{ Name = $Name; ImageReference = $ImageReference }
            }
        }

        AfterEach {
            [void](Get-WslContainerRegistry).Clear()
            $script:DefaultSession = $script:OriginalContainerDefaultSession
        }

        It 'creates, starts, and registers a container' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'demo'

            $container.Name | Should -Be 'demo'
            $container.Id | Should -Be '0123456789abcdef'
            $container.State | Should -Be 'Running'
            $script:TestContainer.Trace.StartCalls | Should -Be 1
            (Get-WslContainer).Name | Should -Contain 'demo'
        }

        It 'creates a container without starting it when NoStart is used' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'created' -NoStart

            $container.State | Should -Be 'Created'
            $script:TestContainer.Trace.StartCalls | Should -Be 0
        }

        It 'creates a container from an image object received from the pipeline' {
            $container = [pscustomobject]@{ Name = 'alpine:3.20' } | New-WslContainer -Name 'piped-image'

            $container.Name | Should -Be 'piped-image'
            $container.State | Should -Be 'Running'
            $script:TestContainer.Trace.StartCalls | Should -Be 1
            (Get-WslContainer).Name | Should -Contain 'piped-image'
            Should -Invoke Get-WslContainerImageReference -Times 1 -ParameterFilter {
                $Image -eq 'alpine:3.20'
            }
        }

        It 'rejects a duplicate container name' {
            $null = New-WslContainer -Image 'alpine:3.20' -Name 'duplicate'

            { New-WslContainer -Image 'alpine:3.20' -Name 'duplicate' } | Should -Throw
        }

        It 'starts a created container through the pipeline' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'pipeline' -NoStart

            $container | Start-WslContainer

            $container.State | Should -Be 'Running'
            $script:TestContainer.Trace.StartCalls | Should -Be 1
        }

        It 'does not start a container when WhatIf is used' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'start-whatif' -NoStart

            Start-WslContainer -Name 'start-whatif' -WhatIf

            $script:TestContainer.Trace.StartCalls | Should -Be 0
            $container.State | Should -Be 'Created'
        }

        It 'stops a container object received from the pipeline' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'pipeline-stop'

            $container | Stop-WslContainer

            $container.State | Should -Be 'Exited'
            $script:TestContainer.Trace.StopCalls | Should -Be 1
        }

        It 'removes a container object received from the pipeline' {
            $container = New-WslContainer -Image 'alpine:3.20' -Name 'pipeline-remove' -NoStart

            $container | Remove-WslContainer

            $script:TestContainer.Trace.DeleteCalls | Should -Be 1
            @(Get-WslContainer).Count | Should -Be 0
        }

        It 'stops and removes a running container' {
            $null = New-WslContainer -Image 'alpine:3.20' -Name 'removed'

            Stop-WslContainer -Name 'removed' -Remove

            $script:TestContainer.Trace.StopCalls | Should -Be 1
            $script:TestContainer.Trace.DeleteCalls | Should -Be 1
            @(Get-WslContainer).Count | Should -Be 0
        }

        It 'rejects removing a running container without Force' {
            $null = New-WslContainer -Image 'alpine:3.20' -Name 'running'

            { Remove-WslContainer -Name 'running' } | Should -Throw
        }

        It 'injects proxy variables into the SDK container environment' {
            Mock Resolve-WslContainerProxyContext {
                return [pscustomobject]@{
                    ProxySettings        = [pscustomobject]@{ Enabled = $true; Source = 'Explicit'; HttpProxy = 'http://host.wslc.internal:7890'; HttpsProxy = 'http://host.wslc.internal:7890'; NoProxy = $null }
                    HostEnvironment      = @{ HTTP_PROXY = 'http://127.0.0.1:7890' }
                    ContainerEnvironment = @{ HTTP_PROXY = 'http://host.wslc.internal:7890'; HTTPS_PROXY = 'http://host.wslc.internal:7890' }
                    HostLoopback         = 'host.wslc.internal'
                    LoopbackProxy        = $null
                }
            }

            $null = New-WslContainer -Image 'alpine:3.20' -Name 'proxy' -Command '/bin/sh', '-c', 'env'

            Should -Invoke New-WslcSdkContainerSettings -Times 1 -ParameterFilter {
                $Environment['HTTP_PROXY'] -eq 'http://host.wslc.internal:7890' -and
                $Environment['HTTPS_PROXY'] -eq 'http://host.wslc.internal:7890'
            }
        }

        It 'uses the CLI path when raw arguments are supplied' {
            Mock New-WslcSdkContainerSettings {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
            Mock Open-WslcSdkContainer { return $script:TestContainer }

            $container = New-WslContainer -Image 'alpine:3.20' -Name 'raw' -ArgumentList '--memory', '512m'

            $container.Name | Should -Be 'raw'
            Should -Invoke New-WslcSdkContainerSettings -Times 0
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $ArgumentList -contains '--memory' -and
                $ArgumentList -contains '512m' -and
                $ArgumentList -contains 'create'
            }
        }

        It 'uses the CLI path when environment variables are set without a command' {
            Mock New-WslcSdkContainerSettings {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
            Mock Open-WslcSdkContainer { return $script:TestContainer }

            $null = New-WslContainer -Image 'alpine:3.20' -Name 'envonly' -Environment @{ FOO = 'bar' }

            Should -Invoke New-WslcSdkContainerSettings -Times 0
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $ArgumentList -contains '--env' -and $ArgumentList -contains 'FOO=bar'
            }
        }

        It 'registers an interactive container after the CLI exits' {
            $script:InteractiveContainer = $script:TestContainer
            $script:InteractiveContainer.State = 'Exited'
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Invoke-WslcNativeProcessAttached {
                return [pscustomobject]@{ ExitCode = 0 }
            }
            Mock Open-WslcSdkContainer { return $script:InteractiveContainer }

            $container = New-WslContainer -Image 'alpine:3.20' -Name 'interactive' -Interactive

            $container.Name | Should -Be 'interactive'
            Should -Invoke Invoke-WslcNativeProcessAttached -Times 1 -ParameterFilter {
                $ArgumentList -contains '--interactive' -and
                $ArgumentList -contains '--tty' -and
                $ArgumentList -contains 'run'
            }
            (Get-WslContainer).Name | Should -Contain 'interactive'
        }

        It 'returns a job and supports AsJob with NoStart' {
            Mock New-WslContainerJob {
                return [pscustomobject]@{ Name = 'container-job'; State = 'NotStarted' }
            }

            $job = New-WslContainer -Image 'alpine:3.20' -Name 'jobbed' -AsJob -NoStart

            $job.Name | Should -Be 'container-job'
            Should -Invoke New-WslContainerJob -Times 1 -ParameterFilter {
                $Arguments['NoStart'] -eq $true -and
                $Arguments['Session'] -eq 'container-session' -and
                -not $Arguments.ContainsKey('AsJob')
            }
        }

        It 'does not delete containers when a session cleanup releases them' {
            $null = New-WslContainer -Image 'alpine:3.20' -Name 'cleanup'

            Clear-WslSessionContainers -SessionName 'container-session'

            $script:TestContainer.Trace.StopCalls | Should -Be 1
            $script:TestContainer.Trace.DeleteCalls | Should -Be 0
            $script:TestContainer.Trace.DisposeCalls | Should -Be 1
        }

        It 'filters containers by name' {
            $null = New-WslContainer -Image 'alpine:3.20' -Name 'one'

            (Get-WslContainer -Name 'one').Name | Should -Be 'one'
            @(Get-WslContainer -Name 'missing') | Should -BeNullOrEmpty
        }
    }

    Describe 'Session container enumeration' {
        BeforeEach {
            [void](Get-WslContainerRegistry).Clear()
            $script:EnumerationContainer = New-WslcFakeContainer -Id 'abc123' -State 'Exited'
            $script:EnumerationSession = New-WslcFakeContainerSession -Container $script:EnumerationContainer
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
        }

        AfterEach {
            [void](Get-WslContainerRegistry).Clear()
        }

        It 'parses JSON container arrays and registers opened containers' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{
                    ExitCode       = 0
                    StandardOutput = '[{"ID":"abc123","Names":["/existing"],"State":"Exited"}]'
                    StandardError  = ''
                }
            }

            Sync-WslSessionContainers -Session $script:EnumerationSession

            $containers = @(Get-WslLiveContainers -SessionName 'container-session')
            $containers.Count | Should -Be 1
            $containers[0].Name | Should -Be 'existing'
            $containers[0].Id | Should -Be 'abc123'
        }

        It 'parses JSON lines and does not register the same container twice' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{
                    ExitCode       = 0
                    StandardOutput = '{"ID":"abc123","Names":["/existing"],"State":"Exited"}'
                    StandardError  = ''
                }
            }

            Sync-WslSessionContainers -Session $script:EnumerationSession
            Sync-WslSessionContainers -Session $script:EnumerationSession

            @(Get-WslLiveContainers -SessionName 'container-session').Count | Should -Be 1
        }
    }

    Describe 'Container name checks' {
        BeforeEach {
            [void](Get-WslContainerRegistry).Clear()
            $script:NameCheckRecord = [pscustomobject]@{
                Name                  = 'existing'
                Id                    = 'fedcba9876543210'
                SessionName           = 'container-session'
                SdkContainer          = $null
                OwnerModuleInstanceId = $script:ModuleInstanceId
                IsDisposed            = $false
                State                 = 'Exited'
                IsContainerRecord     = $true
            }
            [void](Add-WslContainerRegistration -Container $script:NameCheckRecord)
            Mock Find-WslcSession { throw 'Find-WslcSession must not be called.' }
            Mock Open-WslcSdkContainer { throw 'Open-WslcSdkContainer must not be called.' }
        }

        AfterEach {
            [void](Get-WslContainerRegistry).Clear()
        }

        It 'checks container names without materializing descriptors' {
            Test-WslContainerNameInUse -SessionName 'container-session' -Name 'existing' | Should -BeTrue
            Test-WslContainerNameInUse -SessionName 'container-session' -Name 'missing' | Should -BeFalse

            Should -Invoke Find-WslcSession -Times 0
            Should -Invoke Open-WslcSdkContainer -Times 0
        }
    }

    Describe 'Container runtime commands' {
        BeforeAll {
            function New-WslcRuntimeTestContainer {
                param(
                    [string]$Id = '0123456789abcdef',
                    [string]$Name = 'probe',
                    [string]$State = 'Running'
                )

                $sdkContainer = [pscustomobject]@{
                    InspectJson        = '{"Id":"0123456789abcdef","State":"Running"}'
                    InspectFailure     = $null
                    LastSettings       = $null
                    CreateProcessCalls = 0
                    LastProcess        = $null
                }
                $sdkContainer | Add-Member -MemberType ScriptMethod -Name Inspect -Value {
                    if ($null -ne $this.InspectFailure) {
                        throw $this.InspectFailure
                    }
                    return $this.InspectJson
                }
                $sdkContainer | Add-Member -MemberType ScriptMethod -Name CreateProcess -Value {
                    $this.CreateProcessCalls++
                    $this.LastSettings = $args[0]
                    $process = [pscustomobject]@{
                        StartCalls   = 0
                        DisposeCalls = 0
                    }
                    $process | Add-Member -MemberType ScriptMethod -Name Start -Value {
                        $this.StartCalls++
                    }
                    $process | Add-Member -MemberType ScriptMethod -Name Dispose -Value {
                        $this.DisposeCalls++
                    }
                    $this.LastProcess = $process
                    return $process
                }
                return [pscustomobject]@{
                    Id           = $Id
                    Name         = $Name
                    State        = $State
                    SessionName  = 'container-session'
                    SdkContainer = $sdkContainer
                }
            }
        }

        BeforeEach {
            $script:OriginalRuntimeDefaultSession = $script:DefaultSession
            $script:RuntimeContainer = New-WslcRuntimeTestContainer
            $script:RuntimeSession = [pscustomobject]@{
                Name       = 'container-session'
                IsStarted  = $true
                IsDisposed = $false
                SdkSession = [pscustomobject]@{}
            }
            $script:DefaultSession = $script:RuntimeSession
            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
            Mock Find-WslContainer { return $script:RuntimeContainer }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalRuntimeDefaultSession
        }

        Context 'Invoke-WslContainerCommand' {
            BeforeEach {
                $script:ExecProcessSettings = [pscustomobject]@{
                    CommandLine          = $null
                    EnvironmentVariables = $null
                    WorkingDirectory     = $null
                    OutputMode           = $null
                }
                Mock New-WslcSdkProcessSettings { return $script:ExecProcessSettings }
            }

            It 'writes output lines and forwards stderr through the SDK process' {
                Mock Get-WslcSdkProcessResult {
                    return [pscustomobject]@{
                        ExitCode       = 0
                        StandardOutput = "hello`nworld`n"
                        StandardError  = "warn line`n"
                    }
                }
                Mock Invoke-WslcNativeProcess { throw 'The CLI process should not be used for the SDK path.' }
                Mock Invoke-WslcNativeProcessAttached { throw 'The attached CLI process should not be used for the SDK path.' }

                $lines = @(Invoke-WslContainerCommand -Name 'probe' -Command '/bin/echo', 'hello' -ErrorVariable runtimeError -ErrorAction SilentlyContinue)

                ($lines -join '|') | Should -Be 'hello|world'
                (($runtimeError | ForEach-Object { $_.Exception.Message }) -join '|') | Should -Be 'warn line'
                $settings = $script:RuntimeContainer.SdkContainer.LastSettings
                $settings | Should -Be $script:ExecProcessSettings
                Should -Invoke New-WslcSdkProcessSettings -Times 1 -ParameterFilter {
                    ($Command -join '|') -eq '/bin/echo|hello' -and
                    $null -eq $Environment -and
                    [string]::IsNullOrEmpty($WorkingDirectory)
                }
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.StartCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.DisposeCalls | Should -Be 1
                Should -Invoke Get-WslcSdkProcessResult -Times 1
                Should -Invoke Invoke-WslcNativeProcess -Times 0
                Should -Invoke Invoke-WslcNativeProcessAttached -Times 0
            }

            It 'passes environment variables and working directory to the process settings factory' {
                Mock Get-WslcSdkProcessResult {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }
                Mock Invoke-WslcNativeProcess { throw 'The CLI process should not be used for the SDK path.' }
                Mock Invoke-WslcNativeProcessAttached { throw 'The attached CLI process should not be used for the SDK path.' }

                Invoke-WslContainerCommand -Name 'probe' -Command '/bin/sh', '-c', 'env' -Environment @{ B = '2'; A = '1' } -WorkingDirectory '/app'

                $settings = $script:RuntimeContainer.SdkContainer.LastSettings
                $settings | Should -Be $script:ExecProcessSettings
                Should -Invoke New-WslcSdkProcessSettings -Times 1 -ParameterFilter {
                    ($Command -join '|') -eq '/bin/sh|-c|env' -and
                    $Environment -is [hashtable] -and
                    $Environment['A'] -eq '1' -and
                    $Environment['B'] -eq '2' -and
                    $WorkingDirectory -eq '/app'
                }
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.StartCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.DisposeCalls | Should -Be 1
                Should -Invoke Get-WslcSdkProcessResult -Times 1
                Should -Invoke Invoke-WslcNativeProcess -Times 0
                Should -Invoke Invoke-WslcNativeProcessAttached -Times 0
            }

            It 'forwards detach, environment, workdir, and user options' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }
                Mock Get-WslcSdkProcessResult { throw 'The SDK process should not be used for the CLI path.' }

                Invoke-WslContainerCommand -Name 'probe' -Command '/bin/sh', '-c', 'env' -Detach -Environment @{ B = '2'; A = '1' } -WorkingDirectory '/app' -User 'root'

                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|exec|--detach|--env|A=1|--env|B=2|--workdir|/app|--user|root|0123456789abcdef|/bin/sh|-c|env'
                }
                Should -Invoke Get-WslcSdkProcessResult -Times 0
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 0
            }

            It 'falls back to the CLI when only User is specified' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }
                Mock Get-WslcSdkProcessResult { throw 'The SDK process should not be used when User is specified.' }

                Invoke-WslContainerCommand -Name 'probe' -Command '/bin/true' -User 'root'

                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|exec|--user|root|0123456789abcdef|/bin/true'
                }
                Should -Invoke Get-WslcSdkProcessResult -Times 0
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 0
            }

            It 'uses the wslc error detail on a CLI fallback failure' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                Mock Get-WslcSdkProcessResult { throw 'The SDK process should not be used when User is specified.' }
                $expected = $script:LocalizedData.ContainerExecFailed -f 'probe', 'container-session', 'wslc exited with code 1: boom'

                { Invoke-WslContainerCommand -Name 'probe' -Command '/bin/false' -User 'root' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'returns the SDK process result with PassThru on a non-zero exit code' {
                Mock Get-WslcSdkProcessResult {
                    return [pscustomobject]@{ ExitCode = 3; StandardOutput = 'out'; StandardError = 'err' }
                }
                Mock Invoke-WslcNativeProcess { throw 'The CLI process should not be used for the SDK path.' }

                $result = Invoke-WslContainerCommand -Name 'probe' -Command '/bin/false' -PassThru

                $result.ExitCode | Should -Be 3
                $result.StandardOutput | Should -Be 'out'
                $result.StandardError | Should -Be 'err'
                $script:RuntimeContainer.SdkContainer.LastSettings | Should -Be $script:ExecProcessSettings
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.StartCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.DisposeCalls | Should -Be 1
            }

            It 'throws the localized failure on a non-zero SDK exit code without PassThru' {
                Mock Get-WslcSdkProcessResult {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                $expected = $script:LocalizedData.ContainerExecFailed -f 'probe', 'container-session', 'process exited with code 1: boom'

                { Invoke-WslContainerCommand -Name 'probe' -Command '/bin/false' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'wraps SDK process failures with the localized message' {
                Mock Get-WslcSdkProcessResult { throw 'sdk boom' }
                $expected = $script:LocalizedData.ContainerExecFailed -f 'probe', 'container-session', '*sdk boom*'

                { Invoke-WslContainerCommand -Name 'probe' -Command '/bin/true' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.StartCalls | Should -Be 1
                $script:RuntimeContainer.SdkContainer.LastProcess.DisposeCalls | Should -Be 1
            }

            It 'surfaces ContainerNotFound for a missing container' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Invoke-WslContainerCommand -Name 'missing' -Command '/bin/true' } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }

            It 'uses the attached process when Interactive is used' {
                Mock Invoke-WslcNativeProcessAttached {
                    return [pscustomobject]@{ ExitCode = 0 }
                }
                Mock Invoke-WslcNativeProcess { throw 'The captured native process should not be used for Interactive execution.' }
                Mock Get-WslcSdkProcessResult { throw 'The SDK process should not be used for Interactive execution.' }

                Invoke-WslContainerCommand -Name 'probe' -Command '/bin/sh' -Interactive

                Should -Invoke Invoke-WslcNativeProcessAttached -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|exec|--interactive|--tty|0123456789abcdef|/bin/sh'
                }
                Should -Invoke Invoke-WslcNativeProcess -Times 0
                Should -Invoke Get-WslcSdkProcessResult -Times 0
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 0
            }

            It 'rejects Interactive combined with Detach or PassThru' {
                $expected = $script:LocalizedData.ContainerExecOptionsConflict

                { Invoke-WslContainerCommand -Name 'probe' -Command '/bin/sh' -Interactive -Detach } | Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage $expected
                { Invoke-WslContainerCommand -Name 'probe' -Command '/bin/sh' -Interactive -PassThru } | Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage $expected
            }

            It 'does not create a process when WhatIf is used' {
                Mock Get-WslcSdkProcessResult { throw 'The SDK process should not be used when WhatIf is specified.' }
                Mock Invoke-WslcNativeProcess { throw 'The CLI process should not be used when WhatIf is specified.' }
                Mock Invoke-WslcNativeProcessAttached { throw 'The attached CLI process should not be used when WhatIf is specified.' }

                Invoke-WslContainerCommand -Name 'probe' -Command '/bin/echo', 'hello' -WhatIf

                Should -Invoke Get-WslcSdkProcessResult -Times 0
                $script:RuntimeContainer.SdkContainer.CreateProcessCalls | Should -Be 0
            }
        }

        Context 'Get-WslContainer -Inspect' {
            It 'parses the SDK inspect JSON' {
                $result = Get-WslContainer -Name 'probe' -Inspect

                $result.Id | Should -Be '0123456789abcdef'
                $result.State | Should -Be 'Running'
                Should -Invoke Find-WslContainer -Times 1 -ParameterFilter {
                    $SessionName -eq 'container-session' -and $NameOrId -eq 'probe'
                }
            }

            It 'wraps SDK inspect failures with the localized message' {
                $script:RuntimeContainer.SdkContainer.InspectFailure = 'inspect failed'
                $expected = $script:LocalizedData.ContainerInspectFailed -f 'probe', 'container-session', '*'

                { Get-WslContainer -Name 'probe' -Inspect } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'surfaces ContainerNotFound for a missing container' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Get-WslContainer -Name 'missing' -Inspect } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }

            It 'requires Name when Inspect is used' {
                { Get-WslContainer -Inspect } | Should -Throw
            }
        }

        Context 'Get-WslContainerLog' {
            It 'returns log lines for a stopped container' {
                $script:RuntimeContainer.State = 'Exited'
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = "first`nsecond`n"; StandardError = '' }
                }

                $lines = @(Get-WslContainerLog -Name 'probe')

                ($lines -join '|') | Should -Be 'first|second'
                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|logs|0123456789abcdef'
                }
            }

            It 'maps the log options to the CLI' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }

                Get-WslContainerLog -Name 'probe' -Follow -Tail 100 -Timestamps -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z' -Details

                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|logs|--follow|--tail|100|--timestamps|--since|2024-01-01T00:00:00Z|--until|2024-01-02T00:00:00Z|--details|0123456789abcdef'
                }
            }

            It 'throws the localized failure on a non-zero exit code' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                $expected = $script:LocalizedData.ContainerLogFailed -f 'probe', 'container-session', 'wslc exited with code 1: boom'

                { Get-WslContainerLog -Name 'probe' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'surfaces ContainerNotFound for a missing container' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Get-WslContainerLog -Name 'missing' } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }
        }

        Context 'Get-WslContainerStats' {
            It 'resolves names and parses the JSON stats' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{
                        ExitCode       = 0
                        StandardOutput = '[{"ID":"0123456789abcdef","CPUPerc":"1.00%"}]'
                        StandardError  = ''
                    }
                }

                $stats = @(Get-WslContainerStats -Name 'probe' -All -NoTrunc)

                $stats.Count | Should -Be 1
                $stats[0].CPUPerc | Should -Be '1.00%'
                Should -Invoke Find-WslContainer -Times 1 -ParameterFilter {
                    $SessionName -eq 'container-session' -and $NameOrId -eq 'probe'
                }
                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|stats|--format|json|--all|--no-trunc|0123456789abcdef'
                }
            }

            It 'throws the localized failure on a non-zero exit code' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                $expected = $script:LocalizedData.ContainerStatsFailed -f 'container-session', 'wslc exited with code 1: boom'

                { Get-WslContainerStats -Name 'probe' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'surfaces ContainerNotFound for a missing container' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Get-WslContainerStats -Name 'missing' } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }
        }

        Context 'Copy-WslContainerFile' {
            It 'resolves container operands to the container ID' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }

                Copy-WslContainerFile -Source './app.conf' -Destination 'probe:/etc/app.conf'

                Should -Invoke Find-WslContainer -Times 1 -ParameterFilter {
                    $SessionName -eq 'container-session' -and $NameOrId -eq 'probe'
                }
                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|cp|./app.conf|0123456789abcdef:/etc/app.conf'
                }
            }

            It 'passes local operands through with copy options' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
                }

                Copy-WslContainerFile -Source './source' -Destination './destination' -Archive -FollowLink -Quiet

                Should -Invoke Find-WslContainer -Times 0
                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|cp|--archive|--follow-link|--quiet|./source|./destination'
                }
            }

            It 'throws the localized failure on a non-zero exit code' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                $expected = $script:LocalizedData.ContainerCopyFailed -f './app.conf', 'probe:/etc/app.conf', 'container-session', 'wslc exited with code 1: boom'

                { Copy-WslContainerFile -Source './app.conf' -Destination 'probe:/etc/app.conf' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'surfaces ContainerNotFound for a missing container operand' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Copy-WslContainerFile -Source './app.conf' -Destination 'missing:/etc/app.conf' } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }

            It 'does not copy files when WhatIf is used' {
                Mock Invoke-WslcNativeProcess { throw 'The CLI process should not be used when WhatIf is specified.' }

                Copy-WslContainerFile -Source './app.conf' -Destination 'probe:/etc/app.conf' -WhatIf

                Should -Invoke Invoke-WslcNativeProcess -Times 0
            }
        }

        Context 'Enter-WslContainer' {
            It 'attaches through the CLI with the container ID' {
                Mock Invoke-WslcNativeProcessAttached {
                    return [pscustomobject]@{ ExitCode = 0 }
                }

                Enter-WslContainer -Name 'probe'

                Should -Invoke Invoke-WslcNativeProcessAttached -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|container|attach|0123456789abcdef'
                }
            }

            It 'throws the localized failure on a non-zero exit code' {
                Mock Invoke-WslcNativeProcessAttached {
                    return [pscustomobject]@{ ExitCode = 1 }
                }
                $expected = $script:LocalizedData.ContainerAttachFailed -f 'probe', 'container-session', 'wslc exited with code 1'

                { Enter-WslContainer -Name 'probe' } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }

            It 'surfaces ContainerNotFound for a missing container' {
                Mock Find-WslContainer {
                    throw [System.Collections.Generic.KeyNotFoundException]::new(
                        ($script:LocalizedData.ContainerNotFound -f $NameOrId, $SessionName)
                    )
                }
                $expected = $script:LocalizedData.ContainerNotFound -f 'missing', 'container-session'

                { Enter-WslContainer -Name 'missing' } | Should -Throw -ExceptionType ([System.Collections.Generic.KeyNotFoundException]) -ExpectedMessage $expected
            }

            It 'does not attach to a container when WhatIf is used' {
                Mock Invoke-WslcNativeProcessAttached { throw 'The attached CLI process should not be used when WhatIf is specified.' }

                Enter-WslContainer -Name 'probe' -WhatIf

                Should -Invoke Invoke-WslcNativeProcessAttached -Times 0
            }
        }

        Context 'Get-WslContainerEvent' {
            It 'maps event options and parses JSON objects' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{
                        ExitCode       = 0
                        StandardOutput = '[{"Type":"container","Action":"start"},{"Type":"container","Action":"stop"}]'
                        StandardError  = ''
                    }
                }

                $events = @(Get-WslContainerEvent -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z' -Filter 'type=container', 'event=start')

                $events.Count | Should -Be 2
                $events[0].Action | Should -Be 'start'
                Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                    ($ArgumentList -join '|') -eq '--session|container-session|system|events|--format|json|--since|2024-01-01T00:00:00Z|--until|2024-01-02T00:00:00Z|--filter|type=container|--filter|event=start'
                }
            }

            It 'throws the localized failure on a non-zero exit code' {
                Mock Invoke-WslcNativeProcess {
                    return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "boom`n" }
                }
                $expected = $script:LocalizedData.ContainerEventFailed -f 'container-session', 'wslc exited with code 1: boom'

                { Get-WslContainerEvent } | Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
            }
        }
    }
}
