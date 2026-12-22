#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "Add-ServerConfiguration" -Tag Unit {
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
                $script:command = Get-Command -Name Add-ServerConfiguration
            }

            It "has a mandatory parameter 'Uri' of type [Uri]" {
                $command | Should -HaveParameter "Uri" -Mandatory -Type [Uri]
            }

            It "has a parameter 'Name' of type [String]" {
                $command | Should -HaveParameter "Name" -Type [String]
            }

            It "has a mandatory parameter 'Type' of type [AtlassianPS.ServerType]" {
                $command | Should -HaveParameter "Type" -Mandatory -Type [AtlassianPS.ServerType]
            }

            It "has a parameter 'Headers' of type [Hashtable]" {
                $command | Should -HaveParameter "Headers" -Type [Hashtable]
            }

            It "has an alias '<AliasName>' for parameter '<ParameterName>'" -TestCases @(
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

            It "adds a new server to the collection" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Add-ServerConfiguration -Name "New Server" -Uri "https://atlassianps.org" -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "New Server"
            }

            It "does not add or save a server when WhatIf is used" {
                Add-ServerConfiguration -Name "New Server" -Uri "https://atlassianps.org" -Type Jira -WhatIf

                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"
                Should -Invoke "Save-Configuration" -ModuleName "AtlassianPS.Configuration" -Exactly -Times 0 -Scope It
            }

            It "uses the [Uri]::Authority as default for server's name" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "atlassianps.org"

                Add-ServerConfiguration -Uri "https://atlassianps.org" -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "atlassianps.org"
            }

            It "adds a new server entry from an existing over the pipeline" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Get-ServerConfiguration |
                    Where-Object Id -eq 1 |
                    Add-ServerConfiguration -Name "New Server"

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "New Server"
                (Get-ServerConfiguration)[0].Uri | Should -Be (Get-ServerConfiguration)[-1].Uri
                (Get-ServerConfiguration)[0].Type | Should -Be (Get-ServerConfiguration)[-1].Type
            }

            It "accepts the Uri over the pipeline" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                "https://atlassianps.org" | Add-ServerConfiguration -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "atlassianps.org"
                (Get-ServerConfiguration)[-1].Uri | Should -Be "https://atlassianps.org/"
                (Get-ServerConfiguration)[-1].Type | Should -Be "JIRA"
            }

            It "adds new server with the next highest index available" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Id | Should -Be @(1, 2)

                1..8 | ForEach-Object {
                    Add-ServerConfiguration -Name "New Server $_" -Uri "https://atlassianps.org" -Type Jira
                }

                Get-ServerConfiguration | Should -HaveCount 10
                (Get-ServerConfiguration).Id | Should -Be @(1, 2, 3, 4, 5, 6, 7, 8, 9, 10)
            }

            It "adds piped servers with unique names and IDs" {
                @(
                    [PSCustomObject]@{ Name = "New Server 1"; Uri = "https://one.atlassianps.org"; Type = "Jira" }
                    [PSCustomObject]@{ Name = "New Server 2"; Uri = "https://two.atlassianps.org"; Type = "Jira" }
                ) | Add-ServerConfiguration

                Get-ServerConfiguration | Should -HaveCount 4
                (Get-ServerConfiguration).Id | Should -Be @(1, 2, 3, 4)
                (Get-ServerConfiguration).Name | Should -Contain "New Server 1"
                (Get-ServerConfiguration).Name | Should -Contain "New Server 2"
            }

            It "rejects duplicate names within one pipeline invocation" {
                @(
                    [PSCustomObject]@{ Name = "New Server"; Uri = "https://one.atlassianps.org"; Type = "Jira" }
                    [PSCustomObject]@{ Name = "New Server"; Uri = "https://two.atlassianps.org"; Type = "Jira" }
                ) | Add-ServerConfiguration -ErrorAction SilentlyContinue

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration | Where-Object Name -eq "New Server") | Should -HaveCount 1
            }

            It "writes an error if the Name already exists in the collection" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Contain "Google"
                (Get-ServerConfiguration).Uri | Should -Not -Contain "https://atlassianps.org/"

                {
                    Add-ServerConfiguration -Name "Google" -Uri "https://atlassianps.org/" -Type Jira -ErrorAction Stop
                } | Should -Throw
                try {
                    Add-ServerConfiguration -Name "Google" -Uri "https://atlassianps.org/" -Type Jira -ErrorAction Stop
                }
                catch {
                    $_.Exception.Message | Should -Be "An entry with name [Google] already exists"
                }
                { Add-ServerConfiguration -Name "Google" -Uri "https://atlassianps.org/" -Type Jira -ErrorAction SilentlyContinue } | Should -Not -Throw

                Get-ServerConfiguration | Should -HaveCount 2
            }

            It "keeps the live list when the save fails and adds the server on retry" {
                $liveList = $script:Configuration["ServerList"]
                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" { throw "Export failed" }

                { Add-ServerConfiguration -Name "New Server" -Uri "https://atlassianps.org" -Type Jira } | Should -Throw "Export failed"

                [Object]::ReferenceEquals($script:Configuration["ServerList"], $liveList) | Should -BeTrue
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Mock Save-Configuration -ModuleName "AtlassianPS.Configuration" {}

                Add-ServerConfiguration -Name "New Server" -Uri "https://atlassianps.org" -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration | Where-Object Name -eq "New Server").Id | Should -Be 3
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

            It "adds a server with the minimum set of parameters" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "atlassianps.org"

                Add-ServerConfiguration -Uri "https://atlassianps.org" -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "atlassianps.org"
            }

            It "only allowed AtlassianPS server types" {
                Get-ServerConfiguration | Should -HaveCount 2

                { Add-ServerConfiguration -Name "Bitbucket" -Uri "https://atlassianps.org" -Type Bitbucket } | Should -Not -Throw
                { Add-ServerConfiguration -Name "Confluence" -Uri "https://atlassianps.org" -Type Confluence } | Should -Not -Throw
                { Add-ServerConfiguration -Name "Jira" -Uri "https://atlassianps.org" -Type Jira } | Should -Not -Throw
                # Hipchat is not yet supported
                { Add-ServerConfiguration -Name "Hipchat" -Uri "https://atlassianps.org" -Type Hipchat } | Should -Throw

                { Add-ServerConfiguration -Name "None" -Uri "https://atlassianps.org" -Type "" } | Should -Throw
                { Add-ServerConfiguration -Name "Github" -Uri "https://atlassianps.org" -Type Github } | Should -Throw

                { Add-ServerConfiguration -Name "Relative" -Uri "relative/path" -Type Jira } | Should -Throw
                { Add-ServerConfiguration -Name "Ftp" -Uri "ftp://atlassianps.org" -Type Jira } | Should -Throw

                Get-ServerConfiguration | Should -HaveCount 5
            }

            It "adds a server with the minimum set of parameters + Name" {
                Get-ServerConfiguration | Should -HaveCount 2
                (Get-ServerConfiguration).Name | Should -Not -Contain "New Server"

                Add-ServerConfiguration -Name "New Server" -Uri "https://atlassianps.org" -Type Jira

                Get-ServerConfiguration | Should -HaveCount 3
                (Get-ServerConfiguration).Name | Should -Contain "New Server"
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

                $failures = @(
                    { Add-ServerConfiguration -Uri $Uri -Type Jira } | Should -Throw -PassThru
                    { $Uri | Add-ServerConfiguration -Type Jira -ErrorAction Stop } | Should -Throw -PassThru
                    { [PSCustomObject]@{ Uri = $Uri; Type = 'Jira' } | Add-ServerConfiguration -ErrorAction Stop } | Should -Throw -PassThru
                )

                $failures | Should -HaveCount 3
                $failures.Exception.Message | Should -Not -Match 'sentinel'
            }

            It "saves custom headers with the server" {
                Add-ServerConfiguration -Name "Routed" -Uri "https://atlassianps.org" -Type Jira -Headers @{ 'X-Route' = 'blue' }

                (Get-ServerConfiguration | Where-Object Name -eq "Routed").Headers['x-route'] | Should -Be 'blue'
            }

            It "copies the headers of a piped server" {
                Add-ServerConfiguration -Name "Routed" -Uri "https://atlassianps.org" -Type Jira -Headers @{ 'X-Route' = 'blue' }

                Get-ServerConfiguration | Where-Object Name -eq "Routed" | Add-ServerConfiguration -Name "Copy"

                (Get-ServerConfiguration | Where-Object Name -eq "Copy").Headers['X-Route'] | Should -Be 'blue'
            }

            It "copies headers to a different server only when explicitly supplied" {
                Add-ServerConfiguration -Name Routed -Uri https://jira.example.com -Type Jira -Headers @{ 'X-Route' = 'blue' }
                $source = Get-ServerConfiguration | Where-Object Name -eq Routed

                $source | Add-ServerConfiguration -Name Copy -Uri https://other.example.com
                $source | Add-ServerConfiguration -Name Explicit -Uri https://other.example.com -Headers @{ 'X-Route' = 'green' }

                (Get-ServerConfiguration | Where-Object Name -eq Copy).Headers.Count | Should -Be 0
                (Get-ServerConfiguration | Where-Object Name -eq Explicit).Headers['X-Route'] | Should -Be 'green'
            }

            It "rejects header '<Header>' without adding the server or repeating the value" -TestCases @(
                @{ Header = 'Authorization' }
                @{ Header = 'cookie' }
                @{ Header = 'X-API-KEY' }
                @{ Header = 'host' }
                @{ Header = 'Transfer-Encoding' }
                @{ Header = 'Content-Type' }
                @{ Header = 'Ocp-Apim-Subscription-Key' }
            ) {
                param($Header)

                $failure = { Add-ServerConfiguration -Name "Rejected" -Uri "https://atlassianps.org" -Type Jira -Headers @{ $Header = 'sentinel' } } |
                    Should -Throw -PassThru

                $failure.Exception.Message | Should -Not -Match 'sentinel'
                Get-ServerConfiguration | Should -HaveCount 2
            }
        }
    }
}
