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

Describe 'Container integration' {
    It 'creates, starts, finds, and removes a real container' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-container-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -ErrorAction Stop
            $container = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Command '/bin/sh', '-c', 'sleep 30' -NoStart
            $container.State | Should -Be 'Created'

            $container | Start-WslContainer
            Start-Sleep -Seconds 1
            $container.State | Should -Be 'Running'

            (Get-WslContainer -Name $containerName).Name | Should -Be $containerName

            Stop-WslContainer -Name $containerName -Remove
            @(Get-WslContainer -Name $containerName) | Should -BeNullOrEmpty
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }


    It 'creates a container in an asynchronous job and materializes it in the caller' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-job-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        $job = $null
        try {
            Import-WslcImage -Path $script:ImageArchive -ErrorAction Stop
            $job = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Command '/bin/sh', '-c', 'sleep 60' -AsJob -NoStart
            Wait-Job -Job $job -Timeout 120 | Out-Null
            $record = @(Receive-Job -Job $job -ErrorAction Stop)[0]
            $record.IsContainerRecord | Should -BeTrue

            $record | Start-WslContainer
            Start-Sleep -Seconds 1
            $container = @(Get-WslContainer -Name $containerName)[0]
            $container.State | Should -Be 'Running'

            Stop-WslContainer -Name $containerName -Remove
            @(Get-WslContainer -Name $containerName) | Should -BeNullOrEmpty
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
            if ($null -ne $job) {
                Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
            }
        }
    }

    It 'enumerates an existing container when the session is recreated' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-enum-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -ErrorAction Stop
            $null = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Command '/bin/sh', '-c', 'sleep 60'
            Stop-WslcSession -Session $sessionName -ErrorAction Stop

            $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
            $found = @(Get-WslContainer -Name $containerName)
            $found.Count | Should -Be 1
            $found[0].State | Should -Be 'Exited'

            Remove-WslContainer -Name $containerName -Force
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'builds an image from a Dockerfile in the session' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-build-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $contextPath = Join-Path -Path $TestDrive -ChildPath 'build-context'
        [void][System.IO.Directory]::CreateDirectory($contextPath)
        Set-Content -LiteralPath (Join-Path -Path $contextPath -ChildPath 'Dockerfile') -Value "FROM ubuntu:latest`nRUN echo hello > /hello.txt`n" -Encoding utf8

        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -ErrorAction Stop
            Build-WslcImage -Context $contextPath -Image 'built-integration:latest' -Progress 'plain' -ErrorAction Stop

            @(Get-WslcImage).Name | Should -Contain 'built-integration:latest'
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'starts, stops, and removes a container without -Remove' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-lifecycle-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -Session $sessionName -ErrorAction Stop
            $container = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Session $sessionName -Command '/bin/sh', '-c', 'sleep 60' -NoStart
            $container.State | Should -Be 'Created'

            Start-WslContainer -Name $containerName -Session $sessionName
            Start-Sleep -Seconds 1
            (Get-WslContainer -Name $containerName -Session $sessionName).State | Should -Be 'Running'

            Stop-WslContainer -Name $containerName -Session $sessionName
            (Get-WslContainer -Name $containerName -Session $sessionName).State | Should -Not -Be 'Running'

            Remove-WslContainer -Name $containerName -Session $sessionName
            @(Get-WslContainer -Name $containerName -Session $sessionName) | Should -BeNullOrEmpty
        }
        finally {
            try {
                Remove-WslContainer -Name $containerName -Session $sessionName -Force -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'rejects removing a running container without -Force' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-remove-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -Session $sessionName -ErrorAction Stop
            $null = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Session $sessionName -Command '/bin/sh', '-c', 'sleep 60'
            Start-Sleep -Seconds 1
            (Get-WslContainer -Name $containerName -Session $sessionName).State | Should -Be 'Running'

            $errorRecord = $null
            try {
                Remove-WslContainer -Name $containerName -Session $sessionName
            }
            catch {
                $errorRecord = $_
            }

            $errorRecord | Should -Not -BeNullOrEmpty
            $errorRecord.Exception | Should -BeOfType ([System.InvalidOperationException])
            $errorRecord.Exception.Message | Should -BeLike ('*{0}*' -f $containerName)
            @(Get-WslContainer -Name $containerName -Session $sessionName).Count | Should -Be 1
        }
        finally {
            try {
                Remove-WslContainer -Name $containerName -Session $sessionName -Force -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }

    It 'stops a container object received from Get-WslContainer through the pipeline' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-pipeline-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $containerName = 'ctr-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            Import-WslcImage -Path $script:ImageArchive -Session $sessionName -ErrorAction Stop
            $null = New-WslContainer -Image 'ubuntu:latest' -Name $containerName -Session $sessionName -Command '/bin/sh', '-c', 'sleep 60'
            Start-Sleep -Seconds 1
            $running = @(Get-WslContainer -Name $containerName -Session $sessionName)
            $running.Count | Should -Be 1
            $running[0].State | Should -Be 'Running'

            $running | Stop-WslContainer

            (Get-WslContainer -Name $containerName -Session $sessionName).State | Should -Not -Be 'Running'
        }
        finally {
            try {
                Remove-WslContainer -Name $containerName -Session $sessionName -Force -ErrorAction Stop
            }
            catch {
            }
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }
}
