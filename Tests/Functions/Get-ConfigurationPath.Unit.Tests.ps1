#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConfigurationPath' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $variables = 'ATLASSIANPS_CONFIGURATION_ROOT', 'XDG_CONFIG_DIRS', 'XDG_CONFIG_HOME'
            $script:saved = @{}
            foreach ($name in $variables) {
                $script:saved[$name] = [Environment]::GetEnvironmentVariable($name)
                [Environment]::SetEnvironmentVariable($name, $null)
            }
            $script:file = [IO.Path]::Combine('powershell', 'AtlassianPS', 'AtlassianPS.Configuration', 'Configuration.psd1')
        }
        AfterEach {
            foreach ($name in $script:saved.Keys) { [Environment]::SetEnvironmentVariable($name, $script:saved[$name]) }
        }

        # These locations hold the files of existing users.
        It 'uses the location of <Scope> settings on Windows' -Skip:($IsLinux -or $IsMacOS) -ForEach @(
            @{ Scope = 'Enterprise'; Folder = 'ApplicationData' }
            @{ Scope = 'User'; Folder = 'LocalApplicationData' }
            @{ Scope = 'Machine'; Folder = 'CommonApplicationData' }
        ) {
            Get-ConfigurationPath -Scope $Scope | Should -Be (Join-Path ([Environment]::GetFolderPath($Folder)) $script:file)
        }

        It 'uses the location of <Scope> settings on Linux and macOS' -Skip:(-not ($IsLinux -or $IsMacOS)) -ForEach @(
            @{ Scope = 'Enterprise'; Folder = "$HOME/.local/share" }
            @{ Scope = 'User'; Folder = "$HOME/.config" }
            @{ Scope = 'Machine'; Folder = '/etc/xdg' }
        ) {
            Get-ConfigurationPath -Scope $Scope | Should -Be (Join-Path $Folder $script:file)
        }

        It 'follows the XDG variables on Linux and macOS' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            $env:XDG_CONFIG_DIRS = "/missing:/usr:$TestDrive"
            $env:XDG_CONFIG_HOME = '/home-config'

            Get-ConfigurationPath -Scope Enterprise | Should -Be "/missing/$script:file"
            Get-ConfigurationPath -Scope Machine | Should -Be (Join-Path "$TestDrive" $script:file)
            Get-ConfigurationPath -Scope User | Should -Be "/home-config/$script:file"
        }

        It 'rejects a relative configuration root' {
            $env:ATLASSIANPS_CONFIGURATION_ROOT = 'relative'

            { Get-ConfigurationPath -Scope User } | Should -Throw '*absolute*'
        }
    }
}
