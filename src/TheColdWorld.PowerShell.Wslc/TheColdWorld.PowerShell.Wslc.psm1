#Requires -Version 7.5

Set-StrictMode -Version Latest

$script:ModuleRoot = $PSScriptRoot
$script:ModuleInstanceId = [Guid]::NewGuid().ToString('N')
$script:DefaultSession = $null
$script:CacheDirectory = $null
$script:DefaultRepositoryUri = $null
$script:LocalizedData = @{}
$script:SessionRegistryKey = 'TheColdWorld.PowerShell.Wslc.SessionRegistry'
$script:ContainerRegistryKey = 'TheColdWorld.PowerShell.Wslc.ContainerRegistry'
$script:ExitEventSubscriptionId = $null

foreach ($directoryName in @('Classes', 'Private', 'Public')) {
    $directoryPath = Join-Path -Path $script:ModuleRoot -ChildPath $directoryName
    if (-not (Test-Path -LiteralPath $directoryPath -PathType Container)) {
        continue
    }

    Get-ChildItem -LiteralPath $directoryPath -Filter '*.ps1' -File |
        Sort-Object -Property Name |
        ForEach-Object { . $_.FullName }
}

$script:LocalizedData = Get-WslcLocalizedData
[WslContainer]::LocalizedData = $script:LocalizedData
Register-WslcProcessExitHandler
Register-WslcCompleters

$ExecutionContext.SessionState.Module.OnRemove = {
    if (Get-Command -Name 'Clear-WslcModuleState' -ErrorAction SilentlyContinue) {
        Clear-WslcModuleState
    }
}
