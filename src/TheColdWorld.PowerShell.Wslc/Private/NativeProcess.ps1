function Get-WslcExecutablePath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $command = Get-Command -Name 'wslc.exe' -ErrorAction SilentlyContinue
    if ($null -eq $command) {
        throw [System.InvalidOperationException]::new($script:LocalizedData.WslcExecutableNotFound)
    }
    return [string]$command.Source
}

function Invoke-WslcNativeProcess {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$FilePath,
        [Parameter()]
        [string[]]$ArgumentList,
        [Parameter()]
        [hashtable]$Environment,
        [Parameter()]
        [AllowEmptyString()]
        [string]$StandardInput
    )

    $standardInputBound = $PSBoundParameters.ContainsKey('StandardInput')

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $FilePath
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.RedirectStandardInput = $standardInputBound
    $startInfo.CreateNoWindow = $true
    if ($standardInputBound) {
        # Write through Process.StandardInput so the child receives UTF-8 without a BOM.
        $startInfo.StandardInputEncoding = [System.Text.UTF8Encoding]::new($false)
    }
    if ($null -ne $ArgumentList) {
        foreach ($argument in $ArgumentList) {
            [void]$startInfo.ArgumentList.Add([string]$argument)
        }
    }
    if ($null -ne $Environment) {
        foreach ($key in $Environment.Keys) {
            $startInfo.Environment[[string]$key] = [string]$Environment[$key]
        }
    }

    $process = $null
    try {
        try {
            $process = [System.Diagnostics.Process]::Start($startInfo)
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.NativeProcessStartFailed -f $FilePath, $_.Exception.Message),
                $_.Exception
            )
        }
        if ($null -eq $process) {
            throw [System.InvalidOperationException]::new(($script:LocalizedData.NativeProcessStartFailed -f $FilePath, 'Process.Start returned null.'))
        }
        $standardOutputTask = $process.StandardOutput.ReadToEndAsync()
        $standardErrorTask = $process.StandardError.ReadToEndAsync()
        if ($standardInputBound) {
            $standardInputWriter = $process.StandardInput
            try {
                try {
                    $standardInputWriter.Write($StandardInput)
                    # Send a single LF; tools such as crane trim only the trailing newline.
                    $standardInputWriter.Write("`n")
                }
                catch [System.IO.IOException] {
                    # The child can exit before consuming stdin; its exit code and stderr describe the failure.
                }
                catch [System.ObjectDisposedException] {
                }
            }
            finally {
                try {
                    $standardInputWriter.Close()
                }
                catch [System.IO.IOException] {
                }
                catch [System.ObjectDisposedException] {
                }
            }
        }
        $process.WaitForExit()
        return [pscustomobject]@{
            ExitCode       = $process.ExitCode
            StandardOutput = $standardOutputTask.GetAwaiter().GetResult()
            StandardError  = $standardErrorTask.GetAwaiter().GetResult()
        }
    }
    finally {
        if ($null -ne $process) { $process.Dispose() }
    }
}

function Invoke-WslcNativeProcessAttached {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrWhiteSpace()]
        [string]$FilePath,
        [Parameter()]
        [string[]]$ArgumentList,
        [Parameter()]
        [hashtable]$Environment
    )

    $startInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $FilePath
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $false
    $startInfo.RedirectStandardError = $false
    $startInfo.RedirectStandardInput = $false
    $startInfo.CreateNoWindow = $false
    if ($null -ne $ArgumentList) {
        foreach ($argument in $ArgumentList) {
            [void]$startInfo.ArgumentList.Add([string]$argument)
        }
    }
    if ($null -ne $Environment) {
        foreach ($key in $Environment.Keys) {
            $startInfo.Environment[[string]$key] = [string]$Environment[$key]
        }
    }

    $process = $null
    try {
        try {
            $process = [System.Diagnostics.Process]::Start($startInfo)
        }
        catch {
            throw [System.InvalidOperationException]::new(
                ($script:LocalizedData.NativeProcessStartFailed -f $FilePath, $_.Exception.Message),
                $_.Exception
            )
        }
        if ($null -eq $process) {
            throw [System.InvalidOperationException]::new(($script:LocalizedData.NativeProcessStartFailed -f $FilePath, 'Process.Start returned null.'))
        }
        $process.WaitForExit()
        return [pscustomobject]@{
            ExitCode = $process.ExitCode
        }
    }
    finally {
        if ($null -ne $process) { $process.Dispose() }
    }
}
