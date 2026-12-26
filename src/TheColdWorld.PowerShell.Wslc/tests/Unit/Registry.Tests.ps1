BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    Describe 'ConvertTo-WslcRegistryHost' {
        It 'normalizes Docker Hub aliases to index.docker.io' {
            ConvertTo-WslcRegistryHost -Registry 'docker.io' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry 'index.docker.io' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry 'registry-1.docker.io' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry 'REGISTRY-1.DOCKER.IO' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry 'DOCKER.IO' | Should -Be 'index.docker.io'
        }

        It 'uses index.docker.io when the registry is omitted or blank' {
            ConvertTo-WslcRegistryHost | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry '' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry '   ' | Should -Be 'index.docker.io'
        }

        It 'keeps other registry hosts and ports' {
            ConvertTo-WslcRegistryHost -Registry 'ghcr.io' | Should -Be 'ghcr.io'
            ConvertTo-WslcRegistryHost -Registry 'Registry.Example.com:5000' | Should -Be 'registry.example.com:5000'
            ConvertTo-WslcRegistryHost -Registry 'localhost:5000' | Should -Be 'localhost:5000'
        }

        It 'strips a scheme and path from a registry URL' {
            ConvertTo-WslcRegistryHost -Registry 'https://index.docker.io/v1/' | Should -Be 'index.docker.io'
            ConvertTo-WslcRegistryHost -Registry 'https://registry.example.com/team' | Should -Be 'registry.example.com'
        }

        It 'throws RegistryNameInvalid for an invalid registry name' {
            $expected = $script:LocalizedData.RegistryNameInvalid -f 'bad registry'
            { ConvertTo-WslcRegistryHost -Registry 'bad registry' } |
                Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage ('*' + $expected + '*')
        }
    }

    Describe 'Invoke-WslcNativeProcess standard input' {
        It 'writes UTF-8 without a BOM and terminates the input with a single LF' {
            $probePath = Join-Path -Path $TestDrive -ChildPath 'stdin-probe.ps1'
            $probe = @(
                '$stream = [Console]::OpenStandardInput()'
                '$memory = [System.IO.MemoryStream]::new()'
                '$stream.CopyTo($memory)'
                '[Console]::Out.Write([System.BitConverter]::ToString($memory.ToArray()))'
            ) -join [Environment]::NewLine
            [System.IO.File]::WriteAllText($probePath, $probe)
            $pwshPath = (Get-Process -Id $PID).Path
            $inputText = 'p' + [char]0xe4 + 'ssw' + [char]0xf6 + 'rd'

            $result = Invoke-WslcNativeProcess -FilePath $pwshPath -ArgumentList @('-NoLogo', '-NoProfile', '-File', $probePath) -StandardInput $inputText

            $result.ExitCode | Should -Be 0
            $result.StandardOutput.Trim() | Should -Be '70-C3-A4-73-73-77-C3-B6-72-64-0A'
        }
    }

    Describe 'Invoke-WslcCraneLogin' {
        BeforeEach {
            $script:LoginPassword = 's3cret-password'
            $script:LoginSecureString = [System.Security.SecureString]::new()
            foreach ($character in $script:LoginPassword.ToCharArray()) {
                $script:LoginSecureString.AppendChar($character)
            }
            $script:LoginSecureString.MakeReadOnly()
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
            Mock Get-WslcCraneExecutable { 'crane.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'logs in through crane with the password on standard input' {
            $result = Invoke-WslcCraneLogin -Registry 'docker.io' -UserName 'alice' -Password $script:LoginSecureString

            $result.Registry | Should -Be 'index.docker.io'
            $result.UserName | Should -Be 'alice'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'crane.exe' -and
                $ArgumentList.Count -eq 6 -and
                $ArgumentList[0] -eq 'auth' -and
                $ArgumentList[1] -eq 'login' -and
                $ArgumentList[2] -eq 'index.docker.io' -and
                $ArgumentList[3] -eq '-u' -and
                $ArgumentList[4] -eq 'alice' -and
                $ArgumentList[5] -eq '--password-stdin' -and
                $ArgumentList -notcontains '-p' -and
                $ArgumentList -notcontains '--password' -and
                -not ($ArgumentList -contains 's3cret-password') -and
                $StandardInput -eq 's3cret-password' -and
                $Environment.Count -eq 0
            }
            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://index.docker.io/v2/' -and
                -not $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            Should -Invoke Get-WslcCraneExecutable -Times 1 -ParameterFilter {
                -not $ProxySettings.Enabled
            }
        }

        It 'resolves the proxy for the registry and passes the proxy environment to crane download and login' {
            $script:LoginProxySettings = [pscustomobject]@{
                Enabled    = $true
                Source     = 'Explicit'
                HttpProxy  = 'http://proxy.example.com:8080'
                HttpsProxy = 'http://proxy.example.com:8080'
                NoProxy    = $null
            }
            Mock Resolve-WslcProxy { return $script:LoginProxySettings }
            Mock Get-WslcProxyEnvironment { @{ HTTP_PROXY = 'http://proxy.example.com:8080'; HTTPS_PROXY = 'http://proxy.example.com:8080' } }

            Invoke-WslcCraneLogin -Registry 'registry.example.com' -UserName 'alice' -Password $script:LoginSecureString -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://registry.example.com/v2/' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
            Should -Invoke Get-WslcCraneExecutable -Times 1 -ParameterFilter {
                $ProxySettings.Enabled -and
                $ProxySettings.HttpsProxy -eq 'http://proxy.example.com:8080'
            }
            Should -Invoke Get-WslcProxyEnvironment -Times 1 -ParameterFilter {
                $ProxySettings.Enabled -and
                $ProxySettings.HttpsProxy -eq 'http://proxy.example.com:8080'
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $Environment['HTTP_PROXY'] -eq 'http://proxy.example.com:8080' -and
                $Environment['HTTPS_PROXY'] -eq 'http://proxy.example.com:8080' -and
                $StandardInput -eq 's3cret-password'
            }
        }

        It 'bypasses a system proxy when NoProxy is specified' {
            Mock Resolve-WslcProxy {
                if ($NoProxy) {
                    return [pscustomobject]@{ Enabled = $false; Source = 'NoProxy'; HttpProxy = $null; HttpsProxy = $null; NoProxy = $null }
                }
                return [pscustomobject]@{ Enabled = $true; Source = 'System'; HttpProxy = 'http://system.example.com:8080'; HttpsProxy = 'http://system.example.com:8080'; NoProxy = $null }
            }

            Invoke-WslcCraneLogin -Registry 'docker.io' -UserName 'alice' -Password $script:LoginSecureString -NoProxy

            Should -Invoke Resolve-WslcProxy -Times 1 -ParameterFilter {
                $TargetUrl -eq 'https://index.docker.io/v2/' -and
                $NoProxy -and
                [string]::IsNullOrEmpty($Proxy)
            }
            Should -Invoke Get-WslcCraneExecutable -Times 1 -ParameterFilter {
                -not $ProxySettings.Enabled
            }
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $Environment.Count -eq 0
            }
        }

        It 'does not write the password to verbose output' {
            $output = @(Invoke-WslcCraneLogin -Registry 'registry.example.com' -UserName 'alice' -Password $script:LoginSecureString -Verbose 4>&1)

            ($output | Out-String) | Should -Not -Match [regex]::Escape($script:LoginPassword)
        }

        It 'throws RegistryLoginFailed without exposing the password' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'unauthorized' }
            }
            $expected = $script:LocalizedData.RegistryLoginFailed -f 'index.docker.io', 'crane exited with code 1: unauthorized'

            $caught = $null
            try {
                Invoke-WslcCraneLogin -Registry 'docker.io' -UserName 'alice' -Password $script:LoginSecureString
            }
            catch {
                $caught = $_
            }

            $caught | Should -Not -BeNullOrEmpty
            $caught.Exception | Should -BeOfType [System.InvalidOperationException]
            $caught.Exception.Message | Should -Be $expected
            $caught.Exception.Message | Should -Not -Match [regex]::Escape($script:LoginPassword)
        }

        It 'redacts the password if crane repeats it in an error' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = "invalid password 's3cret-password'" }
            }

            $caught = $null
            try {
                Invoke-WslcCraneLogin -Registry 'docker.io' -UserName 'alice' -Password $script:LoginSecureString
            }
            catch {
                $caught = $_
            }

            $caught.Exception.Message | Should -Not -Match [regex]::Escape($script:LoginPassword)
            $caught.Exception.Message | Should -Match '\*\*\*'
        }

        It 'requires a user name and password' {
            { Invoke-WslcCraneLogin -Registry 'docker.io' -UserName '' -Password $script:LoginSecureString } |
                Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage $script:LocalizedData.RegistryCredentialRequired
            { Invoke-WslcCraneLogin -Registry 'docker.io' -UserName 'alice' -Password $null } |
                Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage $script:LocalizedData.RegistryCredentialRequired
        }
    }

    Describe 'Invoke-WslcCraneLogout' {
        BeforeEach {
            Mock Get-WslcCraneExecutable { 'crane.exe' }
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 0; StandardOutput = ''; StandardError = '' }
            }
        }

        It 'logs out through crane after normalizing the registry' {
            $result = Invoke-WslcCraneLogout -Registry 'docker.io'

            $result.Registry | Should -Be 'index.docker.io'
            Should -Invoke Invoke-WslcNativeProcess -Times 1 -ParameterFilter {
                $FilePath -eq 'crane.exe' -and
                $ArgumentList.Count -eq 3 -and
                $ArgumentList[0] -eq 'auth' -and
                $ArgumentList[1] -eq 'logout' -and
                $ArgumentList[2] -eq 'index.docker.io'
            }
        }

        It 'throws RegistryLogoutFailed when crane fails' {
            Mock Invoke-WslcNativeProcess {
                return [pscustomobject]@{ ExitCode = 1; StandardOutput = ''; StandardError = 'logout boom' }
            }
            $expected = $script:LocalizedData.RegistryLogoutFailed -f 'registry.example.com', 'crane exited with code 1: logout boom'

            { Invoke-WslcCraneLogout -Registry 'registry.example.com' } |
                Should -Throw -ExceptionType ([System.InvalidOperationException]) -ExpectedMessage $expected
        }
    }

    Describe 'Connect-WslcRegistry' {
        BeforeEach {
            $script:CredentialPassword = 's3cret-password'
            $script:CredentialSecureString = [System.Security.SecureString]::new()
            foreach ($character in $script:CredentialPassword.ToCharArray()) {
                $script:CredentialSecureString.AppendChar($character)
            }
            $script:CredentialSecureString.MakeReadOnly()
            Mock Assert-WslcPlatform {}
            Mock Invoke-WslcCraneLogin {
                return [pscustomobject]@{ Registry = $Registry; UserName = $UserName }
            }
        }

        It 'uses index.docker.io by default and reads a PSCredential' {
            $credential = [System.Management.Automation.PSCredential]::new('alice', $script:CredentialSecureString)

            Connect-WslcRegistry -Credential $credential

            Should -Invoke Invoke-WslcCraneLogin -Times 1 -ParameterFilter {
                $Registry -eq 'index.docker.io' -and
                $UserName -eq 'alice' -and
                $Password -is [System.Security.SecureString] -and
                [System.Net.NetworkCredential]::new('', $Password).Password -eq 's3cret-password'
            }
        }

        It 'normalizes docker.io and accepts user name and password parameters' {
            Connect-WslcRegistry -Registry 'docker.io' -UserName 'alice' -Password $script:CredentialSecureString

            Should -Invoke Invoke-WslcCraneLogin -Times 1 -ParameterFilter {
                $Registry -eq 'index.docker.io' -and $UserName -eq 'alice'
            }
        }

        It 'normalizes registry-1.docker.io to index.docker.io' {
            Connect-WslcRegistry -Registry 'registry-1.docker.io' -UserName 'alice' -Password $script:CredentialSecureString

            Should -Invoke Invoke-WslcCraneLogin -Times 1 -ParameterFilter {
                $Registry -eq 'index.docker.io'
            }
        }

        It 'forwards an explicit proxy to the crane login' {
            Connect-WslcRegistry -Registry 'registry.example.com' -UserName 'alice' -Password $script:CredentialSecureString -Proxy 'http://proxy.example.com:8080'

            Should -Invoke Invoke-WslcCraneLogin -Times 1 -ParameterFilter {
                $Registry -eq 'registry.example.com' -and
                $Proxy -eq 'http://proxy.example.com:8080' -and
                -not $NoProxy
            }
        }

        It 'forwards NoProxy to the crane login' {
            Connect-WslcRegistry -Registry 'registry.example.com' -UserName 'alice' -Password $script:CredentialSecureString -NoProxy

            Should -Invoke Invoke-WslcCraneLogin -Times 1 -ParameterFilter {
                $Registry -eq 'registry.example.com' -and $NoProxy
            }
        }

        It 'returns a login summary without the password when PassThru is specified' {
            $result = Connect-WslcRegistry -Registry 'registry.example.com' -UserName 'alice' -Password $script:CredentialSecureString -PassThru

            $result.Registry | Should -Be 'registry.example.com'
            $result.UserName | Should -Be 'alice'
            $result.PSObject.Properties.Name | Should -Not -Contain 'Password'
            ($result | Out-String) | Should -Not -Match [regex]::Escape($script:CredentialPassword)
        }

        It 'does not call crane when WhatIf is used' {
            Mock Invoke-WslcNativeProcess { throw 'crane must not run when WhatIf is used' }

            Connect-WslcRegistry -Registry 'registry.example.com' -UserName 'alice' -Password $script:CredentialSecureString -WhatIf

            Should -Invoke Invoke-WslcCraneLogin -Times 0
            Should -Invoke Invoke-WslcNativeProcess -Times 0
        }

        It 'returns no output when PassThru is omitted' {
            $result = @(Connect-WslcRegistry -Registry 'registry.example.com' -UserName 'alice' -Password $script:CredentialSecureString)

            $result | Should -BeNullOrEmpty
        }

        It 'requires a user name in a PSCredential' {
            $credential = [System.Management.Automation.PSCredential]::new('   ', $script:CredentialSecureString)

            { Connect-WslcRegistry -Credential $credential } |
                Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage ('*' + $script:LocalizedData.RegistryCredentialRequired + '*')
            Should -Invoke Invoke-WslcCraneLogin -Times 0
        }

        It 'rejects an invalid registry name' {
            $expected = $script:LocalizedData.RegistryNameInvalid -f 'bad registry'

            { Connect-WslcRegistry -Registry 'bad registry' -UserName 'alice' -Password $script:CredentialSecureString } |
                Should -Throw -ExceptionType ([System.ArgumentException]) -ExpectedMessage ('*' + $expected + '*')
            Should -Invoke Invoke-WslcCraneLogin -Times 0
        }
    }

    Describe 'Disconnect-WslcRegistry' {
        BeforeEach {
            Mock Assert-WslcPlatform {}
            Mock Invoke-WslcCraneLogout {
                return [pscustomobject]@{ Registry = $Registry }
            }
        }

        It 'uses index.docker.io by default' {
            Disconnect-WslcRegistry

            Should -Invoke Invoke-WslcCraneLogout -Times 1 -ParameterFilter { $Registry -eq 'index.docker.io' }
        }

        It 'normalizes docker.io and returns a summary when PassThru is specified' {
            $result = Disconnect-WslcRegistry -Registry 'docker.io' -PassThru

            $result.Registry | Should -Be 'index.docker.io'
            Should -Invoke Invoke-WslcCraneLogout -Times 1 -ParameterFilter { $Registry -eq 'index.docker.io' }
        }

        It 'normalizes registry-1.docker.io' {
            $result = Disconnect-WslcRegistry -Registry 'registry-1.docker.io' -PassThru

            $result.Registry | Should -Be 'index.docker.io'
            Should -Invoke Invoke-WslcCraneLogout -Times 1 -ParameterFilter { $Registry -eq 'index.docker.io' }
        }

        It 'does not call crane when WhatIf is used' {
            Mock Invoke-WslcNativeProcess { throw 'crane must not run when WhatIf is used' }

            Disconnect-WslcRegistry -Registry 'registry.example.com' -WhatIf

            Should -Invoke Invoke-WslcCraneLogout -Times 0
            Should -Invoke Invoke-WslcNativeProcess -Times 0
        }

        It 'returns no output when PassThru is omitted' {
            $result = @(Disconnect-WslcRegistry -Registry 'registry.example.com')

            $result | Should -BeNullOrEmpty
        }
    }

    Describe 'Registry localization' {
        It 'defines the same message keys for English and Chinese' {
            $english = Import-PowerShellDataFile -LiteralPath (Join-Path -Path $script:ModuleRoot -ChildPath 'en-US' | Join-Path -ChildPath 'module.strings.psd1')
            $chinese = Import-PowerShellDataFile -LiteralPath (Join-Path -Path $script:ModuleRoot -ChildPath 'zh-CN' | Join-Path -ChildPath 'module.strings.psd1')

            @($english.Keys | Sort-Object) | Should -Be @($chinese.Keys | Sort-Object)
        }
    }
}
