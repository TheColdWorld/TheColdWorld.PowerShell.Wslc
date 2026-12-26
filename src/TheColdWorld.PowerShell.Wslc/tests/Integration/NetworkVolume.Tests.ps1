BeforeAll {
    $script:SkipReason = $null

    if (-not $IsWindows) {
        $script:SkipReason = 'Integration tests require Windows.'
    }
    elseif (-not [System.Environment]::Is64BitProcess) {
        $script:SkipReason = 'Integration tests require a 64-bit PowerShell process.'
    }
    elseif ($null -eq (Get-Command -Name 'wslc.exe' -ErrorAction SilentlyContinue)) {
        $script:SkipReason = 'wslc.exe is not available. Install WSL container support before running integration tests.'
    }
    else {
        $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
        $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
        Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
        try {
            Initialize-WslcSdk -ErrorAction Stop
        }
        catch {
            $script:SkipReason = 'The WSLC SDK is unavailable: {0}' -f $_.Exception.Message
        }
    }
}

Describe 'Network and volume integration' {
    It 'creates, lists, inspects, and removes a real network' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-network-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $networkName = 'net-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $created = New-WslcNetwork -Name $networkName -Session $sessionName
            $created.Name | Should -Be $networkName

            (Get-WslcNetwork -Name $networkName -Session $sessionName).Name | Should -Be $networkName

            $inspected = @(Get-WslcNetwork -Name $networkName -Inspect -Session $sessionName)
            $inspected.Count | Should -BeGreaterThan 0

            Remove-WslcNetwork -Name $networkName -Session $sessionName
            @(Get-WslcNetwork -Name $networkName -Session $sessionName) | Should -BeNullOrEmpty
        }
        finally {
            try {
                Remove-WslcNetwork -Name $networkName -Session $sessionName -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'creates, lists, inspects, and removes a real guest volume' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-volume-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $volumeName = 'vol-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $created = New-WslcVolume -Name $volumeName -Session $sessionName
            $created.Name | Should -Be $volumeName

            (Get-WslcVolume -Name $volumeName -Session $sessionName).Name | Should -Be $volumeName

            $inspected = @(Get-WslcVolume -Name $volumeName -Inspect -Session $sessionName)
            $inspected.Count | Should -BeGreaterThan 0

            Remove-WslcVolume -Name $volumeName -Session $sessionName
            @(Get-WslcVolume -Name $volumeName -Session $sessionName) | Should -BeNullOrEmpty
        }
        finally {
            try {
                Remove-WslcVolume -Name $volumeName -Session $sessionName -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'creates, lists, and removes a real vhd volume' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-vhd-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $volumeName = 'vhd-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $created = New-WslcVolume -Name $volumeName -Driver 'vhd' -SizeBytes 67108864 -Session $sessionName
            $created.Name | Should -Be $volumeName

            $listed = @(Get-WslcVolume -Name $volumeName -Session $sessionName)
            $listed.Count | Should -Be 1
            $listed[0].Name | Should -Be $volumeName

            Remove-WslcVolume -Name $volumeName -Session $sessionName
            @(Get-WslcVolume -Name $volumeName -Session $sessionName) | Should -BeNullOrEmpty
        }
        finally {
            try {
                Remove-WslcVolume -Name $volumeName -Session $sessionName -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'prunes unused networks and volumes without error' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-prune-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            { Clear-WslcNetwork -Session $sessionName -ErrorAction Stop } | Should -Not -Throw
            { Clear-WslcVolume -Session $sessionName -ErrorAction Stop } | Should -Not -Throw
            { Clear-WslcVolume -Session $sessionName -All -ErrorAction Stop } | Should -Not -Throw
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }
}
