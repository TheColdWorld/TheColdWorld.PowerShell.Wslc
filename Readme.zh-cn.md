# TheColdWorld.PowerShell.Wslc

**语言：** [English](Readme.md) | 简体中文

> [!IMPORTANT]
> 本插件由 AI 生成

一个用于通过 WSLC SDK（`Microsoft.WSL.Containers`）管理 WSL 容器的 Windows PowerShell 脚本模块。

## 概述

`TheColdWorld.PowerShell.Wslc` 是一个 PowerShell 脚本模块。它提供 PowerShell 风格的会话生命周期、WSLC SDK 加载、镜像管理、容器生命周期、镜像构建与模块配置命令。

## 环境要求

- Windows，且系统具备 WSL 容器支持。
- PowerShell 7.5 或更高版本（Core 版本），模块清单会强制校验此最低版本。
- 64 位进程架构（x64 或 arm64）。
- `PATH` 中的 `wslc` CLI，用于镜像导出、镜像构建、会话容器枚举、交互容器、指定 `-User`、`-Detach` 或 `-Interactive` 时的 `Invoke-WslContainerCommand`、容器 logs/copy/attach/stats、系统事件、网络 inspect/connect/disconnect/prune，以及卷 list/inspect/guest 创建/删除/prune。
- 当 WSLC SDK 包尚未缓存，或需要为镜像拉取、推送、仓库登录或登出下载 `crane` helper 时需要网络访问。
- 访问需认证的仓库时，需要 Docker 的凭据配置（`%USERPROFILE%\.docker\config.json`，与 `docker login` 使用同一文件）。

## 安装

从 PowerShell Gallery 安装模块：

```powershell
Install-PSResource -Name TheColdWorld.PowerShell.Wslc -Repository PSGallery
Import-Module TheColdWorld.PowerShell.Wslc
```

如需从源码检出目录运行模块，可直接导入模块目录：

```powershell
Import-Module ./src/TheColdWorld.PowerShell.Wslc
```

## 命令

### 会话

| 命令 | 用途 |
| --- | --- |
| `New-WslcSession` | 创建并启动显式会话，返回会话对象。`-StoragePath` 为必填参数。 |
| `Get-WslcSession` | 列出当前进程跟踪的会话对象；不会创建默认会话。 |
| `Get-WslcSessionId` | 返回会话名称/ID；无参数时返回默认会话，必要时按需创建。 |
| `Stop-WslcSession` | 终止并释放会话；不会创建默认会话。 |

```powershell
Import-Module ./src/TheColdWorld.PowerShell.Wslc

$session = New-WslcSession -Name build -StoragePath ./sessions/build -MemorySizeInMB 4096
Get-WslcSession
Get-WslcSessionId
Stop-WslcSession -All
```

#### 默认会话

默认会话按需延迟创建。当依赖会话的命令在未指定 `-Session` 且模块实例没有存活默认会话时被调用，模块会创建默认会话（或复用当前进程中已注册的同名存活会话），并将其用于该命令。依赖会话的命令包括 `Import-WslcImage`、`Export-WslcImage`、`Get-WslcImage`、`Remove-WslcImage`、`New-WslcImageTag`、`Push-WslcImage`、`Build-WslcImage`、`New-WslContainer`、`Get-WslContainer`、`Start-WslContainer`、`Stop-WslContainer`、`Remove-WslContainer`、`Invoke-WslContainerCommand`、`Get-WslContainerLog`、`Get-WslContainerStats`、`Copy-WslContainerFile`、`Enter-WslContainer`、`Get-WslContainerEvent`、`Get-WslcNetwork`、`New-WslcNetwork`、`Remove-WslcNetwork`、`Connect-WslcNetwork`、`Disconnect-WslcNetwork`、`Clear-WslcNetwork`、`Get-WslcVolume`、`New-WslcVolume`、`Remove-WslcVolume`、`Clear-WslcVolume` 和 `Get-WslcSessionId`。`Get-WslcSession` 仅列出跟踪的会话；`Stop-WslcSession` 与参数补全不会创建默认会话。显式指定未跟踪的 `-Session` 仍会抛出 `SessionNotFound` 错误。

