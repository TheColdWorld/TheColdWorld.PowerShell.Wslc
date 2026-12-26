function Connect-WslcRegistry {
    <#
    .EXTERNALHELP TheColdWorld.PowerShell.Wslc-help.xml
    .SYNOPSIS
        Logs in to a container registry.

    .DESCRIPTION
        Logs in to a container registry by invoking crane auth login. Credentials are stored
        in Docker's config file (%USERPROFILE%\.docker\config.json), the same file used by
        docker login, so image pulls and pushes performed through crane use them
        automatically. Supply a PSCredential with -Credential, or specify -UserName and
        -Password.

        Proxy settings follow explicit parameters, then PowerShell environment proxy
        variables, then the Windows system proxy, then no proxy. The resolved proxy is used
        both to download the crane helper when it is not cached and to run crane auth login.

        The password is passed to crane over standard input and is never placed on the
        command line, written to logs, or included in error messages.

    .PARAMETER Registry
        The registry host name, such as index.docker.io or registry.example.com. docker.io,
        index.docker.io, and registry-1.docker.io are normalized to index.docker.io. When
        omitted, index.docker.io is used.

    .PARAMETER Credential
        A PSCredential whose user name and password are used to log in.

    .PARAMETER UserName
        The user name used to log in. Requires -Password.

    .PARAMETER Password
        The password used to log in, as a SecureString. Requires -UserName.

    .PARAMETER Proxy
        The HTTP or HTTPS proxy address used to download the crane helper and log in to the
        registry. Overrides environment and system proxy settings.

    .PARAMETER NoProxy
        Forces the crane download and login to bypass proxy settings, including system proxy
        settings.

    .PARAMETER PassThru
        Returns a summary object with the Registry and UserName properties after a
        successful login.

    .EXAMPLE
        Connect-WslcRegistry -Credential (Get-Credential)

    .EXAMPLE
        Connect-WslcRegistry -Registry registry.example.com -UserName alice -Password (Read-Host -AsSecureString 'Password')

    .EXAMPLE
        Connect-WslcRegistry -Registry ghcr.io -Credential $credential -WhatIf

    .EXAMPLE
        Connect-WslcRegistry -Registry registry.example.com -Credential (Get-Credential) -Proxy http://proxy:8080

    .NOTES
        Requires Windows, a 64-bit PowerShell process, PowerShell 7.5 or later, and the
        crane helper defined in dependencies.psd1, which is downloaded to the module cache
        when it is not present. Network access to the registry is required. Credentials are
        written to Docker's config file (%USERPROFILE%\.docker\config.json) by crane auth
        login, which is the same file used by docker login. Proxy settings are resolved for
        the https://<registry>/v2/ target and passed to both the crane helper download and
        crane auth login as environment variables.
    #>
    [CmdletBinding(DefaultParameterSetName = 'Credential', SupportsShouldProcess)]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Position = 0)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Registry = 'index.docker.io',
        [Parameter(Mandatory, ParameterSetName = 'Credential')]
        [ValidateNotNull()]
        [System.Management.Automation.PSCredential]$Credential,
        [Parameter(Mandatory, ParameterSetName = 'UserName')]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$UserName,
        [Parameter(Mandatory, ParameterSetName = 'UserName')]
        [ValidateNotNull()]
        [System.Security.SecureString]$Password,
        [Parameter()]
        [string]$Proxy,
        [Parameter()]
        [switch]$NoProxy,
        [Parameter()]
        [switch]$PassThru
    )

    Assert-WslcPlatform

    if ($PSCmdlet.ParameterSetName -eq 'Credential') {
        $resolvedUserName = $Credential.UserName
        $resolvedPassword = $Credential.Password
    }
    else {
        $resolvedUserName = $UserName
        $resolvedPassword = $Password
    }
    if ([string]::IsNullOrWhiteSpace($resolvedUserName) -or $null -eq $resolvedPassword) {
        throw [System.ArgumentException]::new($script:LocalizedData.RegistryCredentialRequired, 'Credential')
    }

    $registryHost = ConvertTo-WslcRegistryHost -Registry $Registry
    if (-not $PSCmdlet.ShouldProcess($registryHost, 'Log in to registry')) {
        return
    }

    $result = Invoke-WslcCraneLogin -Registry $registryHost -UserName $resolvedUserName -Password $resolvedPassword -Proxy $Proxy -NoProxy:$NoProxy
    if ($PassThru) {
        $result
    }
}
