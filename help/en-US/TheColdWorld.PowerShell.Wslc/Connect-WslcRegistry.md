---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Connect-WslcRegistry
---

# Connect-WslcRegistry

## SYNOPSIS

Logs in to a container registry.

## SYNTAX

### Credential (Default)

```
Connect-WslcRegistry [[-Registry] <string>] -Credential <pscredential> [-Proxy <string>] [-NoProxy]
 [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### UserName

```
Connect-WslcRegistry [[-Registry] <string>] -UserName <string> -Password <securestring>
 [-Proxy <string>] [-NoProxy] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Logs in to a container registry by invoking crane auth login.
Credentials are stored
in Docker's config file (%USERPROFILE%\.docker\config.json), the same file used by
docker login, so image pulls and pushes performed through crane use them
automatically.
Supply a PSCredential with -Credential, or specify -UserName and
-Password.

Proxy settings follow explicit parameters, then PowerShell environment proxy
variables, then the Windows system proxy, then no proxy.
The resolved proxy is used
both to download the crane helper when it is not cached and to run crane auth login.

The password is passed to crane over standard input and is never placed on the
command line, written to logs, or included in error messages.

## EXAMPLES

### EXAMPLE 1

Connect-WslcRegistry -Credential (Get-Credential)

### EXAMPLE 2

Connect-WslcRegistry -Registry registry.example.com -UserName alice -Password (Read-Host -AsSecureString 'Password')

### EXAMPLE 3

Connect-WslcRegistry -Registry ghcr.io -Credential $credential -WhatIf

### EXAMPLE 4

Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential) -Proxy http://proxy:8080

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

### -Credential

A PSCredential whose user name and password are used to log in.

```yaml
Type: System.Management.Automation.PSCredential
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Credential
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

Forces the crane download and login to bypass proxy settings, including system proxy
settings.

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

### -PassThru

Returns a summary object with the Registry and UserName properties after a
successful login.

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

### -Password

The password used to log in, as a SecureString.
Requires -UserName.

```yaml
Type: System.Security.SecureString
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: UserName
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Proxy

The HTTP or HTTPS proxy address used to download the crane helper and log in to the
registry.
Overrides environment and system proxy settings.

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

### -UserName

The user name used to log in.
Requires -Password.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: UserName
  Position: Named
  IsRequired: true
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
Network access to the registry is required.
Credentials are
written to Docker's config file (%USERPROFILE%\.docker\config.json) by crane auth
login, which is the same file used by docker login.
Proxy settings are resolved for
the https://<registry>/v2/ target and passed to both the crane helper download and
crane auth login as environment variables.


## RELATED LINKS

