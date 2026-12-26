# about_Wslc

## Short description

Describes the `TheColdWorld.PowerShell.Wslc` module for managing WSL container sessions, images, and containers through the WSLC SDK (`Microsoft.WSL.Containers`).

## Long description

`TheColdWorld.PowerShell.Wslc` is a Windows PowerShell script module that provides PowerShell-style commands for:

- WSL container session lifecycle.
- On-demand loading of the WSLC SDK assemblies.
- Image pull, import, export, builds, deletion, tagging, and push.
- Registry login and logout through `crane auth` and Docker's config file.
- Container creation, listing, starting, stopping, and removal.
- Container command execution, logs, file copy, attach, statistics, and system events.
- Network listing, creation, removal, container attach/detach, and pruning.
- Volume listing, creation, removal, and pruning for guest and VHD volumes.
- Process-scoped control of the cache directory and default image repository.

The module does not load the WSLC SDK when it is imported. The SDK is loaded on first use by a public command, or explicitly with `Initialize-WslcSdk`. See [Readme.md](../../Readme.md) for the full project overview.

## Prerequisites

- Windows with WSL container support available.
- PowerShell 7.5 or later (Core edition), as enforced by the module manifest.
- A 64-bit process architecture (x64 or arm64).
- The `wslc` CLI on `PATH` for image export, image builds, session container enumeration, interactive containers, `Invoke-WslContainerCommand` when `-User`, `-Detach`, or `-Interactive` is specified, container logs/copy/attach/stats, system events, network inspect/connect/disconnect/prune, and volume list/inspect/guest creation/removal/prune. Image deletion and tagging use the WSLC SDK; image pulls, pushes, registry logins, and registry logouts use the `crane` helper, which is downloaded to the module cache when it is not present.
- Docker's credential configuration (`%USERPROFILE%\.docker\config.json`, the same file used by `docker login`) for authenticated registries.
- Network access when WSLC SDK packages are not already cached, or when the `crane` helper must be downloaded.

Platform checks run before the WSLC SDK is loaded and report a clear error on unsupported systems. Commands that require `wslc` report an error when the CLI cannot be found.

## Sessions

A session is a tracked WSL container environment that owns images and containers. Commands that accept `-Session` use the default session when the parameter is omitted.

The default session is created lazily. When a session-dependent command is invoked without `-Session` and the module instance has no live default session, the module creates the default session (or reuses a live session with the default name already registered in the process) and uses it for that command. Session-dependent commands are `Import-WslcImage`, `Export-WslcImage`, `Get-WslcImage`, `Remove-WslcImage`, `New-WslcImageTag`, `Push-WslcImage`, `Build-WslcImage`, `New-WslContainer`, `Get-WslContainer`, `Start-WslContainer`, `Stop-WslContainer`, `Remove-WslContainer`, `Invoke-WslContainerCommand`, `Get-WslContainerLog`, `Get-WslContainerStats`, `Copy-WslContainerFile`, `Enter-WslContainer`, `Get-WslContainerEvent`, `Get-WslcNetwork`, `New-WslcNetwork`, `Remove-WslcNetwork`, `Connect-WslcNetwork`, `Disconnect-WslcNetwork`, `Clear-WslcNetwork`, `Get-WslcVolume`, `New-WslcVolume`, `Remove-WslcVolume`, `Clear-WslcVolume`, and `Get-WslcSessionId`. `Get-WslcSession` only lists tracked sessions; `Stop-WslcSession` and argument completers do not create a default session. An explicit `-Session` value that is not tracked still raises a `SessionNotFound` error.

The default session name is `wslc-powershell-extension-default-<username>`, where `<username>` is the current Windows user name. Its storage directory is `<session.storagePath>\wslc\sessions\wslc-powershell-extension-default-<username>`, where `<session.storagePath>` is the `session.storagePath` value from the wslc settings file and defaults to `%LOCALAPPDATA%`.

| Command | Description |
| --- | --- |
| `New-WslcSession` | Creates and starts an explicit session, then returns the session object. `-StoragePath` is mandatory. |
| `Get-WslcSession` | Lists session objects tracked by the current process; does not create a default session. |
| `Get-WslcSessionId` | Returns a session name or, with no arguments, the default session name, creating the default session on demand if necessary. |
| `Stop-WslcSession` | Terminates and disposes one or more sessions; does not create a default session. |

### New-WslcSession

`New-WslcSession` creates, starts, and registers an explicit session. Explicit sessions do not read the wslc settings file; only the automatically created default session does. The first session explicitly created by a module instance becomes its default session when no default session exists. Parameters:

| Parameter | Description |
| --- | --- |
| `-Name` | The session name. When omitted, a unique name is generated. |
| `-StoragePath` | The session storage directory. This parameter is mandatory; there is no module cache fallback. |
| `-CpuCount` | The number of CPUs assigned to the session. Zero uses the host processor count. |
| `-MemorySizeInMB` | The session memory size in MB. Zero uses half of the host physical memory. |
| `-Timeout` | The session timeout. The default is six hours. |
| `-EnableGpu` | Enables GPU access for the session. |
| `-HostLoopback` | The host loopback hostname reported to the session. The default is empty (disabled). The value is fixed when the session is created and cannot be changed afterward. |
| `-DefaultRepositoryUri` | The default image repository for the session. |

