---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcSessionId
---

# Get-WslcSessionId

## SYNOPSIS

获取会话名称或默认会话名称。

## SYNTAX

### __AllParameterSets

```
Get-WslcSessionId [[-Session] <string>] [<CommonParameters>]
```

## DESCRIPTION

返回指定会话的会话标识符。
不带参数时，返回
模块实例默认会话的标识符。
当尚不存在存活的默认会话时，
将按需创建默认会话并返回其标识符。

指定 -Session 时，命令查找该受跟踪会话，而不会
创建会话。
未知的会话名称会引发 SessionNotFound 错误。

## EXAMPLES

### 示例 1

Get-WslcSessionId

### 示例 2

Get-WslcSessionId -Session build

## PARAMETERS

### -Session

要查询的受跟踪会话的名称。
省略时使用默认会话，
如果默认会话尚不存在则按需创建。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- Name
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


## RELATED LINKS

