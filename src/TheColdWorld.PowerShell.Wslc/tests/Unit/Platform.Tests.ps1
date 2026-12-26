BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'Assert-WslcPlatform' {
        It 'accepts a supported platform' {
            Mock Test-WslcWindowsPlatform { return $true }
            Mock Test-Wslc64BitPlatform { return $true }

            { Assert-WslcPlatform } | Should -Not -Throw
        }

        It 'rejects a non-Windows platform with the localized message' {
            Mock Test-WslcWindowsPlatform { return $false }
            Mock Test-Wslc64BitPlatform { return $true }

            $caught = $null
            try {
                Assert-WslcPlatform
            }
            catch {
                $caught = $_.Exception
            }

            $caught | Should -BeOfType [System.PlatformNotSupportedException]
            $caught.Message | Should -Be $script:LocalizedData.PlatformWindowsOnly
            Should -Invoke Test-Wslc64BitPlatform -Times 0 -Exactly
        }

        It 'rejects a non-64-bit platform with the localized message' {
            Mock Test-WslcWindowsPlatform { return $true }
            Mock Test-Wslc64BitPlatform { return $false }

            $caught = $null
            try {
                Assert-WslcPlatform
            }
            catch {
                $caught = $_.Exception
            }

            $caught | Should -BeOfType [System.PlatformNotSupportedException]
            $caught.Message | Should -Be $script:LocalizedData.Platform64BitOnly
        }
    }

    Describe 'Initialize-WslcSdkInternal' {
        It 'rejects an unsupported platform before downloading the SDK' {
            Mock Test-WslcWindowsPlatform { return $false }
            Mock Test-Wslc64BitPlatform { return $true }
            Mock Save-WslcSdkPackage { throw 'The SDK package should not be downloaded.' }

            $caught = $null
            try {
                Initialize-WslcSdkInternal -CacheDirectory (Join-Path -Path $TestDrive -ChildPath 'cache')
            }
            catch {
                $caught = $_.Exception
            }

            $caught | Should -BeOfType [System.PlatformNotSupportedException]
            $caught.Message | Should -Be $script:LocalizedData.PlatformWindowsOnly
            Should -Invoke Save-WslcSdkPackage -Times 0 -Exactly
        }
    }
}
