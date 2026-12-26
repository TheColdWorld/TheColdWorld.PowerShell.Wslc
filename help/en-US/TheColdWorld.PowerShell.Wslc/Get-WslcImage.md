---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcImage
---

# Get-WslcImage

## SYNOPSIS

Lists images known to a WSL container session.

## SYNTAX

### __AllParameterSets

```
Get-WslcImage [[-Session] <string>] [<CommonParameters>]
```

## DESCRIPTION

Returns the image objects reported by the WSLC SDK for the specified session.
With no arguments, the default session is used.

## EXAMPLES

### EXAMPLE 1

Get-WslcImage

### EXAMPLE 2

Get-WslcImage -Session build

## PARAMETERS

### -Session

The name of the session to query.
When omitted, the default session is used.

```yaml
Type: System.String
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

### Microsoft.WSL.Containers.ImageInfo

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

