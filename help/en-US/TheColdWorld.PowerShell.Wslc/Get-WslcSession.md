---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcSession
---

# Get-WslcSession

## SYNOPSIS

Gets WSL container sessions tracked by the current process.

## SYNTAX

### __AllParameterSets

```
Get-WslcSession [[-Name] <string[]>] [<CommonParameters>]
```

## DESCRIPTION

Returns the session objects that are registered in the current process.
No WSLC SDK
session is returned after it has been stopped.

## EXAMPLES

### EXAMPLE 1

Get-WslcSession

### EXAMPLE 2

Get-WslcSession -Name build

## PARAMETERS

### -Name

Returns only sessions with the specified names.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### WslcSession

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

