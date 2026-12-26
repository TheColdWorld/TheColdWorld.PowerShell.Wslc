@{
    RootModule           = 'TheColdWorld.PowerShell.Wslc.psm1'
    ModuleVersion        = '1.0.0'
    GUID                 = '5a5a6f8b-df8d-472c-ad96-f6550e50de98'
    Author               = 'TheColdWorld'
    CompanyName          = 'TheColdWorld'
    Copyright            = 'Copyright (c) 2026 TheColdWorld'
    Description          = 'PowerShell-style session, image, and container commands around the WSLC SDK (Microsoft.WSL.Containers).'
    PowerShellVersion    = '7.5'
    CompatiblePSEditions = @('Core')

    FunctionsToExport    = @(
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
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()

    PrivateData          = @{
        PSData = @{
            Tags         = @('WSL', 'Container', 'Windows', 'PSEdition_Core')
            LicenseUri   = 'https://opensource.org/license/mit'
            ProjectUri   = 'https://github.com/TheColdWorld/TheColdWorld.PowerShell.Wslc'
            ReleaseNotes = 'Initial public release of TheColdWorld.PowerShell.Wslc.'
        }
    }
}
