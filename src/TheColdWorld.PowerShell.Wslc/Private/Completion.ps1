function Resolve-WslcCompletionSession {
    [CmdletBinding()]
    [OutputType([object])]
    param(
        [Parameter()]
        [string]$Session
    )

    try {
        if (-not [string]::IsNullOrWhiteSpace($Session)) {
            return Find-WslcSession -Name $Session
        }
        if ($null -ne $script:DefaultSession -and -not $script:DefaultSession.IsDisposed) {
            return $script:DefaultSession
        }
    }
    catch {
        return $null
    }
    return $null
}

function Get-WslcCompletionCandidates {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Session', 'Container', 'Image', 'Network', 'Volume', 'RepositoryUri')]
        [string]$Kind,
        [Parameter()]
        [AllowEmptyString()]
        [string]$WordToComplete = '',
        [Parameter()]
        [System.Collections.IDictionary]$BoundParameters
    )

    if ($null -eq $BoundParameters) {
        $BoundParameters = @{}
    }

    $candidates = [System.Collections.Generic.List[string]]::new()
    try {
        switch ($Kind) {
            'Session' {
                foreach ($session in @(Get-WslcLiveSessions)) {
                    if ($null -eq $session -or [string]::IsNullOrWhiteSpace([string]$session.Name)) {
                        continue
                    }
                    $candidates.Add([string]$session.Name)
                }
            }

            'Container' {
                $sessionName = [string]$BoundParameters['Session']
                if ([string]::IsNullOrWhiteSpace($sessionName)) {
                    if ($null -ne $script:DefaultSession -and -not $script:DefaultSession.IsDisposed) {
                        $sessionName = [string]$script:DefaultSession.Name
                    }
                }
                if (-not [string]::IsNullOrWhiteSpace($sessionName)) {
                    $registry = Get-WslContainerRegistry
                    foreach ($container in @($registry.Values)) {
                        if ($null -eq $container) {
                            continue
                        }
                        if ($container.SessionName -ine $sessionName) {
                            continue
                        }
                        if ($null -ne $container.PSObject.Properties['IsDisposed'] -and [bool]$container.IsDisposed) {
                            continue
                        }
                        if ([string]::IsNullOrWhiteSpace([string]$container.Name)) {
                            continue
                        }
                        $candidates.Add([string]$container.Name)
                    }
                }
            }

            'Image' {
                $session = Resolve-WslcCompletionSession -Session ([string]$BoundParameters['Session'])
                if ($null -ne $session -and (Test-WslcSdkLoaded)) {
                    foreach ($image in @(Get-WslcSdkImages -Session $session)) {
                        if ($null -eq $image -or [string]::IsNullOrWhiteSpace([string]$image.Name)) {
                            continue
                        }
                        $candidates.Add([string]$image.Name)
                    }
                }
            }

            'Network' {
                $session = Resolve-WslcCompletionSession -Session ([string]$BoundParameters['Session'])
                if ($null -ne $session -and (Test-WslcSdkLoaded)) {
                    foreach ($network in @(Get-WslcSdkNetworks -Session $session)) {
                        if ($null -eq $network -or [string]::IsNullOrWhiteSpace([string]$network.Name)) {
                            continue
                        }
                        $candidates.Add([string]$network.Name)
                    }
                }
            }

            'Volume' {
                $session = Resolve-WslcCompletionSession -Session ([string]$BoundParameters['Session'])
                if ($null -ne $session) {
                    foreach ($volume in @(Get-WslcCliVolumeList -Session $session)) {
                        if ($null -eq $volume -or [string]::IsNullOrWhiteSpace([string]$volume.Name)) {
                            continue
                        }
                        $candidates.Add([string]$volume.Name)
                    }
                }
            }

            'RepositoryUri' {
                $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
                $values = [System.Collections.Generic.List[string]]::new()
                $values.Add([string]$script:DefaultRepositoryUri)
                $values.Add([string]$env:WSLC_DEFAULT_REPOSITORY_URI)
                foreach ($session in @(Get-WslcLiveSessions)) {
                    if ($null -eq $session) {
                        continue
                    }
                    $values.Add([string]$session.DefaultRepositoryUri)
                }
                foreach ($common in @('docker.io', 'ghcr.io', 'mcr.microsoft.com', 'quay.io', 'gcr.io')) {
                    $values.Add($common)
                }
                foreach ($value in $values) {
                    if ([string]::IsNullOrWhiteSpace($value)) {
                        continue
                    }
                    if ($seen.Add($value)) {
                        $candidates.Add($value)
                    }
                }
            }
        }
    }
    catch {
        return @()
    }

    $filtered = [System.Collections.Generic.List[string]]::new()
    $seenMatches = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($candidate in $candidates) {
        if ([string]::IsNullOrWhiteSpace($WordToComplete) -or
            $candidate.StartsWith($WordToComplete, [System.StringComparison]::OrdinalIgnoreCase)) {
            if ($seenMatches.Add($candidate)) {
                $filtered.Add($candidate)
            }
        }
    }
    return $filtered
}

