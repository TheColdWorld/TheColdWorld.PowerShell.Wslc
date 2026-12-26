# Online integration test suite. These tests require internet access to pull an image from Docker Hub
# and to download the crane helper from GitHub.
# Run explicitly with: ./src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1 -Path ./src/TheColdWorld.PowerShell.Wslc/tests/Online

BeforeAll {
    $script:SkipReason = $null

    if (-not $IsWindows) {
        $script:SkipReason = 'Online integration tests require Windows.'
    }
    elseif (-not [System.Environment]::Is64BitProcess) {
        $script:SkipReason = 'Online integration tests require a 64-bit PowerShell process.'
    }
    elseif ($null -eq (Get-Command -Name 'wslc.exe' -ErrorAction SilentlyContinue)) {
        $script:SkipReason = 'wslc.exe is not available. Install WSL container support before running online integration tests.'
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
            $client = $null
            $response = $null
            try {
                $client = [System.Net.Http.HttpClient]::new()
                $client.Timeout = [System.TimeSpan]::FromSeconds(15)
                $response = $client.GetAsync('https://registry-1.docker.io/v2/').GetAwaiter().GetResult()
            }
            catch {
                $script:SkipReason = 'Internet access is required to pull an image from Docker Hub: {0}' -f $_.Exception.Message
            }
            finally {
                if ($null -ne $response) {
                    $response.Dispose()
                }
                if ($null -ne $client) {
                    $client.Dispose()
                }
            }
        }

        if ($null -eq $script:SkipReason) {
            $client = $null
            $response = $null
            try {
                $client = [System.Net.Http.HttpClient]::new()
                $client.Timeout = [System.TimeSpan]::FromSeconds(15)
                $response = $client.GetAsync('https://github.com/google/go-containerregistry/releases').GetAwaiter().GetResult()
                if (-not $response.IsSuccessStatusCode) {
                    $script:SkipReason = 'The crane helper download source on GitHub returned HTTP status {0}.' -f [int]$response.StatusCode
                }
            }
            catch {
                $script:SkipReason = 'Internet access to GitHub is required to download the crane helper: {0}' -f $_.Exception.Message
            }
            finally {
                if ($null -ne $response) {
                    $response.Dispose()
                }
                if ($null -ne $client) {
                    $client.Dispose()
                }
            }
        }
    }
}

Describe 'Online image pull' {
    It 'pulls alpine:3.20 from Docker Hub and lists it for the target session' {
        if ($null -ne $script:SkipReason) {
            Set-ItResult -Skipped -Because $script:SkipReason
            return
        }

        $sessionName = 'wslc-online-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $null = New-WslcSession -Name $sessionName -StoragePath (Join-Path -Path $TestDrive -ChildPath $sessionName) -MemorySizeInMB 1024 -Timeout ([System.TimeSpan]::FromMinutes(5))
        try {
            $imported = Import-WslcImage -Image 'alpine:3.20' -Session $sessionName -PassThru -ErrorAction Stop
            $imported | Should -Not -BeNullOrEmpty
            @(Get-WslcImage -Session $sessionName).Name | Should -Contain 'alpine:3.20'
        }
        finally {
            Stop-WslcSession -Session $sessionName -ErrorAction SilentlyContinue
        }
    }
}
