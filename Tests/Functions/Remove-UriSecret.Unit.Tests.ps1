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

        It 'keeps only the host, port and path of <Address>, which has no scheme' -ForEach @(
            @{ Address = 'jira.example.com'; Expected = 'jira.example.com' }
            @{ Address = 'jira.example.com/jira?token=value#fragment'; Expected = 'jira.example.com/jira' }
            @{ Address = 'user@jira.example.com/jira'; Expected = 'jira.example.com/jira' }
            @{ Address = 'user:password@jira.example.com:8443/jira?token=value'; Expected = 'jira.example.com:8443/jira' }
        ) {
            (Remove-UriSecret -Uri $Address).OriginalString | Should -BeExactly $Expected
        }
    }
}
