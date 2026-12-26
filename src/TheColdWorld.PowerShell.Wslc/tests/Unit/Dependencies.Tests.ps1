BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Get-WslcPackageInfo' {
        BeforeAll {
            $script:DependencyData = Import-PowerShellDataFile -Path (Join-Path -Path $script:ModuleRoot -ChildPath 'dependencies.psd1')
        }

        It 'reads the package version from dependencies.psd1' {
            $expectedVersion = [string]$script:DependencyData.Packages['Microsoft.WSL.Containers'].Version
            $packageInfo = Get-WslcPackageInfo -PackageName 'Microsoft.WSL.Containers'

            $packageInfo.Version | Should -Be $expectedVersion
        }

        It 'exposes the pinned SHA512 value for both packages' {
            foreach ($packageName in @('Microsoft.WSL.Containers', 'Microsoft.Windows.SDK.NET.Ref')) {
                $expectedHash = [string]$script:DependencyData.Packages[$packageName].Sha512
                $packageInfo = Get-WslcPackageInfo -PackageName $packageName

                $packageInfo.Sha512 | Should -Be $expectedHash
                $packageInfo.Sha512 | Should -Match '^[0-9a-f]{128}$'
            }
        }

        It 'builds the default NuGet download URI' {
            $expectedVersion = [string]$script:DependencyData.Packages['Microsoft.Windows.SDK.NET.Ref'].Version
            $packageInfo = Get-WslcPackageInfo -PackageName 'Microsoft.Windows.SDK.NET.Ref'
            $packageId = 'Microsoft.Windows.SDK.NET.Ref'.ToLowerInvariant()
            $packageVersion = $expectedVersion.ToLowerInvariant()

            $packageInfo.Uri.AbsoluteUri | Should -Be (
                'https://api.nuget.org/v3-flatcontainer/{0}/{1}/{0}.{1}.nupkg' -f $packageId, $packageVersion
            )
        }

        It 'throws for a package that is not listed' {
            { Get-WslcPackageInfo -PackageName 'Missing.Package' } | Should -Throw
        }
    }

    Describe 'Resolve-WslcCacheDirectory' {
        It 'prefers an explicit path over the environment variable' {
            $OriginalValue = $env:WSLC_CACHE_DIRECTORY
            try {
                $env:WSLC_CACHE_DIRECTORY = Join-Path -Path $TestDrive -ChildPath 'environment'
                $explicitPath = Join-Path -Path $TestDrive -ChildPath 'explicit'
                $result = Resolve-WslcCacheDirectory -Path $explicitPath

                $result.FullName | Should -Be ([System.IO.Path]::GetFullPath($explicitPath))
            }
            finally {
                $env:WSLC_CACHE_DIRECTORY = $OriginalValue
            }
        }

        It 'uses the environment variable when no explicit path or module setting exists' {
            $OriginalValue = $env:WSLC_CACHE_DIRECTORY
            $OriginalSetting = $script:CacheDirectory
            try {
                $script:CacheDirectory = $null
                $environmentPath = Join-Path -Path $TestDrive -ChildPath 'environment'
                $env:WSLC_CACHE_DIRECTORY = $environmentPath
                $result = Resolve-WslcCacheDirectory

                $result.FullName | Should -Be ([System.IO.Path]::GetFullPath($environmentPath))
            }
            finally {
                $env:WSLC_CACHE_DIRECTORY = $OriginalValue
                $script:CacheDirectory = $OriginalSetting
            }
        }
    }

    Describe 'Get-WslcArchitecture' {
        It 'returns a supported Windows architecture' {
            Get-WslcArchitecture | Should -Match '^win-(x64|arm64)$'
        }
    }

    Describe 'Get-WslcHelperInfo' {
        It 'reads the crane helper version from dependencies.psd1' {
            $helper = Get-WslcHelperInfo -HelperName 'crane'
            $dependencyData = Import-PowerShellDataFile -Path (Join-Path -Path $script:ModuleRoot -ChildPath 'dependencies.psd1')

            $helper.Version | Should -Be ([string]$dependencyData.Helpers['crane'].Version)
        }

        It 'expands the version placeholder in an architecture-specific download URL' {
            $helper = Get-WslcHelperInfo -HelperName 'crane'
            $uri = Resolve-WslcHelperUrl -HelperInfo $helper -Architecture 'win-x64' -Kind Asset

            $uri.AbsoluteUri | Should -Be (
                'https://github.com/google/go-containerregistry/releases/download/v{0}/go-containerregistry_Windows_x86_64.tar.gz' -f $helper.Version
            )
        }

        It 'expands the version placeholder in the checksums URL' {
            $helper = Get-WslcHelperInfo -HelperName 'crane'
            $uri = Resolve-WslcHelperUrl -HelperInfo $helper -Architecture 'win-x64' -Kind Checksums

            $uri.AbsoluteUri | Should -Be (
                'https://github.com/google/go-containerregistry/releases/download/v{0}/checksums.txt' -f $helper.Version
            )
        }
    }

    Describe 'Get-WslcDependencies' {
        BeforeAll {
            function New-WslcTestDependencyFile {
                param(
                    [Parameter(Mandatory)]
                    [string]$ModuleRoot,
                    [Parameter(Mandatory)]
                    [string]$Content
                )

                [void][System.IO.Directory]::CreateDirectory($ModuleRoot)
                [System.IO.File]::WriteAllText((Join-Path -Path $ModuleRoot -ChildPath 'dependencies.psd1'), $Content)
            }
        }

        It 'loads a minimal dependency file with a valid pinned package hash' {
            $validHash = 'a' * 128
            $moduleRoot = Join-Path -Path $TestDrive -ChildPath 'valid-dependencies'
            New-WslcTestDependencyFile -ModuleRoot $moduleRoot -Content @"
@{
    Packages = @{
        'Example.Package' = @{
            Version = '1.0.0'
            Sha512  = '$validHash'
        }
    }
}
"@
            $originalRoot = $script:ModuleRoot
            try {
                $script:ModuleRoot = $moduleRoot
                $dependencies = Get-WslcDependencies

                $dependencies.Packages['Example.Package'].Version | Should -Be '1.0.0'
                $dependencies.Packages['Example.Package'].Sha512 | Should -Be $validHash
            }
            finally {
                $script:ModuleRoot = $originalRoot
            }
        }

        It 'rejects a package entry that does not specify Sha512' {
            $moduleRoot = Join-Path -Path $TestDrive -ChildPath 'missing-sha512'
            New-WslcTestDependencyFile -ModuleRoot $moduleRoot -Content @"
@{
    Packages = @{
        'Example.Package' = @{
            Version = '1.0.0'
        }
    }
}
"@
            $originalRoot = $script:ModuleRoot
            try {
                $script:ModuleRoot = $moduleRoot

                { Get-WslcDependencies } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage ($script:LocalizedData.DependencySha512Missing -f 'Example.Package')
            }
            finally {
                $script:ModuleRoot = $originalRoot
            }
        }

        It 'rejects a package entry with an invalid Sha512 format' {
            $moduleRoot = Join-Path -Path $TestDrive -ChildPath 'invalid-sha512'
            New-WslcTestDependencyFile -ModuleRoot $moduleRoot -Content @"
@{
    Packages = @{
        'Example.Package' = @{
            Version = '1.0.0'
            Sha512  = 'not-a-sha512'
        }
    }
}
"@
            $originalRoot = $script:ModuleRoot
            try {
                $script:ModuleRoot = $moduleRoot

                { Get-WslcDependencies } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage ($script:LocalizedData.DependencySha512Invalid -f 'Example.Package')
            }
            finally {
                $script:ModuleRoot = $originalRoot
            }
        }
    }
}
