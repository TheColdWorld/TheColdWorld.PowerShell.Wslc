BeforeAll {
    $script:ModuleName = 'TheColdWorld.PowerShell.Wslc'
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath "$($script:ModuleName).psd1"
    $script:ExportedCommands = @((Import-PowerShellDataFile -Path $script:ManifestPath).FunctionsToExport)
}

Describe 'Localized external help' {
    It 'ships a MAML help file for both cultures' {
        foreach ($culture in @('en-US', 'zh-CN')) {
            (Join-Path -Path $script:ModuleDirectory -ChildPath $culture -AdditionalChildPath "$($script:ModuleName)-help.xml") | Should -Exist
        }
    }

    It 'covers every exported command in both cultures' {
        foreach ($culture in @('en-US', 'zh-CN')) {
            $helpPath = Join-Path -Path $script:ModuleDirectory -ChildPath $culture -AdditionalChildPath "$($script:ModuleName)-help.xml"
            $content = Get-Content -LiteralPath $helpPath -Raw
            foreach ($command in $script:ExportedCommands) {
                $content | Should -Match ("<command:name>{0}</command:name>" -f [regex]::Escape($command))
            }
        }
    }

    It 'declares .EXTERNALHELP in every public command' {
        $publicPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'Public'
        foreach ($command in $script:ExportedCommands) {
            $scriptPath = Join-Path -Path $publicPath -ChildPath "$command.ps1"
            $scriptPath | Should -Exist
            (Get-Content -LiteralPath $scriptPath -Raw) | Should -Match '\.EXTERNALHELP TheColdWorld\.PowerShell\.Wslc-help\.xml'
        }
    }
}
