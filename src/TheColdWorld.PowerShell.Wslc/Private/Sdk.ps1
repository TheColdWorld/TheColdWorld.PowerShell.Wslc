function New-WslcSdkHttpClient {
    [CmdletBinding()]
    [OutputType([System.Net.Http.HttpClient])]
    param()

    return [System.Net.Http.HttpClient]::new()
}

function New-WslcSdkMemoryStream {
    [CmdletBinding(DefaultParameterSetName = 'Capacity')]
    [OutputType([System.IO.MemoryStream])]
    param(
        [Parameter(ParameterSetName = 'Capacity')]
        [int]$Capacity = 0,
        [Parameter(ParameterSetName = 'Buffer', Mandatory)]
        [byte[]]$Buffer
    )

    if ($PSCmdlet.ParameterSetName -eq 'Buffer') {
        return [System.IO.MemoryStream]::new($Buffer, $false)
    }
    return [System.IO.MemoryStream]::new($Capacity)
}

function Get-WslcNuGetPackageBytes {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param(
        [Parameter(Mandatory)]
        [Uri]$Uri
    )

    $client = $null
    $response = $null
    $stream = $null
    $memory = $null
    try {
        $client = New-WslcSdkHttpClient
        try {
            $response = $client.GetAsync(
                $Uri,
                [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead
            ).GetAwaiter().GetResult()
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkDownloadFailed -f $Uri.AbsoluteUri, $_.Exception.Message),
                $_.Exception
            )
        }

        if (-not $response.IsSuccessStatusCode) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkHttpStatus -f $Uri.AbsoluteUri, [int]$response.StatusCode, $response.StatusCode)
            )
        }

        $contentLength = $response.Content.Headers.ContentLength
        $capacity = 0
        if ($null -ne $contentLength -and $contentLength -gt 0 -and $contentLength -le [int]::MaxValue) {
            $capacity = [int]$contentLength
        }
        $memory = New-WslcSdkMemoryStream -Capacity $capacity

        try {
            $stream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            $buffer = [byte[]]::new(81920)
            while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $memory.Write($buffer, 0, $read)
            }
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkDownloadFailed -f $Uri.AbsoluteUri, $_.Exception.Message),
                $_.Exception
            )
        }

        if ($memory.Length -eq 0) {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkDownloadEmpty -f $Uri.AbsoluteUri)
            )
        }

        return ,$memory.ToArray()
    }
    finally {
        if ($null -ne $memory) { $memory.Dispose() }
        if ($null -ne $stream) { $stream.Dispose() }
        if ($null -ne $response) { $response.Dispose() }
        if ($null -ne $client) { $client.Dispose() }
    }
}

function Assert-WslcPackageIdentity {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.IO.Compression.ZipArchive]$Archive,
        [Parameter(Mandatory)]
        [string]$PackageName,
        [Parameter(Mandatory)]
        [string]$Version
    )

    $nuspecEntry = $Archive.Entries |
        Where-Object { $_.FullName -like '*.nuspec' } |
        Select-Object -First 1
    if ($null -eq $nuspecEntry) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.SdkPackageIdentityMissing -f $PackageName)
        )
    }

    $document = [System.Xml.XmlDocument]::new()
    $nuspecStream = $nuspecEntry.Open()
    try {
        try {
            $document.Load($nuspecStream)
        }
        catch {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageInvalid -f $PackageName, $_.Exception.Message),
                $_.Exception
            )
        }
    }
    finally {
        $nuspecStream.Dispose()
    }

    $idNode = $document.SelectSingleNode("//*[local-name()='id']")
    $versionNode = $document.SelectSingleNode("//*[local-name()='version']")
    if ($null -eq $idNode -or $null -eq $versionNode) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.SdkPackageIdentityMissing -f $PackageName)
        )
    }

    $actualId = $idNode.InnerText.Trim()
    $actualVersion = $versionNode.InnerText.Trim()
    if ($actualId -ne $PackageName) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.SdkPackageIdMismatch -f $PackageName, $actualId)
        )
    }
    if ($actualVersion -ne $Version) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.SdkPackageVersionMismatch -f $PackageName, $actualVersion, $Version)
        )
    }
}

