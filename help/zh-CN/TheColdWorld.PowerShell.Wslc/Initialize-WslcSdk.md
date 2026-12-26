---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Initialize-WslcSdk
---

# Initialize-WslcSdk

## SYNOPSIS

加载 WSLC SDK。

## SYNTAX

### __AllParameterSets

```
Initialize-WslcSdk [[-CacheDirectory] <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

当配置的 WSLC SDK 包尚未缓存时下载这些包，仅将
所需的运行时程序集写入缓存，并将其加载到当前进程。

加载 SDK 会将 WSLC SDK 程序集注入当前 PowerShell 进程。
此操作不可逆：程序集在进程的整个生命周期内都无法卸载。

## EXAMPLES

### 示例 1

Initialize-WslcSdk

## PARAMETERS

### -CacheDirectory

WSLC SDK 程序集的缓存目录。
省略时，使用模块设置、
WSLC_CACHE_DIRECTORY 环境变量或默认临时目录。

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

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。
除非包已经缓存，
否则需要网络访问。 SDK 程序集会被注入当前进程，且无法卸载。


## RELATED LINKS

