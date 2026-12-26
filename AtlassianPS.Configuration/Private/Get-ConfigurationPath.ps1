function Get-ConfigurationPath {
    <#
    .SYNOPSIS
        Get the path of the settings file of a scope.

    .DESCRIPTION
        The module saves to the Enterprise scope and reads all three.
        The locations are the ones of the PoshCode Configuration module, which wrote these files before version 0.3.0.

    .EXAMPLE
        Get-ConfigurationPath -Scope Enterprise

        Returns the path of the file the module saves to, whether it exists or not.
    #>
    [CmdletBinding()]
    [OutputType([String])]
    param(
        [Parameter( Mandatory )]
        [ValidateSet('Machine', 'Enterprise', 'User')]
        [String]
        $Scope
    )

    if ($env:ATLASSIANPS_CONFIGURATION_ROOT) {
        $root = $env:ATLASSIANPS_CONFIGURATION_ROOT
        if (-not [IO.Path]::IsPathRooted($root)) { throw 'Configuration root must be an absolute disposable path.' }
    }
    elseif ($IsLinux -or $IsMacOS) {
        $configDirs = @("$env:XDG_CONFIG_DIRS" -split [IO.Path]::PathSeparator)
        $root = switch ($Scope) {
            'Machine' { @($configDirs | Where-Object { $_ -and (Test-Path -LiteralPath $_) })[1] }
            'Enterprise' { $configDirs[0] }
            'User' { $env:XDG_CONFIG_HOME }
        }
        if (-not $root) {
            $root = @{ Machine = '/etc/xdg'; Enterprise = "$HOME/.local/share"; User = "$HOME/.config" }[$Scope]
        }
    }
    else {
        $folder = @{ Machine = 'CommonApplicationData'; Enterprise = 'ApplicationData'; User = 'LocalApplicationData' }[$Scope]
        $root = @{ Enterprise = $env:AppData; User = $env:LocalAppData }[$Scope]
        if (-not $root) { $root = [Environment]::GetFolderPath($folder) }
    }

    [IO.Path]::Combine($root, 'powershell', 'AtlassianPS', 'AtlassianPS.Configuration', 'Configuration.psd1')
}
