# TheColdWorld.PowerShell.Wslc

**Language:** English | [简体中文](Readme.zh-cn.md)

> [!IMPORTANT]
> This plugin is  AI-generated.

A Windows PowerShell script module for managing WSL containers through the WSLC SDK (`Microsoft.WSL.Containers`).

## Overview

`TheColdWorld.PowerShell.Wslc` is a PowerShell script module. It provides PowerShell-style commands for session lifecycle, WSLC SDK loading, image management, container lifecycle, image builds, and module configuration.

## Requirements

- Windows with WSL container support available.
- PowerShell 7.5 or later (Core edition), as enforced by the module manifest.
- 64-bit process architecture (x64 or arm64).
- The `wslc` CLI on `PATH` for image export, image builds, session container enumeration, interactive containers, `Invoke-WslContainerCommand` when `-User`, `-Detach`, or `-Interactive` is specified, container logs/copy/attach/stats, system events, network inspect/connect/disconnect/prune, and volume list/inspect/guest creation/removal/prune.
- Network access when WSLC SDK packages are not already cached, and when the `crane` helper must be downloaded for image pulls, pushes, registry logins, or registry logouts.
- Docker's credential configuration (`%USERPROFILE%\.docker\config.json`, the same file used by `docker login`) for authenticated registries.

## Installation

Install the module from the PowerShell Gallery:

```powershell
Install-PSResource -Name TheColdWorld.PowerShell.Wslc -Repository PSGallery
Import-Module TheColdWorld.PowerShell.Wslc
```

To run the module from a source checkout, import the module directory directly:

```powershell
Import-Module ./src/TheColdWorld.PowerShell.Wslc
```

## Commands

### Sessions

| Command | Purpose |
| --- | --- |
| `New-WslcSession` | Create and start an explicit session, then return a session object. `-StoragePath` is mandatory. |
| `Get-WslcSession` | List tracked session objects; does not create a default session. |
| `Get-WslcSessionId` | Return a session name/ID; with no arguments, return the default session, creating it on demand if necessary. |
| `Stop-WslcSession` | Terminate and dispose a session; does not create a default session. |

```powershell
Import-Module ./src/TheColdWorld.PowerShell.Wslc

$session = New-WslcSession -Name build -StoragePath ./sessions/build -MemorySizeInMB 4096
Get-WslcSession
Get-WslcSessionId
Stop-WslcSession -All
```

#### Default session

The default session is created lazily. When a session-dependent command is invoked without `-Session` and the module instance has no live default session, the module creates the default session (or reuses a live session with the default name already registered in this process) and uses it for that command. Session-dependent commands are `Import-WslcImage`, `Export-WslcImage`, `Get-WslcImage`, `Remove-WslcImage`, `New-WslcImageTag`, `Push-WslcImage`, `Build-WslcImage`, `New-WslContainer`, `Get-WslContainer`, `Start-WslContainer`, `Stop-WslContainer`, `Remove-WslContainer`, `Invoke-WslContainerCommand`, `Get-WslContainerLog`, `Get-WslContainerStats`, `Copy-WslContainerFile`, `Enter-WslContainer`, `Get-WslContainerEvent`, `Get-WslcNetwork`, `New-WslcNetwork`, `Remove-WslcNetwork`, `Connect-WslcNetwork`, `Disconnect-WslcNetwork`, `Clear-WslcNetwork`, `Get-WslcVolume`, `New-WslcVolume`, `Remove-WslcVolume`, `Clear-WslcVolume`, and `Get-WslcSessionId`. `Get-WslcSession` only lists tracked sessions; `Stop-WslcSession` and argument completers do not create a default session. An explicit `-Session` value that is not tracked still raises a `SessionNotFound` error.

The default session name is `wslc-powershell-extension-default-<username>`, where `<username>` is the current Windows user name. Its storage directory is `<session.storagePath>\wslc\sessions\wslc-powershell-extension-default-<username>`, where `<session.storagePath>` is the `session.storagePath` value from the wslc settings file and defaults to `%LOCALAPPDATA%`.

