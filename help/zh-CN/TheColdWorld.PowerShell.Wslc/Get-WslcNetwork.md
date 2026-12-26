---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcNetwork
---

# Get-WslcNetwork

## SYNOPSIS

列出 WSL 容器会话中的网络。

## SYNTAX

### List (Default)

```
Get-WslcNetwork [[-Name] <string[]>] [-Session <string>] [-Inspect] [<CommonParameters>]
```

## DESCRIPTION

返回 WSLC SDK 为指定会话报告的网络对象。
不带参数时使用默认会话。
指定 Name 时，只返回与所提供名称或 ID 匹配的网络；
不匹配的名称会被省略。

指定 Inspect 时，返回指定名称的 wslc CLI network inspect 输出。

## EXAMPLES

### 示例 1

Get-WslcNetwork

### 示例 2

Get-WslcNetwork -Session build

### 示例 3

Get-WslcNetwork -Name demo

### 示例 4

Get-WslcNetwork -Name demo -Inspect

## PARAMETERS

### -Inspect

返回来自 wslc network inspect 的详细网络信息，而不是会话网络列表。
需要 Name。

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

要返回的网络名称或 ID。
匹配不区分大小写，可以使用完整 ID 或唯一的 ID 前缀。
与 Inspect 一起使用时为必填项。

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

### -Session

要查询的会话的名称。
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


## RELATED LINKS

