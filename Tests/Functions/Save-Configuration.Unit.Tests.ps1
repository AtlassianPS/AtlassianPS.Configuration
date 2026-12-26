#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "Save-Configuration" -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:moduleToTest = Initialize-TestEnvironment
        Import-Module $script:moduleToTest
    }

    InModuleScope "AtlassianPS.Configuration" {
        BeforeEach {
            #region Mocking
            Mock Write-DebugMessage -ModuleName "AtlassianPS.Configuration" {}
            Mock Write-Verbose -ModuleName "AtlassianPS.Configuration" {}

            $script:originalSettingsFile = $script:SettingsFile
            $script:SettingsFile = Join-Path $TestDrive 'new/Configuration.psd1'

            Mock Get-Configuration -ModuleName "AtlassianPS.Configuration" {
                @{
                    Foo        = "lorem ipsum"
                    Bar        = 42
                    ServerList = @(
                        [AtlassianPS.ServerData]@{
                            Id   = 1
                            Name = "Google"
                            Uri  = "https://google.com"
                            Type = "Jira"
                        }
                        [AtlassianPS.ServerData]@{
                            Id   = 2
                            Name = "Google with Session"
                            Uri  = "https://google.com"
                            Type = "Jira"
                        }
                    )
                }
            }
            #endregion Mocking
        }

        AfterEach {
            $script:SettingsFile = $script:originalSettingsFile
        }

        Context "Sanity checking" { }

        Context "Behavior checking" {
            It "does not fail on invocation" {
                { Save-Configuration } | Should -Not -Throw
            }

            It "exports all keys in the configuration" {
                Save-Configuration
                $after = Import-ConfigurationFile -Path $script:SettingsFile

                $after["Foo"] | Should -Not -BeNullOrEmpty
                $after["Foo"] | Should -BeOfType [String]
                $after["Bar"] | Should -Not -BeNullOrEmpty
                $after["Bar"] | Should -BeOfType [Int]
                $after["ServerList"] | Should -Not -BeNullOrEmpty
                ($after["ServerList"] | Select-Object -First 1) | Should -BeOfType [AtlassianPS.ServerData]
                $after["ServerList"] | Should -HaveCount 2
            }

            It "exports a staged ServerList in place of the live one" {
                $staged = [AtlassianPS.ServerData]@{
                    Id   = 3
                    Name = "Staged"
                    Uri  = "https://user:secret@atlassianps.org/?q=1"
                    Type = "Jira"
                }

                Save-Configuration -ServerList $staged
                $after = Import-ConfigurationFile -Path $script:SettingsFile

                $after["Foo"] | Should -Be "lorem ipsum"
                $after["ServerList"] | Should -HaveCount 1
                $after["ServerList"][0].Name | Should -Be "Staged"
                $after["ServerList"][0].Uri | Should -Be "https://atlassianps.org/"
            }

            It "exports an empty staged ServerList" {
                Save-Configuration -ServerList ([System.Collections.Generic.List[AtlassianPS.ServerData]]::new())
                $after = Import-ConfigurationFile -Path $script:SettingsFile

                $after["ServerList"] | Should -BeNullOrEmpty
            }
        }
    }
}
