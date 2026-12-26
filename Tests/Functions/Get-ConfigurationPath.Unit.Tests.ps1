#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConfigurationPath' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $variables = 'ATLASSIANPS_CONFIGURATION_ROOT', 'XDG_CONFIG_DIRS'
            $script:saved = @{}
            foreach ($name in $variables) {
                $script:saved[$name] = [Environment]::GetEnvironmentVariable($name)
                [Environment]::SetEnvironmentVariable($name, $null)
            }
            $script:file = 'powershell/AtlassianPS/AtlassianPS.Configuration/Configuration.psd1'
        }
        AfterEach {
            foreach ($name in $script:saved.Keys) { [Environment]::SetEnvironmentVariable($name, $script:saved[$name]) }
        }

        # These locations hold the file of existing users.
        It 'uses the application data folder on Windows' -Skip:($IsLinux -or $IsMacOS) {
            Get-ConfigurationPath | Should -Be (Join-Path ([Environment]::GetFolderPath('ApplicationData')) $script:file)
        }

        It 'uses the local share folder on Linux and macOS' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            Get-ConfigurationPath | Should -Be "$HOME/.local/share/$script:file"
        }

        It 'uses the first folder of XDG_CONFIG_DIRS on Linux and macOS' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            $env:XDG_CONFIG_DIRS = '/missing:/usr'

            Get-ConfigurationPath | Should -Be "/missing/$script:file"
        }

        It 'rejects a relative configuration root' {
            $env:ATLASSIANPS_CONFIGURATION_ROOT = 'relative'

            { Get-ConfigurationPath } | Should -Throw '*absolute*'
        }
    }
}
