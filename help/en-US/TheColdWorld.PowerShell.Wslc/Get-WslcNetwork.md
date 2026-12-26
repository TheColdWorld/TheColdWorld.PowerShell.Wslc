---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcNetwork
---

# Get-WslcNetwork

## SYNOPSIS

Lists networks in a WSL container session.

## SYNTAX

### List (Default)

```
Get-WslcNetwork [[-Name] <string[]>] [-Session <string>] [-Inspect] [<CommonParameters>]
```

## DESCRIPTION

Returns the network objects reported by the WSLC SDK for the specified session.
With no arguments, the default session is used.
When Name is specified, only
networks matching the provided names or IDs are returned; names that do not match
are omitted.

With Inspect, the wslc CLI network inspect output is returned for the specified
names.

## EXAMPLES

### EXAMPLE 1

Get-WslcNetwork

### EXAMPLE 2

Get-WslcNetwork -Session build

### EXAMPLE 3

Get-WslcNetwork -Name demo

### EXAMPLE 4

Get-WslcNetwork -Name demo -Inspect

## PARAMETERS

### -Inspect

Returns detailed network information from wslc network inspect instead of the
session network list.
Requires Name.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Name

The network names or IDs to return.
Matches are case-insensitive and may use a
full ID or a unique ID prefix.
Required with Inspect.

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
  Position: Named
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

### System.Object[]

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

