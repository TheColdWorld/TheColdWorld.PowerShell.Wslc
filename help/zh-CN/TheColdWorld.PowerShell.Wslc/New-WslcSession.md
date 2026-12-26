---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: New-WslcSession
---

# New-WslcSession

## SYNOPSIS

创建并启动 WSL 容器会话。

## SYNTAX

### __AllParameterSets

```
New-WslcSession [[-Name] <string>] [-StoragePath] <string> [-CpuCount <uint>]
 [-MemorySizeInMB <uint>] [-Timeout <timespan>] [-EnableGpu] [-HostLoopback <string>]
 [-DefaultRepositoryUri <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

创建 WSL 容器会话，启动该会话，将其注册到当前进程，
并返回会话对象。
当不存在默认会话时，模块实例创建的第一个会话
会成为其默认会话。

显式会话不读取位于
%LOCALAPPDATA%\wslc\settings.yaml 的 wslc 设置文件；只有自动创建的默认会话
会读取。
当依赖于会话的命令在未指定 -Session 且不存在存活默认会话的情况下被调用时，
这些命令会按需创建该默认会话。
调用此命令
可创建使用显式设置而非默认会话布局的会话。

## EXAMPLES

### 示例 1

New-WslcSession -Name build -StoragePath ./sessions/build -MemorySizeInMB 4096

### 示例 2

New-WslcSession -Name build -StoragePath ./sessions/build -HostLoopback host.wslc.internal

## PARAMETERS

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

### -CpuCount

分配给会话的 CPU 数量。
值为 0 时使用主机的处理器数量。

```yaml
Type: System.UInt32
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

### -DefaultRepositoryUri

会话的默认镜像仓库。
省略时，使用模块设置、
WSLC_DEFAULT_REPOSITORY_URI 环境变量或 docker.io。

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

### -EnableGpu

为会话启用 GPU 访问。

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

### -HostLoopback

报告给会话的主机回环地址。
默认值为空，
表示禁用显式会话的主机回环。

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

### -MemorySizeInMB

会话内存大小，单位为 MB。
值为 0 时使用主机物理内存的一半。

```yaml
Type: System.UInt32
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

### -Name

会话名称。
省略时，会生成唯一名称。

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

### -StoragePath

会话存储目录。
此参数为必填项；省略时模块不会
回退到模块缓存目录。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Timeout

会话超时时间。
默认值为六小时。

```yaml
Type: System.TimeSpan
DefaultValue: '[System.TimeSpan]::FromHours(6)'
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

### CommonParameters

此 cmdlet 支持通用参数：-Debug、-ErrorAction、-ErrorVariable、
-InformationAction、-InformationVariable、-OutBuffer、-OutVariable、-PipelineVariable、
-ProgressAction、-Verbose、-WarningAction 和 -WarningVariable。有关详细信息，请参阅
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216)。

## INPUTS

## OUTPUTS

### WslcSession

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。


## RELATED LINKS

