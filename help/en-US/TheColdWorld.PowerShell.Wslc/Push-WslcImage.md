---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Push-WslcImage
---

# Push-WslcImage

## SYNOPSIS

Pushes an image from a WSL container session to a registry.

## SYNTAX

### __AllParameterSets

```
Push-WslcImage [-Image] <string> [-Session <string>] [-Proxy <string>] [-NoProxy] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Pushes an image known to a WSL container session to its registry through the crane
helper.
The image is saved to a temporary archive with wslc save before the push and
the archive is removed afterward.
Proxy settings follow explicit parameters, then
PowerShell environment variables, then the Windows system proxy, then no proxy; they
are passed to crane as environment variables.
Registry credentials are read from
Docker's config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to
log in.

## EXAMPLES

### EXAMPLE 1

Push-WslcImage -Image myapp:latest

### EXAMPLE 2

Push-WslcImage -Session build -Image registry.example.com/myapp:1.0 -Proxy http://proxy:8080

### EXAMPLE 3

Get-WslcImage | Push-WslcImage -WhatIf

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

### -Image

The image reference or image object to push.
Image objects received from the
pipeline are matched by their Name property.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- Name
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: true
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

Forces the push to bypass proxy settings, including system proxy settings.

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

### -Proxy

The HTTP or HTTPS proxy address used to push the image.
Overrides system proxy
settings.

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

### -Session

The name of the session that contains the image.
When omitted, the default session
is used.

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

### System.String

## OUTPUTS

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.
Pushing to a registry requires network access and
always uses the crane helper defined in dependencies.psd1, which is downloaded to
the module cache when it is not present.
Registry credentials are read from Docker's
config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to log in.


## RELATED LINKS

