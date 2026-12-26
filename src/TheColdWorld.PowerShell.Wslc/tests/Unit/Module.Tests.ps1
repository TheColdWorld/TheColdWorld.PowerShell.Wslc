BeforeAll {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    $script:RootModulePath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psm1'
}

Describe 'Module scaffolding' {
    It 'provides the module manifest and root module' {
        $script:ManifestPath | Should -Exist
        $script:RootModulePath | Should -Exist
    }

    It 'declares the required manifest metadata' {
        $ManifestData = Import-PowerShellDataFile -Path $script:ManifestPath

        $ManifestData.ModuleVersion | Should -Match '^(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)$'
        $ManifestData.RootModule | Should -Be 'TheColdWorld.PowerShell.Wslc.psm1'
        $ManifestData.PowerShellVersion | Should -Be '7.5'
        $ManifestData.CompatiblePSEditions | Should -Be @('Core')
        $ManifestData.PrivateData.PSData.Tags | Should -Contain 'PSEdition_Core'
        $ManifestData.PrivateData.PSData.ProjectUri | Should -Be 'https://github.com/TheColdWorld/TheColdWorld.PowerShell.Wslc'
        $ManifestData.PrivateData.PSData.ReleaseNotes | Should -Not -BeNullOrEmpty
        $ManifestData.FunctionsToExport | Should -Be @(
            'Build-WslcImage'
            'Export-WslcImage'
            'Get-WslcImage'
            'Get-WslContainer'
            'Get-WslcSession'
            'Get-WslcSessionId'
            'Import-WslcImage'
            'Initialize-WslcSdk'
            'New-WslContainer'
            'New-WslcSession'
            'Remove-WslContainer'
            'Set-WslcCacheDirectory'
            'Set-WslcDefaultRepositoryUri'
            'Start-WslContainer'
            'Stop-WslContainer'
            'Stop-WslcSession'
            'Clear-WslcNetwork'
            'Clear-WslcVolume'
            'Connect-WslcNetwork'
            'Disconnect-WslcNetwork'
            'Get-WslcNetwork'
            'Get-WslcVolume'
            'New-WslcNetwork'
            'New-WslcVolume'
            'Remove-WslcNetwork'
            'Remove-WslcVolume'
            'Invoke-WslContainerCommand'
            'Get-WslContainerLog'
            'Get-WslContainerStats'
            'Copy-WslContainerFile'
            'Enter-WslContainer'
            'Get-WslContainerEvent'
            'Remove-WslcImage'
            'New-WslcImageTag'
            'Push-WslcImage'
            'Connect-WslcRegistry'
            'Disconnect-WslcRegistry'
        )
    }

    It 'declares a valid prerelease label when present' {
        $ManifestData = Import-PowerShellDataFile -Path $script:ManifestPath
        $psData = $ManifestData.PrivateData.PSData

        if ($null -ne $psData -and $psData.ContainsKey('Prerelease') -and -not [string]::IsNullOrEmpty([string]$psData.Prerelease)) {
            [string]$psData.Prerelease | Should -Match '^[0-9A-Za-z]+(?:-[0-9A-Za-z]+)*$'
        }
    }

    It 'imports without loading the WSLC SDK' {
        $probePath = Join-Path -Path $TestDrive -ChildPath 'import-probe.ps1'
        $probe = @'
param([string]$ManifestPath)

Import-Module -Name $ManifestPath -Force -ErrorAction Stop

$loadedAssembly = [AppDomain]::CurrentDomain.GetAssemblies() |
    Where-Object { $_.GetName().Name -eq 'wslcsdkcs' }
if ($null -ne $loadedAssembly) {
    exit 1
}
exit 0
'@
        Set-Content -LiteralPath $probePath -Value $probe -Encoding utf8

        $pwshPath = (Get-Process -Id $PID).Path
        & $pwshPath -NoProfile -File $probePath -ManifestPath $script:ManifestPath | Out-Null
        $LASTEXITCODE | Should -Be 0
    }

    It 'declares PowerShell 7.5 as the minimum version in the root module' {
        $script:RootModulePath | Should -Exist
        $content = Get-Content -LiteralPath $script:RootModulePath -Raw
        $content | Should -Match '(?m)^#Requires\s+-Version\s+7\.5\s*$'
    }
}
