---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Get-WslContainer
---

# Get-WslContainer

## SYNOPSIS

获取 WSL 容器会话跟踪的容器。

## SYNTAX

### List (Default)

```
Get-WslContainer [[-Name] <string[]>] [-Session <string>] [<CommonParameters>]
```

### Inspect

```
Get-WslContainer -Name <string[]> -Inspect [-Session <string>] [<CommonParameters>]
```

## DESCRIPTION

返回指定会话的容器对象。
这些容器包括创建会话时枚举的容器，以及本模块在会话期间创建或登记的容器。

返回的对象可以通过 PowerShell 管道筛选，例如使用 Where-Object。

使用 Inspect 时，输出 WSLC SDK 返回的容器 inspect 对象，
而不是会话容器列表。
Inspect 需要 Name，并保留所请求名称的顺序。

## EXAMPLES

### 示例 1

Get-WslContainer

### 示例 2

Get-WslContainer -Session build

### 示例 3

Get-WslContainer | Where-Object { $_.State -eq 'Running' }

### 示例 4

Get-WslContainer -Name demo -Inspect

## PARAMETERS

### -Inspect

返回 WSLC SDK Inspect 方法提供的详细容器信息，而不是会话容器列表。
需要 Name。

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Inspect
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Name

仅返回名称与某个值匹配的容器，或其 ID 与完整 ID 或唯一 ID 前缀匹配的容器。

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Inspect
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: List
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
- Name: Inspect
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: List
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

### WslContainer

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。


## RELATED LINKS

