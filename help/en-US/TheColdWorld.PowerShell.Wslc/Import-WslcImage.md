---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Import-WslcImage
---

# Import-WslcImage

## SYNOPSIS

Pulls an image from a registry or loads an image from a local archive.

## SYNTAX

### Repository (Default)

```
Import-WslcImage [-Image] <string> [-Session <string>] [-SavePath <string>] [-Proxy <string>]
 [-NoProxy] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Archive

```
Import-WslcImage [-Path] <string> [-ImageName <string>] [-Session <string>] [-PassThru] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Pulls a repository image into a WSL container session, or loads an image archive
into the session.
Repository references without a registry are resolved with the
session, module, or environment default repository before pulling.
Repository pulls
always use the crane helper, which receives proxy settings as environment variables
and reads registry credentials from Docker's config file; loading a local archive
uses the WSLC SDK.

## EXAMPLES

### EXAMPLE 1

Import-WslcImage -Image alpine:3.20

### EXAMPLE 2

Import-WslcImage -Image alpine:3.20 -SavePath ./alpine.tar

### EXAMPLE 3

Import-WslcImage -Path ./alpine.tar -ImageName alpine:3.20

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

The repository image reference to pull.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -ImageName

The image name to assign when importing an archive.
When omitted, the archive metadata
is loaded as-is.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Archive
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

Forces image pulls to bypass proxy settings, including system proxy settings.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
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

Returns the image object after the import completes.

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

### -Path

The path of the local image archive to load.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- ArchivePath
ParameterSets:
- Name: Archive
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Proxy

The HTTP or HTTPS proxy address used to pull the image.
Overrides system proxy settings
and is passed to the crane helper as environment variables.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SavePath

The path to which the pulled image is saved as an archive after a successful pull.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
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

The name of the session that receives the image.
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
Pulling from a registry requires network access and
always uses the crane helper defined in dependencies.psd1, which is downloaded to
the module cache when it is not present.
Registry credentials are read from Docker's
config file (%USERPROFILE%\.docker\config.json); use Connect-WslcRegistry to log in.


## RELATED LINKS

