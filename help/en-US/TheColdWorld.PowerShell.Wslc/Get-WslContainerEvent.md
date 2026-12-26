---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainerEvent
---

# Get-WslContainerEvent

## SYNOPSIS

Reads system events for a WSL container session.

## SYNTAX

### __AllParameterSets

```
Get-WslContainerEvent [[-Session] <string>] [[-Since] <string>] [[-Until] <string>]
 [[-Filter] <string[]>] [<CommonParameters>]
```

## DESCRIPTION

Returns session and system events from the wslc CLI as parsed JSON objects.
The
events are read from the session event stream, not from a single container.

Without Until, the wslc event stream may continue until the command is interrupted.
A non-zero exit code throws an error with the localized message ID
ContainerEventFailed.
Standard error lines are written as non-terminating errors
when the command succeeds.

## EXAMPLES

### EXAMPLE 1

Get-WslContainerEvent -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z'

### EXAMPLE 2

Get-WslContainerEvent -Session build -Filter 'type=container'

## PARAMETERS

### -Filter

Restricts events with one --filter argument per value.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 3
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Session

The name of the session to read events for.
When omitted, the default session is
used.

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

### -Since

Returns events after the specified time with --since.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Until

Returns events before the specified time with --until.
Without this parameter, the
event stream may run until interrupted.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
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
This command uses the wslc CLI found on PATH.


## RELATED LINKS

