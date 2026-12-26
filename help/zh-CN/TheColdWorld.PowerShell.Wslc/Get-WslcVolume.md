---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcVolume
---

# Get-WslcVolume

## SYNOPSIS

列出 WSL 容器会话中的卷。

## SYNTAX

### List (Default)

```
Get-WslcVolume [[-Name] <string[]>] [-Session <string>] [-Inspect] [<CommonParameters>]
```

## DESCRIPTION

返回 wslc volume list 为指定会话报告的卷对象。
不带参数时使用默认会话。
指定 Name 时，
只返回与所提供名称匹配的卷；
不匹配的名称会被省略。

指定 Inspect 时，返回指定名称的 wslc CLI volume inspect 输出。

## EXAMPLES

### 示例 1

Get-WslcVolume

### 示例 2

Get-WslcVolume -Session build

### 示例 3

Get-WslcVolume -Name data

### 示例 4

Get-WslcVolume -Name data -Inspect

## PARAMETERS

### -Inspect

返回来自 wslc volume inspect 的详细卷信息，而不是卷列表。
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

要返回的卷名称。
匹配不区分大小写。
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

