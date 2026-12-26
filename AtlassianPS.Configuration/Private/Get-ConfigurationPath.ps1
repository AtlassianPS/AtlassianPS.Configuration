function Get-ConfigurationPath {
    <#
    .SYNOPSIS
        Get the path of the settings file.

    .DESCRIPTION
        The location is the one of the PoshCode Configuration module, which wrote this file before version 0.3.0.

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
    elseif ($IsLinux -or $IsMacOS) {
        $root = ("$env:XDG_CONFIG_DIRS" -split ':')[0]
        if (-not $root) { $root = "$HOME/.local/share" }
    }
    else {
        $root = $env:AppData
        if (-not $root) { $root = [Environment]::GetFolderPath('ApplicationData') }
    }

    Join-Path $root 'powershell/AtlassianPS/AtlassianPS.Configuration/Configuration.psd1'
}
