---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: New-WslcVolume
---

# New-WslcVolume

## SYNOPSIS

Creates a volume in a WSL container session.

## SYNTAX

### __AllParameterSets

```
New-WslcVolume [-Name] <string> [-Driver <string>] [-SizeBytes <ulong>] [-Type <string>]
 [-Session <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Creates a volume in the specified session and returns the created volume object.
Guest volumes are created with wslc volume create.
VHD volumes are created
through the WSLC SDK and require SizeBytes.

## EXAMPLES

### EXAMPLE 1

New-WslcVolume -Name data

### EXAMPLE 2

New-WslcVolume -Name data -Driver vhd -SizeBytes 1073741824

### EXAMPLE 3

New-WslcVolume -Name data -Driver vhd -SizeBytes 1073741824 -Type Fixed -Session build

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

### -Driver

The volume driver: guest or vhd.
Defaults to guest.

```yaml
Type: System.String
DefaultValue: guest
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

The volume name.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Session

The name of the session that receives the volume.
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

### -SizeBytes

The volume size in bytes.
Required for vhd volumes and not allowed for guest
volumes.

```yaml
Type: System.UInt64
DefaultValue: 0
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

### -Type

The VHD volume type: Dynamic or Fixed.
Defaults to Dynamic and can be used only
with the vhd driver.

```yaml
Type: System.String
DefaultValue: Dynamic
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

### System.Object

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

