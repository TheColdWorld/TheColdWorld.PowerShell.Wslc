#Requires -Version 7.5

<#
.SYNOPSIS
Generates localized MAML external help for TheColdWorld.PowerShell.Wslc.

.DESCRIPTION
Generates English markdown from the public commands' comment-based help using
platyPS (Microsoft.PowerShell.PlatyPS), then converts the English markdown and
the hand-translated zh-CN markdown into MAML external help files
(TheColdWorld.PowerShell.Wslc-help.xml) under the module's en-US/ and zh-CN/
folders.

The English comment-based help in Public/*.ps1 is the single source of truth.
help/zh-CN/ holds the hand-maintained Chinese translation of help/en-US/ and
must already exist before this script can emit the zh-CN help file.

Get-Help loads these files because every public command declares the
.EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml keyword in its comment-based
help.

Requires the Microsoft.PowerShell.PlatyPS module (platyPS 1.x, build-time only;
not listed in dependencies.psd1). Install it with:
Install-PSResource -Name platyPS -Scope CurrentUser -TrustRepository

.PARAMETER ModulePath
The module directory (defaults to src/TheColdWorld.PowerShell.Wslc).

.PARAMETER HelpPath
The platyPS markdown source directory (defaults to help/).
#>

[CmdletBinding()]
param(
    [string]$ModulePath,
    [string]$HelpPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

[System.Threading.Thread]::CurrentThread.CurrentUICulture = [System.Globalization.CultureInfo]::GetCultureInfo('en-US')

Import-Module Microsoft.PowerShell.PlatyPS -ErrorAction Stop

$repositoryRoot = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..'))
$moduleName = 'TheColdWorld.PowerShell.Wslc'

if ([string]::IsNullOrWhiteSpace($ModulePath)) {
    $ModulePath = Join-Path -Path $repositoryRoot -ChildPath 'src' -AdditionalChildPath $moduleName
}
if ([string]::IsNullOrWhiteSpace($HelpPath)) {
    $HelpPath = Join-Path -Path $repositoryRoot -ChildPath 'help'
}

Import-Module (Join-Path -Path $ModulePath -ChildPath "$moduleName.psd1") -ErrorAction Stop
$module = Get-Module $moduleName

$enMarkdownPath = Join-Path -Path $HelpPath -ChildPath 'en-US' -AdditionalChildPath $moduleName
$zhMarkdownPath = Join-Path -Path $HelpPath -ChildPath 'zh-CN' -AdditionalChildPath $moduleName

New-MarkdownCommandHelp -ModuleInfo $module -Locale en-US -OutputFolder (Join-Path -Path $HelpPath -ChildPath 'en-US') -Force

function Export-WslcMaml {
    param(
        [string[]]$MarkdownFiles,
        [string]$Culture
    )

    $temporary = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ("wslc-help-$Culture-$([guid]::NewGuid().ToString('N'))")
    $objects = Import-MarkdownCommandHelp -Path $MarkdownFiles
    Export-MamlCommandHelp -CommandHelp $objects -OutputFolder $temporary -Force
    $generated = Join-Path -Path $temporary -ChildPath $moduleName -AdditionalChildPath "$moduleName-Help.xml"
    $destination = Join-Path -Path $ModulePath -ChildPath $Culture -AdditionalChildPath "$moduleName-help.xml"
    Move-Item -LiteralPath $generated -Destination $destination -Force
    Remove-Item -LiteralPath $temporary -Recurse -Force -ErrorAction SilentlyContinue
}

$enFiles = @(Get-ChildItem -LiteralPath $enMarkdownPath -Filter '*.md' -File | ForEach-Object { $_.FullName })
Export-WslcMaml -MarkdownFiles $enFiles -Culture 'en-US'

if (-not (Test-Path -LiteralPath $zhMarkdownPath -PathType Container)) {
    throw "Translated help markdown was not found under '$zhMarkdownPath'. Translate the .md files under '$enMarkdownPath' to Chinese first."
}
$zhFiles = @(Get-ChildItem -LiteralPath $zhMarkdownPath -Filter '*.md' -File | ForEach-Object { $_.FullName })
Export-WslcMaml -MarkdownFiles $zhFiles -Culture 'zh-CN'

Write-Output "Generated MAML help for '$moduleName' under en-US/ and zh-CN/."
