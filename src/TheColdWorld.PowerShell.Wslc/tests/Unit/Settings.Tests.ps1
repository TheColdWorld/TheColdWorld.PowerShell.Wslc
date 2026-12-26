BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'ConvertFrom-WslcSize' {
        It 'parses binary size units' {
            ConvertFrom-WslcSize -Value '1GB' | Should -Be 1073741824
            ConvertFrom-WslcSize -Value '512MB' | Should -Be 536870912
            ConvertFrom-WslcSize -Value '1024KB' | Should -Be 1048576
            ConvertFrom-WslcSize -Value '2TB' | Should -Be 2199023255552
        }

        It 'parses a bare byte count' {
            ConvertFrom-WslcSize -Value '1048576' | Should -Be 1048576
        }

        It 'rejects invalid sizes' {
            { ConvertFrom-WslcSize -Value '1.5GB' } | Should -Throw
            { ConvertFrom-WslcSize -Value '512KB' } | Should -Throw
            { ConvertFrom-WslcSize -Value '0' } | Should -Throw
            { ConvertFrom-WslcSize -Value '-1GB' } | Should -Throw
            { ConvertFrom-WslcSize -Value '1XB' } | Should -Throw
        }
    }

    Describe 'ConvertFrom-WslcSettingsYaml' {
        It 'reads session entries and strips comments and quotes' {
            $content = @(
                '# wslc settings'
                'session:'
                '  cpuCount: 4 # inline comment'
                '  memorySize: "8GB"'
                '  storagePath: "D:\wslc-data"'
                '  hostLoopback: host.wslc.internal'
                '  idleTimeout: 60'
                '  defaultBindingAddress: 127.0.0.1'
                'credentialStore:'
                '  store: none'
            )

            $result = ConvertFrom-WslcSettingsYaml -Content $content

            $result['cpuCount'] | Should -Be '4'
            $result['memorySize'] | Should -Be '8GB'
            $result['storagePath'] | Should -Be 'D:\wslc-data'
            $result['hostLoopback'] | Should -Be 'host.wslc.internal'
            $result['idleTimeout'] | Should -Be '60'
            $result['defaultBindingAddress'] | Should -Be '127.0.0.1'
            $result.ContainsKey('credentialStore') | Should -BeFalse
        }

        It 'preserves colons in an unquoted value' {
            $result = ConvertFrom-WslcSettingsYaml -Content @(
                'session:'
                '  storagePath: C:\wslc-data'
            )

            $result['storagePath'] | Should -Be 'C:\wslc-data'
        }

        It 'rejects a tab-indented child entry' {
            $content = @(
                'session:'
                "`tcpuCount: 4"
            )

            { ConvertFrom-WslcSettingsYaml -Content $content } | Should -Throw
        }

        It 'rejects an indented entry without a parent section' {
            $content = @(
                'cpuCount: 4'
                '  memorySize: 8GB'
            )

            { ConvertFrom-WslcSettingsYaml -Content $content } | Should -Throw
        }

        It 'rejects a line without a key separator' {
            $content = @(
                'session:'
                '  cpuCount 4'
            )

            { ConvertFrom-WslcSettingsYaml -Content $content } | Should -Throw
        }
    }

    Describe 'Read-WslcSessionSettings' {
        BeforeEach {
            $script:OriginalLocalAppData = $env:LOCALAPPDATA
            $env:LOCALAPPDATA = Join-Path -Path $TestDrive -ChildPath 'localappdata'
            Mock Get-WslcDefaultMemorySizeInMB { 2048 }
        }

        AfterEach {
            $env:LOCALAPPDATA = $script:OriginalLocalAppData
        }

        It 'uses built-in defaults when the settings file is missing' {
            $settingsPath = Join-Path -Path $TestDrive -ChildPath 'missing-settings.yaml'
            $settingsWarnings = $null

            $result = Read-WslcSessionSettings -Path $settingsPath -WarningVariable settingsWarnings -WarningAction SilentlyContinue

            $result.CpuCount | Should -Be ([System.Environment]::ProcessorCount)
            $result.MemorySizeInMB | Should -Be 2048
            $result.MaxStorageSize | Should -Be ([uint64]1099511627776)
            $result.StoragePath | Should -Be $env:LOCALAPPDATA
            $result.HostLoopback | Should -Be 'host.wslc.internal'
            $result.IdleTimeout | Should -Be ([System.TimeSpan]::FromSeconds(30))
            $settingsWarnings | Should -BeNullOrEmpty
        }

        It 'reads session values from the settings file' {
            $storageRoot = Join-Path -Path $TestDrive -ChildPath 'session-storage'
            $settingsPath = Join-Path -Path $TestDrive -ChildPath 'settings.yaml'
            @(
                'session:'
                '  cpuCount: 4'
                '  memorySize: 8GB'
                '  maxStorageSize: 500GB'
                "  storagePath: $storageRoot"
                '  hostLoopback: none'
                '  idleTimeout: 60'
            ) | Set-Content -LiteralPath $settingsPath -Encoding utf8
            $settingsWarnings = $null

            $result = Read-WslcSessionSettings -Path $settingsPath -WarningVariable settingsWarnings -WarningAction SilentlyContinue

            $result.CpuCount | Should -Be 4
            $result.MemorySizeInMB | Should -Be 8192
            $result.MaxStorageSize | Should -Be ([uint64]536870912000)
            $result.StoragePath | Should -Be ([System.IO.Path]::GetFullPath($storageRoot))
            $result.HostLoopback | Should -BeNullOrEmpty
            $result.IdleTimeout | Should -Be ([System.TimeSpan]::FromSeconds(60))
            $settingsWarnings | Should -BeNullOrEmpty
        }

        It 'falls back to defaults for literal default values and unknown keys' {
            $settingsPath = Join-Path -Path $TestDrive -ChildPath 'defaults.yaml'
            @(
                'session:'
                '  cpuCount: default'
                '  memorySize: default'
                '  maxStorageSize: default'
                '  storagePath: default'
                '  hostLoopback: default'
                '  idleTimeout: default'
                '  defaultBindingAddress: 127.0.0.1'
                '  credentialStore: none'
            ) | Set-Content -LiteralPath $settingsPath -Encoding utf8
            $settingsWarnings = $null

            $result = Read-WslcSessionSettings -Path $settingsPath -WarningVariable settingsWarnings -WarningAction SilentlyContinue

            $result.CpuCount | Should -Be ([System.Environment]::ProcessorCount)
            $result.MemorySizeInMB | Should -Be 2048
            $result.MaxStorageSize | Should -Be ([uint64]1099511627776)
            $result.StoragePath | Should -Be $env:LOCALAPPDATA
            $result.HostLoopback | Should -Be 'host.wslc.internal'
            $result.IdleTimeout | Should -Be ([System.TimeSpan]::FromSeconds(30))
            $settingsWarnings | Should -BeNullOrEmpty
        }

        It 'warns and uses the default for an invalid value while keeping valid keys' {
            $settingsPath = Join-Path -Path $TestDrive -ChildPath 'invalid-values.yaml'
            @(
                'session:'
                '  cpuCount: 0'
                '  memorySize: 1KB'
                '  idleTimeout: 60'
            ) | Set-Content -LiteralPath $settingsPath -Encoding utf8
            $settingsWarnings = $null

            $result = Read-WslcSessionSettings -Path $settingsPath -WarningVariable settingsWarnings -WarningAction SilentlyContinue
            $warningText = $settingsWarnings -join [Environment]::NewLine

            $result.CpuCount | Should -Be ([System.Environment]::ProcessorCount)
            $result.MemorySizeInMB | Should -Be 2048
            $result.IdleTimeout | Should -Be ([System.TimeSpan]::FromSeconds(60))
            $warningText | Should -Match 'session\.cpuCount'
            $warningText | Should -Match 'session\.memorySize'
        }

        It 'warns and returns all defaults when the settings file is invalid YAML' {
            $settingsPath = Join-Path -Path $TestDrive -ChildPath 'invalid-yaml.yaml'
            @(
                'session:'
                "`tcpuCount: 4"
            ) | Set-Content -LiteralPath $settingsPath -Encoding utf8
            $settingsWarnings = $null

            $result = Read-WslcSessionSettings -Path $settingsPath -WarningVariable settingsWarnings -WarningAction SilentlyContinue
            $warningText = $settingsWarnings -join [Environment]::NewLine

            $result.CpuCount | Should -Be ([System.Environment]::ProcessorCount)
            $result.MemorySizeInMB | Should -Be 2048
            $result.MaxStorageSize | Should -Be ([uint64]1099511627776)
            $result.StoragePath | Should -Be $env:LOCALAPPDATA
            $result.HostLoopback | Should -Be 'host.wslc.internal'
            $result.IdleTimeout | Should -Be ([System.TimeSpan]::FromSeconds(30))
            @($settingsWarnings).Count | Should -Be 1
            $warningText | Should -Match ([regex]::Escape($settingsPath))
        }
    }
}
