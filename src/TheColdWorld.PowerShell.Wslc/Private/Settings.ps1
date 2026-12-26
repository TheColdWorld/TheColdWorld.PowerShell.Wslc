function Get-WslcSettingsFilePath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $basePath = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($basePath)) {
        $basePath = [System.Environment]::GetFolderPath('LocalApplicationData')
    }
    return (Join-Path -Path $basePath -ChildPath 'wslc\settings.yaml')
}

function ConvertFrom-WslcSize {
    [CmdletBinding()]
    [OutputType([uint64])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    $trimmed = $Value.Trim()
    $sizeMatch = [regex]::Match($trimmed, '^([0-9]+)\s*([A-Za-z]*)$')
    if (-not $sizeMatch.Success) {
        throw [System.ArgumentException]::new(
            ("Size '{0}' is not valid. Use a positive integer with an optional unit B, KB, MB, GB, TB, or PB." -f $Value)
        )
    }

    $digits = $sizeMatch.Groups[1].Value
    $unit = $sizeMatch.Groups[2].Value.ToUpperInvariant()
    $unitMultipliers = @{
        ''   = [uint64]1
        'B'  = [uint64]1
        'K'  = [uint64]1024
        'KB' = [uint64]1024
        'M'  = [uint64]1048576
        'MB' = [uint64]1048576
        'G'  = [uint64]1073741824
        'GB' = [uint64]1073741824
        'T'  = [uint64]1099511627776
        'TB' = [uint64]1099511627776
        'P'  = [uint64]1125899906842624
        'PB' = [uint64]1125899906842624
    }
    if (-not $unitMultipliers.ContainsKey($unit)) {
        throw [System.ArgumentException]::new(
            ("Size '{0}' uses the unknown unit '{1}'. Supported units are B, KB, MB, GB, TB, and PB." -f $Value, $sizeMatch.Groups[2].Value)
        )
    }

    # BigInteger keeps the overflow check exact for digit counts up to the UInt64 limit.
    $digitValue = [System.Numerics.BigInteger]::Parse($digits, [System.Globalization.CultureInfo]::InvariantCulture)
    $totalBytes = $digitValue * [System.Numerics.BigInteger]($unitMultipliers[$unit])
    if ($totalBytes -gt [System.Numerics.BigInteger][uint64]::MaxValue) {
        throw [System.ArgumentException]::new(
            ("Size '{0}' is too large to fit in a 64-bit byte count." -f $Value)
        )
    }
    if ($totalBytes -lt [System.Numerics.BigInteger]1048576) {
        throw [System.ArgumentException]::new(
            ("Size '{0}' is smaller than the minimum of 1MB." -f $Value)
        )
    }

    return [uint64]$totalBytes
}

function ConvertFrom-WslcSettingsYaml {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [AllowEmptyCollection()]
        [AllowNull()]
        [string[]]$Content
    )

    $sessionSettings = @{}
    if ($null -eq $Content) {
        return $sessionSettings
    }

    $currentSection = $null
    $sessionIndent = -1

    foreach ($line in $Content) {
        if ($null -eq $line) {
            continue
        }

        # Strip comments outside quoted values. Quotes only open a scalar, so an
        # apostrophe inside a plain value is not treated as a quote.
        $inSingleQuote = $false
        $inDoubleQuote = $false
        $atScalarStart = $true
        $commentIndex = -1
        for ($index = 0; $index -lt $line.Length; $index++) {
            $character = $line[$index]
            if ($inSingleQuote) {
                if ($character -eq "'") {
                    $inSingleQuote = $false
                    $atScalarStart = $false
                }
            }
            elseif ($inDoubleQuote) {
                if ($character -eq '"') {
                    $inDoubleQuote = $false
                    $atScalarStart = $false
                }
            }
            elseif ($character -eq '#') {
                $commentIndex = $index
                break
            }
            elseif ($character -eq ':' -or $character -eq ' ' -or $character -eq "`t") {
                $atScalarStart = $true
            }
            elseif ($character -eq "'" -and $atScalarStart) {
                $inSingleQuote = $true
            }
            elseif ($character -eq '"' -and $atScalarStart) {
                $inDoubleQuote = $true
            }
            else {
                $atScalarStart = $false
            }
        }
        if ($inSingleQuote -or $inDoubleQuote) {
            throw [System.ArgumentException]::new(
                ("Invalid YAML line '{0}': unterminated quote." -f $line)
            )
        }
        if ($commentIndex -ge 0) {
            $line = $line.Substring(0, $commentIndex)
        }

        $line = $line.TrimEnd()
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }

        $indentMatch = [regex]::Match($line, '^(\s*)(.*)$')
        $indentText = $indentMatch.Groups[1].Value
        $body = $indentMatch.Groups[2].Value
        if ($indentText.Contains("`t")) {
            throw [System.ArgumentException]::new(
                ("Invalid YAML line '{0}': tab indentation is not supported." -f $line)
            )
        }

        if ($indentText.Length -gt 0) {
            if ($null -eq $currentSection) {
                throw [System.ArgumentException]::new(
                    ("Invalid YAML line '{0}': indented line has no parent section." -f $line)
                )
            }
            # Sections other than 'session' are ignored, including nested content.
            if ($currentSection -ine 'session') {
                continue
            }
        }

        $entryMatch = [regex]::Match($body, '^([^\s:]+)\s*:(.*)$')
        if (-not $entryMatch.Success) {
            throw [System.ArgumentException]::new(
                ("Invalid YAML line '{0}': expected 'key: value'." -f $line)
            )
        }
        $key = $entryMatch.Groups[1].Value
        $rawValue = $entryMatch.Groups[2].Value.Trim()

        if ($indentText.Length -eq 0) {
            if ($key -ieq 'session' -and $rawValue.Length -gt 0) {
                throw [System.ArgumentException]::new(
                    ("Invalid YAML line '{0}': inline mappings are not supported." -f $line)
                )
            }
            # A top-level key with a value is a scalar that is not a section.
            $currentSection = if ($rawValue.Length -eq 0) { $key } else { $null }
            continue
        }

        if ($sessionIndent -lt 0) {
            $sessionIndent = $indentText.Length
        }
        elseif ($indentText.Length -ne $sessionIndent) {
            throw [System.ArgumentException]::new(
                ("Invalid YAML line '{0}': inconsistent indentation." -f $line)
            )
        }

        if ($rawValue.Length -ge 1 -and ($rawValue[0] -eq "'" -or $rawValue[0] -eq '"')) {
            $quote = $rawValue[0]
            if ($rawValue.Length -lt 2 -or $rawValue[$rawValue.Length - 1] -ne $quote) {
                throw [System.ArgumentException]::new(
                    ("Invalid YAML line '{0}': malformed quoted value." -f $line)
                )
            }
            $inner = $rawValue.Substring(1, $rawValue.Length - 2)
            if ($inner.Contains([string]$quote)) {
                throw [System.ArgumentException]::new(
                    ("Invalid YAML line '{0}': malformed quoted value." -f $line)
                )
            }
            $rawValue = $inner
        }

        $sessionSettings[$key] = $rawValue
    }

    return $sessionSettings
}

