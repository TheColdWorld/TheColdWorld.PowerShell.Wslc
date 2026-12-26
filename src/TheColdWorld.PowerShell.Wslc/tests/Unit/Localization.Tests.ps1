BeforeAll {
    $script:ModuleName = 'TheColdWorld.PowerShell.Wslc'
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
}

Describe 'Localized message strings' {
    BeforeAll {
        $script:English = Import-PowerShellDataFile -LiteralPath (Join-Path -Path $script:ModuleDirectory -ChildPath 'en-US' -AdditionalChildPath 'module.strings.psd1')
        $script:Chinese = Import-PowerShellDataFile -LiteralPath (Join-Path -Path $script:ModuleDirectory -ChildPath 'zh-CN' -AdditionalChildPath 'module.strings.psd1')
    }

    It 'has identical message keys in en-US and zh-CN' {
        $englishKeys = @($script:English.Keys | Sort-Object)
        $chineseKeys = @($script:Chinese.Keys | Sort-Object)
        $chineseKeys | Should -Be $englishKeys
    }

    It 'has a non-empty value for every key in both cultures' {
        foreach ($key in $script:English.Keys) {
            [string]$script:English[$key] | Should -Not -BeNullOrEmpty
            [string]$script:Chinese[$key] | Should -Not -BeNullOrEmpty
        }
    }
}
