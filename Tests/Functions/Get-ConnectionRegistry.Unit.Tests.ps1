#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConnectionRegistry' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"

        Initialize-TestEnvironment
    }

    It 'returns one registry per product, regardless of case' {
        $jira = Get-AtlassianConnectionRegistry -Product Jira

        Get-AtlassianConnectionRegistry -Product JIRA | Should -Be $jira
        Get-AtlassianConnectionRegistry -Product Confluence | Should -Not -Be $jira
        $jira.Product | Should -Be 'Jira'
    }

    It 'provides a fresh registry after disposal' {
        $registry = Get-AtlassianConnectionRegistry -Product Jira
        $registry.Dispose()

        $replacement = Get-AtlassianConnectionRegistry -Product Jira
        $replacement | Should -Not -Be $registry
        $replacement.IsDisposed | Should -BeFalse
    }

    It 'rejects an empty product' {
        { Get-AtlassianConnectionRegistry -Product '' } | Should -Throw
        { Get-AtlassianConnectionRegistry -Product ' ' } | Should -Throw
    }
}
