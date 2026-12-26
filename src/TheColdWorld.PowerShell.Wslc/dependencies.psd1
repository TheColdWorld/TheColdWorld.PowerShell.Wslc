# Dependency versions for TheColdWorld.PowerShell.Wslc.
# Version is required; Sha512 is the pinned package hash; DownloadUrl is optional.

@{
    SchemaVersion = 1

    Packages = @{
        'Microsoft.WSL.Containers' = @{
            Version = '3.0.5'
            Sha512  = '6f5320ba2e2a3b74486224fdc3c3ed36168dba0a02285a391ebdeaae18825bfcb768ef65ab197d0fc2ca0ce2ae2274661af8ee7f405f589edf04aa02932a95d6'
        }
        'Microsoft.Windows.SDK.NET.Ref' = @{
            Version = '10.0.28000.87'
            Sha512  = '4d14651cc72f28921be2feb77815d678eb6487fe289a453fe67194edefb80300e18159167564d61d647856d6690c2381f86ad3b675b491b3036fde5242913ead'
        }
    }

    Helpers = @{
        'crane' = @{
            Version      = '0.22.1'
            DownloadUrls = @{
                'win-x64'   = 'https://github.com/google/go-containerregistry/releases/download/v{Version}/go-containerregistry_Windows_x86_64.tar.gz'
                'win-arm64' = 'https://github.com/google/go-containerregistry/releases/download/v{Version}/go-containerregistry_Windows_arm64.tar.gz'
            }
            ChecksumsUrl = 'https://github.com/google/go-containerregistry/releases/download/v{Version}/checksums.txt'
        }
    }
}
