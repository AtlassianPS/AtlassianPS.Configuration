function Get-ConfigurationPath {
    <#
    .SYNOPSIS
        Get the path of the settings file.

    .DESCRIPTION
        The file is in the home folder of the user, on every platform.
        ATLASSIANPS_CONFIGURATION_ROOT replaces the folder in tests and builds.

    .EXAMPLE
        Get-ConfigurationPath

        Returns the path of the file, whether it exists or not.
    #>
    [CmdletBinding()]
    [OutputType([String])]
    param()

    if ($env:ATLASSIANPS_CONFIGURATION_ROOT) {
        $root = $env:ATLASSIANPS_CONFIGURATION_ROOT
        if (-not (Split-Path $root -IsAbsolute)) { throw 'Configuration root must be an absolute disposable path.' }
    }
    # $HOME can be a network drive in Windows PowerShell.
    else { $root = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.atlassianps' }

    Join-Path $root 'config.psd1'
}
