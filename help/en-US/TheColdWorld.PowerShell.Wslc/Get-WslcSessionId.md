---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcSessionId
---

# Get-WslcSessionId

## SYNOPSIS

Gets a session name or the default session name.

## SYNTAX

### __AllParameterSets

```
Get-WslcSessionId [[-Session] <string>] [<CommonParameters>]
```

## DESCRIPTION

Returns the session identifier for the specified session.
With no arguments, returns
the identifier of the module instance default session.
When no live default session
exists yet, the default session is created on demand and its identifier is returned.

When -Session is specified, the command looks up that tracked session and does not
create a session.
An unknown session name raises a SessionNotFound error.

## EXAMPLES

### EXAMPLE 1

Get-WslcSessionId

### EXAMPLE 2

Get-WslcSessionId -Session build

## PARAMETERS

### -Session

The name of the tracked session to query.
When omitted, the default session is used,
creating it on demand if it does not exist yet.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- Name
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

### System.String

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

