BeforeAll {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:SettingsPath = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath 'PSScriptAnalyzerSettings.psd1'))
}

Describe 'PSScriptAnalyzer' {
    It 'reports no error or warning findings for the module' {
        Import-Module -Name PSScriptAnalyzer -ErrorAction Stop

        $findings = @(Invoke-ScriptAnalyzer -Path $script:ModuleDirectory -Recurse -Severity Error, Warning -Settings $script:SettingsPath)
        $findings | Should -BeNullOrEmpty
    }
}
