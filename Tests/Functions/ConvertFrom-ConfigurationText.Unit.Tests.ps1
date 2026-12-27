#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'ConvertFrom-ConfigurationText' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        It 'returns no settings for text without values' -ForEach '', "# only a comment`n" {
            (ConvertFrom-ConfigurationText -Text $_).Count | Should -Be 0
        }

        It 'names the line of a syntax error' {
            { ConvertFrom-ConfigurationText -Text "@{`nA = " } | Should -Throw 'line 2*'
        }

        It 'rejects a server list with other values and does not repeat them' {
            { ConvertFrom-ConfigurationText -Text "@{ ServerList = @('https://user:s3cret@a.example/') }" } |
                Should -Throw 'ServerList holds an entry that is not a server.'
        }

        It 'accepts an empty server list' {
            (ConvertFrom-ConfigurationText -Text '@{ ServerList = @() }').ServerList | Should -BeNullOrEmpty
        }

        It 'rejects text that is not one hashtable' -ForEach "'text'", "@{ A = 1 }`n@{ B = 2 }", 'begin { @{ A = 1 } }', "param(`$X)`n@{ A = 1 }" {
            { ConvertFrom-ConfigurationText -Text $_ } | Should -Throw
        }
    }
}