function ConvertTo-WslcCompletionResult {
    [CmdletBinding()]
    [OutputType([System.Management.Automation.CompletionResult])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$Candidates
    )

    foreach ($candidate in $Candidates) {
        [System.Management.Automation.CompletionResult]::new(
            $candidate,
            $candidate,
            [System.Management.Automation.CompletionResultType]::ParameterValue,
            $candidate
        )
    }
}

function Get-WslcCompletionKind {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [string]$CommandName,
        [Parameter(Mandatory)]
        [string]$ParameterName
    )

    foreach ($entry in $script:WslcCompletionTable) {
        if ($entry.CommandName -ieq $CommandName -and $entry.ParameterName -ieq $ParameterName) {
            return $entry.Kind
        }
    }
    return $null
}

function Register-WslcCompleters {
    [CmdletBinding()]
    param()

    $scriptBlock = {
        param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)

        try {
            # The argument completer contract requires the $commandAst parameter position.
            $null = $commandAst
            $kind = Get-WslcCompletionKind -CommandName $commandName -ParameterName $parameterName
            if ($null -eq $kind) {
                return
            }
            $candidates = @(Get-WslcCompletionCandidates -Kind $kind -WordToComplete $wordToComplete -BoundParameters $fakeBoundParameters)
            if ($candidates.Count -eq 0) {
                return
            }
            ConvertTo-WslcCompletionResult -Candidates $candidates
        }
        catch {
            return
        }
    }

    foreach ($entry in $script:WslcCompletionTable) {
        try {
            Register-ArgumentCompleter -CommandName $entry.CommandName -ParameterName $entry.ParameterName -ScriptBlock $scriptBlock
        }
        catch {
            continue
        }
    }
}

$script:WslcCompletionTable = @(
    @{ CommandName = 'Build-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Export-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Import-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'New-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Start-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Stop-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Remove-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Stop-WslcSession'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslcSessionId'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslcSession'; ParameterName = 'Name'; Kind = 'Session' }
    @{ CommandName = 'Get-WslContainer'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Start-WslContainer'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Stop-WslContainer'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Remove-WslContainer'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Export-WslcImage'; ParameterName = 'Image'; Kind = 'Image' }
    @{ CommandName = 'New-WslContainer'; ParameterName = 'Image'; Kind = 'Image' }
    @{ CommandName = 'Remove-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'New-WslcImageTag'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Push-WslcImage'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Remove-WslcImage'; ParameterName = 'Image'; Kind = 'Image' }
    @{ CommandName = 'New-WslcImageTag'; ParameterName = 'Image'; Kind = 'Image' }
    @{ CommandName = 'Push-WslcImage'; ParameterName = 'Image'; Kind = 'Image' }
    @{ CommandName = 'New-WslcSession'; ParameterName = 'DefaultRepositoryUri'; Kind = 'RepositoryUri' }
    @{ CommandName = 'Set-WslcDefaultRepositoryUri'; ParameterName = 'DefaultRepositoryUri'; Kind = 'RepositoryUri' }
    @{ CommandName = 'Get-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'New-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Remove-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Connect-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Disconnect-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Clear-WslcNetwork'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslcVolume'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'New-WslcVolume'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Remove-WslcVolume'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Clear-WslcVolume'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslcNetwork'; ParameterName = 'Name'; Kind = 'Network' }
    @{ CommandName = 'Remove-WslcNetwork'; ParameterName = 'Name'; Kind = 'Network' }
    @{ CommandName = 'Connect-WslcNetwork'; ParameterName = 'Name'; Kind = 'Network' }
    @{ CommandName = 'Disconnect-WslcNetwork'; ParameterName = 'Name'; Kind = 'Network' }
    @{ CommandName = 'New-WslContainer'; ParameterName = 'Network'; Kind = 'Network' }
    @{ CommandName = 'Get-WslcVolume'; ParameterName = 'Name'; Kind = 'Volume' }
    @{ CommandName = 'Remove-WslcVolume'; ParameterName = 'Name'; Kind = 'Volume' }
    @{ CommandName = 'New-WslContainer'; ParameterName = 'NamedVolume'; Kind = 'Volume' }
    @{ CommandName = 'Connect-WslcNetwork'; ParameterName = 'Container'; Kind = 'Container' }
    @{ CommandName = 'Disconnect-WslcNetwork'; ParameterName = 'Container'; Kind = 'Container' }
    @{ CommandName = 'Invoke-WslContainerCommand'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslContainerLog'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslContainerStats'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Copy-WslContainerFile'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Enter-WslContainer'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Get-WslContainerEvent'; ParameterName = 'Session'; Kind = 'Session' }
    @{ CommandName = 'Invoke-WslContainerCommand'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Get-WslContainerLog'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Get-WslContainerStats'; ParameterName = 'Name'; Kind = 'Container' }
    @{ CommandName = 'Enter-WslContainer'; ParameterName = 'Name'; Kind = 'Container' }
)