function Assert-WslcPackageHash {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [byte[]]$PackageBytes,
        [Parameter(Mandatory)]
        [pscustomobject]$PackageInfo
    )

    $sha512 = [System.Security.Cryptography.SHA512]::Create()
    try {
        $actualHash = [System.Convert]::ToHexString($sha512.ComputeHash($PackageBytes)).ToLowerInvariant()
    }
    finally {
        $sha512.Dispose()
    }

    $expectedHash = [string]$PackageInfo.Sha512
    if ($actualHash -ne $expectedHash) {
        throw [System.IO.InvalidDataException]::new(
            ($script:LocalizedData.SdkPackageHashMismatch -f $PackageInfo.Name, $expectedHash, $actualHash)
        )
    }
}

function Test-WslcPackageSignatureTrust {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [System.Security.Cryptography.X509Certificates.X509Certificate2Collection]$Certificates,
        [switch]$IgnoreTimeValidity
    )

    $chain = [System.Security.Cryptography.X509Certificates.X509Chain]::new()
    try {
        $chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::NoCheck
        if ($IgnoreTimeValidity) {
            $chain.ChainPolicy.VerificationFlags = [System.Security.Cryptography.X509Certificates.X509VerificationFlags]::IgnoreNotTimeValid
        }
        [void]$chain.ChainPolicy.ApplicationPolicy.Add(
            [System.Security.Cryptography.Oid]::new('1.3.6.1.5.5.7.3.3')
        )
        foreach ($extraCertificate in $Certificates) {
            if ($extraCertificate.Thumbprint -ne $Certificate.Thumbprint) {
                [void]$chain.ChainPolicy.ExtraStore.Add($extraCertificate)
            }
        }
        return $chain.Build($Certificate)
    }
    finally {
        $chain.Dispose()
    }
}

