---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainerLog
---

# Get-WslContainerLog

## SYNOPSIS

读取容器的日志输出。

## SYNTAX

### __AllParameterSets

```
Get-WslContainerLog [-Name] <string> [-Session <string>] [-Follow] [-Tail <int>] [-Timestamps]
 [-Since <string>] [-Until <string>] [-Details] [<CommonParameters>]
```

## DESCRIPTION

通过 wslc CLI 返回现有容器的日志行。
构建 wslc 命令前，容器会先解析为其完整 ID。
运行中和已停止的容器都可以读取日志。

标准输出行写入成功流，标准错误行在命令成功时作为非终止错误写入。
非零退出码会抛出错误，其本地化消息 ID 为 ContainerLogFailed。

使用 Follow 时，wslc 会持续流式输出新的日志行，直到被中断。

## EXAMPLES

### 示例 1

Get-WslContainerLog -Name demo

### 示例 2

Get-WslContainerLog -Name demo -Tail 100 -Timestamps

### 示例 3

Get-WslContainerLog -Name demo -Follow -Session build

## PARAMETERS

### -Details

使用 --details 添加额外的日志详细信息。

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

### -Follow

使用 --follow 流式输出新的日志行，直到命令被中断。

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

容器的名称或 ID。
构建 wslc 命令前，容器会先解析为其完整 ID。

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

包含该容器的会话的名称。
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

### -Since

使用 --since 返回指定时间之后的日志。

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

### -Tail

使用 --tail 仅返回最后的若干行。
该值不能为负数。

```yaml
Type: System.Nullable`1[System.Int32]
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

### -Timestamps

使用 --timestamps 为每条日志行添加时间戳。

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

### -Until

使用 --until 返回指定时间之前的日志。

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

## OUTPUTS

### System.String

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。
此命令使用 PATH 中的 wslc CLI。


## RELATED LINKS

