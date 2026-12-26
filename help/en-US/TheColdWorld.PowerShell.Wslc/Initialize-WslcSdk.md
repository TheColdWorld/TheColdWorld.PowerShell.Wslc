---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Initialize-WslcSdk
---

# Initialize-WslcSdk

## SYNOPSIS

Loads the WSLC SDK.

## SYNTAX

### __AllParameterSets

```
Initialize-WslcSdk [[-CacheDirectory] <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Downloads the configured WSLC SDK packages when they are not cached, writes only the
required runtime assemblies to the cache, and loads them into the current process.

Loading the SDK injects the WSLC SDK assemblies into the current PowerShell process.
This operation is irreversible: the assemblies cannot be unloaded for the lifetime of
the process.

## EXAMPLES

### EXAMPLE 1

Initialize-WslcSdk

## PARAMETERS

### -CacheDirectory

The cache directory for WSLC SDK assemblies.
When omitted, the module setting,
WSLC_CACHE_DIRECTORY environment variable, or the default temporary directory is used.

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

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.
Network access is required unless the packages are
already cached. The SDK assemblies are injected into the current process and cannot be
unloaded.


## RELATED LINKS