默认会话名称为 `wslc-powershell-extension-default-<用户名>`，其中 `<用户名>` 为当前 Windows 用户名。其存储目录为 `<session.storagePath>\wslc\sessions\wslc-powershell-extension-default-<用户名>`，其中 `<session.storagePath>` 来自 wslc 设置文件中的 `session.storagePath`，默认值为 `%LOCALAPPDATA%`。

在没有默认会话时，第一个显式创建的会话会成为模块实例的默认会话。显式会话必须提供 `-StoragePath`，且不读取 wslc 设置文件。其他显式参数及默认值保持不变：`-HostLoopback` 默认为空，`-CpuCount` 和 `-MemorySizeInMB` 为 0 时使用主机默认值，`-Timeout` 默认为六小时。如果此进程之外已存在同名的默认会话，由于 SDK 没有 `OpenSession` API，模块无法附加到该会话，而是报告本地化的冲突错误。

#### wslc 设置文件

模块读取 `%LOCALAPPDATA%\wslc\settings.yaml`（wslc CLI 设置文件，参见 [wslc 设置](https://aka.ms/wslc-settings)），且仅用于自动创建的默认会话。`session` 节按如下方式映射到默认会话设置：

| 设置键 | 默认会话设置 | 默认值 |
| --- | --- | --- |
| `session.cpuCount` | CPU 数量 | 全部逻辑处理器。 |
| `session.memorySize` | 内存大小 | 物理内存的 50%。 |
| `session.maxStorageSize` | 最大 VHD 大小 | 1 TB。 |
| `session.storagePath` | 存储基准目录 | `%LOCALAPPDATA%`。 |
| `session.hostLoopback` | host loopback 名称 | `host.wslc.internal`；`none` 表示禁用。 |
| `session.idleTimeout` | 会话空闲超时（秒） | 30 秒。 |

缺失的键以及字面值 `default` 使用上述文档默认值。非法 YAML 或某个键的值无效时会发出警告，并对受影响设置回退到默认值。`session.defaultBindingAddress` 与 `credentialStore` 不被本模块使用，因为 WSLC SDK 的 `SessionSettings` 没有对应属性。

使用 `Stop-WslcSession` 的 `-Session` 或 `-All` 参数可停止其他会话。使用 `New-WslcSession -DefaultRepositoryUri` 可设置会话级默认镜像仓库。

`New-WslcSession -HostLoopback` 为显式会话配置可选的 host loopback 主机名。其默认值为空，与 SDK 默认的禁用 host loopback 一致。当显式会话中的容器需要解析 Windows 主机回环名称时，请设置 `-HostLoopback host.wslc.internal`（或其他主机名）。相较之下，自动创建的默认会话会使用 wslc 设置文件中的 `session.hostLoopback`（存在时），其默认为 `host.wslc.internal`，值为 `none` 时禁用。该值必须在创建会话时设置，之后不能修改。

### WSLC SDK 与配置

| 命令 | 用途 |
| --- | --- |
| `Initialize-WslcSdk` | 显式加载 WSLC SDK 及其所需程序集。 |
| `Set-WslcCacheDirectory` | 配置进程级模块缓存目录。 |
| `Set-WslcDefaultRepositoryUri` | 配置进程级默认镜像仓库地址。 |

### 镜像

| 命令 | 用途 |
| --- | --- |
| `Import-WslcImage` | 通过 `crane` 从仓库拉取镜像或导入本地归档；可选择把拉取的镜像保存为本地文件。 |
| `Get-WslcImage` | 列出会话已知镜像。 |
| `Export-WslcImage` | 将会话已知镜像保存为本地归档。 |
| `Build-WslcImage` | 使用 Dockerfile 和构建上下文构建镜像。 |
| `Remove-WslcImage` | 通过 WSLC SDK 删除一个或多个镜像。 |
| `New-WslcImageTag` | 通过 WSLC SDK 为现有镜像添加标签。 |
| `Push-WslcImage` | 通过 `crane` 推送镜像。 |
| `Connect-WslcRegistry` | 通过 `crane auth login` 登录仓库，支持可选的 `-Proxy`/`-NoProxy`；凭据保存在 Docker 配置文件中。 |
| `Disconnect-WslcRegistry` | 通过 `crane auth logout` 登出仓库；仅删除本地凭据。 |

```powershell
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential)
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential) -Proxy http://proxy:8080
Import-WslcImage -Image alpine:3.20 -SavePath ./alpine.tar
Export-WslcImage -Image alpine:3.20 -Path ./alpine.tar
Get-WslcImage
Build-WslcImage -Context . -Image myapp:latest -BuildArgument @{ VERSION = '1.2.3' }
Get-WslcImage | Remove-WslcImage
New-WslcImageTag -Image alpine:3.20 -Tag registry.example.com/team/alpine:3.20
Push-WslcImage -Image registry.example.com/team/alpine:3.20
Disconnect-WslcRegistry -Registry registry.example.com
```

`Build-WslcImage` 接受以下参数：

| 参数 | 别名 | 说明 |
| --- | --- | --- |
| `-Context` | `-Path` | 构建上下文目录。 |
| `-Image` | | 构建生成的镜像标签。 |
| `-Dockerfile` | `-File` | Dockerfile 路径；省略时使用上下文中的默认 Dockerfile。 |
| `-BuildArgument` | `-BuildArg`、`-BuildArgs` | 构建时变量，由名称和值组成的哈希表。 |
| `-Label` | | 镜像标签，由名称和值组成的哈希表。 |
| `-Target` | | 要生成的构建阶段。 |
| `-NoCache` | | 禁用构建缓存。 |
| `-Pull` | | 始终尝试拉取更新的基础镜像。 |
| `-Progress` | | 构建进度输出模式：`auto`、`tty`、`plain` 或 `quiet`。 |
| `-Output` | | 传递给 `wslc build` 的构建输出规范。 |
| `-Proxy` | | 用于构建的 HTTP 或 HTTPS 代理；覆盖环境变量和系统代理设置。 |
| `-NoProxy` | | 禁用构建的代理检测。 |
| `-Session` | | 执行构建的会话；省略时使用默认会话。 |
| `-PassThru` | | 返回构建后的镜像对象。 |

镜像导出、镜像构建和会话容器枚举使用 `PATH` 中的 `wslc` CLI；其中镜像导出与镜像构建继续使用该 CLI，而镜像删除与打标签使用 WSLC SDK（`Session.DeleteImage` 和 `Session.TagImage`）。镜像拉取与推送无论是否配置代理都一律使用 `crane` helper；该 helper 在不存在时会下载到模块缓存，代理设置通过环境变量传递给它。本地归档导入（`Import-WslcImage -Path`）和加载拉取的归档使用 WSLC SDK（`Session.LoadImage` 和 `Session.ImportImage`）。

`Remove-WslcImage` 通过 WSLC SDK `Session.DeleteImage` 删除会话中的一个或多个镜像。它接受 `-Image`、`-Session` 和 `-WhatIf`/`-Confirm`，并可从管道接收 `Get-WslcImage` 返回的镜像对象。缺失的镜像以 `ImageNotFound` 报告；失败会在处理完其余镜像后汇总，并以 `ImageOperationFailed` 错误一并报告。

`New-WslcImageTag` 通过 WSLC SDK `Session.TagImage` 为现有镜像添加标签。它接受 `-Image`、`-Tag`、`-Session` 和 `-WhatIf`/`-Confirm`，并可从管道接收 `Get-WslcImage` 返回的源镜像对象。目标引用会按默认仓库解析；未指定标签时使用 `latest`。

`Push-WslcImage` 将镜像推送到其仓库，接受 `-Image`、`-Session`、`-Proxy`、`-NoProxy` 和 `-WhatIf`/`-Confirm`，并可从管道接收 `Get-WslcImage` 返回的镜像对象。镜像会先用 `wslc save` 保存为临时归档，再由 `crane` helper 推送，推送完成后删除临时归档。无论是否配置代理，推送一律使用 `crane`；代理设置（显式 `-Proxy`，或在未指定 `-NoProxy` 时使用系统代理）通过环境变量传递给 `crane`。

镜像拉取与推送的仓库凭据来自 Docker 的配置文件（`%USERPROFILE%\.docker\config.json`），与 `docker login` 使用同一文件。使用 `Connect-WslcRegistry` 登录，使用 `Disconnect-WslcRegistry` 登出；它们分别调用 `crane auth login` 和 `crane auth logout`。`Connect-WslcRegistry` 支持 `-Proxy` 与 `-NoProxy`：针对 `https://<registry>/v2/` 解析出的代理会同时用于下载 `crane` helper 和执行 `crane auth login`，并通过环境变量传给 `crane`。`Disconnect-WslcRegistry` 调用 `crane auth logout`，只删除 Docker 配置文件中的本地凭据、不访问仓库，因此没有代理参数。Docker Hub 别名 `docker.io`、`index.docker.io` 与 `registry-1.docker.io` 均归一化为 `index.docker.io`。密码通过标准输入传给 `crane`，绝不会出现在命令行、日志或错误消息中。镜像拉取与推送不使用 WSLC 的 `credentialStore`（`wincred` 或 `file`）。

```powershell
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential)
Connect-WslcRegistry -Registry docker.io -UserName alice -Password (Read-Host -AsSecureString 'Password')
Disconnect-WslcRegistry -Registry registry.example.com
```

`Get-WslcImage` 返回的镜像对象可通过管道传入 `New-WslContainer`、`Export-WslcImage`、`Remove-WslcImage`、`New-WslcImageTag` 和 `Push-WslcImage`。`Get-WslContainer` 返回的容器对象可通过管道传入 `Start-WslContainer`、`Stop-WslContainer` 和 `Remove-WslcContainer`：

```powershell
Get-WslcImage | New-WslContainer -Name demo
Get-WslcImage | Export-WslcImage -Path ./alpine.tar
Get-WslcImage | Remove-WslcImage
Get-WslcImage | New-WslcImageTag -Tag registry.example.com/team/alpine:3.20
Get-WslcImage | Push-WslcImage
Get-WslContainer | Start-WslContainer
Get-WslContainer | Stop-WslContainer
Get-WslContainer | Remove-WslcContainer
```

将镜像对象通过管道传入 `New-WslContainer` 时不能同时使用 `-NoStart`，因为 PowerShell 会在管道绑定之前解析参数集；需要 `-NoStart` 时请显式传递 `-Image`。

所有有副作用的命令都支持 `-WhatIf` 和 `-Confirm`，包括各镜像命令，以及 `Import-WslcImage`、`Connect-WslcRegistry`、`Disconnect-WslcRegistry`、`New-WslcSession`、`Stop-WslcSession`、`Initialize-WslcSdk`、`Invoke-WslContainerCommand`、`Copy-WslContainerFile`、`Enter-WslcContainer` 和 `Start-WslContainer`。只读命令不支持这两个参数。

### 容器

| 命令 | 用途 |
| --- | --- |
| `New-WslContainer` | 创建并启动容器；支持 `-NoStart`、`-AsJob`、`-Interactive` 参数集。 |
| `Get-WslContainer` | 获取会话中跟踪的容器；`-Inspect -Name <容器>` 返回 SDK 容器 inspect 对象。 |
| `Start-WslContainer` | 启动通过 `-NoStart` 创建的容器。 |
| `Stop-WslContainer` | 停止容器；使用 `-Remove` 时同时删除。 |
| `Remove-WslContainer` | 删除容器。 |
| `Invoke-WslContainerCommand` | 默认通过 WSLC SDK（`Container.CreateProcess`）在运行中的容器内执行命令，指定 `-User`、`-Detach` 或 `-Interactive` 时回退到 `wslc container exec`。 |
| `Get-WslContainerLog` | 通过 `wslc container logs` 读取容器日志。 |
| `Get-WslContainerStats` | 通过 `wslc container stats --format json` 读取容器统计信息。 |
| `Copy-WslContainerFile` | 通过 `wslc container cp` 在主机与容器之间复制文件。 |
| `Enter-WslContainer` | 通过 `wslc container attach` 附加到运行中的容器。 |
| `Get-WslContainerEvent` | 通过 `wslc system events --format json` 读取会话系统事件。 |

容器按会话跟踪。创建会话时，模块会枚举一次该会话中已有的容器。由 `New-WslContainer` 创建的容器、`-Interactive` 退出后登记的容器，以及初始枚举的容器，都可以通过这些命令管理。会话创建后由外部工具新建的容器不会被自动发现。返回的对象可以通过 PowerShell 管道筛选：

```powershell
$container = New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'
Get-WslContainer | Where-Object { $_.State -eq 'Running' }
New-WslContainer -Image alpine:3.20 -Name later -NoStart | Start-WslContainer
Stop-WslContainer -Name demo -Remove
```

`-ArgumentList` 将额外选项传递给 `wslc create` 或 `wslc run`，并选择 CLI 创建路径。当提供 `-Environment` 或 `-WorkingDirectory` 且未提供 `-Command` 或 `-Entrypoint` 时，也会自动选择 CLI 创建路径。`-AsJob` 可以与 `-NoStart` 组合；其 Job 结果是容器描述符，`Get-WslContainer` 或容器命令会在调用线程中生成可管理的容器对象。`-Interactive` 在当前控制台执行 `wslc run -it`，不能与 `-AsJob` 组合。

`-Privileged` 为容器启用特权模式。它仅在 SDK 创建路径上受支持，无法通过 CLI 路径表达：当与 `-ArgumentList` 或 `-Interactive` 组合，或自动选择 CLI 创建路径时（例如提供 `-Environment` 或 `-WorkingDirectory` 但未提供 `-Command` 或 `-Entrypoint`），会抛出错误，其本地化消息 ID 为 `ContainerPrivilegedCliUnsupported`。要使用 `-Privileged`，请确保创建走 SDK 路径：省略 `-ArgumentList` 和 `-Interactive`；如果原本会自动选择 CLI 路径，请提供 `-Command` 或 `-Entrypoint`。

容器清理会停止容器并释放句柄，但不会删除容器。配置为自动删除的容器由运行时在停止后移除。

`-Network` 和 `-NamedVolume` 支持针对所选会话的网络与卷名称进行参数补全。省略 `-Session` 时，补全使用默认会话。

`Get-WslContainer -Inspect -Name <容器>` 返回 WSLC SDK 的容器 inspect 对象，而不是会话容器列表。使用 `-Inspect` 时必须提供 `-Name`；列表行为保持不变。inspect 与默认的命令执行使用 WSLC SDK（`Container.Inspect()` 与 `Container.CreateProcess`）；`Invoke-WslContainerCommand` 仅在指定 `-User`、`-Detach` 或 `-Interactive` 时回退到 `wslc container exec`，而 `Get-WslContainerLog`、`Get-WslContainerStats`、`Copy-WslContainerFile`、`Enter-WslContainer` 和 `Get-WslContainerEvent` 使用 `wslc` CLI。

`Invoke-WslContainerCommand` 默认通过 WSLC SDK `Container.CreateProcess` 在运行中的容器内执行命令，传递命令行、环境和工作目录。它接受 `-Name`、`-Command`、`-Environment`（由名称和值组成的哈希表）、`-WorkingDirectory`、`-User`、`-Interactive`、`-Detach`、`-Session` 和 `-PassThru`。默认情况下，标准输出行写入管道，标准错误行写入错误流，非零退出码会抛出本地化的 `ContainerExecFailed` 错误。使用 `-PassThru` 时，命令返回包含 `ExitCode`、`StandardOutput` 和 `StandardError` 的对象，既不输出行，也不抛出错误。指定 `-User`、`-Detach` 或 `-Interactive` 时回退到 `wslc container exec`；`-Interactive` 会继承当前控制台，不能与 `-Detach` 或 `-PassThru` 组合。

`Get-WslContainerLog` 通过 `wslc container logs` 读取日志行，接受 `-Follow`、`-Tail`、`-Timestamps`、`-Since`、`-Until` 和 `-Details`；运行中与已停止的容器都可以读取日志。`Get-WslContainerStats` 运行 `wslc container stats --format json` 并返回解析后的对象，接受 `-Name`、`-All` 和 `-NoTrunc`。`Copy-WslContainerFile` 运行 `wslc container cp`；`-Source` 和 `-Destination` 可以是本地路径或 `CONTAINER:PATH` 操作数，`-Archive`、`-FollowLink` 和 `-Quiet` 控制复制行为。`Enter-WslContainer` 运行 `wslc container attach` 并继承当前控制台。`Get-WslContainerEvent` 运行 `wslc system events --format json`，接受 `-Since`、`-Until` 和 `-Filter`；未提供 `-Until` 时，事件流可能持续到命令被中断。与 `Invoke-WslContainerCommand` 一样，日志、复制和事件命令将标准输出行写入管道、将标准错误行写入错误流，并在命令以非零退出码结束时抛出本地化错误。这些命令都接受 `-Session`，省略时使用默认会话。

```powershell
Get-WslContainer -Name demo -Inspect
Invoke-WslContainerCommand -Name demo -Command '/bin/echo', 'hello'
Invoke-WslContainerCommand -Name demo -Command '/bin/sh', '-c', 'env' -Environment @{ FOO = 'bar' } -PassThru
Get-WslContainerLog -Name demo -Tail 100 -Timestamps
Get-WslContainerStats -Name demo
Copy-WslContainerFile -Source ./app.conf -Destination 'demo:/etc/app.conf'
Enter-WslContainer -Name demo
Get-WslContainerEvent -Since '2024-01-01T00:00:00Z' -Until '2024-01-02T00:00:00Z'
```

### 网络

| 命令 | 用途 |
| --- | --- |
| `Get-WslcNetwork` | 列出会话中的网络；`-Name` 按名称、ID 或唯一 ID 前缀筛选，`-Inspect` 返回 `wslc network inspect` 的 JSON。 |
| `New-WslcNetwork` | 创建网络并返回创建的网络对象。 |
| `Remove-WslcNetwork` | 删除一个或多个网络。 |
| `Connect-WslcNetwork` | 将容器连接到网络。 |
| `Disconnect-WslcNetwork` | 将容器从网络断开。 |
| `Clear-WslcNetwork` | 删除未使用的网络。 |

```powershell
$network = New-WslcNetwork -Name demo -Subnet 10.10.0.0/24 -Gateway 10.10.0.1
Get-WslcNetwork
Connect-WslcNetwork -Name demo -Container app -NetworkAlias web
Get-WslcNetwork -Name demo -Inspect
Clear-WslcNetwork -PassThru
```

网络命令在省略 `-Session` 时使用默认会话，并可按需创建默认会话。`Get-WslcNetwork` 通过 WSLC SDK 列出网络；`-Name` 按网络名称、ID 或唯一 ID 前缀筛选。使用 `-Inspect` 时必须提供 `-Name`，命令返回 `wslc network inspect --format json` 的 JSON 输出。`New-WslcNetwork` 通过 SDK 创建网络，接受 `-Name`、CIDR 形式的 `-Subnet`、`-Gateway`、`-EnableIPv6` 和 `-Internal`，并返回创建的网络。`Remove-WslcNetwork` 通过 SDK 删除网络，支持 `-Name` 和 `-PassThru`；不存在的名称会汇总到一个聚合错误中报告。`Connect-WslcNetwork` 运行 `wslc network connect`，接受 `-Name`、`-Container` 以及可选的 `-NetworkAlias`、`-IpAddress`、`-DriverOpt`、`-Link` 和 `-LinkLocalIP`；`Disconnect-WslcNetwork` 运行 `wslc network disconnect`，接受 `-Name` 和 `-Container`。配合 `-PassThru` 时两者都返回网络对象。`Clear-WslcNetwork` 运行 `wslc network prune --force`，支持可选的 `-Filter`；`-PassThru` 通过比较 prune 前后的网络，返回被删除的网络对象。

网络命令的 list/create/remove 使用 WSLC SDK，inspect/connect/disconnect/prune 使用 `wslc` CLI。`New-WslcNetwork`、`Remove-WslcNetwork`、`Connect-WslcNetwork`、`Disconnect-WslcNetwork` 和 `Clear-WslcNetwork` 支持 `-WhatIf` 和 `-Confirm`；`Get-WslcNetwork` 不支持。

### 卷

| 命令 | 用途 |
| --- | --- |
| `Get-WslcVolume` | 列出会话中的卷；`-Name` 按卷名筛选，`-Inspect` 返回 `wslc volume inspect` 的 JSON。 |
| `New-WslcVolume` | 创建 guest 或 vhd 卷并返回创建的卷对象。 |
| `Remove-WslcVolume` | 删除一个或多个卷。 |
| `Clear-WslcVolume` | 删除未使用的卷。 |

```powershell
$volume = New-WslcVolume -Name data
New-WslcVolume -Name disk -Driver vhd -SizeBytes 1073741824 -Type Dynamic
Get-WslcVolume
Remove-WslcVolume -Name data -PassThru
Clear-WslcVolume -All -PassThru
```

卷命令在省略 `-Session` 时使用默认会话，并可按需创建默认会话。`Get-WslcVolume` 通过 `wslc volume list --format json` 列出卷；`-Name` 按卷名筛选，使用 `-Inspect`（必须同时提供 `-Name`）时命令返回 `wslc volume inspect --format json` 的 JSON 输出。`New-WslcVolume` 接受 `-Name` 和 `-Driver`：`guest`（默认）或 `vhd`。guest 卷通过 `wslc` CLI 创建；vhd 卷通过 WSLC SDK 创建，必须提供 `-SizeBytes`，`-Type` 可取 `Dynamic`（默认）或 `Fixed`。命令返回创建的卷。`Remove-WslcVolume` 对 vhd 卷通过 SDK 删除，对 guest 卷通过 `wslc` CLI 删除；支持 `-Name` 和 `-PassThru`，不存在的名称会汇总到一个聚合错误中报告。`Clear-WslcVolume` 运行 `wslc volume prune`，支持 `-All` 和 `-Filter`；`-PassThru` 返回被删除的卷对象。

卷命令的 vhd 创建与删除使用 WSLC SDK，list/inspect、guest 卷的创建与删除以及 prune 使用 `wslc` CLI。`New-WslcVolume`、`Remove-WslcVolume` 和 `Clear-WslcVolume` 支持 `-WhatIf` 和 `-Confirm`；`Get-WslcVolume` 不支持。

## 依赖与配置策略

### 依赖版本单一文件

所有依赖版本保存在 `src/TheColdWorld.PowerShell.Wslc/dependencies.psd1`。每个包条目必须包含 `Version`，可选包含 `DownloadUrl`，并必须包含 `Sha512` 哈希：128 个小写十六进制字符，用于固定确切的包。代码必须从该文件读取版本、下载地址和哈希，不得硬编码。

```powershell
@{
    Packages = @{
        'PackageName' = @{
            Version     = '<version>'   # 必选
            Sha512      = '<128 个小写十六进制字符>'   # 必选，固定包哈希
            DownloadUrl = '<url>'       # 可选
        }
    }
}
```

下载内容在写入任何缓存之前，会先按固定的 `Sha512` 哈希和 NuGet 包签名进行校验。校验失败的包会被拒绝，已有的缓存内容会保留。

帮助程序还可以定义按架构区分的 `DownloadUrls` 和 `ChecksumsUrl`；URL 模板可以使用 `{Version}` 和 `{Architecture}` 占位符。

当前依赖包括 `Microsoft.WSL.Containers`、`Microsoft.Windows.SDK.NET.Ref` 和 `crane` helper；`crane` helper 在需要时下载到模块缓存。

### 代理与配置优先级

- 代理：显式参数（含强制无代理） > PowerShell 环境变量代理 > Windows 系统代理 > 无代理。
- 缓存目录：命令参数 > 模块设置 > `WSLC_CACHE_DIRECTORY` 环境变量 > `%TEMP%\TheColdWorld\Wslc`。
- 默认仓库：会话参数 > 模块设置 > `WSLC_DEFAULT_REPOSITORY_URI` 环境变量 > `docker.io`。模块设置为进程级，不持久化。

代理支持覆盖镜像拉取、镜像推送、镜像构建和容器运行。镜像拉取与推送无论是否配置代理都一律使用 `crane` helper，代理设置通过环境变量传递给 `crane`。`Connect-WslcRegistry` 对下载 `crane` helper 和 `crane auth login` 应用同样的代理优先级；`Disconnect-WslcRegistry` 只删除本地凭据，没有代理参数。仓库凭据来自 Docker 的配置文件（`%USERPROFILE%\.docker\config.json`），由 `Connect-WslcRegistry` 和 `Disconnect-WslcRegistry` 管理，而非 WSLC 的 `credentialStore`（`wincred` 或 `file`）。对于在会话内执行的操作，回环代理地址会使用会话的 `HostLoopback` 值进行改写。如果没有 `HostLoopback`，这些操作中的回环代理会被禁用并发出警告；非回环代理仍然可用。宿主侧下载不依赖 `HostLoopback`。

## 仓库结构

```text
src/TheColdWorld.PowerShell.Wslc/
  dependencies.psd1          # 依赖版本与可选下载地址
  TheColdWorld.PowerShell.Wslc.psd1
  TheColdWorld.PowerShell.Wslc.psm1
  Classes/
  Private/
  Public/
  en-US/
  zh-CN/
  tests/
    Invoke-Tests.ps1         # Pester 入口；默认运行 tests/Unit
    run-pester.mjs           # 定位 pwsh 并运行 Invoke-Tests.ps1
    PSScriptAnalyzerSettings.psd1
    Unit/
    Integration/
    Online/                  # 可选测试套件，需要网络访问
scripts/
  New-WslcHelp.ps1           # 生成本地化的 MAML 帮助文件
help/                        # platyPS markdown 源（英文生成，zh-CN 翻译）
.agents/docs/                # 面向 Agent 的设计文档
wiki/                        # GitHub wiki（子模块）
package.json                 # 仅用于开发的测试入口
```

模块清单、模块入口、会话、WSLC SDK、镜像、容器和配置实现以及 Pester 测试均已存在。公开命令的 comment-based help 通过 platyPS 生成的 MAML 外部帮助文件本地化到 `en-US/` 与 `zh-CN/`。镜像拉取覆盖现已位于 `src/TheColdWorld.PowerShell.Wslc/tests/Online` 下的可选在线测试套件中；默认测试保持离线。

## 发布

模块目录 `src/TheColdWorld.PowerShell.Wslc` 即发布包，其中包含 `tests/` 下的 Pester 测试。发布到 PowerShell Gallery 与 GitHub Release 由 CI 完成，不使用本地打包脚本，也不会在本地构建发布归档。

## 运行测试

在 PowerShell 中运行 Pester 测试套件：

```powershell
./src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1
```

`src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1` 默认运行 `src/TheColdWorld.PowerShell.Wslc/tests/Unit`；可通过 `-Path` 指定其他测试路径。本机需要安装 Pester 5 或更高版本以及 PSScriptAnalyzer，因为默认单元测试套件包含分析器测试。

### 在线集成测试

在线集成测试套件位于 `src/TheColdWorld.PowerShell.Wslc/tests/Online`，不属于默认运行范围。它需要网络访问，因为会从 Docker Hub 拉取 `alpine:3.20`。可通过以下命令显式运行：

```powershell
./src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1 -Path ./src/TheColdWorld.PowerShell.Wslc/tests/Online
```

`npm test` 保持离线，仅运行默认的单元测试套件。

也可以在仓库根目录运行 `npm test`，它会启动 `src/TheColdWorld.PowerShell.Wslc/tests/run-pester.mjs`。该 Node.js 启动器只负责定位 `pwsh`（依次尝试 `PWSH` 环境变量、`PATH`，以及从 WSL 运行时 `/mnt/c` 下的 Windows PowerShell 安装），随后运行 `src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1`。模块本身不依赖 Node.js。

## 开发状态

发布记录见 [CHANGELOG.md](CHANGELOG.md)，实现约束见 [Agents.md](Agents.md)。

## 相关文档

- [WSL 容器文档](https://learn.microsoft.com/en-us/windows/wsl/wsl-container)
- [WSL 容器 API 参考](https://wsl.dev/api-reference/)
- [Justin Grote / PowerShell.WSLC](https://github.com/JustinGrote/WSLC)（命令面的设计参考）

## 许可证

本项目使用 MIT 许可证。请参阅 [LICENSE](LICENSE)。
