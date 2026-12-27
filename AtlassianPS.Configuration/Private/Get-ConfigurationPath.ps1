function Get-ConfigurationPath {
    <#
    .SYNOPSIS
        Get the folder of the files that this module saves.

    .DESCRIPTION
        The folder is in the home folder of the user, on every platform.
        ATLASSIANPS_CONFIGURATION_ROOT replaces it in tests and builds.

    .EXAMPLE
        Get-ConfigurationPath

        Returns the path of the folder, whether it exists or not.
    #>
    [CmdletBinding()]
    [OutputType([String])]
    param()

    if ($env:ATLASSIANPS_CONFIGURATION_ROOT) {
        if (-not (Split-Path $env:ATLASSIANPS_CONFIGURATION_ROOT -IsAbsolute)) { throw 'Configuration root must be an absolute disposable path.' }
        return $env:ATLASSIANPS_CONFIGURATION_ROOT
    }
    # $HOME can be a network drive in Windows PowerShell.
    Join-Path ([Environment]::GetFolderPath('UserProfile')) '.atlassianps'
}
