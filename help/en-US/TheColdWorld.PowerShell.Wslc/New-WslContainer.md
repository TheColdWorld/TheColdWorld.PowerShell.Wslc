---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: en-US
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: New-WslContainer
---

# New-WslContainer

## SYNOPSIS

Creates a container in a WSL container session.

## SYNTAX

### Start (Default)

```
New-WslContainer [-Image] <Object> [-Name <string>] [-Session <string>] [-Command <string[]>]
 [-Entrypoint <string>] [-Environment <hashtable>] [-WorkingDirectory <string>] [-Port <string[]>]
 [-Volume <string[]>] [-NamedVolume <string[]>] [-HostName <string>] [-DomainName <string>]
 [-NetworkingMode <string>] [-Network <string[]>] [-NetworkAlias <string[]>] [-IpAddress <string>]
 [-CapabilityAdd <string[]>] [-CapabilityDrop <string[]>] [-Gpu] [-Privileged] [-Remove]
 [-Proxy <string>] [-NoProxy] [-ArgumentList <string[]>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### AsJob

```
New-WslContainer [-Image] <Object> -AsJob [-Name <string>] [-Session <string>] [-Command <string[]>]
 [-Entrypoint <string>] [-Environment <hashtable>] [-WorkingDirectory <string>] [-Port <string[]>]
 [-Volume <string[]>] [-NamedVolume <string[]>] [-HostName <string>] [-DomainName <string>]
 [-NetworkingMode <string>] [-Network <string[]>] [-NetworkAlias <string[]>] [-IpAddress <string>]
 [-CapabilityAdd <string[]>] [-CapabilityDrop <string[]>] [-Gpu] [-Privileged] [-Remove]
 [-Proxy <string>] [-NoProxy] [-ArgumentList <string[]>] [-NoStart] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

### NoStart

