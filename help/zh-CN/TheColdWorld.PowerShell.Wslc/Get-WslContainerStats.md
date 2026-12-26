---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainerStats
---

# Get-WslContainerStats

## SYNOPSIS

获取容器的资源统计信息。

## SYNTAX

### __AllParameterSets

```
Get-WslContainerStats [[-Name] <string[]>] [-Session <string>] [-All] [-NoTrunc]
 [<CommonParameters>]
```

## DESCRIPTION

以解析后的 JSON 对象形式返回 wslc CLI 提供的容器资源统计信息。
构建 wslc 命令前，每个请求的容器都会解析为其完整 ID。
省略 Name 时，会请求会话中所有容器的统计信息。

非零退出码会抛出错误，其本地化消息 ID 为 ContainerStatsFailed。
标准错误行在命令成功时作为非终止错误写入。

## EXAMPLES

### 示例 1

Get-WslContainerStats -Name demo

### 示例 2

Get-WslContainerStats -Session build -All

### 示例 3

Get-WslContainerStats -Name demo, api -NoTrunc

## PARAMETERS

### -All

使用 --all 包含已停止的容器。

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

要查询的容器的名称或 ID。
构建 wslc 命令前，每个容器都会解析为其完整 ID。

```yaml
Type: System.String[]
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

### -NoTrunc

使用 --no-trunc 禁用值截断。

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

包含这些容器的会话的名称。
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

### CommonParameters

此 cmdlet 支持通用参数：-Debug、-ErrorAction、-ErrorVariable、
-InformationAction、-InformationVariable、-OutBuffer、-OutVariable、-PipelineVariable、
-ProgressAction、-Verbose、-WarningAction 和 -WarningVariable。有关详细信息，请参阅
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216)。

## INPUTS

## OUTPUTS

### System.Object[]

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。
此命令使用 PATH 中的 wslc CLI。


## RELATED LINKS

