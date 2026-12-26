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

        if ($null -eq $script:SkipReason) {
            $script:ImageArchive = Join-Path -Path $TestDrive -ChildPath 'ubuntu-image.tar'
            & wslc.exe save ubuntu:latest -o $script:ImageArchive | Out-Null
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $script:ImageArchive)) {
                $script:SkipReason = 'The default wslc session does not provide the ubuntu:latest image.'
            }
        }
    }
}

AfterAll {
    if ($null -ne $script:ImageArchive -and (Test-Path -LiteralPath $script:ImageArchive)) {
        Remove-Item -LiteralPath $script:ImageArchive -Force -ErrorAction SilentlyContinue
    }
}

Describe 'Image integration' {
    It 'imports an image archive and lists it for the target session' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-image-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $otherSessionName = 'wslc-image-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $imported = Import-WslcImage -Path $script:ImageArchive -Session $sessionName -PassThru -ErrorAction Stop
            @($imported).Name | Should -Contain 'ubuntu:latest'
            @(Get-WslcImage -Session $sessionName).Name | Should -Contain 'ubuntu:latest'

            Stop-WslcSession -Session $sessionName -ErrorAction Stop
            $null = New-WslcSession -Name $otherSessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $otherSessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
            @(Get-WslcImage -Session $otherSessionName).Name | Should -Not -Contain 'ubuntu:latest'
        }
        finally {
            Stop-WslcSession -Session $sessionName, $otherSessionName -ErrorAction SilentlyContinue
        }
    }

    It 'exports an image to a non-empty archive' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-export-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $exportPath = Join-Path -Path $TestDrive -ChildPath ('export-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.tar')
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -Session $sessionName -ErrorAction Stop

            $archive = Export-WslcImage -Image 'ubuntu:latest' -Path $exportPath -Session $sessionName -ErrorAction Stop
            $archive | Should -Not -BeNullOrEmpty
            Test-Path -LiteralPath $exportPath | Should -BeTrue
            (Get-Item -LiteralPath $exportPath).Length | Should -BeGreaterThan 0
        }
        finally {
            if (Test-Path -LiteralPath $exportPath) {
                Remove-Item -LiteralPath $exportPath -Force -ErrorAction SilentlyContinue
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'round-trips an exported archive under a new image name' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-roundtrip-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $exportPath = Join-Path -Path $TestDrive -ChildPath ('roundtrip-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.tar')
        $imageName = 'roundtrip-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + ':latest'
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -Session $sessionName -ErrorAction Stop
            $null = Export-WslcImage -Image 'ubuntu:latest' -Path $exportPath -Session $sessionName -ErrorAction Stop

            $imported = Import-WslcImage -Path $exportPath -ImageName $imageName -Session $sessionName -PassThru -ErrorAction Stop
            @($imported).Name | Should -Contain $imageName
            @(Get-WslcImage -Session $sessionName).Name | Should -Contain $imageName
        }
        finally {
            if (Test-Path -LiteralPath $exportPath) {
                Remove-Item -LiteralPath $exportPath -Force -ErrorAction SilentlyContinue
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }
}