function Assert-WslcPackageSignature {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [byte[]]$PackageBytes,
        [Parameter(Mandatory)]
        [string]$PackageName
    )

    $memory = $null
    $zip = $null
    try {
        $memory = New-WslcSdkMemoryStream -Buffer $PackageBytes
        $zip = New-WslcSdkZipArchive -Stream $memory -Mode ([System.IO.Compression.ZipArchiveMode]::Read) -LeaveOpen $false

        $signatureEntry = $zip.Entries |
            Where-Object { $_.FullName -ceq '.signature.p7s' } |
            Select-Object -First 1
        if ($null -eq $signatureEntry) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureMissing -f $PackageName)
            )
        }
        if ($signatureEntry.CompressedLength -ne $signatureEntry.Length) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signature entry must be stored without compression.')
            )
        }

        $signatureBytes = $null
        $signatureStream = $null
        $entryStream = $signatureEntry.Open()
        try {
            $signatureStream = [System.IO.MemoryStream]::new()
            try {
                $entryStream.CopyTo($signatureStream)
            }
            catch {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, $_.Exception.Message),
                    $_.Exception
                )
            }
            $signatureBytes = $signatureStream.ToArray()
        }
        finally {
            if ($null -ne $signatureStream) { $signatureStream.Dispose() }
            $entryStream.Dispose()
        }

        $signedCms = [System.Security.Cryptography.Pkcs.SignedCms]::new()
        try {
            $signedCms.Decode($signatureBytes)
        }
        catch {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, $_.Exception.Message),
                $_.Exception
            )
        }

        if ($signedCms.SignerInfos.Count -ne 1) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signature must contain exactly one signer.')
            )
        }
        $signerInfo = $signedCms.SignerInfos[0]
        try {
            [void]$signerInfo.CheckSignature($true)
        }
        catch {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, $_.Exception.Message),
                $_.Exception
            )
        }

        $certificate = $signerInfo.Certificate
        if ($null -eq $certificate) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signer certificate is missing.')
            )
        }

        # NuGet accepts an expired or not-yet-valid signer only when the CMS carries a signature-time-stamp attribute.
        $utcNow = [System.DateTime]::UtcNow
        $isTimeValid = $certificate.NotBefore -le $utcNow -and $certificate.NotAfter -ge $utcNow
        if (-not $isTimeValid) {
            $hasTimestamp = $false
            foreach ($attribute in $signerInfo.UnsignedAttributes) {
                if ($attribute.Oid.Value -eq '1.2.840.113549.1.9.16.2.14') {
                    $hasTimestamp = $true
                }
            }
            if (-not $hasTimestamp) {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signer certificate is not currently valid and the signature has no timestamp.')
                )
            }
        }

        # NuGet signature content is a properties document with Version and <oid>-Hash entries.
        $content = $signedCms.ContentInfo.Content
        if ($null -eq $content -or $content.Length -eq 0) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signature content is missing.')
            )
        }
        $contentText = [System.Text.Encoding]::UTF8.GetString($content)
        $version = $null
        $hashOid = $null
        $supportedHashOids = @(
            '2.16.840.1.101.3.4.2.1'
            '2.16.840.1.101.3.4.2.2'
            '2.16.840.1.101.3.4.2.3'
        )
        foreach ($line in ($contentText -split '\r?\n')) {
            if ([string]::IsNullOrWhiteSpace($line)) {
                continue
            }
            $separatorIndex = $line.IndexOf(':')
            if ($separatorIndex -lt 1) {
                continue
            }
            $name = $line.Substring(0, $separatorIndex)
            $value = $line.Substring($separatorIndex + 1)
            if ($name -eq 'Version') {
                $version = $value
            }
            elseif ($name -like '*-Hash') {
                $oid = $name.Substring(0, $name.Length - 5)
                if ($supportedHashOids -notcontains $oid -or [string]::IsNullOrWhiteSpace($value)) {
                    continue
                }
                try {
                    $hashBytes = [System.Convert]::FromBase64String($value)
                }
                catch {
                    continue
                }
                if ($hashBytes.Length -gt 0) {
                    $hashOid = $oid
                }
            }
        }
        if ($version -ne '1' -or $null -eq $hashOid) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signature content does not declare version 1 and a supported package hash.')
            )
        }

        $hasCodeSigningUsage = $false
        foreach ($extension in $certificate.Extensions) {
            if ($extension.Oid.Value -ne '2.5.29.37') {
                continue
            }
            try {
                $enhancedKeyUsage = [System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension]::new($extension, $false)
            }
            catch {
                continue
            }
            foreach ($usageOid in $enhancedKeyUsage.EnhancedKeyUsages) {
                if ($usageOid.Value -eq '1.3.6.1.5.5.7.3.3') {
                    $hasCodeSigningUsage = $true
                }
            }
        }
        if (-not $hasCodeSigningUsage) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signer certificate does not include the code-signing enhanced key usage.')
            )
        }

        $rsaKey = $null
        try {
            $rsaKey = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPublicKey($certificate)
            if ($null -eq $rsaKey -or $rsaKey.KeySize -lt 2048) {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.SdkPackageSignatureInvalid -f $PackageName, 'The signer certificate must provide an RSA public key of at least 2048 bits.')
                )
            }
        }
        finally {
            if ($null -ne $rsaKey) { $rsaKey.Dispose() }
        }

        $extraCertificates = [System.Security.Cryptography.X509Certificates.X509Certificate2Collection]::new()
        if ($null -ne $signedCms.Certificates) {
            foreach ($extraCertificate in $signedCms.Certificates) {
                if ($extraCertificate.Thumbprint -ne $certificate.Thumbprint) {
                    [void]$extraCertificates.Add($extraCertificate)
                }
            }
        }
        if (-not (Test-WslcPackageSignatureTrust -Certificate $certificate -Certificates $extraCertificates -IgnoreTimeValidity:(-not $isTimeValid))) {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageSignatureUntrusted -f $PackageName)
            )
        }
    }
    finally {
        if ($null -ne $zip) { $zip.Dispose() }
        if ($null -ne $memory) { $memory.Dispose() }
    }
}

