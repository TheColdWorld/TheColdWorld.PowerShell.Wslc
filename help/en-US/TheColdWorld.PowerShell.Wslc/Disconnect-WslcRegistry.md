---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Disconnect-WslcRegistry
---

# Disconnect-WslcRegistry

## SYNOPSIS

Logs out of a container registry.

## SYNTAX

### __AllParameterSets

```
Disconnect-WslcRegistry [[-Registry] <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Logs out of a container registry by invoking crane auth logout.
Credentials for the
registry are removed from Docker's config file (%USERPROFILE%\.docker\config.json),
the same file used by docker login.
Subsequent image pulls and pushes performed
through crane no longer use the removed credentials.
crane auth logout only removes
local credentials and does not contact the registry, so this command has no proxy
parameters.

## EXAMPLES

### EXAMPLE 1

Disconnect-WslcRegistry

### EXAMPLE 2

Disconnect-WslcRegistry -Registry registry.example.com

### EXAMPLE 3

Disconnect-WslcRegistry -Registry ghcr.io -WhatIf

## PARAMETERS

### -Confirm

Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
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

### -PassThru

Returns a summary object with the Registry property after a successful logout.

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

### -Registry

The registry host name, such as index.docker.io or registry.example.com.
docker.io,
index.docker.io, and registry-1.docker.io are normalized to index.docker.io.
When
omitted, index.docker.io is used.

```yaml
Type: System.String
DefaultValue: index.docker.io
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

### -WhatIf

Runs the command in a mode that only reports what would happen without performing the actions.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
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

### System.Management.Automation.PSObject

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and the
crane helper defined in dependencies.psd1, which is downloaded to the module cache
when it is not present.
Credentials are removed from Docker's config file
(%USERPROFILE%\.docker\config.json) by crane auth logout, which is the same file
used by docker login.


## RELATED LINKS

