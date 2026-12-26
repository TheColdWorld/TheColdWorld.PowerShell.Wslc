---
document type: cmdlet
external help file: TheColdWorld.PowerShell.Wslc-Help.xml
HelpUri: ''
Locale: zh-CN
Module Name: TheColdWorld.PowerShell.Wslc
ms.date: 12/26/2026
PlatyPS schema version: 2024-05-01
title: Connect-WslcRegistry
---

# Connect-WslcRegistry

## SYNOPSIS

登录到容器仓库。

## SYNTAX

### Credential (Default)

```
Connect-WslcRegistry [[-Registry] <string>] -Credential <pscredential> [-Proxy <string>] [-NoProxy]
 [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

### UserName

```
Connect-WslcRegistry [[-Registry] <string>] -UserName <string> -Password <securestring>
 [-Proxy <string>] [-NoProxy] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## DESCRIPTION

通过调用 crane auth login 登录到容器仓库。
凭据存储在 Docker 的配置文件（%USERPROFILE%\.docker\config.json）中，
该文件与 docker login 使用的是同一个文件，
因此通过 crane 执行的镜像拉取和推送会自动使用这些凭据。
使用 -Credential 提供 PSCredential，或指定 -UserName 和
-Password。

代理设置依次遵循显式参数、PowerShell 环境代理变量、
Windows 系统代理，最后是不使用代理。
解析出的代理既用于在 crane helper 未缓存时下载它，也用于运行 crane auth login。

密码通过标准输入传递给 crane，绝不会出现在命令行中、写入日志或包含在错误消息中。

## EXAMPLES

### 示例 1

Connect-WslcRegistry -Credential (Get-Credential)

### 示例 2

Connect-WslcRegistry -Registry registry.example.com -UserName alice -Password (Read-Host -AsSecureString 'Password')

### 示例 3

Connect-WslcRegistry -Registry ghcr.io -Credential $credential -WhatIf

### 示例 4

Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential) -Proxy http://proxy:8080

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

### -Credential

其用户名和密码用于登录的 PSCredential。

```yaml
Type: System.Management.Automation.PSCredential
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Credential
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NoProxy

强制 crane 下载和登录绕过代理设置，包括系统代理设置。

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

### -PassThru

成功登录后返回包含 Registry 和 UserName 属性的摘要对象。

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

### -Password

用于登录的密码，类型为 SecureString。
需要 -UserName。

```yaml
Type: System.Security.SecureString
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: UserName
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Proxy

用于下载 crane helper 和登录到仓库的 HTTP 或 HTTPS 代理地址。
覆盖环境变量和系统代理设置。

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

### -UserName

用于登录的用户名。
需要 -Password。

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: UserName
  Position: Named
  IsRequired: true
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
访问仓库需要网络。
凭据由 crane auth login 写入 Docker 的配置文件
（%USERPROFILE%\.docker\config.json），该文件与 docker login 使用的是同一个文件。
代理设置针对 https://<registry>/v2/ 目标解析，并以环境变量形式
同时传递给 crane helper 下载和 crane auth login。


## RELATED LINKS

