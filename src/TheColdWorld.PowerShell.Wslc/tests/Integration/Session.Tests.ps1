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

Describe 'Session integration' {
    It 'creates, tracks, and stops a real session' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $name = 'wslc-integration-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $session = New-WslcSession -Name $name -StoragePath (Join-Path -Path $TestDrive -ChildPath $name) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $session.IsStarted | Should -BeTrue
            $session.Name | Should -Be $name
            Get-WslcSessionId | Should -Be $name
            (Get-WslcSession -Name $name).Name | Should -Be $name
        }
        finally {
            Stop-WslcSession -Session $name -ErrorAction SilentlyContinue
        }

        @(Get-WslcSession -Name $name) | Should -BeNullOrEmpty
    }

    It 'rejects a duplicate session name and keeps the original session tracked' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $name = 'wslc-duplicate-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $session = New-WslcSession -Name $name -StoragePath (Join-Path -Path $TestDrive -ChildPath $name) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $errorRecord = $null
            try {
                $null = New-WslcSession -Name $name -StoragePath (Join-Path -Path $TestDrive -ChildPath ($name + '-2')) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
            }
            catch {
                $errorRecord = $_
            }

            $errorRecord | Should -Not -BeNullOrEmpty
            $errorRecord.Exception | Should -BeOfType ([System.InvalidOperationException])
            $errorRecord.Exception.Message | Should -BeLike ('*{0}*' -f $name)
            (Get-WslcSession -Name $name).Name | Should -Be $name
            $session.IsDisposed | Should -BeFalse
        }
        finally {
            Stop-WslcSession -Session $name -ErrorAction SilentlyContinue
        }

        @(Get-WslcSession -Name $name) | Should -BeNullOrEmpty
    }

    It 'stops the default session when no arguments are specified' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $name = 'wslc-default-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $name -StoragePath (Join-Path -Path $TestDrive -ChildPath $name) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Get-WslcSessionId | Should -Be $name

            Stop-WslcSession

            @(Get-WslcSession -Name $name) | Should -BeNullOrEmpty
        }
        finally {
            Stop-WslcSession -Session $name -ErrorAction SilentlyContinue
        }
    }

    It 'stops every tracked session with -All' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $firstName = 'wslc-all-a-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $secondName = 'wslc-all-b-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $firstName -StoragePath (Join-Path -Path $TestDrive -ChildPath $firstName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        $null = New-WslcSession -Name $secondName -StoragePath (Join-Path -Path $TestDrive -ChildPath $secondName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Stop-WslcSession -All

            @(Get-WslcSession -Name $firstName, $secondName) | Should -BeNullOrEmpty
        }
        finally {
            Stop-WslcSession -Session $firstName, $secondName -ErrorAction SilentlyContinue
        }
    }

    It 'rejects a session name that cannot be used as a file name' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $invalidName = 'wslc-invalid-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + ':bad'
        $errorRecord = $null
        try {
            $null = New-WslcSession -Name $invalidName -StoragePath (Join-Path -Path $TestDrive -ChildPath $invalidName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        }
        catch {
            $errorRecord = $_
        }

        $errorRecord | Should -Not -BeNullOrEmpty
        $errorRecord.Exception | Should -BeOfType ([System.ArgumentException])
        $errorRecord.Exception.Message | Should -BeLike ('*{0}*' -f $invalidName)
        @(Get-WslcSession -Name $invalidName) | Should -BeNullOrEmpty
    }
}
