function Get-WslcLocalizedData {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    $data = @{}
    $englishPath = Join-Path -Path $script:ModuleRoot -ChildPath 'en-US' | Join-Path -ChildPath 'module.strings.psd1'
    $englishData = Import-PowerShellDataFile -LiteralPath $englishPath
    foreach ($key in $englishData.Keys) {
        $data[$key] = $englishData[$key]
    }

    try {
        $localizedData = @{}
        Import-LocalizedData -BindingVariable localizedData -BaseDirectory $script:ModuleRoot -FileName 'module.strings.psd1' -ErrorAction Stop
        foreach ($key in $localizedData.Keys) {
            $data[$key] = $localizedData[$key]
        }
    }
    catch {
        Write-Verbose ('Localized strings were not found for the current UI culture: {0}' -f $_.Exception.Message)
    }

    return $data
}
