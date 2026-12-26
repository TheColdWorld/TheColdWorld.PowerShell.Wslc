# Agents.md

Guidance for AI agents and developers working in this repository.

## Project

- Module name: `TheColdWorld.PowerShell.Wslc`.
- Module type: Windows PowerShell script module (PowerShell 7.5+, Core edition).
- Goal: provide PowerShell-style WSLC session, image, and container commands around the WSLC SDK (`Microsoft.WSL.Containers`).
- License: MIT (see `LICENSE`).

## Non-negotiable constraints

### 1. Single dependency version source

- All external dependency versions live in `dependencies.psd1` under the module directory.
- Every package entry must include `Version` (required) and `Sha512` (required, 128 lowercase hex characters), and may include `DownloadUrl` (optional). Helper entries include `Version` and their optional URLs or checksums.
- Do not hard-code dependency versions, package hashes, or default download URLs in code. Read them through the dependency resolver.
- Change a dependency version only in `dependencies.psd1`; do not synchronize versions in multiple places.
- Managed dependencies: `Microsoft.WSL.Containers`, `Microsoft.Windows.SDK.NET.Ref`, and optional external helpers such as `crane`.

Hash provenance: the current `Sha512` values are the SHA512 of the pinned `.nupkg` files downloaded from the nuget.org flat container for the pinned versions: `Microsoft.WSL.Containers` `3.0.5` (`6f5320ba2e2a3b74486224fdc3c3ed36168dba0a02285a391ebdeaae18825bfcb768ef65ab197d0fc2ca0ce2ae2274661af8ee7f405f589edf04aa02932a95d6`) and `Microsoft.Windows.SDK.NET.Ref` `10.0.28000.87` (`4d14651cc72f28921be2feb77815d678eb6487fe289a453fe67194edefb80300e18159167564d61d647856d6690c2381f86ad3b675b491b3036fde5242913ead`). When upgrading a package, update `Version` and `Sha512` together from the downloaded package; never hard-code hashes in module code.

Package verification rules: a downloaded package must pass the following checks before anything is written to the cache. A failure writes no cache and preserves existing cache contents.

- The SHA512 of the downloaded package matches the pinned `Sha512`.
- The `.signature.p7s` CMS signature is valid: exactly one signer, `CheckSignature($true)` succeeds, the properties document declares `Version: 1` and a supported package hash OID, the signer certificate has the code-signing EKU, the RSA key is at least 2048 bits, and the certificate chain builds to an OS-trusted root with the CMS intermediates. A signer certificate that is expired or not yet valid is accepted only when the CMS carries the NuGet signature-time-stamp attribute (`1.2.840.113549.1.9.16.2.14`); in that case the chain time-validity check is relaxed.

### 2. WSLC SDK package loading and memory

Loading the WSLC SDK from NuGet packages or other archives must follow these rules:

1. Download package content as bytes or memory streams. Never write the complete package to disk.
2. Inspect archive entries in memory with `System.IO.Compression.ZipArchive`.
3. Write only the DLLs actually required at runtime to the cache. Do not unpack the full nupkg or write unrelated files.
4. Write each DLL to a temporary file in the same directory, then replace the target with an atomic same-volume move.
5. Dispose `HttpResponseMessage`, streams, `MemoryStream`, `ZipArchive`, and other intermediate objects on both success and failure.
6. Do not retain references to disposed intermediate objects after import.
7. Clean up temporary files on failure while preserving existing cached files.

### 3. Platform and runtime

- Support Windows only. Report a clear error before WSLC SDK loading on non-Windows or non-64-bit environments.
- The minimum PowerShell version is subject to the module manifest and validation; do not claim PS 7.6-only features before that validation.
- Use approved PowerShell verbs. Session and image commands use the `Wslc` noun (for example `New-WslcSession` and `Get-WslcImage`); container commands and the container class use `WslContainer` (for example `New-WslContainer` and `WslContainer`). Use PascalCase for class names such as `WslcSession` and `WslContainer`.

### 4. Comment policy

- Keep explanatory code comments minimal and limited to non-obvious design reasons or constraints.
- All code comments must be in English. Do not repeat what the code already expresses.
- Comment-based help is public documentation, not an ordinary comment, and remains required for public commands.

### 5. Lifecycle

- Store the default session in module scope (`$script:DefaultSession`); do not export it as a public variable.
- Share the process-wide active-session registry across runspaces, preferably through AppDomain-level data or an equivalent mechanism.
- Removing the module should clean up sessions owned by that module instance and release container handles without deleting containers. Process exit should attempt to terminate all sessions.
- All cleanup paths must be idempotent and avoid double `Dispose`.
- Container SDK handles are thread-affine. Asynchronous container creation returns descriptors; obtain managed container objects in the calling thread with `Get-WslContainer` or the container commands.
- Do not load the WSLC SDK during module import. Initialize it on the first public command; provide `Initialize-WslcSdk` for explicit loading.

### 6. Proxy and configuration precedence

- Proxy: explicit parameter (including forced no-proxy) > PowerShell environment proxy variables > system proxy > no proxy.
- Loopback proxies used inside a session require the session HostLoopback setting. Without it, disable the loopback proxy and warn; non-loopback proxies remain usable.
- Cache directory: command parameter > module setting/environment variable > default temporary directory.
- Default repository: session parameter > module setting > environment variable > `docker.io`.

## Planned layout

```text
src/TheColdWorld.PowerShell.Wslc/
  TheColdWorld.PowerShell.Wslc.psd1
  TheColdWorld.PowerShell.Wslc.psm1
  dependencies.psd1
  Classes/
  Private/
  Public/
  en-US/
  zh-CN/
  tests/
    Unit/
    Integration/
    Online/
help/          # platyPS markdown source (en generated, zh-CN translated)
.agents/docs/  # agent-facing design docs
wiki/          # GitHub wiki (submodule)
```

The module manifest, root module, session, WSLC SDK, image, container, and configuration implementations, and Pester tests exist. Pester tests live inside the module directory so that published packages include them.

## Documentation

- `Readme.md` is the primary English document. `Readme.zh-cn.md` is the corresponding Chinese document; keep both in sync.
- The Readmes are user-facing. Internal constraints such as WSLC SDK loading internals and lifecycle implementation belong in this file, not in the Readmes.
- `.agents/docs/` holds agent-facing design and reference documents (for example `about_Wslc.md`); it is not shipped with the module and is not user documentation. `help/` holds the platyPS markdown source used to generate the localized MAML help.
- `CHANGELOG.md` holds the user-visible release history.
- When changing command interfaces, dependency policy, or installation details, update both Readmes and `CHANGELOG.md`.
- Public commands must provide comment-based help and state the Windows, PowerShell, and WSL prerequisites.

## Testing and acceptance

- Use Pester for unit tests. Prefer mocking WSLC SDK boundaries so tests do not require a WSL container environment.
- Integration tests cover real session, image, and container flows. Skip explicitly with a reason when the environment does not support them.
- For every command, verify parameter binding, default-session behavior, error messages, and resource cleanup.
- Tests for WSLC SDK loading must verify memory release and the rule that only required DLLs are written.

## Prohibited

- Do not hard-code dependency versions, package URLs, or bypass `dependencies.psd1` in module code.
- Do not extract a complete package to disk to load the WSLC SDK.
- Do not use unverified PS 7.6-only syntax in code targeting PS 7.5 compatibility.
- Do not treat internal default-session variables or registries as a public API.