```
New-WslContainer [-Image] <Object> -NoStart [-Name <string>] [-Session <string>]
 [-Command <string[]>] [-Entrypoint <string>] [-Environment <hashtable>]
 [-WorkingDirectory <string>] [-Port <string[]>] [-Volume <string[]>] [-NamedVolume <string[]>]
 [-HostName <string>] [-DomainName <string>] [-NetworkingMode <string>] [-Network <string[]>]
 [-NetworkAlias <string[]>] [-IpAddress <string>] [-CapabilityAdd <string[]>]
 [-CapabilityDrop <string[]>] [-Gpu] [-Privileged] [-Remove] [-Proxy <string>] [-NoProxy]
 [-ArgumentList <string[]>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Interactive

```
New-WslContainer [-Image] <Object> -Interactive [-Name <string>] [-Session <string>]
 [-Command <string[]>] [-Entrypoint <string>] [-Environment <hashtable>]
 [-WorkingDirectory <string>] [-Port <string[]>] [-Volume <string[]>] [-NamedVolume <string[]>]
 [-HostName <string>] [-DomainName <string>] [-NetworkingMode <string>] [-Network <string[]>]
 [-NetworkAlias <string[]>] [-IpAddress <string>] [-CapabilityAdd <string[]>]
 [-CapabilityDrop <string[]>] [-Gpu] [-Privileged] [-Remove] [-Proxy <string>] [-NoProxy]
 [-ArgumentList <string[]>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

Creates a container from an image and starts it by default.
The container is tracked
by the session and can be managed with Get-WslContainer, Start-WslContainer,
Stop-WslContainer, and Remove-WslContainer.

By default, the WSLC SDK is used.
When raw wslc options are supplied with
-ArgumentList, or when image options cannot be represented by the SDK, the wslc
CLI creates the container and the SDK opens the result for management.

-Privileged is not supported on the CLI creation path.
It throws an error with
the localized message ID ContainerPrivilegedCliUnsupported when combined with
-ArgumentList or -Interactive, or when the CLI path is selected automatically
(for example, -Environment or -WorkingDirectory without -Command or -Entrypoint).

Proxy settings follow explicit parameters, then PowerShell environment variables,
then the Windows system proxy, then no proxy.
When a loopback proxy is used, the
session HostLoopback value is required to make the proxy reachable from the
container.
Without HostLoopback, the loopback proxy is disabled for the container
and a warning is written; non-loopback proxies remain usable.

## EXAMPLES

### EXAMPLE 1

New-WslContainer -Image alpine:3.20

### EXAMPLE 2

New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'

### EXAMPLE 3

New-WslContainer -Image alpine:3.20 -Name demo -Port '8080:80' -Volume 'C:\data:/data'

### EXAMPLE 4

New-WslContainer -Image alpine:3.20 -Name demo -NoStart

### EXAMPLE 5

New-WslContainer -Image alpine:3.20 -Name demo -ArgumentList '--memory', '512m'

## PARAMETERS

### -ArgumentList

Additional options passed to wslc create or wslc run.
This selects the CLI creation
path.

```yaml
Type: System.String[]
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

### -AsJob

Creates and starts the container in a PowerShell thread job and returns the job.
The
job result is a container descriptor; use Get-WslContainer, or pass the descriptor
to Start-WslContainer, Stop-WslContainer, or Remove-WslContainer, to obtain and
manage the container in the calling thread.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: AsJob
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -CapabilityAdd

Linux capabilities added to the container.

```yaml
Type: System.String[]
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

### -CapabilityDrop

Linux capabilities removed from the container.

```yaml
Type: System.String[]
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

### -Command

The command and arguments passed to the container init process.
When omitted, the
image default command is used.

```yaml
Type: System.String[]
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

### -DomainName

The container domain name.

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

### -Entrypoint

The container init process executable.
When omitted, the image default entrypoint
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

### -Environment

Environment variables for the container init process, as a hashtable of names and
values.

```yaml
Type: System.Collections.Hashtable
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

### -Gpu

Enables GPU access for the container.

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

### -HostName

The container host name.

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

### -Image

The image reference or image object used to create the container.
Image objects
received from the pipeline are matched by their Name property.

```yaml
Type: System.Object
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: true
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Interactive

Runs the container with wslc run -it and inherits the current console.
The container
is registered after the interactive session exits if it still exists.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Interactive
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -IpAddress

The IPv4 address assigned to the primary network.
Requires Network.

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

### -Name

The container name.
When omitted, a unique name is generated.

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

### -NamedVolume

Session named volume mounts in the form volumeName:containerPath[:ro|rw].

```yaml
Type: System.String[]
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

### -Network

One or more session network names.
The first network is the primary network.
Do not
combine with NetworkingMode.

```yaml
Type: System.String[]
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

### -NetworkAlias

Network aliases applied to the container.
Requires Network.

```yaml
Type: System.String[]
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

### -NetworkingMode

The container networking mode: None or Bridged.
Do not combine with Network.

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

### -NoProxy

Disables proxy detection for the container and its image pull.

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

### -NoStart

Creates the container without starting it.
Can be combined with AsJob.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: AsJob
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: NoStart
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Port

Port mappings in the form [hostAddress:]hostPort:containerPort[/tcp|udp].

```yaml
Type: System.String[]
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

### -Privileged

Enables privileged mode for the container.
Not supported on the CLI creation
path: it throws an error with the localized message ID
ContainerPrivilegedCliUnsupported when combined with -ArgumentList or
-Interactive, or when the CLI path is selected automatically (for example,
-Environment or -WorkingDirectory without -Command or -Entrypoint).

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

The HTTP or HTTPS proxy used for the image pull and for the container.
Overrides
environment and system proxy settings.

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

### -Remove

Automatically removes the container after it stops.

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

The name of the session that receives the container.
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

### -Volume

Host bind mounts in the form hostPath:containerPath[:ro|rw].

```yaml
Type: System.String[]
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

### -WorkingDirectory

The working directory of the container init process.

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

### System.Object

## OUTPUTS

### WslContainer

## NOTES

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and WSL
container support on the host.


## RELATED LINKS

