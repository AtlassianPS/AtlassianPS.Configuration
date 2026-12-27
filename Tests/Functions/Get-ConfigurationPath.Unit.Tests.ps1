#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConfigurationPath' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $script:savedRoot = $env:ATLASSIANPS_CONFIGURATION_ROOT
            $env:ATLASSIANPS_CONFIGURATION_ROOT = $null
        }
        AfterEach {
            $env:ATLASSIANPS_CONFIGURATION_ROOT = $script:savedRoot
        }

        It 'uses the home folder of the user' {
            Get-ConfigurationPath | Should -Be (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.atlassianps/config.psd1')
        }

        It 'uses the configuration root instead' {
            $env:ATLASSIANPS_CONFIGURATION_ROOT = "$TestDrive"

            Get-ConfigurationPath | Should -Be (Join-Path "$TestDrive" 'config.psd1')
        }

        It 'rejects a relative configuration root' {
            $env:ATLASSIANPS_CONFIGURATION_ROOT = 'relative'

            { Get-ConfigurationPath } | Should -Throw '*absolute*'
        }
    }
}
