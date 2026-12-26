BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'ConvertTo-WslcImageReference' {
        It 'adds the docker.io library namespace to a bare image name' {
            ConvertTo-WslcImageReference -Image 'alpine:3.20' -DefaultRepositoryUri 'docker.io' |
                Should -Be 'docker.io/library/alpine:3.20'
        }

        It 'adds the docker.io namespace to a user image name' {
            ConvertTo-WslcImageReference -Image 'myuser/alpine' -DefaultRepositoryUri 'docker.io' |
                Should -Be 'docker.io/myuser/alpine'
        }

        It 'leaves a fully qualified reference unchanged' {
            ConvertTo-WslcImageReference -Image 'ghcr.io/org/image:1.0' -DefaultRepositoryUri 'docker.io' |
                Should -Be 'ghcr.io/org/image:1.0'
        }

        It 'uses a configurable repository prefix' {
            ConvertTo-WslcImageReference -Image 'app:latest' -DefaultRepositoryUri 'registry.example.com/team' |
                Should -Be 'registry.example.com/team/app:latest'
        }

        It 'rejects an image reference that contains whitespace' {
            { ConvertTo-WslcImageReference -Image 'bad image' -DefaultRepositoryUri 'docker.io' } | Should -Throw
        }
    }

    Describe 'ConvertTo-WslcRepositoryPrefix' {
        It 'normalizes a scheme and path into a repository prefix' {
            ConvertTo-WslcRepositoryPrefix -Value 'https://registry.example.com:5000/team/' |
                Should -Be 'registry.example.com:5000/team'
        }

        It 'rejects an invalid repository value' {
            { ConvertTo-WslcRepositoryPrefix -Value 'bad value' } | Should -Throw
        }
    }

    Describe 'Resolve-WslcDefaultRepositoryUri' {
        BeforeEach {
            $script:OriginalDefaultRepositoryUri = $script:DefaultRepositoryUri
            $script:OriginalEnvironmentValue = $env:WSLC_DEFAULT_REPOSITORY_URI
            $script:DefaultRepositoryUri = $null
            $env:WSLC_DEFAULT_REPOSITORY_URI = $null
        }

        AfterEach {
            $script:DefaultRepositoryUri = $script:OriginalDefaultRepositoryUri
            $env:WSLC_DEFAULT_REPOSITORY_URI = $script:OriginalEnvironmentValue
        }

        It 'defaults to docker.io' {
            Resolve-WslcDefaultRepositoryUri | Should -Be 'docker.io'
        }

        It 'uses the environment variable when no module setting exists' {
            $env:WSLC_DEFAULT_REPOSITORY_URI = 'env.example.com'

            Resolve-WslcDefaultRepositoryUri | Should -Be 'env.example.com'
        }

        It 'prefers the module setting over the environment variable' {
            $env:WSLC_DEFAULT_REPOSITORY_URI = 'env.example.com'
            $script:DefaultRepositoryUri = 'module.example.com'

            Resolve-WslcDefaultRepositoryUri | Should -Be 'module.example.com'
        }

        It 'prefers the session value over the module setting' {
            $env:WSLC_DEFAULT_REPOSITORY_URI = 'env.example.com'
            $script:DefaultRepositoryUri = 'module.example.com'

            Resolve-WslcDefaultRepositoryUri -SessionDefaultRepositoryUri 'session.example.com' |
                Should -Be 'session.example.com'
        }
    }

    Describe 'Set-WslcDefaultRepositoryUri' {
        It 'stores a normalized process-scoped repository' {
            $originalValue = $script:DefaultRepositoryUri
            try {
                $result = Set-WslcDefaultRepositoryUri -DefaultRepositoryUri 'https://registry.example.com/team' -PassThru

                $result | Should -Be 'registry.example.com/team'
                $script:DefaultRepositoryUri | Should -Be 'registry.example.com/team'
            }
            finally {
                $script:DefaultRepositoryUri = $originalValue
            }
        }
    }

    Describe 'Set-WslcCacheDirectory' {
        It 'stores the resolved cache directory in module scope' {
            $originalValue = $script:CacheDirectory
            $targetPath = Join-Path -Path $TestDrive -ChildPath 'cache'
            try {
                $result = Set-WslcCacheDirectory -Path $targetPath -PassThru

                $result.FullName | Should -Be ([System.IO.Path]::GetFullPath($targetPath))
                $script:CacheDirectory.FullName | Should -Be ([System.IO.Path]::GetFullPath($targetPath))
                $targetPath | Should -Exist
            }
            finally {
                $script:CacheDirectory = $originalValue
            }
        }
    }

    Describe 'Resolve-WslcProxy' {
        BeforeEach {
            $script:OriginalHttpProxy = $env:HTTP_PROXY
            $script:OriginalHttpsProxy = $env:HTTPS_PROXY
            $script:OriginalNoProxy = $env:NO_PROXY
            $env:HTTP_PROXY = $null
            $env:HTTPS_PROXY = $null
            $env:NO_PROXY = $null
        }

        AfterEach {
            $env:HTTP_PROXY = $script:OriginalHttpProxy
            $env:HTTPS_PROXY = $script:OriginalHttpsProxy
            $env:NO_PROXY = $script:OriginalNoProxy
        }

        It 'prefers an explicit proxy over environment settings' {
            $env:HTTP_PROXY = 'http://environment.example.com:8080'

            $result = Resolve-WslcProxy -TargetUrl 'https://registry-1.docker.io/v2/' -Proxy 'http://explicit.example.com:8080'

            $result.Enabled | Should -BeTrue
            $result.Source | Should -Be 'Explicit'
            $result.HttpProxy | Should -Be 'http://explicit.example.com:8080'
        }

        It 'forces no proxy when NoProxy is specified' {
            $env:HTTP_PROXY = 'http://environment.example.com:8080'

            $result = Resolve-WslcProxy -TargetUrl 'https://registry-1.docker.io/v2/' -NoProxy

            $result.Enabled | Should -BeFalse
            $result.Source | Should -Be 'NoProxy'
        }

        It 'uses environment proxy settings as the system proxy' {
            $env:HTTP_PROXY = 'http://environment.example.com:8080'
            $env:HTTPS_PROXY = 'http://environment.example.com:8443'
            $env:NO_PROXY = 'localhost'

            $result = Resolve-WslcProxy -TargetUrl 'https://registry-1.docker.io/v2/'

            $result.Enabled | Should -BeTrue
            $result.Source | Should -Be 'Environment'
            $result.HttpProxy | Should -Be 'http://environment.example.com:8080'
            $result.HttpsProxy | Should -Be 'http://environment.example.com:8443'
            $result.NoProxy | Should -Be 'localhost'
        }

        It 'rejects Proxy and NoProxy together' {
            { Resolve-WslcProxy -Proxy 'http://proxy:8080' -NoProxy } | Should -Throw
        }

        It 'rejects an unsupported proxy scheme' {
            { ConvertTo-WslcProxyUri -Proxy 'socks5://proxy:1080' } | Should -Throw
        }

        It 'accepts a proxy host and port without a scheme' {
            ConvertTo-WslcProxyUri -Proxy 'proxy.example.com:8080' | Should -Be 'http://proxy.example.com:8080'
        }
    }

    Describe 'Resolve-WslcTargetSession' {
        BeforeEach {
            $script:OriginalDefaultSession = $script:DefaultSession
            $script:DefaultSession = $null
            Mock New-WslcDefaultSession {}
        }

        AfterEach {
            $script:DefaultSession = $script:OriginalDefaultSession
        }

        It 'does not create the default session for an explicit session name' {
            { Resolve-WslcTargetSession -Session 'missing-session' } | Should -Throw

            Should -Invoke New-WslcDefaultSession -Times 0
        }
    }
}