function Read-WslcSessionSettings {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter()]
        [string]$Path = (Get-WslcSettingsFilePath)
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        $Path = Get-WslcSettingsFilePath
    }

    $cpuCount = [uint32][System.Environment]::ProcessorCount
    $memorySizeInMB = [uint32](Get-WslcDefaultMemorySizeInMB)
    $maxStorageSize = [uint64]1099511627776
    $storagePath = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($storagePath)) {
        $storagePath = [System.Environment]::GetFolderPath('LocalApplicationData')
    }
    if ([string]::IsNullOrWhiteSpace($storagePath)) {
        $storagePath = [System.IO.Path]::GetTempPath()
    }
    $hostLoopback = 'host.wslc.internal'
    $idleTimeout = [System.TimeSpan]::FromSeconds(30)

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $sessionSettings = $null
        try {
            $lines = [System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8)
            $sessionSettings = ConvertFrom-WslcSettingsYaml -Content $lines
        }
        catch {
            Write-Warning ($script:LocalizedData.WslcSettingsFileInvalid -f $Path, $_.Exception.Message)
            $sessionSettings = $null
        }

        if ($null -ne $sessionSettings) {
            foreach ($key in $sessionSettings.Keys) {
                $valid = $true
                try {
                    $value = [string]$sessionSettings[$key]
                    $value = $value.Trim()
                    if ($value -ine 'default') {
                        switch ($key.ToLowerInvariant()) {
                            'cpucount' {
                                $parsedCpuCount = [uint32]0
                                if ([uint32]::TryParse($value, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsedCpuCount) -and $parsedCpuCount -gt 0) {
                                    $cpuCount = $parsedCpuCount
                                }
                                else {
                                    $valid = $false
                                }
                            }
                            'memorysize' {
                                $sizeBytes = ConvertFrom-WslcSize -Value $value
                                $sizeInMB = [uint64][math]::Floor([double]$sizeBytes / 1MB)
                                if ($sizeInMB -lt 1 -or $sizeInMB -gt [uint32]::MaxValue) {
                                    $valid = $false
                                }
                                else {
                                    $memorySizeInMB = [uint32]$sizeInMB
                                }
                            }
                            'maxstoragesize' {
                                $maxStorageSize = ConvertFrom-WslcSize -Value $value
                            }
                            'storagepath' {
                                $expandedPath = [System.Environment]::ExpandEnvironmentVariables($value)
                                if ([string]::IsNullOrWhiteSpace($expandedPath) -or -not [System.IO.Path]::IsPathRooted($expandedPath)) {
                                    $valid = $false
                                }
                                else {
                                    $storagePath = [System.IO.Path]::GetFullPath($expandedPath)
                                }
                            }
                            'hostloopback' {
                                if ($value -ieq 'none') {
                                    $hostLoopback = ''
                                }
                                elseif ([string]::IsNullOrWhiteSpace($value)) {
                                    $valid = $false
                                }
                                else {
                                    $hostLoopback = $value
                                }
                            }
                            'idletimeout' {
                                $parsedSeconds = [uint32]0
                                if ([uint32]::TryParse($value, [System.Globalization.NumberStyles]::None, [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsedSeconds) -and $parsedSeconds -gt 0) {
                                    $milliseconds = [uint64]$parsedSeconds * 1000
                                    if ($milliseconds -gt [uint32]::MaxValue) {
                                        $valid = $false
                                    }
                                    else {
                                        $idleTimeout = [System.TimeSpan]::FromMilliseconds([double]$milliseconds)
                                    }
                                }
                                else {
                                    $valid = $false
                                }
                            }
                            default {
                                # Unknown keys, including wslc keys without an SDK counterpart, are ignored.
                            }
                        }
                    }
                }
                catch {
                    $valid = $false
                }

                if (-not $valid) {
                    Write-Warning ($script:LocalizedData.WslcSettingsValueInvalid -f ('session.' + $key), $Path)
                }
            }
        }
    }

    return [pscustomobject]@{
        CpuCount       = [uint32]$cpuCount
        MemorySizeInMB = [uint32]$memorySizeInMB
        MaxStorageSize = [uint64]$maxStorageSize
        StoragePath    = [string]$storagePath
        HostLoopback   = [string]$hostLoopback
        IdleTimeout    = [System.TimeSpan]$idleTimeout
    }
}
