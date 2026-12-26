---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslcSession
---

# Get-WslcSession

## SYNOPSIS

获取由当前进程跟踪的 WSL 容器会话。

## SYNTAX

### __AllParameterSets

```
Get-WslcSession [[-Name] <string[]>] [<CommonParameters>]
```

## DESCRIPTION

返回在当前进程中注册的会话对象。
会话停止后不再返回
WSLC SDK 会话。

## EXAMPLES

### 示例 1

Get-WslcSession

### 示例 2

Get-WslcSession -Name build

## PARAMETERS

### -Name

仅返回具有指定名称的会话。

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

