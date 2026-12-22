#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "Set-ServerConfiguration" -Tag Unit {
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

            Mock Get-ServerConfiguration -ModuleName "AtlassianPS.Configuration" {
                $script:Configuration["ServerList"]
            }
            #endregion Mocking
        }

        Context "Sanity checking" {
            BeforeAll {
                $script:command = Get-Command -Name Set-ServerConfiguration
            }

            It "has a mandatory parameter 'Id' of type [UInt32]" {
                $command | Should -HaveParameter "Id" -Mandatory -Type [UInt32]
            }

            It "has a parameter 'Name' of type [String]" {
                $command | Should -HaveParameter "Name" -Type [String]
            }

            It "has a parameter 'Uri' of type [Uri]" {
                $command | Should -HaveParameter "Uri" -Type [Uri]
            }

            It "has a parameter 'Type' of type [AtlassianPS.ServerType]" {
                $command | Should -HaveParameter "Type" -Type [AtlassianPS.ServerType]
            }

            It "has a parameter 'Headers' of type [Hashtable]" {
                $command | Should -HaveParameter "Headers" -Type [Hashtable]
            }

            It "has an alias '<alias>' for parameter '<parameter>'" -TestCases @(
                @{ParameterName = "Uri"; AliasName = "Address" }
                @{ParameterName = "Uri"; AliasName = "Url" }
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

            It "uses -Id to identify the entry to change" {
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Set-ServerConfiguration -Id 1 -Name "New Server"

                (Get-ServerConfiguration).Name | Should -Contain "New Server"
                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "New Server"
            }

            It "does not update or save a server when WhatIf is used" {
                Set-ServerConfiguration -Id 1 -Name "New Server" -WhatIf

                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"
                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "Google"
                Should -Invoke "Save-Configuration" -ModuleName "AtlassianPS.Configuration" -Exactly -Times 0 -Scope It
            }

            It "ignores Confirm when updating a server" {
                Set-ServerConfiguration -Id 1 -Name "New Server" -Confirm:$false

                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "New Server"
                Should -Invoke "Save-Configuration" -ModuleName "AtlassianPS.Configuration" -Exactly -Times 1 -Scope It
            }

            It "accepts the Id over the pipeline" {
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                1 | Set-ServerConfiguration -Name "New Server"

                (Get-ServerConfiguration).Name | Should -Contain "New Server"
                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "New Server"
            }

            It "accepts the Id over the pipeline as a property" {
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Get-ServerConfiguration |
                    Where-Object Id -eq 1 |
                    Set-ServerConfiguration -Name "New Server"

                (Get-ServerConfiguration).Name | Should -Contain "New Server"
                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "New Server"
            }

            It "does not change the number of entries" {
                Get-ServerConfiguration | Should -HaveCount 2

                Set-ServerConfiguration -Id 1 -Name "New Server"
                1 | Set-ServerConfiguration -Name "New Server"
                Get-ServerConfiguration |
                    Where-Object Id -eq 1 |
                    Set-ServerConfiguration -Name "New Server"

                Get-ServerConfiguration | Should -HaveCount 2
            }

            It "writes an error if the index does not exist" {
                { Set-ServerConfiguration -Id 1 -Name "New Server" -ErrorAction Stop } | Should -Not -Throw
                { Set-ServerConfiguration -Id 2 -Name "Other New Server" -ErrorAction Stop } | Should -Not -Throw
                { Set-ServerConfiguration -Id 3 -Name "New Server" -ErrorAction Stop } | Should -Throw "No entry could be found at index 3"
                { Set-ServerConfiguration -Id 3 -Name "New Server" -ErrorAction SilentlyContinue } | Should -Not -Throw
            }

            It "rejects duplicate names" {
                { Set-ServerConfiguration -Id 1 -Name "Google with Session" -ErrorAction Stop } | Should -Throw

                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "Google"
            }

            It "keeps the live entry when the save fails and updates it on retry" {
                $entry = Get-ServerConfiguration | Where-Object Id -eq 1
                $entry.Headers = @{ 'X-Route' = 'blue' }
                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" { throw "Export failed" }

                { Set-ServerConfiguration -Id 1 -Name "New Server" -Uri "https://atlassian.net" } | Should -Throw "Export failed"

                $entry.Name | Should -Be "Google"
                $entry.Uri | Should -Be "https://google.com/"
                $entry.Headers['X-Route'] | Should -Be 'blue'

                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" {}

                Set-ServerConfiguration -Id 1 -Name "New Server" -Uri "https://atlassian.net"

                $entry.Name | Should -Be "New Server"
                $entry.Uri | Should -Be "https://atlassian.net/"
                $entry.Headers.Count | Should -Be 0
            }

            It "saves the staged changes" {
                Set-ServerConfiguration -Id 1 -Name "New Server"

                Should -Invoke "Save-Configuration" -ModuleName "AtlassianPS.Configuration" -Exactly -Times 1 -Scope It -ParameterFilter {
                    ($ServerList | Where-Object Id -eq 1).Name -eq "New Server"
                }
            }
        }

        Context "Parameter checking" {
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

            It "can change the Name" {
                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "Google"

                Set-ServerConfiguration -Id 1 -Name "https://atlassianps.org"

                (Get-ServerConfiguration | Where-Object Id -eq 1).Name | Should -Be "https://atlassianps.org"
            }

            It "can change the Uri" {
                (Get-ServerConfiguration | Where-Object Id -eq 1).Uri | Should -Be "https://google.com/"

                Set-ServerConfiguration -Id 1 -Uri "https://atlassian.net"

                (Get-ServerConfiguration | Where-Object Id -eq 1).Uri | Should -Be "https://atlassian.net/"
            }

            It "can change the Type" {
                (Get-ServerConfiguration | Where-Object Id -eq 1).Type | Should -Be "Jira"

                Set-ServerConfiguration -Id 1 -Type Bitbucket

                (Get-ServerConfiguration | Where-Object Id -eq 1).Type | Should -Be "Bitbucket"
            }

            It "only allowed AtlassianPS server types" {
                Get-ServerConfiguration | Should -HaveCount 2

                { Set-ServerConfiguration -Id 1 -Name "Bitbucket" -Uri "https://atlassianps.org" -Type Bitbucket } | Should -Not -Throw
                { Set-ServerConfiguration -Id 1 -Name "Confluence" -Uri "https://atlassianps.org" -Type Confluence } | Should -Not -Throw
                { Set-ServerConfiguration -Id 1 -Name "Jira" -Uri "https://atlassianps.org" -Type Jira } | Should -Not -Throw
                # Hipchat is not yet supported
                { Set-ServerConfiguration -Id 1 -Name "Hipchat" -Uri "https://atlassianps.org" -Type Hipchat } | Should -Throw

                { Set-ServerConfiguration -Id 1 -Name "None" -Uri "https://atlassianps.org" -Type "" } | Should -Throw
                { Set-ServerConfiguration -Id 1 -Name "Github" -Uri "https://atlassianps.org" -Type Github } | Should -Throw
                { Set-ServerConfiguration -Id 1 -Uri "relative/path" } | Should -Throw
                { Set-ServerConfiguration -Id 1 -Uri "ftp://atlassianps.org" } | Should -Throw
                { Set-ServerConfiguration -Id 0 -Name "Invalid" } | Should -Throw

                Get-ServerConfiguration | Should -HaveCount 2
            }

            It "rejects '<Uri>' without repeating it" -TestCases @(
                @{ Uri = 'https://user:sentinel@example.com' }
                @{ Uri = 'https://example.com?token=sentinel' }
                @{ Uri = 'https://example.com#sentinel' }
                # PowerShell cannot convert these to [Uri] and would quote them in its own error.
                @{ Uri = 'https://user:sentinel@' }
                @{ Uri = 'https://user:sentinel@bad host' }
            ) {
                param($Uri)

                $failure = { Set-ServerConfiguration -Id 1 -Uri $Uri } | Should -Throw -PassThru

                $failure.Exception.Message | Should -Not -Match 'sentinel'
            }

            It "keeps headers unless -Headers replaces or clears them" {
                Set-ServerConfiguration -Id 1 -Headers @{ 'X-Route' = 'blue' }
                Set-ServerConfiguration -Id 1 -Name "Renamed"

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers['x-route'] | Should -Be 'blue'

                Set-ServerConfiguration -Id 1 -Headers @{ 'X-Region' = 'eu' }

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers.Keys | Should -Be 'X-Region'

                Set-ServerConfiguration -Id 1 -Headers @{}

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers.Count | Should -Be 0
            }

            It "clears headers when the server changes, unless they are supplied again" {
                Set-ServerConfiguration -Id 1 -Headers @{ 'X-Route' = 'blue' }
                Set-ServerConfiguration -Id 1 -Uri "https://google.com/other-path"

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers['X-Route'] | Should -Be 'blue'

                Set-ServerConfiguration -Id 1 -Uri "https://google.com:8443"

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers.Count | Should -Be 0

                Set-ServerConfiguration -Id 1 -Uri "https://atlassian.net" -Headers @{ 'X-Route' = 'green' }

                (Get-ServerConfiguration | Where-Object Id -eq 1).Headers['X-Route'] | Should -Be 'green'
            }

            It "rejects credential headers without changing the entry or repeating the value" {
                Set-ServerConfiguration -Id 1 -Headers @{ 'X-Route' = 'blue' }

                $failure = { Set-ServerConfiguration -Id 1 -Uri "https://atlassian.net" -Headers @{ 'proxy-AUTHORIZATION' = 'sentinel' } } |
                    Should -Throw -PassThru

                $failure.Exception.Message | Should -Not -Match 'sentinel'
                $entry = Get-ServerConfiguration | Where-Object Id -eq 1
                $entry.Uri | Should -Be "https://google.com/"
                $entry.Headers['X-Route'] | Should -Be 'blue'
            }
        }
    }
}