The first explicitly created session becomes the module instance default session when no default session exists. Explicit sessions require `-StoragePath` and do not read the wslc settings file. Other explicit parameters and defaults are unchanged: `-HostLoopback` is empty by default, `-CpuCount` and `-MemorySizeInMB` of zero use the host defaults, and `-Timeout` defaults to six hours. If a session with the default name already exists outside this process, the module cannot attach to it because the SDK has no `OpenSession` API; it reports a localized conflict error instead.

#### wslc settings file

The module reads `%LOCALAPPDATA%\wslc\settings.yaml` (the wslc CLI settings file; see [wslc settings](https://aka.ms/wslc-settings)) only for the automatically created default session. The `session` section maps to the default session settings as follows:

| Settings key | Default session setting | Default |
| --- | --- | --- |
| `session.cpuCount` | CPU count | All logical processors. |
| `session.memorySize` | Memory size | 50% of physical memory. |
| `session.maxStorageSize` | Maximum VHD size | 1 TB. |
| `session.storagePath` | Storage base directory | `%LOCALAPPDATA%`. |
| `session.hostLoopback` | Host loopback name | `host.wslc.internal`; `none` disables it. |
| `session.idleTimeout` | Session idle timeout, in seconds | 30 seconds. |

Missing keys and the literal value `default` use the documented default. Invalid YAML, or an invalid value for a key, writes a warning and falls back to the default for the affected setting. `session.defaultBindingAddress` and `credentialStore` are not used by this module because the WSLC SDK `SessionSettings` has no corresponding properties.

Use `-Session` or `-All` with `Stop-WslcSession` to target other sessions. Use `New-WslcSession -DefaultRepositoryUri` to set a per-session default image repository.

`New-WslcSession -HostLoopback` configures the optional host-loopback hostname for an explicit session. Its default is empty, matching the SDK default of disabled host loopback. Set `-HostLoopback host.wslc.internal` (or another hostname) when containers in an explicit session need to resolve the Windows host loopback name. By contrast, the automatically created default session uses `session.hostLoopback` from the wslc settings file when it is present, which defaults to `host.wslc.internal` and is disabled by the value `none`. The value must be set when the session is created and cannot be changed afterward.

### WSLC SDK and configuration

| Command | Purpose |
| --- | --- |
| `Initialize-WslcSdk` | Explicitly load the WSLC SDK and its required assemblies. |
| `Set-WslcCacheDirectory` | Configure the process-scoped module cache directory. |
| `Set-WslcDefaultRepositoryUri` | Configure the process-scoped default image repository. |

### Images

| Command | Purpose |
| --- | --- |
| `Import-WslcImage` | Pull an image from a registry through `crane` or import a local archive; optionally save a pulled image. |
| `Get-WslcImage` | List images known to a session. |
| `Export-WslcImage` | Save an image known to a session to a local archive. |
| `Build-WslcImage` | Build an image from a Dockerfile and build context. |
| `Remove-WslcImage` | Delete one or more images through the WSLC SDK. |
| `New-WslcImageTag` | Add a tag to an existing image through the WSLC SDK. |
| `Push-WslcImage` | Push an image to its registry through `crane`. |
| `Connect-WslcRegistry` | Log in to a registry through `crane auth login`, with optional `-Proxy`/`-NoProxy`; credentials are stored in Docker's config file. |
| `Disconnect-WslcRegistry` | Log out of a registry through `crane auth logout`; only local credentials are removed. |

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

`Build-WslcImage` accepts the following parameters:

| Parameter | Alias | Description |
| --- | --- | --- |
| `-Context` | `-Path` | The build context directory. |
| `-Image` | | The image tag produced by the build. |
| `-Dockerfile` | `-File` | The Dockerfile path; when omitted, the default Dockerfile in the context is used. |
| `-BuildArgument` | `-BuildArg`, `-BuildArgs` | Build-time variables as a hashtable of names and values. |
| `-Label` | | Image labels as a hashtable of names and values. |
| `-Target` | | The build stage to produce. |
| `-NoCache` | | Disables the build cache. |
| `-Pull` | | Always attempts to pull newer base images. |
| `-Progress` | | Build progress output mode: `auto`, `tty`, `plain`, or `quiet`. |
| `-Output` | | The build output specification passed to `wslc build`. |
| `-Proxy` | | The HTTP or HTTPS proxy used for the build; overrides environment and system proxy settings. |
| `-NoProxy` | | Disables proxy detection for the build. |
| `-Session` | | The session that performs the build; when omitted, the default session is used. |
| `-PassThru` | | Returns the built image object. |

Image export, image builds, and session container enumeration use the `wslc` CLI found on `PATH`; image export and image builds continue to use that CLI, while image deletion and tagging use the WSLC SDK (`Session.DeleteImage` and `Session.TagImage`). Image pulls and pushes always use the `crane` helper, with or without a proxy; the helper is downloaded to the module cache when it is not present, and proxy settings are passed to it as environment variables. Local archive import (`Import-WslcImage -Path`) and loading a pulled archive use the WSLC SDK (`Session.LoadImage` and `Session.ImportImage`).

`Remove-WslcImage` deletes one or more images known to a session through the WSLC SDK `Session.DeleteImage`. It accepts `-Image`, `-Session`, and `-WhatIf`/`-Confirm`, and image objects from `Get-WslcImage` can be piped to it. Missing images are reported with `ImageNotFound`; failures are collected across all requested images and reported together as an `ImageOperationFailed` error after the remaining images are processed.

`New-WslcImageTag` adds a tag to an existing image through the WSLC SDK `Session.TagImage`. It accepts `-Image`, `-Tag`, `-Session`, and `-WhatIf`/`-Confirm`, and source image objects from `Get-WslcImage` can be piped to it. The target reference is resolved with the default repository; when it has no tag, `latest` is used.

`Push-WslcImage` pushes an image to its registry and accepts `-Image`, `-Session`, `-Proxy`, `-NoProxy`, and `-WhatIf`/`-Confirm`; image objects from `Get-WslcImage` can be piped to it. The image is saved to a temporary archive with `wslc save`, pushed with the `crane` helper, and the temporary archive is deleted afterward. Pushing always uses `crane`, whether or not a proxy applies; proxy settings (an explicit `-Proxy`, or the system proxy when `-NoProxy` is not specified) are passed to `crane` as environment variables.

Registry credentials for pulls and pushes come from Docker's config file (`%USERPROFILE%\.docker\config.json`), the same file used by `docker login`. Use `Connect-WslcRegistry` to log in and `Disconnect-WslcRegistry` to log out; they invoke `crane auth login` and `crane auth logout`. `Connect-WslcRegistry` accepts `-Proxy` and `-NoProxy`; the proxy resolved for `https://<registry>/v2/` is used both to download the `crane` helper and to run `crane auth login`, and is passed to `crane` as environment variables. `Disconnect-WslcRegistry` invokes `crane auth logout`, which only removes local credentials from Docker's config file and does not contact the registry, so it has no proxy parameters. Docker Hub aliases `docker.io`, `index.docker.io`, and `registry-1.docker.io` are normalized to `index.docker.io`. The password is passed to `crane` over standard input and is never placed on the command line, written to logs, or included in error messages. The WSLC `credentialStore` (`wincred` or `file`) is not used for registry pulls and pushes.

```powershell
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential)
Connect-WslcRegistry -Registry docker.io -UserName alice -Password (Read-Host -AsSecureString 'Password')
Disconnect-WslcRegistry -Registry registry.example.com
```

Image objects returned by `Get-WslcImage` can be piped into `New-WslContainer`, `Export-WslcImage`, `Remove-WslcImage`, `New-WslcImageTag`, and `Push-WslcImage`. Container objects returned by `Get-WslContainer` can be piped into `Start-WslContainer`, `Stop-WslContainer`, and `Remove-WslcContainer`:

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

Piping an image object into `New-WslContainer` cannot be combined with `-NoStart`, because PowerShell resolves the parameter set before pipeline binding; pass `-Image` explicitly when `-NoStart` is needed.

All commands with side effects support `-WhatIf` and `-Confirm`, including the image commands, `Import-WslcImage`, `Connect-WslcRegistry`, `Disconnect-WslcRegistry`, `New-WslcSession`, `Stop-WslcSession`, `Initialize-WslcSdk`, `Invoke-WslContainerCommand`, `Copy-WslContainerFile`, `Enter-WslcContainer`, and `Start-WslContainer`. Read-only commands do not support them.

### Containers

| Command | Purpose |
| --- | --- |
| `New-WslContainer` | Create and start a container; supports `-NoStart`, `-AsJob`, and `-Interactive` parameter sets. |
| `Get-WslContainer` | Get containers tracked for a session; `-Inspect -Name <container>` returns the SDK container inspect object. |
| `Start-WslContainer` | Start a container created with `-NoStart`. |
| `Stop-WslContainer` | Stop a container; `-Remove` also deletes it. |
| `Remove-WslContainer` | Delete a container. |
| `Invoke-WslContainerCommand` | Run a command in a running container with the WSLC SDK (`Container.CreateProcess`) by default, with `wslc container exec` fallback for `-User`, `-Detach`, and `-Interactive`. |
| `Get-WslContainerLog` | Read container logs through `wslc container logs`. |
| `Get-WslContainerStats` | Read container statistics through `wslc container stats --format json`. |
| `Copy-WslContainerFile` | Copy files between the host and a container through `wslc container cp`. |
| `Enter-WslContainer` | Attach to a running container through `wslc container attach`. |
| `Get-WslContainerEvent` | Read session system events through `wslc system events --format json`. |

Containers are tracked per session. When a session is created, the module enumerates the containers already present in the session once. Containers created by `New-WslContainer`, containers registered after `-Interactive` exits, and the initially enumerated containers can all be managed by these commands. Containers created by external tools after the session is created are not discovered automatically. The returned objects can be filtered through the PowerShell pipeline:

```powershell
$container = New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'
Get-WslContainer | Where-Object { $_.State -eq 'Running' }
New-WslContainer -Image alpine:3.20 -Name later -NoStart | Start-WslContainer
Stop-WslContainer -Name demo -Remove
```

`-ArgumentList` passes additional options to `wslc create` or `wslc run` and selects the CLI creation path. The CLI creation path is also selected automatically when `-Environment` or `-WorkingDirectory` is supplied without `-Command` or `-Entrypoint`. `-AsJob` can be combined with `-NoStart`; its job result is a container descriptor, and `Get-WslContainer` or the container commands materialize a managed container in the calling thread. `-Interactive` runs `wslc run -it` in the current console and cannot be combined with `-AsJob`.

`-Privileged` enables privileged mode for the container. It is supported only on the SDK creation path and cannot be expressed on the CLI path: it throws an error with the localized message ID `ContainerPrivilegedCliUnsupported` when combined with `-ArgumentList` or `-Interactive`, or when the CLI creation path is selected automatically (for example, when `-Environment` or `-WorkingDirectory` is supplied without `-Command` or `-Entrypoint`). To use `-Privileged`, keep creation on the SDK path: omit `-ArgumentList` and `-Interactive`, and supply `-Command` or `-Entrypoint` if the CLI path would otherwise be selected automatically.

Container cleanup stops containers and releases handles without deleting them. Containers that are configured for automatic removal are removed by the runtime after they stop.

`-Network` and `-NamedVolume` support argument completion for the networks and volumes of the selected session. When `-Session` is omitted, completion uses the default session.

`Get-WslContainer -Inspect -Name <container>` returns the container inspect object from the WSLC SDK instead of the session container list. `-Name` is required with `-Inspect`; the list behavior is unchanged. Inspect and default command execution use the WSLC SDK (`Container.Inspect()` and `Container.CreateProcess`); `Invoke-WslContainerCommand` falls back to `wslc container exec` only when `-User`, `-Detach`, or `-Interactive` is specified, while `Get-WslContainerLog`, `Get-WslContainerStats`, `Copy-WslContainerFile`, `Enter-WslContainer`, and `Get-WslContainerEvent` use the `wslc` CLI.

`Invoke-WslContainerCommand` runs a command in a running container through the WSLC SDK `Container.CreateProcess` by default, passing the command line, environment, and working directory. It accepts `-Name`, `-Command`, `-Environment` (a hashtable of names and values), `-WorkingDirectory`, `-User`, `-Interactive`, `-Detach`, `-Session`, and `-PassThru`. By default, standard output lines are written to the pipeline, standard error lines are written to the error stream, and a non-zero exit code throws a localized `ContainerExecFailed` error. With `-PassThru`, the command returns an object with `ExitCode`, `StandardOutput`, and `StandardError` instead of writing output lines or throwing. `-User`, `-Detach`, and `-Interactive` fall back to `wslc container exec`; `-Interactive` inherits the current console and cannot be combined with `-Detach` or `-PassThru`.

`Get-WslContainerLog` reads log lines through `wslc container logs` and accepts `-Follow`, `-Tail`, `-Timestamps`, `-Since`, `-Until`, and `-Details`; logs can be read for running and stopped containers. `Get-WslContainerStats` runs `wslc container stats --format json` and returns parsed objects; it accepts `-Name`, `-All`, and `-NoTrunc`. `Copy-WslContainerFile` runs `wslc container cp`; `-Source` and `-Destination` accept a local path or a `CONTAINER:PATH` operand, and `-Archive`, `-FollowLink`, and `-Quiet` control the copy. `Enter-WslContainer` runs `wslc container attach` and inherits the current console. `Get-WslContainerEvent` runs `wslc system events --format json` and accepts `-Since`, `-Until`, and `-Filter`; without `-Until`, the event stream may continue until the command is interrupted. Like `Invoke-WslContainerCommand`, the log, copy, and event commands write standard output lines to the pipeline and standard error lines to the error stream, and throw a localized error when the command exits with a non-zero code. All of these commands accept `-Session` and use the default session when it is omitted.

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

### Networks

| Command | Purpose |
| --- | --- |
| `Get-WslcNetwork` | List networks in a session; `-Name` filters by name, ID, or unique ID prefix, and `-Inspect` returns `wslc network inspect` JSON. |
| `New-WslcNetwork` | Create a network and return the created network object. |
| `Remove-WslcNetwork` | Delete one or more networks. |
| `Connect-WslcNetwork` | Connect a container to a network. |
| `Disconnect-WslcNetwork` | Disconnect a container from a network. |
| `Clear-WslcNetwork` | Remove unused networks. |

```powershell
$network = New-WslcNetwork -Name demo -Subnet 10.10.0.0/24 -Gateway 10.10.0.1
Get-WslcNetwork
Connect-WslcNetwork -Name demo -Container app -NetworkAlias web
Get-WslcNetwork -Name demo -Inspect
Clear-WslcNetwork -PassThru
```

Network commands use the default session when `-Session` is omitted and can create the default session on demand. `Get-WslcNetwork` lists networks through the WSLC SDK; `-Name` filters by network name, ID, or unique ID prefix. With `-Inspect`, `-Name` is required and the command returns the JSON output of `wslc network inspect --format json`. `New-WslcNetwork` creates the network through the SDK and accepts `-Name`, `-Subnet` in CIDR notation, `-Gateway`, `-EnableIPv6`, and `-Internal`; it returns the created network. `Remove-WslcNetwork` deletes networks through the SDK and supports `-Name` and `-PassThru`; names that do not exist are reported together in an aggregate error. `Connect-WslcNetwork` runs `wslc network connect` with `-Name`, `-Container`, and the optional `-NetworkAlias`, `-IpAddress`, `-DriverOpt`, `-Link`, and `-LinkLocalIP` parameters; `Disconnect-WslcNetwork` runs `wslc network disconnect` with `-Name` and `-Container`. With `-PassThru`, both return the network object. `Clear-WslcNetwork` runs `wslc network prune --force` with the optional `-Filter` parameter; `-PassThru` returns the removed network objects by comparing the networks before and after the prune.

Networks use the WSLC SDK for list, create, and remove, and the `wslc` CLI for inspect, connect, disconnect, and prune. `New-WslcNetwork`, `Remove-WslcNetwork`, `Connect-WslcNetwork`, `Disconnect-WslcNetwork`, and `Clear-WslcNetwork` support `-WhatIf` and `-Confirm`; `Get-WslcNetwork` does not.

### Volumes

| Command | Purpose |
| --- | --- |
| `Get-WslcVolume` | List volumes in a session; `-Name` filters by volume name, and `-Inspect` returns `wslc volume inspect` JSON. |
| `New-WslcVolume` | Create a guest or vhd volume and return the created volume object. |
| `Remove-WslcVolume` | Delete one or more volumes. |
| `Clear-WslcVolume` | Remove unused volumes. |

```powershell
$volume = New-WslcVolume -Name data
New-WslcVolume -Name disk -Driver vhd -SizeBytes 1073741824 -Type Dynamic
Get-WslcVolume
Remove-WslcVolume -Name data -PassThru
Clear-WslcVolume -All -PassThru
```

Volume commands use the default session when `-Session` is omitted and can create the default session on demand. `Get-WslcVolume` lists volumes with `wslc volume list --format json`; `-Name` filters by volume name, and with `-Inspect` (which requires `-Name`) the command returns the JSON output of `wslc volume inspect --format json`. `New-WslcVolume` accepts `-Name` and `-Driver` `guest` (the default) or `vhd`. Guest volumes are created with the `wslc` CLI; vhd volumes are created through the WSLC SDK and require `-SizeBytes`, with `-Type` set to `Dynamic` (the default) or `Fixed`. The command returns the created volume. `Remove-WslcVolume` deletes vhd volumes through the SDK and guest volumes with the `wslc` CLI; it supports `-Name` and `-PassThru`, and names that do not exist are reported together in an aggregate error. `Clear-WslcVolume` runs `wslc volume prune` with `-All` and `-Filter`; `-PassThru` returns the removed volume objects.

Volumes use the WSLC SDK to create and delete vhd volumes, and the `wslc` CLI to list, inspect, create and remove guest volumes, and prune. `New-WslcVolume`, `Remove-WslcVolume`, and `Clear-WslcVolume` support `-WhatIf` and `-Confirm`; `Get-WslcVolume` does not.

## Dependency and configuration policy

### Single dependency version file

All dependency versions live in `src/TheColdWorld.PowerShell.Wslc/dependencies.psd1`. Every package entry has a mandatory `Version`, an optional `DownloadUrl`, and a mandatory `Sha512` hash: 128 lowercase hexadecimal characters that pin the exact package. Code must read versions, URLs, and hashes from this file instead of hard-coding them.

```powershell
@{
    Packages = @{
        'PackageName' = @{
            Version     = '<version>'   # mandatory
            Sha512      = '<128 lowercase hex characters>'   # mandatory pinned package hash
            DownloadUrl = '<url>'       # optional
        }
    }
}
```

Downloads are verified against the pinned `Sha512` hash and the package's NuGet signature before anything is written to the cache. A package that fails verification is rejected, and existing cache contents are preserved.

Helpers may also define architecture-specific `DownloadUrls` and `ChecksumsUrl`; URL templates may use `{Version}` and `{Architecture}` placeholders.

The current dependency set covers `Microsoft.WSL.Containers`, `Microsoft.Windows.SDK.NET.Ref`, and the `crane` helper, which is downloaded to the module cache on demand.

### Proxy and configuration precedence

- Proxy: explicit parameter (including forced no-proxy) > PowerShell environment proxy variables > Windows system proxy > no proxy.
- Cache directory: command parameter > module setting > `WSLC_CACHE_DIRECTORY` environment variable > `%TEMP%\TheColdWorld\Wslc`.
- Default repository: session parameter > module setting > `WSLC_DEFAULT_REPOSITORY_URI` environment variable > `docker.io`. The module setting is process-scoped and is not persisted.

Proxy support covers image pulls, image pushes, image builds, and container runs. Image pulls and pushes always use the `crane` helper, with or without a proxy; proxy settings are passed to `crane` as environment variables. `Connect-WslcRegistry` applies the same proxy precedence to downloading the `crane` helper and to `crane auth login`; `Disconnect-WslcRegistry` only removes local credentials and has no proxy parameters. Registry credentials come from Docker's config file (`%USERPROFILE%\.docker\config.json`), managed with `Connect-WslcRegistry` and `Disconnect-WslcRegistry`, rather than the WSLC `credentialStore` (`wincred` or `file`). For operations that execute inside a session, a loopback proxy address is rewritten to the session `HostLoopback` value. Without `HostLoopback`, loopback proxies are disabled for those operations and a warning is written; non-loopback proxies remain available. Host-side downloads do not require `HostLoopback`.

## Repository layout

```text
src/TheColdWorld.PowerShell.Wslc/
  dependencies.psd1          # dependency versions and optional download URLs
  TheColdWorld.PowerShell.Wslc.psd1
  TheColdWorld.PowerShell.Wslc.psm1
  Classes/
  Private/
  Public/
  en-US/
  zh-CN/
  tests/
    Invoke-Tests.ps1         # Pester entry point; defaults to tests/Unit
    run-pester.mjs           # locates pwsh and runs Invoke-Tests.ps1
    PSScriptAnalyzerSettings.psd1
    Unit/
    Integration/
    Online/                  # opt-in suite requiring internet access
scripts/
  New-WslcHelp.ps1           # generates the localized MAML help files
help/                        # platyPS markdown source (en generated, zh-CN translated)
.agents/docs/                # agent-facing design docs
wiki/                        # GitHub wiki (submodule)
package.json                 # development-only test entry point
```

The module manifest, root module, session, WSLC SDK, image, container, and configuration implementations, and Pester tests exist. Comment-based help for public commands is localized to `en-US/` and `zh-CN/` via platyPS-generated MAML external help files. Image-pull coverage now lives in the opt-in online suite under `src/TheColdWorld.PowerShell.Wslc/tests/Online`; the default tests remain offline.

## Publishing

The module directory `src/TheColdWorld.PowerShell.Wslc` is the publishable package, and it includes the Pester tests under `tests/`. Publishing to the PowerShell Gallery and GitHub Release is performed by CI rather than a local packaging script; no release archive is built locally.

## Running the tests

Run the Pester suite from PowerShell:

```powershell
./src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1
```

`src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1` defaults to `src/TheColdWorld.PowerShell.Wslc/tests/Unit`; pass `-Path` to run other test paths. Pester 5 or later and PSScriptAnalyzer must be installed on the machine, because the default unit suite contains the analyzer test.

### Online integration tests

The online integration suite lives in `src/TheColdWorld.PowerShell.Wslc/tests/Online` and is not part of the default run. It requires internet access, because it pulls `alpine:3.20` from Docker Hub. Run it explicitly with:

```powershell
./src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1 -Path ./src/TheColdWorld.PowerShell.Wslc/tests/Online
```

`npm test` remains offline and runs only the default unit suite.

From the repository root you can also run `npm test`, which starts `src/TheColdWorld.PowerShell.Wslc/tests/run-pester.mjs`. The Node.js launcher only locates `pwsh` (from the `PWSH` environment variable, from `PATH`, or from a Windows PowerShell install under `/mnt/c` when running from WSL) and then runs `src/TheColdWorld.PowerShell.Wslc/tests/Invoke-Tests.ps1`. The module itself has no Node.js dependencies.

## Development status

See [CHANGELOG.md](CHANGELOG.md) for release history and [Agents.md](Agents.md) for contribution and implementation constraints.

## Related documentation

- [WSL container documentation](https://learn.microsoft.com/en-us/windows/wsl/wsl-container)
- [WSL container API reference](https://wsl.dev/api-reference/)
- [Justin Grote / PowerShell.WSLC](https://github.com/JustinGrote/WSLC) (design reference for the command surface)

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).
