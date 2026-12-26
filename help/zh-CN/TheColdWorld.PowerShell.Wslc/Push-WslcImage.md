---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Push-WslcImage
---

# Push-WslcImage

## SYNOPSIS

将镜像从 WSL 容器会话推送到仓库。

## SYNTAX

### __AllParameterSets

```
Push-WslcImage [-Image] <string> [-Session <string>] [-Proxy <string>] [-NoProxy] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

将 WSL 容器会话已知的镜像通过 crane helper 推送到
其仓库。
推送前会使用 wslc save 将镜像保存为临时归档，
并在推送后删除该归档。
代理设置依次遵循显式参数、PowerShell 环境变量、
Windows 系统代理，最后是不使用代理；它们
以环境变量形式传递给 crane。
仓库凭据从
Docker 的配置文件（%USERPROFILE%\.docker\config.json）读取；请使用 Connect-WslcRegistry
登录。

## EXAMPLES

### 示例 1

Push-WslcImage -Image myapp:latest

### 示例 2

Push-WslcImage -Session build -Image registry.example.com/myapp:1.0 -Proxy http://proxy:8080

### 示例 3

Get-WslcImage | Push-WslcImage -WhatIf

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

### -Image

要推送的镜像引用或镜像对象。
从管道接收的镜像对象
按其 Name 属性匹配。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- Name
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: true
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

强制推送绕过代理设置，包括系统代理设置。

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

### -Proxy

用于推送镜像的 HTTP 或 HTTPS 代理地址。
覆盖系统代理
设置。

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

### -Session

包含镜像的会话的名称。
省略时，默认会话
会被使用。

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

### System.String

## OUTPUTS

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及主机上的 WSL
容器支持。
推送到仓库需要网络访问，并
始终使用 dependencies.psd1 中定义的 crane helper，当该 helper 不存在时会下载到
模块缓存。
仓库凭据从 Docker 的
配置文件（%USERPROFILE%\.docker\config.json）读取；请使用 Connect-WslcRegistry 登录。


## RELATED LINKS

