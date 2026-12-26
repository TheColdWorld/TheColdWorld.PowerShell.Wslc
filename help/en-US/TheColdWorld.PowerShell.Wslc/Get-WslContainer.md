---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainer
---

# Get-WslContainer

## SYNOPSIS

Gets containers tracked for a WSL container session.

## SYNTAX

### List (Default)

```
Get-WslContainer [[-Name] <string[]>] [-Session <string>] [<CommonParameters>]
```

### Inspect

```
Get-WslContainer -Name <string[]> -Inspect [-Session <string>] [<CommonParameters>]
```

## DESCRIPTION

Returns container objects for the specified session.
The containers include those
enumerated when the session was created and those created or registered by this
module during the session.

The returned objects can be filtered through the PowerShell pipeline, for example
with Where-Object.

With Inspect, the container inspect objects returned by the WSLC SDK are output
instead of the session container list.
Inspect requires Name and preserves the
order of the requested names.

## EXAMPLES

### EXAMPLE 1

Get-WslContainer

### EXAMPLE 2

Get-WslContainer -Session build

### EXAMPLE 3

Get-WslContainer | Where-Object { $_.State -eq 'Running' }

### EXAMPLE 4

Get-WslContainer -Name demo -Inspect

## PARAMETERS

### -Inspect

Returns detailed container information from the WSLC SDK Inspect method instead of
the session container list.
Requires Name.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Inspect
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Name

Returns only containers whose name matches a value or whose ID matches a full ID or
unique ID prefix.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Inspect
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: List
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
- Name: Inspect
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: List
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

### WslContainer

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

