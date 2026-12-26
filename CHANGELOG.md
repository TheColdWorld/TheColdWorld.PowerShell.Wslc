# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-26

### Added

- Initial public release.
- Session commands `New-WslcSession`, `Get-WslcSession`, `Get-WslcSessionId`, and `Stop-WslcSession`, including lazy default-session creation and `wslc` settings-file support.
- On-demand WSLC SDK loading through `Initialize-WslcSdk`, with dependency versions pinned in `dependencies.psd1`, SHA512 and package-signature verification, in-memory archive inspection, and atomic cache writes.
- Image commands `Get-WslcImage`, `Import-WslcImage`, `Export-WslcImage`, `Remove-WslcImage`, `New-WslcImageTag`, `Push-WslcImage`, and `Build-WslcImage`.
- Container commands `Get-WslContainer`, `New-WslContainer` (including `-NoStart`, `-AsJob`, and `-Interactive`), `Start-WslContainer`, `Stop-WslContainer`, `Remove-WslContainer`, `Invoke-WslContainerCommand`, `Get-WslContainerLog`, `Get-WslContainerStats`, `Get-WslContainerEvent`, `Copy-WslContainerFile`, and `Enter-WslContainer`.
- Network commands `Get-WslcNetwork`, `New-WslcNetwork`, `Remove-WslcNetwork`, `Connect-WslcNetwork`, `Disconnect-WslcNetwork`, and `Clear-WslcNetwork`.
- Volume commands `Get-WslcVolume`, `New-WslcVolume`, `Remove-WslcVolume`, and `Clear-WslcVolume`.
- Registry commands `Connect-WslcRegistry` and `Disconnect-WslcRegistry`.
- Proxy resolution for images, containers, and image builds with the precedence explicit parameter (including `-NoProxy`) > PowerShell environment variables > system proxy > no proxy, including loopback-proxy handling.
- Configuration commands `Set-WslcCacheDirectory` and `Set-WslcDefaultRepositoryUri`.
- Comment-based help for every public command, with English and Simplified Chinese external help.
- Pester unit and integration tests, online image-pull tests, GitHub Actions CI, and tag-triggered publishing to the PowerShell Gallery and GitHub Releases.

[Unreleased]: https://github.com/TheColdWorld/TheColdWorld.PowerShell.Wslc/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/TheColdWorld/TheColdWorld.PowerShell.Wslc/releases/tag/v1.0.0
