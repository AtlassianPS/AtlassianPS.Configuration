#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Remove-UriSecret' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        It 'keeps only the scheme, host, port and path' {
            $uri = Remove-UriSecret -Uri 'https://user:password@jira.example.com:8443/jira?token=value#fragment'

            $uri.AbsoluteUri | Should -BeExactly 'https://jira.example.com:8443/jira'
        }

        It 'returns an address without a scheme as it is' {
            (Remove-UriSecret -Uri 'jira.example.com').OriginalString | Should -BeExactly 'jira.example.com'
        }
    }
}
