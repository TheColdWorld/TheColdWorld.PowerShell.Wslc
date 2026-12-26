---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainerStats
---

# Get-WslContainerStats

## SYNOPSIS

Gets resource statistics for containers.

## SYNTAX

### __AllParameterSets

```
Get-WslContainerStats [[-Name] <string[]>] [-Session <string>] [-All] [-NoTrunc]
 [<CommonParameters>]
```

## DESCRIPTION

Returns container resource statistics from the wslc CLI as parsed JSON objects.
Each requested container is resolved to its full ID before the wslc command is
built.
When Name is omitted, statistics for all containers in the session are
requested.

A non-zero exit code throws an error with the localized message ID
ContainerStatsFailed.
Standard error lines are written as non-terminating errors
when the command succeeds.

## EXAMPLES

### EXAMPLE 1

Get-WslContainerStats -Name demo

### EXAMPLE 2

Get-WslContainerStats -Session build -All

### EXAMPLE 3

Get-WslContainerStats -Name demo, api -NoTrunc

## PARAMETERS

### -All

Includes stopped containers with --all.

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

The names or IDs of the containers to query.
Each container is resolved to its
full ID before the wslc command is built.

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

### -NoTrunc

Disables value truncation with --no-trunc.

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

### -Session

The name of the session that contains the containers.
When omitted, the default
session is used.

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
This command uses the wslc CLI found on PATH.


## RELATED LINKS

