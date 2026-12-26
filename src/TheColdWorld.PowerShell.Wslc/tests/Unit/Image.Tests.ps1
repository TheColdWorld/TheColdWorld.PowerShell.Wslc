BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    BeforeAll {
        function New-WslcFakeImageSdkSession {
            param(
                [object[]]$Images = @(),
                [switch]$FailLoad,
                [switch]$FailDelete,
                [switch]$FailTag
            )

            $state = [pscustomobject]@{
                Pulled   = [System.Collections.Generic.List[string]]::new()
                Loaded   = [System.Collections.Generic.List[string]]::new()
                Imported = [System.Collections.Generic.List[string]]::new()
                Deleted  = [System.Collections.Generic.List[string]]::new()
                Tagged   = [System.Collections.Generic.List[string]]::new()
                Pushed   = [System.Collections.Generic.List[string]]::new()
            }
            $sdkSession = [pscustomobject]@{
                State      = $state
                Images     = $Images
                FailLoad   = [bool]$FailLoad
                FailDelete = [bool]$FailDelete
                FailTag    = [bool]$FailTag
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name GetImages -Value {
                return @($this.Images)
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name PullImage -Value {
                $this.State.Pulled.Add([string]$args[0].Uri)
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name LoadImage -Value {
                if ($this.FailLoad) { throw 'load failed' }
                $this.State.Loaded.Add([string]$args[0])
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name ImportImage -Value {
                $this.State.Imported.Add(('{0}|{1}' -f [string]$args[0], [string]$args[1]))
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name DeleteImage -Value {
                if ($this.FailDelete) { throw 'delete failed' }
                $this.State.Deleted.Add([string]$args[0])
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name TagImage -Value {
                if ($this.FailTag) { throw 'tag failed' }
                $this.State.Tagged.Add([string]$args[0])
            }
            $sdkSession | Add-Member -MemberType ScriptMethod -Name PushImage -Value {
                $this.State.Pushed.Add([string]$args[0].Image)
            }
            return $sdkSession
        }

        function New-WslcFakeImageSession {
            param(
                [object[]]$Images = @(),
                [string]$DefaultRepositoryUri = '',
                [switch]$FailLoad,
                [switch]$FailDelete,
                [switch]$FailTag
            )

            return [pscustomobject]@{
                Name                  = 'image-session'
                IsStarted             = $true
                IsDisposed            = $false
                DefaultRepositoryUri  = $DefaultRepositoryUri
                SdkSession            = New-WslcFakeImageSdkSession -Images $Images -FailLoad:$FailLoad -FailDelete:$FailDelete -FailTag:$FailTag
            }
        }
    }

    Describe 'Image commands' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = $null
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
            Mock Initialize-WslcRuntime {}
            Mock New-WslcDefaultSession {
                $script:DefaultSession = New-WslcFakeImageSession
                return $script:DefaultSession
            }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentRepository
        }

        It 'lists images from the default session sorted by name' {
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'beta:latest' }
                [pscustomobject]@{ Name = 'alpha:latest' }
            )

            $result = @(Get-WslcImage)

            $result.Count | Should -Be 2
            $result[0].Name | Should -Be 'alpha:latest'
            $result[1].Name | Should -Be 'beta:latest'
        }

        It 'auto-creates the default session when none exists' {
            $result = @(Get-WslcImage)

            $result | Should -BeNullOrEmpty
            $script:DefaultSession | Should -Not -BeNullOrEmpty
            Should -Invoke New-WslcDefaultSession -Times 1
        }

        It 'pulls a repository image through crane with the default repository' {
            $session = New-WslcFakeImageSession
            $script:DefaultSession = $session
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'alpine:3.20'

            Should -Invoke Invoke-WslcCranePull -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Session.Name -eq 'image-session' -and
                -not $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            @($session.SdkSession.State.Pulled) | Should -BeNullOrEmpty
            @($session.SdkSession.State.Loaded) | Should -BeNullOrEmpty
        }

        It 'uses the session default repository before the module setting' {
            $script:DefaultRepositoryUri = 'module.example.com'
            $script:DefaultSession = New-WslcFakeImageSession -DefaultRepositoryUri 'session.example.com'
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'app:1.0'

            Should -Invoke Invoke-WslcCranePull -Times 1 -ParameterFilter {
                $ImageReference -eq 'session.example.com/app:1.0'
            }
        }

        It 'uses the module default repository before the environment variable' {
            $env:WSLC_DEFAULT_REPOSITORY_URI = 'environment.example.com'
            $script:DefaultRepositoryUri = 'module.example.com'
            $script:DefaultSession = New-WslcFakeImageSession
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'app:1.0'

            Should -Invoke Invoke-WslcCranePull -Times 1 -ParameterFilter {
                $ImageReference -eq 'module.example.com/app:1.0'
            }
        }

        It 'saves a pulled image when SavePath is specified' {
            $script:DefaultSession = New-WslcFakeImageSession
            Mock Invoke-WslcCranePull {}
            Mock Export-WslcImageFile { return [System.IO.FileInfo]::new($Path) }
            $savePath = Join-Path -Path $TestDrive -ChildPath 'alpine.tar'

            Import-WslcImage -Image 'alpine:3.20' -SavePath $savePath

            Should -Invoke Invoke-WslcCranePull -Times 1
            Should -Invoke Export-WslcImageFile -Times 1 -ParameterFilter {
                $Path -eq $savePath
            }
        }

        It 'does not invoke crane when WhatIf is used' {
            $script:DefaultSession = New-WslcFakeImageSession
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'alpine:3.20' -WhatIf

            Should -Invoke Invoke-WslcCranePull -Times 0
        }

        It 'passes an explicit proxy to the crane pull' {
            $script:DefaultSession = New-WslcFakeImageSession
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'alpine:3.20' -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Invoke-WslcCranePull -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
        }

        It 'passes NoProxy to the crane pull and does not use the SDK pull' {
            $session = New-WslcFakeImageSession
            $script:DefaultSession = $session
            Mock Invoke-WslcCranePull {}

            Import-WslcImage -Image 'alpine:3.20' -NoProxy

            Should -Invoke Invoke-WslcCranePull -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and $NoProxy
            }
            @($session.SdkSession.State.Pulled) | Should -BeNullOrEmpty
            @($session.SdkSession.State.Loaded) | Should -BeNullOrEmpty
        }

        It 'loads a local archive without a name' {
            $session = New-WslcFakeImageSession
            $script:DefaultSession = $session
            $archivePath = Join-Path -Path $TestDrive -ChildPath 'image.tar'
            Set-Content -LiteralPath $archivePath -Value 'archive' -Encoding utf8

            Import-WslcImage -Path $archivePath

            $session.SdkSession.State.Loaded | Should -Contain $archivePath
        }

        It 'imports a local archive with an image name' {
            $session = New-WslcFakeImageSession
            $script:DefaultSession = $session
            $archivePath = Join-Path -Path $TestDrive -ChildPath 'image.tar'
            Set-Content -LiteralPath $archivePath -Value 'archive' -Encoding utf8

            Import-WslcImage -Path $archivePath -ImageName 'myimage:1.0'

            $session.SdkSession.State.Imported | Should -Contain ($archivePath + '|myimage:1.0')
        }

        It 'throws when the local archive does not exist' {
            $script:DefaultSession = New-WslcFakeImageSession
            { Import-WslcImage -Path (Join-Path -Path $TestDrive -ChildPath 'missing.tar') } | Should -Throw
        }
    }

    Describe 'Export-WslcImage' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' }
            )
            $script:DefaultRepositoryUri = 'docker.io'
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
            Mock Initialize-WslcRuntime {}
            Mock Get-WslcExecutablePath { return 'wslc.exe' }
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentRepository
        }

        It 'saves the image to the requested path and returns the file' {
            Mock Invoke-WslcNativeProcess {
                $outputPath = $ArgumentList[$ArgumentList.Count - 1]
                [System.IO.File]::WriteAllText($outputPath, 'archive-content')
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
            $exportPath = Join-Path -Path $TestDrive -ChildPath 'alpine.tar'

            $result = Export-WslcImage -Image 'alpine:3.20' -Path $exportPath

            $result.FullName | Should -Be ([System.IO.Path]::GetFullPath($exportPath))
            [System.IO.File]::ReadAllText($exportPath) | Should -Be 'archive-content'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $ArgumentList -contains 'save' -and $ArgumentList -contains 'docker.io/library/alpine:3.20'
            }
        }

        It 'preserves an existing archive when the export fails' {
            $exportPath = Join-Path -Path $TestDrive -ChildPath 'existing.tar'
            [System.IO.File]::WriteAllText($exportPath, 'old-content')
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'save failed' }
            }

            { Export-WslcImage -Image 'alpine:3.20' -Path $exportPath } | Should -Throw

            [System.IO.File]::ReadAllText($exportPath) | Should -Be 'old-content'
            @(Get-ChildItem -LiteralPath $TestDrive -Filter '*.tmp') | Should -BeNullOrEmpty
        }

        It 'does not invoke wslc when WhatIf is used' {
            Mock Invoke-WslcNativeProcess {}

            Export-WslcImage -Image 'alpine:3.20' -Path (Join-Path -Path $TestDrive -ChildPath 'whatif.tar') -WhatIf

            Should -Invoke Invoke-WslcNativeProcess -Times 0
        }

        It 'exports an image object received from the pipeline' {
            Mock Invoke-WslcNativeProcess {
                $outputPath = $ArgumentList[$ArgumentList.Count - 1]
                [System.IO.File]::WriteAllText($outputPath, 'pipeline-content')
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
            $exportPath = Join-Path -Path $TestDrive -ChildPath 'pipeline.tar'

            [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' } | Export-WslcImage -Path $exportPath

            [System.IO.File]::ReadAllText($exportPath) | Should -Be 'pipeline-content'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $ArgumentList -contains 'save' -and $ArgumentList -contains 'docker.io/library/alpine:3.20'
            }
        }
    }

    Describe 'Remove-WslcImage' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' }
            )
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
            Mock Initialize-WslcRuntime {}
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentRepository
        }

        It 'deletes an image through the SDK using its stored reference' {
            Mock Invoke-WslcSdkImageDelete {}

            Remove-WslcImage -Image 'docker.io/library/alpine:3.20'

            Should -Invoke Invoke-WslcSdkImageDelete -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20'
            }
        }

        It 'does not delete images when WhatIf is used' {
            Mock Invoke-WslcSdkImageDelete {}

            Remove-WslcImage -Image 'docker.io/library/alpine:3.20' -WhatIf

            Should -Invoke Invoke-WslcSdkImageDelete -Times 0
        }

        It 'reports a missing image with the localized message' {
            $expected = $script:LocalizedData.ImageOperationFailed -f (
                $script:LocalizedData.ImageNotFound -f 'missing:latest', 'image-session'
            )

            { Remove-WslcImage -Image 'missing:latest' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
        }

        It 'aggregates failures after attempting every image' {
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpha:1' }
                [pscustomobject]@{ Name = 'docker.io/library/beta:1' }
            )
            Mock Invoke-WslcSdkImageDelete {
                if ($ImageReference -like '*beta*') { throw 'delete failed' }
            }
            $expected = $script:LocalizedData.ImageOperationFailed -f 'delete failed'

            { Remove-WslcImage -Image 'docker.io/library/alpha:1', 'docker.io/library/beta:1' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected

            Should -Invoke Invoke-WslcSdkImageDelete -Times 2
            Should -Invoke Invoke-WslcSdkImageDelete -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpha:1'
            }
            Should -Invoke Invoke-WslcSdkImageDelete -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/beta:1'
            }
        }

        It 'deletes images received from the pipeline by name' {
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpha:1' }
                [pscustomobject]@{ Name = 'docker.io/library/beta:1' }
            )
            Mock Invoke-WslcSdkImageDelete {}

            Get-WslcImage | Remove-WslcImage

            Should -Invoke Invoke-WslcSdkImageDelete -Times 2
            Should -Invoke Invoke-WslcSdkImageDelete -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpha:1'
            }
            Should -Invoke Invoke-WslcSdkImageDelete -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/beta:1'
            }
        }
    }

    Describe 'New-WslcImageTag' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' }
            )
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
            Mock Initialize-WslcRuntime {}
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentRepository
        }

        It 'tags an image with an explicit repository and tag' {
            Mock Invoke-WslcSdkImageTag {}

            New-WslcImageTag -Image 'docker.io/library/alpine:3.20' -Tag 'myregistry.example.com/team/alpine:3.20'

            Should -Invoke Invoke-WslcSdkImageTag -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Repository -eq 'myregistry.example.com/team/alpine' -and
                $Tag -eq '3.20'
            }
        }

        It 'uses the default repository and latest when the target has no tag' {
            Mock Invoke-WslcSdkImageTag {}

            New-WslcImageTag -Image 'docker.io/library/alpine:3.20' -Tag 'team/app'

            Should -Invoke Invoke-WslcSdkImageTag -Times 1 -ParameterFilter {
                $Repository -eq 'docker.io/team/app' -and
                $Tag -eq 'latest'
            }
        }

        It 'throws the localized message for a missing source image' {
            $expected = $script:LocalizedData.ImageNotFound -f 'missing:latest', 'image-session'

            { New-WslcImageTag -Image 'missing:latest' -Tag 'myregistry.example.com/team/alpine:3.20' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
        }

        It 'does not tag images when WhatIf is used' {
            Mock Invoke-WslcSdkImageTag {}

            New-WslcImageTag -Image 'docker.io/library/alpine:3.20' -Tag 'myregistry.example.com/team/alpine:3.20' -WhatIf

            Should -Invoke Invoke-WslcSdkImageTag -Times 0
        }

        It 'tags an image object received from the pipeline' {
            Mock Invoke-WslcSdkImageTag {}

            [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' } |
                New-WslcImageTag -Tag 'myregistry.example.com/team/alpine:3.20'

            Should -Invoke Invoke-WslcSdkImageTag -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Repository -eq 'myregistry.example.com/team/alpine' -and
                $Tag -eq '3.20'
            }
        }
    }

    Describe 'Push-WslcImage' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentRepository = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' }
            )
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
            Mock Initialize-WslcRuntime {}
            Mock Invoke-WslcCranePush {}
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentRepository
        }

        It 'pushes an image through crane when no proxy is configured' {
            $session = $script:DefaultSession

            Push-WslcImage -Image 'docker.io/library/alpine:3.20'

            Should -Invoke Invoke-WslcCranePush -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Session.Name -eq 'image-session' -and
                -not $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            @($session.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'passes an explicit proxy to the crane push' {
            Push-WslcImage -Image 'docker.io/library/alpine:3.20' -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Invoke-WslcCranePush -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
            @($script:DefaultSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'passes NoProxy to the crane push and does not use the SDK push' {
            Push-WslcImage -Image 'docker.io/library/alpine:3.20' -NoProxy

            Should -Invoke Invoke-WslcCranePush -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20' -and $NoProxy
            }
            @($script:DefaultSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'does not push images when WhatIf is used' {
            Push-WslcImage -Image 'docker.io/library/alpine:3.20' -WhatIf

            Should -Invoke Invoke-WslcCranePush -Times 0
            @($script:DefaultSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'throws the localized message for a missing image' {
            $expected = $script:LocalizedData.ImageNotFound -f 'missing:latest', 'image-session'

            { Push-WslcImage -Image 'missing:latest' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
        }

        It 'pushes an image object received from the pipeline' {
            [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' } | Push-WslcImage

            Should -Invoke Invoke-WslcCranePush -Times 1 -ParameterFilter {
                $ImageReference -eq 'docker.io/library/alpine:3.20'
            }
            @($script:DefaultSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }
    }

    Describe 'Invoke-WslcCranePull' {
        BeforeEach {
            $script:CraneCachePath = Join-Path -Path $TestDrive -ChildPath ('crane-cache-' + [Guid]::NewGuid().ToString('N'))
            $script:PullArchivePath = $null
            $script:PullSession = New-WslcFakeImageSession
            Mock Resolve-WslcCacheDirectory { [System.IO.DirectoryInfo]::new($script:CraneCachePath) }
            Mock Get-WslcCraneExecutable { 'crane.exe' }
            Mock Get-WslcArchitecture { 'win-x64' }
            Mock Get-WslcCranePlatform { 'linux/amd64' }
            Mock Resolve-WslcProxy {
                return [pscustomobject]@{
                    Enabled    = $false
                    Source     = 'None'
                    HttpProxy  = $null
                    HttpsProxy = $null
                    NoProxy    = $null
                }
            }
            Mock Get-WslcProxyEnvironment { @{} }
            Mock Invoke-WslcNativeProcess {
                $script:PullArchivePath = $ArgumentList[$ArgumentList.Count - 1]
                [System.IO.File]::WriteAllText($script:PullArchivePath, 'archive')
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'pulls with crane, loads the archive through the SDK, and removes the temporary directory' {
            Invoke-WslcCranePull -Session $script:PullSession -ImageReference 'docker.io/library/alpine:3.20'

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://registry-1.docker.io/v2/' -and
                -not $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'crane.exe' -and
                $ArgumentList[0] -eq 'pull' -and
                $ArgumentList[1] -eq '--platform' -and
                $ArgumentList[2] -eq 'linux/amd64' -and
                $ArgumentList[3] -eq 'docker.io/library/alpine:3.20' -and
                $ArgumentList[4] -like '*image.tar' -and
                $Environment.Count -eq 0
            }
            $script:PullSession.SdkSession.State.Loaded.Count | Should -Be 1
            $script:PullSession.SdkSession.State.Loaded[0] | Should -Be $script:PullArchivePath
            @($script:PullSession.SdkSession.State.Pulled) | Should -BeNullOrEmpty
            Test-Path -LiteralPath $script:PullArchivePath | Should -BeFalse
            @(Get-ChildItem -LiteralPath (Join-Path -Path $script:CraneCachePath -ChildPath 'temp') -ErrorAction SilentlyContinue) |
                Should -BeNullOrEmpty
        }

        It 'resolves the registry proxy and passes the proxy environment to crane' {
            Mock Resolve-WslcProxy {
                return [pscustomobject]@{
                    Enabled    = $true
                    Source     = 'Explicit'
                    HttpProxy  = 'http://proxy.example.com:8080'
                    HttpsProxy = 'http://proxy.example.com:8080'
                    NoProxy    = $null
                }
            }
            Mock Get-WslcProxyEnvironment { @{ HTTP_PROXY = 'http://proxy.example.com:8080'; HTTPS_PROXY = 'http://proxy.example.com:8080' } }

            Invoke-WslcCranePull -Session $script:PullSession -ImageReference 'docker.io/library/alpine:3.20' -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://registry-1.docker.io/v2/' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
            Should -Invoke Get-WslcProxyEnvironment -Times 1 -ParameterFilter {
                $ProxySettings.Enabled -and $ProxySettings.HttpsProxy -eq 'http://proxy.example.com:8080'
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $Environment['HTTP_PROXY'] -eq 'http://proxy.example.com:8080' -and
                $Environment['HTTPS_PROXY'] -eq 'http://proxy.example.com:8080'
            }
            $script:PullSession.SdkSession.State.Loaded.Count | Should -Be 1
        }

        It 'bypasses a system proxy when NoProxy is specified' {
            Mock Resolve-WslcProxy {
                if ($NoProxy) {
                    return [pscustomobject]@{ Enabled = $false; Source = 'NoProxy'; HttpProxy = $null; HttpsProxy = $null; NoProxy = $null }
                }
                return [pscustomobject]@{ Enabled = $true; Source = 'System'; HttpProxy = 'http://system.example.com:8080'; HttpsProxy = 'http://system.example.com:8080'; NoProxy = $null }
            }

            Invoke-WslcCranePull -Session $script:PullSession -ImageReference 'docker.io/library/alpine:3.20' -NoProxy

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter { $NoProxy }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter { $Environment.Count -eq 0 }
            $script:PullSession.SdkSession.State.Loaded.Count | Should -Be 1
        }

        It 'throws the localized failure and still removes the temporary directory when crane fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'pull boom' }
            }
            $expected = $script:LocalizedData.ImagePullFailed -f 'docker.io/library/alpine:3.20', 'crane exited with code 1: pull boom'

            { Invoke-WslcCranePull -Session $script:PullSession -ImageReference 'docker.io/library/alpine:3.20' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected

            @($script:PullSession.SdkSession.State.Loaded) | Should -BeNullOrEmpty
            @(Get-ChildItem -LiteralPath (Join-Path -Path $script:CraneCachePath -ChildPath 'temp') -ErrorAction SilentlyContinue) |
                Should -BeNullOrEmpty
        }

        It 'throws the localized failure and still removes the temporary directory when loading fails' {
            $script:PullSession = New-WslcFakeImageSession -FailLoad
            $expectedPattern = $script:LocalizedData.ImagePullFailed -f 'docker.io/library/alpine:3.20', '*'

            $caught = $null
            try {
                Invoke-WslcCranePull -Session $script:PullSession -ImageReference 'docker.io/library/alpine:3.20'
            }
            catch {
                $caught = $_
            }

            $caught.Exception | Should -BeOfType [System.InvalidOperationException]
            $caught.Exception.Message | Should -BeLike $expectedPattern
            $caught.Exception.Message | Should -Match 'load failed'
            @(Get-ChildItem -LiteralPath (Join-Path -Path $script:CraneCachePath -ChildPath 'temp') -ErrorAction SilentlyContinue) |
                Should -BeNullOrEmpty
        }
    }

    Describe 'Invoke-WslcCranePush' {
        BeforeEach {
            $script:CraneCachePath = Join-Path -Path $TestDrive -ChildPath ('crane-cache-' + [Guid]::NewGuid().ToString('N'))
            $script:PushArchivePath = $null
            $script:ArchiveExistedAtPush = $false
            $script:PushSession = New-WslcFakeImageSession -Images @(
                [pscustomobject]@{ Name = 'docker.io/library/alpine:3.20' }
            )
            Mock Resolve-WslcCacheDirectory { [System.IO.DirectoryInfo]::new($script:CraneCachePath) }
            Mock Get-WslcCraneExecutable { 'crane.exe' }
            Mock Resolve-WslcProxy {
                return [pscustomobject]@{
                    Enabled    = $false
                    Source     = 'None'
                    HttpProxy  = $null
                    HttpsProxy = $null
                    NoProxy    = $null
                }
            }
            Mock Get-WslcProxyEnvironment { @{} }
            Mock Export-WslcImageFile {
                [System.IO.File]::WriteAllText($Path, 'archive')
                return [System.IO.FileInfo]::new($Path)
            }
            Mock Invoke-WslcNativeProcess {
                $script:PushArchivePath = $ArgumentList[1]
                $script:ArchiveExistedAtPush = [System.IO.File]::Exists($script:PushArchivePath)
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'pushes with crane when no proxy is configured and removes the temporary archive' {
            Invoke-WslcCranePush -Session $script:PushSession -ImageReference 'docker.io/library/alpine:3.20'

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://registry-1.docker.io/v2/' -and
                -not $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            Should -Invoke Export-WslcImageFile -Times 1 -ParameterFilter {
                $Image -eq 'docker.io/library/alpine:3.20' -and $Path -like '*image.tar'
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'crane.exe' -and
                $ArgumentList[0] -eq 'push' -and
                $ArgumentList[1] -like '*image.tar' -and
                $ArgumentList[2] -eq 'docker.io/library/alpine:3.20' -and
                $Environment.Count -eq 0
            }
            $script:ArchiveExistedAtPush | Should -BeTrue
            Test-Path -LiteralPath $script:PushArchivePath | Should -BeFalse
            @(Get-ChildItem -LiteralPath (Join-Path -Path $script:CraneCachePath -ChildPath 'temp') -ErrorAction SilentlyContinue) |
                Should -BeNullOrEmpty
            @($script:PushSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'passes the proxy environment to crane' {
            Mock Resolve-WslcProxy {
                return [pscustomobject]@{
                    Enabled    = $true
                    Source     = 'Explicit'
                    HttpProxy  = 'http://proxy.example.com:8080'
                    HttpsProxy = 'http://proxy.example.com:8080'
                    NoProxy    = $null
                }
            }
            Mock Get-WslcProxyEnvironment { @{ HTTP_PROXY = 'http://proxy.example.com:8080'; HTTPS_PROXY = 'http://proxy.example.com:8080' } }

            Invoke-WslcCranePush -Session $script:PushSession -ImageReference 'docker.io/library/alpine:3.20' -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://registry-1.docker.io/v2/' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
            Should -Invoke Get-WslcProxyEnvironment -Times 1 -ParameterFilter {
                $ProxySettings.Enabled -and $ProxySettings.HttpsProxy -eq 'http://proxy.example.com:8080'
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $ArgumentList[0] -eq 'push' -and
                $Environment['HTTPS_PROXY'] -eq 'http://proxy.example.com:8080'
            }
        }

        It 'bypasses a system proxy when NoProxy is specified' {
            Mock Resolve-WslcProxy {
                if ($NoProxy) {
                    return [pscustomobject]@{ Enabled = $false; Source = 'NoProxy'; HttpProxy = $null; HttpsProxy = $null; NoProxy = $null }
                }
                return [pscustomobject]@{ Enabled = $true; Source = 'System'; HttpProxy = 'http://system.example.com:8080'; HttpsProxy = 'http://system.example.com:8080'; NoProxy = $null }
            }

            Invoke-WslcCranePush -Session $script:PushSession -ImageReference 'docker.io/library/alpine:3.20' -NoProxy

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter { $NoProxy }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter { $Environment.Count -eq 0 }
            @($script:PushSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }

        It 'throws the localized failure and still removes the temporary archive when crane fails' {
            Mock Invoke-WslcNativeProcess {
                $script:PushArchivePath = $ArgumentList[1]
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'push boom' }
            }
            $expected = $script:LocalizedData.ImagePushFailed -f 'docker.io/library/alpine:3.20', 'crane exited with code 1: push boom'

            { Invoke-WslcCranePush -Session $script:PushSession -ImageReference 'docker.io/library/alpine:3.20' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected

            Test-Path -LiteralPath $script:PushArchivePath | Should -BeFalse
            @(Get-ChildItem -LiteralPath (Join-Path -Path $script:CraneCachePath -ChildPath 'temp') -ErrorAction SilentlyContinue) |
                Should -BeNullOrEmpty
            @($script:PushSession.SdkSession.State.Pushed) | Should -BeNullOrEmpty
        }
    }
}