function Get-WslcSdkPackageRoot {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$PackageName,
        [Parameter(Mandatory)]
        [string]$Version,
        [Parameter(Mandatory)]
        [string]$Architecture
    )

    $packageRoot = Join-Path -Path 'sdk' -ChildPath $PackageName | Join-Path -ChildPath $Version
    if ($PackageName -eq 'Microsoft.WSL.Containers') {
        $packageRoot = $packageRoot | Join-Path -ChildPath $Architecture
    }
    return $packageRoot
}

function Get-WslcSdkFileSpecifications {
    [CmdletBinding()]
    [OutputType([pscustomobject[]])]
    param(
        [Parameter(Mandatory)]
        [string]$PackageName,
        [Parameter(Mandatory)]
        [string]$Version,
        [Parameter(Mandatory)]
        [string]$Architecture
    )

    $packageRoot = Get-WslcSdkPackageRoot -PackageName $PackageName -Version $Version -Architecture $Architecture

    if ($PackageName -eq 'Microsoft.WSL.Containers') {
        return @(
            [pscustomobject]@{
                Pattern      = 'lib/*/wslcsdkcs.dll'
                RelativePath = Join-Path -Path $packageRoot -ChildPath 'wslcsdkcs.dll'
            }
            [pscustomobject]@{
                Pattern      = 'runtimes/{0}/native/wslcsdk.dll' -f $Architecture
                RelativePath = Join-Path -Path $packageRoot -ChildPath 'wslcsdk.dll'
            }
        )
    }

    if ($PackageName -eq 'Microsoft.Windows.SDK.NET.Ref') {
        return @(
            [pscustomobject]@{
                Pattern      = 'lib/*/WinRT.Runtime.dll'
                RelativePath = Join-Path -Path $packageRoot -ChildPath 'WinRT.Runtime.dll'
            }
            [pscustomobject]@{
                Pattern      = 'lib/*/Microsoft.Windows.SDK.NET.dll'
                RelativePath = Join-Path -Path $packageRoot -ChildPath 'Microsoft.Windows.SDK.NET.dll'
            }
        )
    }

    throw [System.ArgumentException]::new(($script:LocalizedData.SdkPackageUnknown -f $PackageName), 'PackageName')
}

function New-WslcSdkZipArchive {
    [CmdletBinding()]
    [OutputType([System.IO.Compression.ZipArchive])]
    param(
        [Parameter(Mandatory)]
        [System.IO.Stream]$Stream,
        [Parameter(Mandatory)]
        [System.IO.Compression.ZipArchiveMode]$Mode,
        [Parameter(Mandatory)]
        [bool]$LeaveOpen
    )

    return [System.IO.Compression.ZipArchive]::new($Stream, $Mode, $LeaveOpen)
}

