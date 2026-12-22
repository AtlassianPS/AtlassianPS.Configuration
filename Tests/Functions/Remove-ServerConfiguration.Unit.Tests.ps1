#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "Remove-ServerConfiguration" -Tag Unit {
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
            Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" {}

            Mock Get-ServerConfiguration {
                $script:Configuration["ServerList"]
            }
            #endregion Mocking
        }

        Context "Sanity checking" {
            BeforeAll {
                $script:command = Get-Command -Name Remove-ServerConfiguration
            }

            It "has a mandatory parameter 'Name' of type [String[]] with ArgumentCompleter" {
                $command | Should -HaveParameter "Name" -Mandatory -Type [String[]] -HasArgumentCompleter
            }

            It "has an alias '<alias>' for parameter '<parameter>'" -TestCases @(
                @{ParameterName = "Name"; AliasName = "ServerName" }
                @{ParameterName = "Name"; AliasName = "Alias" }
            ) {
                param($ParameterName, $AliasName)
                $command.Parameters[$ParameterName].Aliases | Should -Contain $AliasName
            }
        }

        Context "Behavior checking" {
            #region Arrange
            BeforeEach {
                $script:Configuration = @{
                    Foo        = "lorem ipsum"
                    Bar        = 42
                    Baz        = (Get-Date)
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
            #endregion Arrange

            It "removes one entry of the servers" {
                Get-ServerConfiguration | Should -HaveCount 2

                Remove-ServerConfiguration -Name "Google"

                Get-ServerConfiguration | Should -HaveCount 1
            }

            It "does not remove or save a server when WhatIf is used" {
                Remove-ServerConfiguration -Name "Google" -WhatIf

                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Contain "Google"
                Should -Invoke "Save-Configuration" -ModuleName "AtlassianPS.Configuration" -Exactly -Times 0 -Scope It
            }

            It "removes multiple entries of the servers" {
                Get-ServerConfiguration | Should -HaveCount 2

                Remove-ServerConfiguration -Name "Google", "Google with Session"

                Get-ServerConfiguration | Should -BeNullOrEmpty
                $script:Configuration["ServerList"].GetType() | Should -Be ([System.Collections.Generic.List[AtlassianPS.ServerData]])
            }

            It "accepts an object over the pipeline" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Contain "Google"
                (Get-ServerConfiguration).Name | Should -Contain "Google with Session"

                Get-ServerConfiguration | Remove-ServerConfiguration

                Get-ServerConfiguration | Should -BeNullOrEmpty
            }

            It "accepts strings over the pipeline" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Contain "Google"
                (Get-ServerConfiguration).Name | Should -Contain "Google with Session"

                "Google", "Google with Session" | Remove-ServerConfiguration

                Get-ServerConfiguration | Should -BeNullOrEmpty
                $script:Configuration["ServerList"].GetType() | Should -Be ([System.Collections.Generic.List[AtlassianPS.ServerData]])
            }

            It "writes an error when the server could not be removed" {
                { Remove-ServerConfiguration -Name "Foo" -ErrorAction SilentlyContinue } | Should -Not -Throw
                { Remove-ServerConfiguration -Name "Foo" -ErrorAction Stop } | Should -Throw "No server 'foo' could be found."
            }

            It "keeps the live list when the save fails and removes the server on retry" {
                $liveList = $script:Configuration["ServerList"]
                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" { throw "Export failed" }

                { Remove-ServerConfiguration -Name "Google" } | Should -Throw "Export failed"

                [Object]::ReferenceEquals($script:Configuration["ServerList"], $liveList) | Should -BeTrue
                (Get-ServerConfiguration).Name | Should -Contain "Google"

                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" {}

                Remove-ServerConfiguration -Name "Google"

                (Get-ServerConfiguration).Name | Should -Not -Contain "Google"
                Get-ServerConfiguration | Should -HaveCount 1
            }
        }
    }
}
