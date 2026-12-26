---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Import-WslcImage
---

# Import-WslcImage

## SYNOPSIS

从仓库拉取镜像，或从本地归档加载镜像。

## SYNTAX

### Repository (Default)

```
Import-WslcImage [-Image] <string> [-Session <string>] [-SavePath <string>] [-Proxy <string>]
 [-NoProxy] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### Archive

```
Import-WslcImage [-Path] <string> [-ImageName <string>] [-Session <string>] [-PassThru] [-WhatIf]
 [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

将仓库镜像拉取到 WSL 容器会话中，或将镜像归档
加载到会话中。
未包含仓库的镜像引用在拉取前会按
会话、模块或环境默认仓库解析。
仓库拉取
始终使用 crane helper，它以环境变量形式接收代理设置，
并从 Docker 的配置文件中读取仓库凭据；加载本地归档
使用 WSLC SDK。

## EXAMPLES

### 示例 1

Import-WslcImage -Image alpine:3.20

### 示例 2

Import-WslcImage -Image alpine:3.20 -SavePath ./alpine.tar

### 示例 3

Import-WslcImage -Path ./alpine.tar -ImageName alpine:3.20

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

要拉取的仓库镜像引用。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -ImageName

导入归档时为镜像指定的名称。
省略时，归档元数据
按原样加载。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Archive
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

强制镜像拉取绕过代理设置，包括系统代理设置。

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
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

导入完成后返回镜像对象。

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

### -Path

要加载的本地镜像归档的路径。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- ArchivePath
ParameterSets:
- Name: Archive
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Proxy

用于拉取镜像的 HTTP 或 HTTPS 代理地址。
覆盖系统代理设置，
并以环境变量形式传递给 crane helper。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SavePath

成功拉取后，将拉取的镜像保存为归档的路径。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Repository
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

接收镜像的会话的名称。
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
从仓库拉取需要网络访问，并
始终使用 dependencies.psd1 中定义的 crane helper，当该 helper 不存在时会下载到
模块缓存。
仓库凭据从 Docker 的
配置文件（%USERPROFILE%\.docker\config.json）读取；请使用 Connect-WslcRegistry 登录。


## RELATED LINKS

