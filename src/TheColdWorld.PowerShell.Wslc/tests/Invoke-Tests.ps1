#Requires -Version 7.5

[CmdletBinding()]
param(
    [string[]]$Path = @(
        (Join-Path -Path $PSScriptRoot -ChildPath 'Unit')
    )
)

Import-Module -Name Pester -MinimumVersion 5.0 -ErrorAction Stop

$configuration = New-PesterConfiguration
$configuration.Run.Path = $Path
$configuration.Run.Exit = $true

Invoke-Pester -Configuration $configuration
