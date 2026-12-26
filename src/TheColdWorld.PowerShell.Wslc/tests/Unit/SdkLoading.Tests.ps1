BeforeDiscovery {
    $script:ModuleDirectory = [System.IO.Path]::GetFullPath((Join-Path -Path $PSScriptRoot -ChildPath '..' -AdditionalChildPath '..'))
    $script:ManifestPath = Join-Path -Path $script:ModuleDirectory -ChildPath 'TheColdWorld.PowerShell.Wslc.psd1'
    Import-Module -Name $script:ManifestPath -Force -ErrorAction Stop
}

InModuleScope TheColdWorld.PowerShell.Wslc {
    BeforeAll {
        if (-not ('WslcTestTrackingMemoryStream' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;

public sealed class WslcTestTrackingMemoryStream : MemoryStream
{
    public bool IsDisposed { get; private set; }
    public WslcTestTrackingMemoryStream(int capacity) : base(capacity) { }
    public WslcTestTrackingMemoryStream(byte[] buffer, bool writable) : base(buffer, writable) { }
    protected override void Dispose(bool disposing)
    {
        IsDisposed = true;
        base.Dispose(disposing);
    }
}

public sealed class WslcTestTrackingHttpClient : HttpClient
{
    public bool IsDisposed { get; private set; }
    public WslcTestTrackingHttpClient(HttpMessageHandler handler) : base(handler) { }
    protected override void Dispose(bool disposing)
    {
        IsDisposed = true;
        base.Dispose(disposing);
    }
}

public sealed class WslcTestTrackingHttpResponseMessage : HttpResponseMessage
{
    public bool IsDisposed { get; private set; }
    public WslcTestTrackingHttpResponseMessage(HttpStatusCode statusCode) : base(statusCode) { }
    protected override void Dispose(bool disposing)
    {
        IsDisposed = true;
        base.Dispose(disposing);
    }
}

public sealed class WslcTestTrackingZipArchive : ZipArchive
{
    public bool IsDisposed { get; private set; }
    public WslcTestTrackingZipArchive(Stream stream, ZipArchiveMode mode, bool leaveOpen) : base(stream, mode, leaveOpen) { }
    protected override void Dispose(bool disposing)
    {
        IsDisposed = true;
        base.Dispose(disposing);
    }
}

public sealed class WslcTestFakeHttpMessageHandler : HttpMessageHandler
{
    private readonly HttpResponseMessage _response;
    public WslcTestFakeHttpMessageHandler(HttpResponseMessage response) { _response = response; }
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        return Task.FromResult(_response);
    }
}
'@
        }

        function Get-WslcTestSha512 {
            param(
                [Parameter(Mandatory)]
                [AllowEmptyCollection()]
                [byte[]]$Bytes
            )

            $sha512 = [System.Security.Cryptography.SHA512]::Create()
            try {
                return [System.Convert]::ToHexString($sha512.ComputeHash($Bytes)).ToLowerInvariant()
            }
            finally {
                $sha512.Dispose()
            }
        }

        function New-WslcTestPackageArchive {
            param(
                [string]$Id = 'Microsoft.WSL.Containers',
                [string]$Version = '1.2.3',
                [hashtable]$Entries = @{},
                [byte[]]$SignatureBytes
            )

            $memory = [System.IO.MemoryStream]::new()
            $archive = [System.IO.Compression.ZipArchive]::new(
                $memory,
                [System.IO.Compression.ZipArchiveMode]::Create,
                $true
            )
            try {
                $nuspec = '<?xml version="1.0"?><package><metadata><id>{0}</id><version>{1}</version></metadata></package>' -f $Id, $Version
                $nuspecEntry = $archive.CreateEntry('Test.nuspec')
                $nuspecStream = $nuspecEntry.Open()
                try {
                    $nuspecWriter = [System.IO.StreamWriter]::new($nuspecStream)
                    try {
                        $nuspecWriter.Write($nuspec)
                    }
                    finally {
                        $nuspecWriter.Dispose()
                    }
                }
                finally {
                    $nuspecStream.Dispose()
                }

                foreach ($entryName in $Entries.Keys) {
                    $entry = $archive.CreateEntry($entryName)
                    $entryStream = $entry.Open()
                    try {
                        $content = [System.Text.Encoding]::UTF8.GetBytes([string]$Entries[$entryName])
                        $entryStream.Write($content, 0, $content.Length)
                    }
                    finally {
                        $entryStream.Dispose()
                    }
                }

                if ($PSBoundParameters.ContainsKey('SignatureBytes')) {
                    $signatureEntry = $archive.CreateEntry('.signature.p7s', [System.IO.Compression.CompressionLevel]::NoCompression)
                    $signatureStream = $signatureEntry.Open()
                    try {
                        $signatureStream.Write($SignatureBytes, 0, $SignatureBytes.Length)
                    }
                    finally {
                        $signatureStream.Dispose()
                    }
                }
            }
            finally {
                $archive.Dispose()
            }

            $bytes = $memory.ToArray()
            $memory.Dispose()
            return , $bytes
        }

        function New-WslcTestCodeSigningCertificate {
            param(
                [System.DateTimeOffset]$NotBefore = [System.DateTimeOffset]::UtcNow.AddDays(-1),
                [System.DateTimeOffset]$NotAfter = [System.DateTimeOffset]::UtcNow.AddDays(1)
            )

            $rsa = [System.Security.Cryptography.RSA]::Create(2048)
            try {
                $request = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new(
                    'CN=WslcTestCodeSigning',
                    $rsa,
                    [System.Security.Cryptography.HashAlgorithmName]::SHA256,
                    [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
                )
                $usages = [System.Security.Cryptography.OidCollection]::new()
                [void]$usages.Add([System.Security.Cryptography.Oid]::new('1.3.6.1.5.5.7.3.3'))
                $request.CertificateExtensions.Add(
                    [System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension]::new($usages, $false)
                )
                $certificate = $request.CreateSelfSigned($NotBefore, $NotAfter)
            }
            catch {
                $rsa.Dispose()
                throw
            }
            return [pscustomobject]@{
                Certificate = $certificate
                Rsa         = $rsa
            }
        }

        function New-WslcTestCmsSignature {
            param(
                [Parameter(Mandatory)]
                [string]$Properties,
                [Parameter(Mandatory)]
                [System.Security.Cryptography.X509Certificates.X509Certificate2]$Certificate,
                [switch]$Timestamp
            )

            $contentInfo = [System.Security.Cryptography.Pkcs.ContentInfo]::new(
                [System.Text.Encoding]::UTF8.GetBytes($Properties)
            )
            $signedCms = [System.Security.Cryptography.Pkcs.SignedCms]::new($contentInfo, $false)
            $signer = [System.Security.Cryptography.Pkcs.CmsSigner]::new($Certificate)
            try {
                $signer.IncludeOption = [System.Security.Cryptography.X509Certificates.X509IncludeOption]::EndCertOnly
                if ($Timestamp) {
                    $timestampOid = [System.Security.Cryptography.Oid]::new('1.2.840.113549.1.9.16.2.14')
                    $timestampValues = [System.Security.Cryptography.AsnEncodedDataCollection]::new(
                        [System.Security.Cryptography.AsnEncodedData]::new($timestampOid, [byte[]](0x30, 0x00))
                    )
                    [void]$signer.UnsignedAttributes.Add(
                        [System.Security.Cryptography.CryptographicAttributeObject]::new($timestampOid, $timestampValues)
                    )
                }
                $signedCms.ComputeSignature($signer)
            }
            finally {
                if ($signer -is [System.IDisposable]) {
                    $signer.Dispose()
                }
            }
            return , [byte[]]$signedCms.Encode()
        }
    }

    Describe 'Get-WslcNuGetPackageBytes' {
        It 'disposes the client, response, content stream, and memory stream on success' {
            $payload = [System.Text.Encoding]::UTF8.GetBytes('package-bytes')
            $script:WslcTestContentStream = [WslcTestTrackingMemoryStream]::new($payload, $false)
            $script:WslcTestResponse = [WslcTestTrackingHttpResponseMessage]::new([System.Net.HttpStatusCode]::OK)
            $script:WslcTestResponse.Content = [System.Net.Http.StreamContent]::new($script:WslcTestContentStream)
            $script:WslcTestHttpClient = [WslcTestTrackingHttpClient]::new(
                [WslcTestFakeHttpMessageHandler]::new($script:WslcTestResponse)
            )
            $script:WslcTestMemoryStream = [WslcTestTrackingMemoryStream]::new(0)
            Mock New-WslcSdkHttpClient { return $script:WslcTestHttpClient }
            Mock New-WslcSdkMemoryStream { return $script:WslcTestMemoryStream }

            $bytes = Get-WslcNuGetPackageBytes -Uri ([System.Uri]'https://example.invalid/package.nupkg')

            [System.Convert]::ToBase64String([byte[]]$bytes) |
                Should -Be ([System.Convert]::ToBase64String($payload))
            $script:WslcTestHttpClient.IsDisposed | Should -BeTrue
            $script:WslcTestResponse.IsDisposed | Should -BeTrue
            $script:WslcTestContentStream.IsDisposed | Should -BeTrue
            $script:WslcTestMemoryStream.IsDisposed | Should -BeTrue
        }

        It 'disposes the client, response, and content stream when the HTTP status is not successful' {
            $script:WslcTestContentStream = [WslcTestTrackingMemoryStream]::new([byte[]]::new(0), $false)
            $script:WslcTestResponse = [WslcTestTrackingHttpResponseMessage]::new([System.Net.HttpStatusCode]::NotFound)
            $script:WslcTestResponse.Content = [System.Net.Http.StreamContent]::new($script:WslcTestContentStream)
            $script:WslcTestHttpClient = [WslcTestTrackingHttpClient]::new(
                [WslcTestFakeHttpMessageHandler]::new($script:WslcTestResponse)
            )
            Mock New-WslcSdkHttpClient { return $script:WslcTestHttpClient }
            Mock New-WslcSdkMemoryStream { throw 'The memory stream should not be created.' }

            { Get-WslcNuGetPackageBytes -Uri ([System.Uri]'https://example.invalid/package.nupkg') } |
                Should -Throw -ExceptionType ([System.InvalidOperationException])

            $script:WslcTestHttpClient.IsDisposed | Should -BeTrue
            $script:WslcTestResponse.IsDisposed | Should -BeTrue
            $script:WslcTestContentStream.IsDisposed | Should -BeTrue
            Should -Invoke New-WslcSdkMemoryStream -Times 0 -Exactly
        }

        It 'disposes the client, response, content stream, and memory stream for empty content' {
            $script:WslcTestContentStream = [WslcTestTrackingMemoryStream]::new([byte[]]::new(0), $false)
            $script:WslcTestResponse = [WslcTestTrackingHttpResponseMessage]::new([System.Net.HttpStatusCode]::OK)
            $script:WslcTestResponse.Content = [System.Net.Http.StreamContent]::new($script:WslcTestContentStream)
            $script:WslcTestHttpClient = [WslcTestTrackingHttpClient]::new(
                [WslcTestFakeHttpMessageHandler]::new($script:WslcTestResponse)
            )
            $script:WslcTestMemoryStream = [WslcTestTrackingMemoryStream]::new(0)
            Mock New-WslcSdkHttpClient { return $script:WslcTestHttpClient }
            Mock New-WslcSdkMemoryStream { return $script:WslcTestMemoryStream }

            { Get-WslcNuGetPackageBytes -Uri ([System.Uri]'https://example.invalid/package.nupkg') } |
                Should -Throw -ExceptionType ([System.InvalidOperationException])

            $script:WslcTestHttpClient.IsDisposed | Should -BeTrue
            $script:WslcTestResponse.IsDisposed | Should -BeTrue
            $script:WslcTestContentStream.IsDisposed | Should -BeTrue
            $script:WslcTestMemoryStream.IsDisposed | Should -BeTrue
        }
    }

    Describe 'Get-WslcSdkFileSpecifications' {
        It 'targets the architecture-specific native library and the managed projection' {
            $specifications = Get-WslcSdkFileSpecifications -PackageName 'Microsoft.WSL.Containers' -Version '1.2.3' -Architecture 'win-x64'

            $specifications.Count | Should -Be 2
            $specifications[0].Pattern | Should -Be 'lib/*/wslcsdkcs.dll'
            $specifications[0].RelativePath | Should -Be 'sdk\Microsoft.WSL.Containers\1.2.3\win-x64\wslcsdkcs.dll'
            $specifications[1].Pattern | Should -Be 'runtimes/win-x64/native/wslcsdk.dll'
            $specifications[1].RelativePath | Should -Be 'sdk\Microsoft.WSL.Containers\1.2.3\win-x64\wslcsdk.dll'
        }

        It 'targets the Windows SDK runtime assemblies' {
            $specifications = Get-WslcSdkFileSpecifications -PackageName 'Microsoft.Windows.SDK.NET.Ref' -Version '1.2.3' -Architecture 'win-x64'

            $specifications.Count | Should -Be 2
            $specifications[0].RelativePath | Should -Be 'sdk\Microsoft.Windows.SDK.NET.Ref\1.2.3\WinRT.Runtime.dll'
            $specifications[1].RelativePath | Should -Be 'sdk\Microsoft.Windows.SDK.NET.Ref\1.2.3\Microsoft.Windows.SDK.NET.dll'
        }
    }

    Describe 'Save-WslcSdkPackage' {
        BeforeAll {
                function New-WslcTestPackage {
                    param(
                        [Parameter(Mandatory)]
                        [string]$Id,
                        [Parameter(Mandatory)]
                        [string]$Version,
                        [Parameter(Mandatory)]
                        [hashtable]$Entries
                    )
        
                    $memory = [System.IO.MemoryStream]::new()
                    $archive = [System.IO.Compression.ZipArchive]::new(
                        $memory,
                        [System.IO.Compression.ZipArchiveMode]::Create,
                        $true
                    )
                    try {
                        $nuspec = '<?xml version="1.0"?><package><metadata><id>{0}</id><version>{1}</version></metadata></package>' -f $Id, $Version
                        $nuspecEntry = $archive.CreateEntry('Test.nuspec')
                        $nuspecStream = $nuspecEntry.Open()
                        try {
                            $nuspecWriter = [System.IO.StreamWriter]::new($nuspecStream)
                            try {
                                $nuspecWriter.Write($nuspec)
                            }
                            finally {
                                $nuspecWriter.Dispose()
                            }
                        }
                        finally {
                            $nuspecStream.Dispose()
                        }
        
                        foreach ($entryName in $Entries.Keys) {
                            $entry = $archive.CreateEntry($entryName)
                            $entryStream = $entry.Open()
                            try {
                                $content = [System.Text.Encoding]::UTF8.GetBytes([string]$Entries[$entryName])
                                $entryStream.Write($content, 0, $content.Length)
                            }
                            finally {
                                $entryStream.Dispose()
                            }
                        }
                    }
                    finally {
                        $archive.Dispose()
                    }
        
                    $bytes = $memory.ToArray()
                    $memory.Dispose()
                    return , $bytes
                }
        }

        It 'writes only the required DLLs from the package' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
                'runtimes/win-arm64/native/wslcsdk.dll'        = 'native-arm64'
                'docs/README.MD'                               = 'documentation'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'cache'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }
            Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64'

            $files = @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File)
            $files.Count | Should -Be 2
            $files.Name | Sort-Object | Should -Be @('wslcsdk.dll', 'wslcsdkcs.dll')
            $files | Where-Object { $_.Name -eq 'wslcsdk.dll' } | Get-Content | Should -Be 'native-x64'
            $files | Where-Object { $_.Name -eq 'wslcsdkcs.dll' } | Get-Content | Should -Be 'managed'
        }

        It 'does not download when every required DLL is cached' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'cache'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }
            Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64'
            Mock Get-WslcNuGetPackageBytes { throw 'The package should not be downloaded again.' }
            Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64'
        }

        It 'preserves an existing cached file when the package is rejected' {
            $existingDirectory = Join-Path -Path $TestDrive -ChildPath 'existing\sdk\Microsoft.WSL.Containers\1.2.3\win-x64'
            [void][System.IO.Directory]::CreateDirectory($existingDirectory)
            $existingFile = Join-Path -Path $existingDirectory -ChildPath 'wslcsdkcs.dll'
            [System.IO.File]::WriteAllText($existingFile, 'old-content')

            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'new-content'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'existing'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }

            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])
            [System.IO.File]::ReadAllText($existingFile) | Should -Be 'old-content'
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp') | Should -BeNullOrEmpty
        }

        It 'rejects a package whose manifest version does not match dependencies.psd1' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '9.9.9' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'mismatch'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }

            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
        }

        It 'disposes the memory stream and archive after extracting the package' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
                'docs/README.MD'                               = 'documentation'
            }
            $script:WslcTestMemoryStream = [WslcTestTrackingMemoryStream]::new($script:WslcTestPackageBytes, $false)
            $script:WslcTestZipArchive = $null
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }
            Mock New-WslcSdkMemoryStream { return $script:WslcTestMemoryStream }
            Mock New-WslcSdkZipArchive {
                param($Stream, $Mode, $LeaveOpen)
                $script:WslcTestZipArchive = [WslcTestTrackingZipArchive]::new($Stream, $Mode, $LeaveOpen)
                return $script:WslcTestZipArchive
            }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'dispose-success'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }
            Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64'

            $script:WslcTestMemoryStream.IsDisposed | Should -BeTrue
            $script:WslcTestZipArchive.IsDisposed | Should -BeTrue
            $files = @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File)
            $files.Name | Sort-Object | Should -Be @('wslcsdk.dll', 'wslcsdkcs.dll')
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp') | Should -BeNullOrEmpty
        }

        It 'disposes the memory stream and archive and preserves cached files when the package is rejected' {
            $existingDirectory = Join-Path -Path $TestDrive -ChildPath 'dispose-rejected\sdk\Microsoft.WSL.Containers\1.2.3\win-x64'
            [void][System.IO.Directory]::CreateDirectory($existingDirectory)
            $existingFile = Join-Path -Path $existingDirectory -ChildPath 'wslcsdkcs.dll'
            [System.IO.File]::WriteAllText($existingFile, 'old-content')

            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '9.9.9' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'new-content'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'new-native'
            }
            $script:WslcTestMemoryStream = [WslcTestTrackingMemoryStream]::new($script:WslcTestPackageBytes, $false)
            $script:WslcTestZipArchive = $null
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { }
            Mock New-WslcSdkMemoryStream { return $script:WslcTestMemoryStream }
            Mock New-WslcSdkZipArchive {
                param($Stream, $Mode, $LeaveOpen)
                $script:WslcTestZipArchive = [WslcTestTrackingZipArchive]::new($Stream, $Mode, $LeaveOpen)
                return $script:WslcTestZipArchive
            }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'dispose-rejected'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }
            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])

            $script:WslcTestMemoryStream.IsDisposed | Should -BeTrue
            $script:WslcTestZipArchive.IsDisposed | Should -BeTrue
            [System.IO.File]::ReadAllText($existingFile) | Should -Be 'old-content'
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File) | Should -HaveCount 1
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp') | Should -BeNullOrEmpty
        }

        It 'writes no cache files when the package hash does not match' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { throw 'The signature should not be verified.' }
            Mock New-WslcSdkMemoryStream { throw 'The memory stream should not be created.' }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'hash-mismatch'
            $wrongHash = '0' * 128
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $wrongHash
            }
            $expectedMessage = $script:LocalizedData.SdkPackageHashMismatch -f 'Microsoft.WSL.Containers', $wrongHash, (Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes)

            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage $expectedMessage
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp' -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
            Should -Invoke Assert-WslcPackageSignature -Times 0 -Exactly
            Should -Invoke New-WslcSdkMemoryStream -Times 0 -Exactly
        }

        It 'writes no cache files when the package signature is rejected' {
            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'native-x64'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { throw [System.IO.InvalidDataException]::new('The package signature was rejected.') }
            Mock New-WslcSdkMemoryStream { throw 'The memory stream should not be created.' }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'signature-rejected'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }

            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp' -ErrorAction SilentlyContinue) | Should -BeNullOrEmpty
            Should -Invoke Assert-WslcPackageSignature -Times 1 -Exactly
            Should -Invoke New-WslcSdkMemoryStream -Times 0 -Exactly
        }

        It 'preserves an existing cached file when the package signature is rejected' {
            $existingDirectory = Join-Path -Path $TestDrive -ChildPath 'signature-existing\sdk\Microsoft.WSL.Containers\1.2.3\win-x64'
            [void][System.IO.Directory]::CreateDirectory($existingDirectory)
            $existingFile = Join-Path -Path $existingDirectory -ChildPath 'wslcsdkcs.dll'
            [System.IO.File]::WriteAllText($existingFile, 'old-content')

            $script:WslcTestPackageBytes = New-WslcTestPackage -Id 'Microsoft.WSL.Containers' -Version '1.2.3' -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'new-content'
                'runtimes/win-x64/native/wslcsdk.dll'          = 'new-native'
            }
            Mock Get-WslcNuGetPackageBytes { return , $script:WslcTestPackageBytes }
            Mock Assert-WslcPackageSignature { throw [System.IO.InvalidDataException]::new('The package signature was rejected.') }
            Mock New-WslcSdkMemoryStream { throw 'The memory stream should not be created.' }

            $cacheRoot = Join-Path -Path $TestDrive -ChildPath 'signature-existing'
            $packageHash = Get-WslcTestSha512 -Bytes $script:WslcTestPackageBytes
            $packageInfo = [pscustomobject]@{
                Name    = 'Microsoft.WSL.Containers'
                Version = '1.2.3'
                Uri     = [System.Uri]'https://example.invalid/package.nupkg'
                Sha512  = $packageHash
            }

            { Save-WslcSdkPackage -PackageInfo $packageInfo -CacheRoot $cacheRoot -Architecture 'win-x64' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])
            [System.IO.File]::ReadAllText($existingFile) | Should -Be 'old-content'
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -File) | Should -HaveCount 1
            @(Get-ChildItem -LiteralPath $cacheRoot -Recurse -Filter '*.tmp') | Should -BeNullOrEmpty
            Should -Invoke New-WslcSdkMemoryStream -Times 0 -Exactly
        }
    }

    Describe 'Assert-WslcPackageHash' {
        It 'accepts a package whose SHA512 matches the pinned value' {
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('package-bytes')
            $packageHash = Get-WslcTestSha512 -Bytes $bytes
            $packageInfo = [pscustomobject]@{
                Name   = 'Microsoft.WSL.Containers'
                Sha512 = $packageHash
            }

            { Assert-WslcPackageHash -PackageBytes $bytes -PackageInfo $packageInfo } | Should -Not -Throw
        }

        It 'rejects a package whose SHA512 does not match the pinned value' {
            $bytes = [System.Text.Encoding]::UTF8.GetBytes('package-bytes')
            $wrongHash = '0' * 128
            $packageInfo = [pscustomobject]@{
                Name   = 'Microsoft.WSL.Containers'
                Sha512 = $wrongHash
            }
            $expectedMessage = $script:LocalizedData.SdkPackageHashMismatch -f 'Microsoft.WSL.Containers', $wrongHash, (Get-WslcTestSha512 -Bytes $bytes)

            { Assert-WslcPackageHash -PackageBytes $bytes -PackageInfo $packageInfo } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage $expectedMessage
        }
    }

    Describe 'Assert-WslcPackageSignature' {
        It 'rejects a package without a NuGet signature' {
            $packageBytes = New-WslcTestPackageArchive -Entries @{
                'lib/net8.0-windows10.0.19041.0/wslcsdkcs.dll' = 'managed'
            }

            { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage ($script:LocalizedData.SdkPackageSignatureMissing -f 'Microsoft.WSL.Containers')
        }

        It 'rejects a package whose NuGet signature is not valid CMS' {
            $packageBytes = New-WslcTestPackageArchive -SignatureBytes ([System.Text.Encoding]::UTF8.GetBytes('not-a-valid-cms-signature'))

            { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                Should -Throw -ExceptionType ([System.IO.InvalidDataException])
        }

        It 'accepts a stored signature from a trusted signer chain' {
            $signingMaterial = New-WslcTestCodeSigningCertificate
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:1`n2.16.840.1.101.3.4.2.1-Hash:AAAA" -Certificate $signingMaterial.Certificate
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $true }

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Not -Throw
                Should -Invoke Test-WslcPackageSignatureTrust -Times 1 -Exactly -ParameterFilter { -not $IgnoreTimeValidity }
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }

        It 'rejects an expired signer certificate without a timestamp attribute' {
            $signingMaterial = New-WslcTestCodeSigningCertificate -NotBefore ([System.DateTimeOffset]::UtcNow.AddDays(-30)) -NotAfter ([System.DateTimeOffset]::UtcNow.AddDays(-1))
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:1`n2.16.840.1.101.3.4.2.1-Hash:AAAA" -Certificate $signingMaterial.Certificate
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $true }
                $expectedMessage = $script:LocalizedData.SdkPackageSignatureInvalid -f 'Microsoft.WSL.Containers', 'The signer certificate is not currently valid and the signature has no timestamp.'

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage $expectedMessage
                Should -Invoke Test-WslcPackageSignatureTrust -Times 0 -Exactly
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }

        It 'accepts an expired signer certificate that carries a NuGet signature-time-stamp attribute' {
            $signingMaterial = New-WslcTestCodeSigningCertificate -NotBefore ([System.DateTimeOffset]::UtcNow.AddDays(-30)) -NotAfter ([System.DateTimeOffset]::UtcNow.AddDays(-1))
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:1`n2.16.840.1.101.3.4.2.1-Hash:AAAA" -Certificate $signingMaterial.Certificate -Timestamp
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $true }

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Not -Throw
                Should -Invoke Test-WslcPackageSignatureTrust -Times 1 -Exactly -ParameterFilter { $IgnoreTimeValidity }
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }

        It 'rejects a valid signature when the signer chain is not trusted' {
            $signingMaterial = New-WslcTestCodeSigningCertificate
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:1`n2.16.840.1.101.3.4.2.1-Hash:AAAA" -Certificate $signingMaterial.Certificate
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $false }

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException]) -ExpectedMessage ($script:LocalizedData.SdkPackageSignatureUntrusted -f 'Microsoft.WSL.Containers')
                Should -Invoke Test-WslcPackageSignatureTrust -Times 1 -Exactly
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }

        It 'rejects a signature whose properties document uses an unsupported version' {
            $signingMaterial = New-WslcTestCodeSigningCertificate
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:2`n2.16.840.1.101.3.4.2.1-Hash:AAAA" -Certificate $signingMaterial.Certificate
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $true }

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException])
                Should -Invoke Test-WslcPackageSignatureTrust -Times 0 -Exactly
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }

        It 'rejects a signature whose properties document lacks a supported hash' {
            $signingMaterial = New-WslcTestCodeSigningCertificate
            try {
                $signatureBytes = New-WslcTestCmsSignature -Properties "Version:1`n1.2.3.4-Hash:AAAA" -Certificate $signingMaterial.Certificate
                $packageBytes = New-WslcTestPackageArchive -SignatureBytes $signatureBytes
                Mock Test-WslcPackageSignatureTrust { return $true }

                { Assert-WslcPackageSignature -PackageBytes $packageBytes -PackageName 'Microsoft.WSL.Containers' } |
                    Should -Throw -ExceptionType ([System.IO.InvalidDataException])
                Should -Invoke Test-WslcPackageSignatureTrust -Times 0 -Exactly
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }
    }

    Describe 'Test-WslcPackageSignatureTrust' {
        It 'returns false for a self-signed certificate that is not trusted' {
            $signingMaterial = New-WslcTestCodeSigningCertificate
            try {
                $certificates = [System.Security.Cryptography.X509Certificates.X509Certificate2Collection]::new()
                Test-WslcPackageSignatureTrust -Certificate $signingMaterial.Certificate -Certificates $certificates | Should -BeFalse
            }
            finally {
                $signingMaterial.Certificate.Dispose()
                $signingMaterial.Rsa.Dispose()
            }
        }
    }

    Describe 'Initialize-WslcSdk' {
        It 'does not load the SDK when WhatIf is used' {
            Mock Initialize-WslcSdkInternal {}

            Initialize-WslcSdk -CacheDirectory (Join-Path -Path $TestDrive -ChildPath 'whatif-cache') -WhatIf

            Should -Invoke Initialize-WslcSdkInternal -Times 0
        }
    }
}