function Save-WslcSdkPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PackageInfo,
        [Parameter(Mandatory)]
        [string]$CacheRoot,
        [Parameter(Mandatory)]
        [string]$Architecture
    )

    $specifications = Get-WslcSdkFileSpecifications -PackageName $PackageInfo.Name -Version $PackageInfo.Version -Architecture $Architecture
    $pendingSpecifications = @(
        $specifications | Where-Object {
            -not [System.IO.File]::Exists((Join-Path -Path $CacheRoot -ChildPath $_.RelativePath))
        }
    )
    if ($pendingSpecifications.Count -eq 0) {
        return
    }

    Write-Verbose ('Downloading {0} {1}' -f $PackageInfo.Name, $PackageInfo.Version)
    $packageBytes = Get-WslcNuGetPackageBytes -Uri $PackageInfo.Uri
    Assert-WslcPackageHash -PackageBytes $packageBytes -PackageInfo $PackageInfo
    Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName $PackageInfo.Name
    $memory = New-WslcSdkMemoryStream -Buffer $packageBytes
    $zip = $null
    try {
        try {
            $zip = New-WslcSdkZipArchive -Stream $memory -Mode ([System.IO.Compression.ZipArchiveMode]::Read) -LeaveOpen $false
        }
        catch {
            throw [System.IO.InvalidDataException]::new(
                ($script:LocalizedData.SdkPackageInvalid -f $PackageInfo.Name, $_.Exception.Message),
                $_.Exception
            )
        }

        Assert-WslcPackageIdentity -Archive $zip -PackageName $PackageInfo.Name -Version $PackageInfo.Version

        $resolvedEntries = [System.Collections.Generic.List[hashtable]]::new()
        foreach ($specification in $pendingSpecifications) {
            $entry = $zip.Entries |
                Where-Object { $_.FullName -like $specification.Pattern } |
                Select-Object -First 1
            if ($null -eq $entry) {
                throw [System.IO.InvalidDataException]::new(
                    ($script:LocalizedData.SdkEntryNotFound -f $PackageInfo.Name, $specification.Pattern)
                )
            }

            $targetPath = Join-Path -Path $CacheRoot -ChildPath $specification.RelativePath
            $resolvedEntries.Add(@{
                    Entry  = $entry
                    Target = $targetPath
                })
        }

        $stagedFiles = [System.Collections.Generic.List[hashtable]]::new()
        try {
            foreach ($item in $resolvedEntries) {
                $targetDirectory = [System.IO.Path]::GetDirectoryName($item.Target)
                [void][System.IO.Directory]::CreateDirectory($targetDirectory)
                $temporaryPath = '{0}.{1}.tmp' -f $item.Target, [Guid]::NewGuid().ToString('N')
                $stagedFiles.Add(@{
                        Temporary = $temporaryPath
                        Target    = $item.Target
                    })

                $entryStream = $item.Entry.Open()
                try {
                    $outputStream = [System.IO.File]::Create($temporaryPath)
                    try {
                        $entryStream.CopyTo($outputStream)
                    }
                    finally {
                        $outputStream.Dispose()
                    }
                }
                finally {
                    $entryStream.Dispose()
                }
            }

            foreach ($stagedFile in $stagedFiles) {
                [System.IO.File]::Move($stagedFile.Temporary, $stagedFile.Target, $true)
            }
        }
        catch {
            foreach ($stagedFile in $stagedFiles) {
                if ([System.IO.File]::Exists($stagedFile.Temporary)) {
                    [System.IO.File]::Delete($stagedFile.Temporary)
                }
            }
            throw
        }
    }
    finally {
        if ($null -ne $zip) { $zip.Dispose() }
        $memory.Dispose()
    }
}

function Get-WslcSdkAssemblyPaths {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [string]$CacheRoot,
        [Parameter(Mandatory)]
        [string]$Architecture
    )

    $windowsSdk = Get-WslcPackageInfo -PackageName 'Microsoft.Windows.SDK.NET.Ref'
    $wslContainers = Get-WslcPackageInfo -PackageName 'Microsoft.WSL.Containers'
    $windowsSdkRoot = Get-WslcSdkPackageRoot -PackageName $windowsSdk.Name -Version $windowsSdk.Version -Architecture $Architecture
    $wslContainersRoot = Get-WslcSdkPackageRoot -PackageName $wslContainers.Name -Version $wslContainers.Version -Architecture $Architecture

    return @(
        Join-Path -Path $CacheRoot -ChildPath $windowsSdkRoot | Join-Path -ChildPath 'WinRT.Runtime.dll'
        Join-Path -Path $CacheRoot -ChildPath $windowsSdkRoot | Join-Path -ChildPath 'Microsoft.Windows.SDK.NET.dll'
        Join-Path -Path $CacheRoot -ChildPath $wslContainersRoot | Join-Path -ChildPath 'wslcsdkcs.dll'
    )
}

function Test-WslcSdkLoaded {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    foreach ($assembly in [AppDomain]::CurrentDomain.GetAssemblies()) {
        if ($null -ne $assembly.GetType('Microsoft.WSL.Containers.WslcService', $false)) {
            return $true
        }
    }
    return $false
}

