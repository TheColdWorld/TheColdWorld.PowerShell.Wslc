---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Disconnect-WslcRegistry
---

# Disconnect-WslcRegistry

## SYNOPSIS

从容器仓库登出。

## SYNTAX

### __AllParameterSets

```
Disconnect-WslcRegistry [[-Registry] <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

通过调用 crane auth logout 从容器仓库登出。
该仓库的凭据会从 Docker 的配置文件（%USERPROFILE%\.docker\config.json）中移除，
该文件与 docker login 使用的是同一个文件。
之后通过 crane 执行的镜像拉取和推送
将不再使用被移除的凭据。
crane auth logout 只移除本地凭据，
不会联系仓库，因此此命令没有代理参数。

## EXAMPLES

### 示例 1

Disconnect-WslcRegistry

### 示例 2

Disconnect-WslcRegistry -Registry registry.example.com

### 示例 3

Disconnect-WslcRegistry -Registry ghcr.io -WhatIf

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

### -PassThru

成功登出后返回包含 Registry 属性的摘要对象。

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

### -Registry

仓库主机名，例如 index.docker.io 或 registry.example.com。
docker.io、
index.docker.io 和 registry-1.docker.io 会被规范化为 index.docker.io。
省略时使用 index.docker.io。

```yaml
Type: System.String
DefaultValue: index.docker.io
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

### System.Management.Automation.PSObject

## NOTES

需要 Windows、64 位 PowerShell 进程、PowerShell 7.5 或更高版本，以及
dependencies.psd1 中定义的 crane helper；当该 helper 不存在时会下载到模块缓存。
凭据由 crane auth logout 从 Docker 的配置文件
（%USERPROFILE%\.docker\config.json）中移除，该文件与 docker login 使用的是同一个文件。


## RELATED LINKS

