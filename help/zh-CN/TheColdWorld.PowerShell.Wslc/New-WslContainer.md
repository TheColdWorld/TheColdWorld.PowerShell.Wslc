---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: New-WslContainer
---

# New-WslContainer

## SYNOPSIS

在 WSL 容器会话中创建容器。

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

从镜像创建容器，并默认启动它。
容器由会话跟踪，可通过 Get-WslContainer、Start-WslContainer、
Stop-WslContainer 和 Remove-WslContainer 管理。

默认使用 WSLC SDK。
当通过 -ArgumentList 提供原始 wslc 选项，或
镜像选项无法由 SDK 表达时，由 wslc CLI
创建容器，随后 SDK 打开结果进行管理。

-Privileged 在 CLI 创建路径上不受支持。
当与 -ArgumentList 或 -Interactive 组合，或在自动选择 CLI 路径时
（例如指定 -Environment 或 -WorkingDirectory 但未指定 -Command 或 -Entrypoint），
会抛出错误，其本地化消息 ID 为 ContainerPrivilegedCliUnsupported。

代理设置依次遵循显式参数、PowerShell 环境变量、
Windows 系统代理，最后是不使用代理。
使用回环代理时，需要会话的 HostLoopback 值
才能让代理可从容器中访问。
没有 HostLoopback 时，该容器的回环代理
会被禁用并写入警告；非回环代理仍然可用。

## EXAMPLES

### 示例 1

New-WslContainer -Image alpine:3.20

### 示例 2

New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'

### 示例 3

New-WslContainer -Image alpine:3.20 -Name demo -Port '8080:80' -Volume 'C:\data:/data'

### 示例 4

New-WslContainer -Image alpine:3.20 -Name demo -NoStart

### 示例 5

New-WslContainer -Image alpine:3.20 -Name demo -ArgumentList '--memory', '512m'

## PARAMETERS

### -ArgumentList

传递给 wslc create 或 wslc run 的额外选项。
这会选择 CLI 创建路径。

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

在 PowerShell 线程作业中创建并启动容器，并返回该作业。
作业结果是容器描述符；请使用 Get-WslContainer，或将描述符传给
Start-WslContainer、Stop-WslContainer 或 Remove-WslContainer，
以在调用线程中获取并管理该容器。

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

添加到容器的 Linux 能力。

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

从容器中移除的 Linux 能力。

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

传递给容器 init 进程的命令和参数。
省略时使用镜像的默认命令。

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

在运行 cmdlet 之前提示你进行确认。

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

容器的域名。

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

容器 init 进程的可执行文件。
省略时使用镜像的默认入口点。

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

容器 init 进程的环境变量，由名称和值组成的哈希表。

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

为容器启用 GPU 访问。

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

容器的主机名。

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

用于创建容器的镜像引用或镜像对象。
从管道接收的镜像对象按其 Name 属性匹配。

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

使用 wslc run -it 运行容器并继承当前控制台。
交互式会话退出后，如果容器仍然存在，则会登记该容器。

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

分配给主网络的 IPv4 地址。
需要 Network。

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

容器名称。
省略时，会生成唯一名称。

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

会话命名卷挂载，格式为 volumeName:containerPath[:ro|rw]。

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

一个或多个会话网络名称。
第一个网络是主网络。
不要与 NetworkingMode 组合。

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

应用于容器的网络别名。
需要 Network。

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

容器的网络模式：None 或 Bridged。
不要与 Network 组合。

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

禁用容器及其镜像拉取的代理检测。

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

创建容器但不启动它。
可与 AsJob 组合。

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

端口映射，格式为 [hostAddress:]hostPort:containerPort[/tcp|udp]。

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

为容器启用特权模式。
在 CLI 创建路径上不受支持：当与 -ArgumentList 或 -Interactive 组合，
或在自动选择 CLI 路径时（例如指定 -Environment 或 -WorkingDirectory 但未指定
-Command 或 -Entrypoint），会抛出错误，其本地化消息 ID 为
ContainerPrivilegedCliUnsupported。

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

用于镜像拉取和容器的 HTTP 或 HTTPS 代理。
覆盖环境变量和系统代理设置。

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

容器停止后自动删除它。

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

接收该容器的会话的名称。
省略时使用默认会话。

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

主机绑定挂载，格式为 hostPath:containerPath[:ro|rw]。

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

在仅报告将要发生什么而不执行操作的模式下运行命令。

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

容器 init 进程的工作目录。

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

此 cmdlet 支持通用参数：-Debug、-ErrorAction、-ErrorVariable、
-InformationAction、-InformationVariable、-OutBuffer、-OutVariable、-PipelineVariable、
-ProgressAction、-Verbose、-WarningAction 和 -WarningVariable。有关详细信息，请参阅
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216)。

## INPUTS

### System.Object

## OUTPUTS

### WslContainer

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。


## RELATED LINKS