When a session is created, the module enumerates the containers already present in it once by using the `wslc` CLI. If enumeration fails, a warning is written. Containers created by external tools after the session is created are not discovered automatically.

### wslc settings file

The module reads `%LOCALAPPDATA%\wslc\settings.yaml` (the wslc CLI settings file; see [wslc settings](https://aka.ms/wslc-settings)) only when it automatically creates the default session. The `session` section maps to the default session settings as follows:

| Settings key | Default session setting | Default |
| --- | --- | --- |
| `session.cpuCount` | CPU count | All logical processors. |
| `session.memorySize` | Memory size | 50% of physical memory. |
| `session.maxStorageSize` | Maximum VHD size | 1 TB. |
| `session.storagePath` | Storage base directory | `%LOCALAPPDATA%`. |
| `session.hostLoopback` | Host loopback name | `host.wslc.internal`; `none` disables it. |
| `session.idleTimeout` | Session idle timeout, in seconds | 30 seconds. |

Missing keys and the literal value `default` use the documented default. Invalid YAML, or an invalid value for a key, writes a warning and falls back to the default for the affected setting. `session.defaultBindingAddress` and `credentialStore` are not used by this module because the WSLC SDK `SessionSettings` has no corresponding properties.

If a session with the default name already exists outside this process, the module cannot attach to it because the SDK has no `OpenSession` API; it reports a localized conflict error instead.

### Get-WslcSession and Get-WslcSessionId

`Get-WslcSession` lists live sessions tracked by the current process. It does not create a default session. Use `-Name` to return only sessions with the specified names. Stopped sessions are not returned.

`Get-WslcSessionId` returns the identifier of a session. Use `-Session` (alias `-Name`) to select a tracked session; it does not create a session, and an unknown name raises a `SessionNotFound` error. When `-Session` is omitted, it returns the default session identifier, creating the default session on demand if none exists.

### Stop-WslcSession

`Stop-WslcSession` terminates and disposes the specified sessions and removes them from tracking. With no arguments, it stops the default session; it does not create a default session when none exists. Use `-Session` for named sessions or `-All` for every session tracked by the current process. Stopping a session that is already stopped has no effect.

## WSLC SDK and configuration

| Command | Description |
| --- | --- |
| `Initialize-WslcSdk` | Explicitly loads the WSLC SDK and its required assemblies. |
| `Set-WslcCacheDirectory` | Configures the process-scoped module cache directory. |
| `Set-WslcDefaultRepositoryUri` | Configures the process-scoped default image repository. |

`Initialize-WslcSdk` downloads the configured WSLC SDK packages when they are not cached, writes the required runtime assemblies to the cache, and loads them into the current process. Use `-CacheDirectory` to override the cache directory for that call. Network access is required unless the packages are already cached.

`Set-WslcCacheDirectory` sets the directory used for WSLC SDK assemblies and helper executables. The setting applies to the current process, is not persisted, and takes precedence over the `WSLC_CACHE_DIRECTORY` environment variable. Parameters:

- `-Path` (aliases `-CacheDirectory`, `-FullName`): The cache directory path.
- `-PassThru`: Returns the resolved cache directory.

`Set-WslcDefaultRepositoryUri` sets the repository used to resolve image references that do not include a registry. The setting applies to the current process, is not persisted, and takes precedence over the `WSLC_DEFAULT_REPOSITORY_URI` environment variable. A session's `-DefaultRepositoryUri` takes precedence over this setting. Parameters:

- `-DefaultRepositoryUri` (aliases `-RepositoryUri`, `-Uri`): The default repository, such as `docker.io` or `registry.example.com/team`.
- `-PassThru`: Returns the normalized repository value.

Both configuration commands support `-WhatIf` and `-Confirm`.

## Images

| Command | Description |
| --- | --- |
| `Import-WslcImage` | Pulls an image from a registry through `crane` or imports a local archive; optionally saves a pulled image. |
| `Get-WslcImage` | Lists images known to a session. |
| `Export-WslcImage` | Saves an image known to a session to a local archive. |
| `Build-WslcImage` | Builds an image from a Dockerfile and build context. |
| `Remove-WslcImage` | Deletes one or more images through the WSLC SDK. |
| `New-WslcImageTag` | Adds a tag to an existing image through the WSLC SDK. |
| `Push-WslcImage` | Pushes an image to its registry through `crane`. |
| `Connect-WslcRegistry` | Logs in to a registry through `crane auth login`, with optional `-Proxy`/`-NoProxy`; credentials are stored in Docker's config file. |
| `Disconnect-WslcRegistry` | Logs out of a registry through `crane auth logout`; only local credentials are removed. |

Session-dependent image commands use the default session when `-Session` is omitted.

### Import-WslcImage

`Import-WslcImage` has two parameter sets:

- Repository set: `-Image` selects the repository image reference to pull. `-SavePath` saves the pulled image as an archive after a successful pull. `-Proxy` and `-NoProxy` control proxying for the pull.
- Archive set: `-Path` (alias `-ArchivePath`) selects the local image archive to load. `-ImageName` assigns an image name; when omitted, archive metadata is loaded as-is.

`-Session` selects the session that receives the image, and `-PassThru` returns the imported image object. Repository references without a registry are resolved with the session, module, or environment default repository before pulling. Pulling from a registry requires network access and always uses the `crane` helper defined in `dependencies.psd1`, which is downloaded to the module cache when it is not present. Proxy settings are passed to `crane` as environment variables. Registry credentials come from Docker's config file; use `Connect-WslcRegistry` to log in. Loading a local archive uses the WSLC SDK (`Session.LoadImage` or `Session.ImportImage`).

### Get-WslcImage

`Get-WslcImage` returns the image objects reported by the WSLC SDK for the specified session, sorted by name. Use `-Session` to select a session.

### Export-WslcImage

`Export-WslcImage` saves an image known to a session as a local tar archive and returns the archive file object. Parameters:

- `-Image`: The image reference to save.
- `-Path`: The destination archive path.
- `-Session`: The session that contains the image.

An existing archive at the destination is replaced only after the export succeeds. Image export uses the `wslc` CLI found on `PATH`. The command supports `-WhatIf` and `-Confirm`.

### Build-WslcImage

`Build-WslcImage` builds an image in a session using the `wslc` CLI. The image tag is resolved with the session, module, or environment default repository before the build. `wslc` must be on `PATH`. Parameters:

| Parameter | Alias | Description |
| --- | --- | --- |
| `-Context` | `-Path` | The build context directory. |
| `-Image` | | The image tag produced by the build. |
| `-Dockerfile` | `-File` | The Dockerfile path; when omitted, the image default Dockerfile location is used. |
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

The command supports `-WhatIf` and `-Confirm`.

### Remove-WslcImage

`Remove-WslcImage` deletes one or more images known to a session through the WSLC SDK `Session.DeleteImage`. Parameters:

- `-Image`: One or more image references or image objects from `Get-WslcImage`, matched by name.
- `-Session`: The session that contains the images; when omitted, the default session is used.

Missing images are reported with the localized `ImageNotFound` error. Deletion failures are collected across all requested images and reported together as an `ImageOperationFailed` error after the remaining images are processed. The command supports `-WhatIf` and `-Confirm`.

### New-WslcImageTag

`New-WslcImageTag` adds a tag to an existing image through the WSLC SDK `Session.TagImage`. Parameters:

- `-Image`: The source image reference or image object from `Get-WslcImage`.
- `-Tag`: The target image reference, such as `registry.example.com/team/alpine:3.20`. When no tag is given, `latest` is used.
- `-Session`: The session that contains the image; when omitted, the default session is used.

The target reference is resolved with the default repository before tagging. The command supports `-WhatIf` and `-Confirm`.

### Push-WslcImage

`Push-WslcImage` pushes an image to its registry. Parameters:

- `-Image`: The image reference or image object from `Get-WslcImage`.
- `-Session`: The session that contains the image; when omitted, the default session is used.
- `-Proxy`: The HTTP or HTTPS proxy used to push the image; overrides environment and system proxy settings.
- `-NoProxy`: Forces the push to bypass proxy settings, including system proxy settings.

Pushing always uses the `crane` helper, whether or not a proxy applies. The image is first saved to a temporary archive with `wslc save`, which is deleted after the push. Proxy settings (an explicit `-Proxy`, the system proxy, or `-NoProxy` bypassing the system proxy) are passed to `crane` as environment variables. The `crane` helper is defined in `dependencies.psd1` and is downloaded to the module cache when it is not present. Pushing requires network access. The command supports `-WhatIf` and `-Confirm`.

Registry credentials for pulls and pushes come from Docker's config file (`%USERPROFILE%\.docker\config.json`), the same file used by `docker login`. Use `Connect-WslcRegistry` and `Disconnect-WslcRegistry` to manage them. The WSLC `credentialStore` (`wincred` or `file`) is not used for registry pulls and pushes.

Image export and image builds use the `wslc` CLI; image deletion and tagging use the WSLC SDK; image pulls and pushes use `crane`. Local archive import (`Import-WslcImage -Path`) and loading a pulled archive use the WSLC SDK. `Get-WslcImage` output can be piped into `New-WslcContainer`, `Export-WslcImage`, `Remove-WslcImage`, `New-WslcImageTag`, and `Push-WslcImage`; `Get-WslContainer` output can be piped into `Start-WslContainer`, `Stop-WslContainer`, and `Remove-WslcContainer`.

All side-effect public commands support `-WhatIf` and `-Confirm`, including `Import-WslcImage`, `Connect-WslcRegistry`, `Disconnect-WslcRegistry`, `New-WslcSession`, `Stop-WslcSession`, `Initialize-WslcSdk`, `Invoke-WslContainerCommand`, `Copy-WslContainerFile`, `Enter-WslcContainer`, `Start-WslContainer`, `Remove-WslcImage`, `New-WslcImageTag`, and `Push-WslcImage`. Read-only commands do not support them.

### Connect-WslcRegistry and Disconnect-WslcRegistry

`Connect-WslcRegistry` logs in to a registry by invoking `crane auth login`. Credentials are written to Docker's config file (`%USERPROFILE%\.docker\config.json`), the same file used by `docker login`, so subsequent image pulls and pushes through `crane` use them automatically. Proxy settings follow the same precedence as other operations and are resolved for `https://<registry>/v2/`; they are passed to both the `crane` helper download and `crane auth login` as environment variables. Parameters:

- `-Registry`: The registry host name, such as `index.docker.io` or `registry.example.com`. `docker.io`, `index.docker.io`, and `registry-1.docker.io` are normalized to `index.docker.io`; a scheme or path is ignored. When omitted, `index.docker.io` is used.
- `-Credential`: A `PSCredential` whose user name and password are used to log in.
- `-UserName` and `-Password`: The user name and a `SecureString` password used to log in.
- `-Proxy`: The HTTP or HTTPS proxy used to download the `crane` helper and log in; overrides environment and system proxy settings.
- `-NoProxy`: Forces the crane download and login to bypass proxy settings, including system proxy settings.
- `-PassThru`: Returns a summary object with `Registry` and `UserName` properties.

The password is passed to `crane` over standard input (`--password-stdin`) and is never placed on the command line, written to logs, or included in error messages. The command supports `-WhatIf` and `-Confirm`.

`Disconnect-WslcRegistry` logs out of a registry by invoking `crane auth logout`, removing the registry's credentials from Docker's config file. Because `crane auth logout` only removes local credentials and does not contact the registry, it has no proxy parameters. It accepts `-Registry` (default `index.docker.io`), `-PassThru` (returns a summary object with the `Registry` property), and `-WhatIf`/`-Confirm`.

```powershell
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential)
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential) -Proxy http://proxy:8080
Connect-WslcRegistry -Registry docker.io -UserName alice -Password (Read-Host -AsSecureString 'Password')
Disconnect-WslcRegistry -Registry registry.example.com
```

Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and the `crane` helper defined in `dependencies.psd1`, which is downloaded to the module cache when it is not present. Registry access requires network access.

## Containers

Containers are tracked per session. The containers initially enumerated when the session was created, containers created by `New-WslContainer`, and containers registered after `-Interactive` exits can all be managed by these commands. Containers created by external tools after the session is created are not discovered automatically. Returned objects can be filtered through the PowerShell pipeline.

| Command | Description |
| --- | --- |
| `New-WslContainer` | Creates a container; starts it by default and supports `-NoStart`, `-AsJob`, and `-Interactive` parameter sets. |
| `Get-WslContainer` | Gets containers tracked for a session, or returns the SDK container inspect object with `-Inspect`. |
| `Start-WslContainer` | Starts a container created with `-NoStart`. |
| `Stop-WslContainer` | Stops a container; `-Remove` also deletes it. |
| `Remove-WslContainer` | Deletes a container. |
| `Invoke-WslContainerCommand` | Runs a command in a running container with the WSLC SDK (`Container.CreateProcess`) by default, with `wslc container exec` fallback for `-User`, `-Detach`, and `-Interactive`. |
| `Get-WslContainerLog` | Reads container logs through `wslc container logs`. |
| `Get-WslContainerStats` | Reads container statistics through `wslc container stats --format json`. |
| `Copy-WslContainerFile` | Copies files between the host and a container through `wslc container cp`. |
| `Enter-WslContainer` | Attaches to a running container through `wslc container attach`. |
| `Get-WslContainerEvent` | Reads session system events through `wslc system events --format json`. |

Container commands use the default session when `-Session` is omitted and are session-dependent commands that can create the default session on demand. `Get-WslContainer`, `Start-WslContainer`, `Stop-WslContainer`, and `Remove-WslContainer` accept container names, IDs, or unique ID prefixes where names are accepted. `Start-WslContainer`, `Stop-WslContainer`, and `Remove-WslContainer` also accept `WslContainer` objects from the pipeline through `-InputObject`. Container inspect and default command execution use the WSLC SDK; `Invoke-WslContainerCommand` falls back to `wslc container exec` only when `-User`, `-Detach`, or `-Interactive` is specified, while `Get-WslContainerLog`, `Get-WslContainerStats`, `Copy-WslContainerFile`, `Enter-WslContainer`, and `Get-WslContainerEvent` use the `wslc` CLI.

### New-WslContainer

`New-WslContainer` creates a container from an image and starts it by default. `-Image` is mandatory. `-Name` sets the container name; when omitted, a unique name is generated. `-NoStart` creates the container without starting it and can be combined with `-AsJob`.

The command supports the following container configuration parameters:

- `-Command`, `-Entrypoint`, `-Environment`, `-WorkingDirectory`
- `-Port`, `-Volume`, `-NamedVolume`
- `-HostName`, `-DomainName`, `-NetworkingMode` (`None` or `Bridged`), `-Network`, `-NetworkAlias`, `-IpAddress`
- `-CapabilityAdd`, `-CapabilityDrop`
- `-Gpu`, `-Privileged`, `-Remove`
- `-Proxy`, `-NoProxy`
- `-ArgumentList`

`-NetworkingMode` cannot be combined with `-Network`. `-NetworkAlias` and `-IpAddress` require `-Network`. `-Proxy` and `-NoProxy` control proxying for the image pull and the container.

By default, the WSLC SDK creates the container. The CLI creation path is selected when `-ArgumentList` is supplied, or automatically when `-Environment` or `-WorkingDirectory` is supplied without `-Command` or `-Entrypoint`. `-Interactive` runs `wslc run -it` in the current console and cannot be combined with `-AsJob`; the container is registered after the interactive session exits if it still exists.

`-AsJob` creates and starts the container in a PowerShell thread job and returns the job. The job result is a container descriptor; use `Get-WslContainer`, or pass the descriptor to `Start-WslContainer`, `Stop-WslContainer`, or `Remove-WslContainer`, to obtain and manage the container in the calling thread.

`-Privileged` is supported only on the SDK creation path. It throws an error when combined with `-ArgumentList` or `-Interactive`, or when the CLI path is selected automatically. To use `-Privileged`, omit `-ArgumentList` and `-Interactive`, and supply `-Command` or `-Entrypoint` if the CLI path would otherwise be selected. `-Remove` automatically removes the container after it stops. The command supports `-WhatIf` and `-Confirm`.

`-Network` and `-NamedVolume` support argument completion for the networks and volumes of the selected session. When `-Session` is omitted, completion uses the default session.

### Get-WslContainer

`Get-WslContainer` returns containers tracked for the session, sorted by name. `-Name` accepts one or more names, full IDs, or unique ID prefixes. Results can be filtered through the pipeline, for example with `Where-Object`.

With `-Inspect`, `-Name` is required and the command returns the parsed container inspect objects from the WSLC SDK `Inspect` method, preserving the order of the requested names. The list behavior is unchanged.

### Start-WslContainer

`Start-WslContainer` starts containers that were created without starting them. Containers can be selected with `-Name` (alias `-ContainerName`) and `-Session`, or passed as `WslContainer` objects through the pipeline. A container that is already running is left unchanged. `-PassThru` returns the container objects after they are started. Only the `-Name` parameter set accepts `-Session`.

### Stop-WslContainer

`Stop-WslContainer` stops containers by name/ID or pipeline object. Parameters:

- `-Name` (alias `-ContainerName`): The names or IDs of the containers to stop.
- `-Session`: The session that contains the containers. Only available with the `-Name` parameter set.
- `-InputObject`: One or more `WslContainer` objects from the pipeline.
- `-Signal`: The signal sent to the container init process. The default is `SIGTERM`.
- `-Timeout`: The time to wait for the container to stop. The default is ten seconds.
- `-Remove`: Deletes the container after it stops and removes it from tracking.
- `-PassThru`: Returns the container objects that were not deleted.

Containers that are already stopped are left unchanged. The command supports `-WhatIf` and `-Confirm`.

### Remove-WslContainer

`Remove-WslContainer` deletes containers by name/ID or pipeline object and removes them from tracking. A running container must be stopped first unless `-Force` is specified. The command supports `-WhatIf` and `-Confirm`.

### Invoke-WslContainerCommand

`Invoke-WslContainerCommand` runs a command in a running container through the WSLC SDK `Container.CreateProcess` by default, passing the command line, environment, and working directory. `-Name` and `-Command` are mandatory. When `-User`, `-Detach`, or `-Interactive` is specified, the command falls back to `wslc container exec`. Parameters:

| Parameter | Description |
| --- | --- |
| `-Name` | The name or ID of the container. |
| `-Command` | The command and its arguments; each element is passed separately. |
| `-Environment` | Environment variables as a hashtable of names and values. |
| `-WorkingDirectory` | The working directory inside the container. |
| `-User` | The user inside the container. |
| `-Interactive` | Runs the command attached to the current console and inherits it; cannot be combined with `-Detach` or `-PassThru`. |
| `-Detach` | Runs the command in the background; cannot be combined with `-Interactive`. |
| `-Session` | The session that contains the container; when omitted, the default session is used. |
| `-PassThru` | Returns `ExitCode`, `StandardOutput`, and `StandardError` instead of writing output lines or throwing on a non-zero exit code; cannot be combined with `-Interactive`. |

By default, standard output lines are written to the pipeline, standard error lines are written to the error stream, and a non-zero exit code throws a localized `ContainerExecFailed` error. With `-PassThru`, an object containing `ExitCode`, `StandardOutput`, and `StandardError` is returned instead. `-Interactive` inherits the current console and cannot be combined with `-Detach` or `-PassThru`.

### Get-WslContainerLog

`Get-WslContainerLog` reads log lines through `wslc container logs`; logs can be read for running and stopped containers. `-Name` (mandatory) selects the container and `-Session` selects the session. `-Follow` streams new log lines until the command is interrupted, `-Tail` returns the last number of lines, `-Timestamps` adds timestamps, `-Since` and `-Until` bound the time range, and `-Details` adds extra log detail. Standard output lines are written to the pipeline, standard error lines to the error stream, and a non-zero exit code throws a localized error.

### Get-WslContainerStats

`Get-WslContainerStats` runs `wslc container stats --format json` and returns parsed objects. `-Name` selects one or more containers; when omitted, statistics for all containers in the session are requested. `-All` includes stopped containers and `-NoTrunc` disables value truncation. A non-zero exit code throws a localized error.

### Copy-WslContainerFile

`Copy-WslContainerFile` runs `wslc container cp`. `-Source` and `-Destination` are mandatory and accept a local path or a `CONTAINER:PATH` operand; a container operand is resolved to its full ID. `-Archive` preserves file modes and ownership, `-FollowLink` follows symbolic links in the source, and `-Quiet` suppresses progress output. `-Session` selects the session. Standard output lines are written to the pipeline, standard error lines to the error stream, and a non-zero exit code throws a localized error.

### Enter-WslContainer

`Enter-WslContainer` attaches the current console to a container through `wslc container attach`. `-Name` selects the container and `-Session` selects the session. Output is not captured, so the console remains attached until the session exits. A non-zero exit code throws a localized error.

### Get-WslContainerEvent

`Get-WslContainerEvent` runs `wslc system events --format json` and returns parsed event objects for the session. `-Session` selects the session, `-Since` and `-Until` bound the time range, and `-Filter` accepts one or more wslc event filters. Without `-Until`, the event stream may continue until the command is interrupted. Standard error lines are written to the error stream, and a non-zero exit code throws a localized error.

## Networks

Network commands use the default session when `-Session` is omitted and are session-dependent commands that can create the default session on demand. `Get-WslcNetwork`, `New-WslcNetwork`, and `Remove-WslcNetwork` use the WSLC SDK; `Get-WslcNetwork -Inspect`, `Connect-WslcNetwork`, `Disconnect-WslcNetwork`, and `Clear-WslcNetwork` use the `wslc` CLI.

| Command | Description |
| --- | --- |
| `Get-WslcNetwork` | Lists networks in a session, or returns inspect JSON with `-Inspect`. |
| `New-WslcNetwork` | Creates a network and returns the created network object. |
| `Remove-WslcNetwork` | Deletes one or more networks. |
| `Connect-WslcNetwork` | Connects a container to a network. |
| `Disconnect-WslcNetwork` | Disconnects a container from a network. |
| `Clear-WslcNetwork` | Removes unused networks. |

### Get-WslcNetwork

`Get-WslcNetwork` lists the networks of a session through the WSLC SDK, sorted by name. `-Name` accepts one or more network names, IDs, or unique ID prefixes. With `-Inspect`, `-Name` is required and the command returns the JSON output of `wslc network inspect --format json`. The command does not support `-WhatIf` or `-Confirm`.

### New-WslcNetwork

`New-WslcNetwork` creates a network through the WSLC SDK and returns the created network object. Parameters:

| Parameter | Description |
| --- | --- |
| `-Name` | The network name. Mandatory. |
| `-Subnet` | The optional network subnet in CIDR notation. An IPv6 subnet enables IPv6 for the network. |
| `-Gateway` | The optional network gateway address. |
| `-EnableIPv6` | Enables IPv6 for the network. |
| `-Internal` | Creates an internal network that is not connected to the host network. |
| `-Session` | The session that receives the network; when omitted, the default session is used. |

The command supports `-WhatIf` and `-Confirm`.

### Remove-WslcNetwork

`Remove-WslcNetwork` deletes networks through the WSLC SDK. `-Name` accepts one or more network names, IDs, or unique ID prefixes, and `-Session` selects the session. Names that do not exist are collected and reported together in an aggregate error. With `-PassThru`, the removed network objects are returned. The command supports `-WhatIf` and `-Confirm`.

### Connect-WslcNetwork and Disconnect-WslcNetwork

`Connect-WslcNetwork` and `Disconnect-WslcNetwork` run `wslc network connect` and `wslc network disconnect`. `-Name` is the network and `-Container` is the container name or ID; both are mandatory. `Connect-WslcNetwork` accepts the optional `-NetworkAlias`, `-IpAddress`, `-DriverOpt`, `-Link`, and `-LinkLocalIP` parameters; `Disconnect-WslcNetwork` accepts only `-Name`, `-Container`, `-Session`, and `-PassThru`. With `-PassThru`, the network object is returned. Both commands support `-WhatIf` and `-Confirm`.

### Clear-WslcNetwork

`Clear-WslcNetwork` removes unused networks by running `wslc network prune --force`. `-Filter` accepts one or more wslc prune filters, and `-Session` selects the session. With `-PassThru`, the removed network objects are returned by comparing the networks before and after the prune. The command supports `-WhatIf` and `-Confirm`.

## Volumes

Volume commands use the default session when `-Session` is omitted and are session-dependent commands that can create the default session on demand. The WSLC SDK creates and deletes vhd volumes; the `wslc` CLI handles list, inspect, guest volume creation and removal, and prune.

| Command | Description |
| --- | --- |
| `Get-WslcVolume` | Lists volumes in a session, or returns inspect JSON with `-Inspect`. |
| `New-WslcVolume` | Creates a guest or vhd volume and returns the created volume object. |
| `Remove-WslcVolume` | Deletes one or more volumes. |
| `Clear-WslcVolume` | Removes unused volumes. |

### Get-WslcVolume

`Get-WslcVolume` lists the volumes of a session with `wslc volume list --format json`, sorted by name. `-Name` filters by volume name. With `-Inspect`, `-Name` is required and the command returns the JSON output of `wslc volume inspect --format json`. The command does not support `-WhatIf` or `-Confirm`.

### New-WslcVolume

`New-WslcVolume` creates a volume and returns the created volume object. Parameters:

| Parameter | Description |
| --- | --- |
| `-Name` | The volume name. Mandatory. |
| `-Driver` | `guest` (the default) or `vhd`. Guest volumes are created with the `wslc` CLI; vhd volumes are created through the WSLC SDK. |
| `-SizeBytes` | The volume size in bytes. Required for `vhd` volumes and not allowed for `guest` volumes. |
| `-Type` | The VHD volume type: `Dynamic` (the default) or `Fixed`. Can be used only with the `vhd` driver. |
| `-Session` | The session that receives the volume; when omitted, the default session is used. |

The command supports `-WhatIf` and `-Confirm`.

### Remove-WslcVolume

`Remove-WslcVolume` deletes volumes by name. vhd volumes are deleted through the WSLC SDK and guest volumes with the `wslc` CLI. `-Name` accepts one or more volume names, and `-Session` selects the session. Names that do not exist are collected and reported together in an aggregate error. With `-PassThru`, the removed volume objects are returned. The command supports `-WhatIf` and `-Confirm`.

### Clear-WslcVolume

`Clear-WslcVolume` removes unused volumes by running `wslc volume prune`. `-All` includes volumes that are not in use, `-Filter` accepts one or more wslc prune filters, and `-Session` selects the session. With `-PassThru`, the removed volume objects are returned by comparing the volumes before and after the prune. The command supports `-WhatIf` and `-Confirm`.

## Dependencies and configuration policy

Dependency versions live in `src/TheColdWorld.PowerShell.Wslc/dependencies.psd1`. Every package entry has a mandatory `Version`, an optional `DownloadUrl`, and a mandatory `Sha512` hash (128 lowercase hexadecimal characters); the current dependency set covers `Microsoft.WSL.Containers`, `Microsoft.Windows.SDK.NET.Ref`, and the `crane` helper, which is downloaded to the module cache on demand. Commands read versions, optional URLs, and hashes through the dependency resolver rather than hard-coding them.

Package downloads are verified against the pinned `Sha512` hash and the NuGet `.signature.p7s` signature before anything is written to the cache. A package with a missing or invalid hash or signature is rejected, and existing cache contents are preserved.

### Proxy precedence

Proxy settings are resolved in this order:

1. An explicit `-Proxy` parameter (or `-NoProxy` to force no proxy).
2. PowerShell environment proxy variables (`HTTP_PROXY`/`http_proxy`, `HTTPS_PROXY`/`https_proxy`, with `NO_PROXY`/`no_proxy`).
3. The Windows system proxy.
4. No proxy.

Supplying both `-Proxy` and `-NoProxy` is an error. Proxy support covers image pulls, image pushes, image builds, and container runs. Image pulls and pushes always use the `crane` helper, with or without a proxy; proxy settings are passed to `crane` as environment variables. `Connect-WslcRegistry` applies the same proxy precedence to downloading the `crane` helper and to `crane auth login`; `Disconnect-WslcRegistry` only removes local credentials and has no proxy parameters. Registry credentials come from Docker's config file (`%USERPROFILE%\.docker\config.json`), managed with `Connect-WslcRegistry` and `Disconnect-WslcRegistry`, rather than the WSLC `credentialStore` (`wincred` or `file`).

For operations that execute inside a session, a loopback proxy address is rewritten to the session `HostLoopback` value. Without `HostLoopback`, loopback proxies are disabled for those operations and a warning is written; non-loopback proxies remain usable. Host-side downloads do not require `HostLoopback`.

### Cache directory precedence

The cache directory is resolved in this order:

1. The command parameter (`Initialize-WslcSdk -CacheDirectory`).
2. The module setting from `Set-WslcCacheDirectory`.
3. The `WSLC_CACHE_DIRECTORY` environment variable.
4. `%TEMP%\TheColdWorld\Wslc`.

### Default repository precedence

The default image repository is resolved in this order:

1. The session parameter (`New-WslcSession -DefaultRepositoryUri`).
2. The module setting from `Set-WslcDefaultRepositoryUri`.
3. The `WSLC_DEFAULT_REPOSITORY_URI` environment variable.
4. `docker.io`.

Both module settings are process-scoped and are not persisted.

## Lifecycle and cleanup

- Each session is tracked by the current process. The default session is created on demand by session-dependent commands using the wslc settings file; the first explicitly created session becomes the default session only when no default session exists.
- `Stop-WslcSession` terminates and disposes the targeted sessions, releases their container handles, and removes them from tracking. Use `-All` to stop every session tracked by the current process.
- Container cleanup stops running containers and releases their handles without deleting the containers. Containers configured for automatic removal are removed by the runtime after they stop. To delete a container explicitly, use `Stop-WslContainer -Remove` or `Remove-WslcContainer`.
- Removing the module cleans up sessions owned by that module instance and releases container handles without deleting containers.
- Process exit attempts to terminate all sessions tracked by the process.

Cleanup paths are idempotent, so stopping or removing an already stopped session or container has no further effect.

## Examples

### Import the module and manage a session

```powershell
Import-Module ./src/TheColdWorld.PowerShell.Wslc

$session = New-WslcSession -Name build -StoragePath ./sessions/build -MemorySizeInMB 4096
Get-WslcSession
Get-WslcSessionId
Stop-WslcSession -Session build
```

Create a session with host loopback and a per-session default repository:

```powershell
$session = New-WslcSession -Name build -StoragePath ./sessions/build -HostLoopback host.wslc.internal -DefaultRepositoryUri registry.example.com/team
```

Use the default session without creating it explicitly; the default session is created on demand:

```powershell
Get-WslcImage
Get-WslcSessionId
```

### Configure the cache and default repository

```powershell
Set-WslcCacheDirectory -Path C:\Temp\WslcCache -PassThru
Set-WslcDefaultRepositoryUri -DefaultRepositoryUri docker.io -PassThru
Initialize-WslcSdk
```

### Work with images

```powershell
Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential)
Import-WslcImage -Image alpine:3.20 -SavePath ./alpine.tar
Import-WslcImage -Path ./alpine.tar -ImageName alpine:3.20
Export-WslcImage -Image alpine:3.20 -Path ./alpine.tar
Get-WslcImage
Build-WslcImage -Context . -Image myapp:latest -BuildArgument @{ VERSION = '1.2.3' }
Get-WslcImage | Remove-WslcImage
New-WslcImageTag -Image alpine:3.20 -Tag registry.example.com/team/alpine:3.20
Push-WslcImage -Image registry.example.com/team/alpine:3.20
Disconnect-WslcRegistry -Registry registry.example.com
Get-WslcImage | New-WslcContainer -Name demo
```

Piping an image object into `New-WslContainer` cannot be combined with `-NoStart`, because PowerShell resolves the parameter set before pipeline binding; pass `-Image` explicitly when `-NoStart` is needed.

### Work with containers

```powershell
$container = New-WslContainer -Image alpine:3.20 -Name demo -Command '/bin/sh', '-c', 'sleep 60'
Get-WslContainer | Where-Object { $_.State -eq 'Running' }
New-WslContainer -Image alpine:3.20 -Name later -NoStart | Start-WslContainer
Stop-WslContainer -Name demo -Remove
```

Create a container without starting it and start it later:

```powershell
New-WslContainer -Image alpine:3.20 -Name slow -NoStart | Start-WslContainer
Remove-WslContainer -Name slow
```

Inspect a container and run runtime commands:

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

### Work with networks and volumes

```powershell
$network = New-WslcNetwork -Name demo -Subnet 10.10.0.0/24 -Gateway 10.10.0.1
$container = New-WslContainer -Image alpine:3.20 -Name app -Network demo
Connect-WslcNetwork -Name demo -Container app -NetworkAlias web
Get-WslcNetwork -Name demo -Inspect
Remove-WslcNetwork -Name demo

$volume = New-WslcVolume -Name data
New-WslcVolume -Name disk -Driver vhd -SizeBytes 1073741824 -Type Fixed
Get-WslcVolume
Remove-WslcVolume -Name data -PassThru
Clear-WslcVolume -All -PassThru
```

## Related topics

- [TheColdWorld.PowerShell.Wslc Readme](../../Readme.md)
- [TheColdWorld.PowerShell.Wslc changelog](../../CHANGELOG.md)
- [WSL container documentation](https://learn.microsoft.com/en-us/windows/wsl/wsl-container)
- [WSL container API reference](https://wsl.dev/api-reference/)