function Get-WslcProcessLock {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $key = 'TheColdWorld.PowerShell.Wslc.Lock.{0}' -f $Name
    $lockObject = [AppDomain]::CurrentDomain.GetData($key)
    if ($null -eq $lockObject) {
        $lockObject = [object]::new()
        [AppDomain]::CurrentDomain.SetData($key, $lockObject)
    }
    return $lockObject
}

function Initialize-WslcSdkInternal {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$CacheDirectory
    )

    Assert-WslcPlatform
    if (Test-WslcSdkLoaded) {
        Write-Verbose $script:LocalizedData.SdkAlreadyLoaded
        return
    }

    $cache = Resolve-WslcCacheDirectory -Path $CacheDirectory
    $lockObject = Get-WslcProcessLock -Name 'SdkLoad'
    $lockAcquired = $false
    try {
        $lockAcquired = [System.Threading.Monitor]::TryEnter($lockObject, [System.TimeSpan]::FromMinutes(5))
        if (-not $lockAcquired) {
            throw [System.TimeoutException]::new($script:LocalizedData.SdkLoadTimeout)
        }
        if (Test-WslcSdkLoaded) {
            Write-Verbose $script:LocalizedData.SdkAlreadyLoaded
            return
        }

        $architecture = Get-WslcArchitecture
        foreach ($packageName in @('Microsoft.Windows.SDK.NET.Ref', 'Microsoft.WSL.Containers')) {
            $packageInfo = Get-WslcPackageInfo -PackageName $packageName
            Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cache.FullName -Architecture $architecture
        }

        $assemblyPaths = Get-WslcSdkAssemblyPaths -CacheRoot $cache.FullName -Architecture $architecture
        foreach ($assemblyPath in $assemblyPaths) {
            if (-not [System.IO.File]::Exists($assemblyPath)) {
                throw [System.IO.FileNotFoundException]::new(
                    ($script:LocalizedData.SdkAssemblyNotFound -f $assemblyPath),
                    $assemblyPath
                )
            }

            $requestedName = [System.Reflection.AssemblyName]::GetAssemblyName($assemblyPath)
            $alreadyLoaded = $false
            foreach ($loadedAssembly in [AppDomain]::CurrentDomain.GetAssemblies()) {
                $loadedName = $loadedAssembly.GetName()
                if ($loadedName.Name -ne $requestedName.Name) {
                    continue
                }
                if ($loadedName.Version -ne $requestedName.Version) {
                    throw [System.InvalidOperationException]::new(
                        ($script:LocalizedData.SdkAssemblyVersionMismatch -f $requestedName.Name, $loadedName.Version, $requestedName.Version)
                    )
                }
                $alreadyLoaded = $true
                break
            }

            if ($alreadyLoaded) {
                continue
            }

            try {
                [void][System.Reflection.Assembly]::LoadFrom($assemblyPath)
            }
            catch {
                throw [System.InvalidOperationException]::new(
                    ($script:LocalizedData.SdkAssemblyLoadFailed -f $assemblyPath, $_.Exception.Message),
                    $_.Exception
                )
            }
        }

        try {
            $missingComponents = @([Microsoft.WSL.Containers.WslcService]::GetMissingComponents())
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkComponentCheckFailed -f $_.Exception.Message),
                $_.Exception
            )
        }
        if ($missingComponents.Count -gt 0) {
            $missingNames = ($missingComponents | ForEach-Object { $_.ToString() }) -join ', '
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.SdkMissingComponents -f $missingNames)
            )
        }

        Write-Verbose ($script:LocalizedData.SdkLoaded -f $cache.FullName)
    }
    finally {
        if ($lockAcquired) {
            [System.Threading.Monitor]::Exit($lockObject)
        }
    }
}

function Initialize-WslcRuntime {
    [CmdletBinding()]
    param()

    Assert-WslcPlatform
    if (-not (Test-WslcSdkLoaded)) {
        Initialize-WslcSdkInternal
    }
}
