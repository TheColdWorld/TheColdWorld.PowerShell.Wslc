---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainerEvent
---

# Get-WslContainerEvent

## SYNOPSIS

读取 WSL 容器会话的系统事件。

## SYNTAX

### __AllParameterSets

```
Get-WslContainerEvent [[-Session] <string>] [[-Since] <string>] [[-Until] <string>]
 [[-Filter] <string[]>] [<CommonParameters>]
```

## DESCRIPTION

以解析后的 JSON 对象形式返回 wslc CLI 提供的会话和系统事件。
事件从会话事件流读取，而不是从单个容器读取。

未指定 Until 时，wslc 事件流可能会持续到命令被中断。
非零退出码会抛出错误，其本地化消息 ID 为 ContainerEventFailed。
标准错误行在命令成功时作为非终止错误写入。

## EXAMPLES

### 示例 1

Get-WslContainerEvent -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z'

### 示例 2

Get-WslContainerEvent -Session build -Filter 'type=container'

## PARAMETERS

### -Filter

为每个值使用一个 --filter 参数来限制事件。

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 3
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Session

要读取事件的会话的名称。
省略时使用默认会话。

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

### -Since

使用 --since 返回指定时间之后的事件。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Until

使用 --until 返回指定时间之前的事件。
未指定此参数时，事件流可能会持续到被中断。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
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

