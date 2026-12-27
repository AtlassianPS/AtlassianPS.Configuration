#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Remove-SavedCredential' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $script:originalCredentialFile = $script:CredentialFile
            $script:CredentialFile = Join-Path $TestDrive "$([Guid]::NewGuid())/credentials.psd1"
            Export-SavedCredential -Entry @(
                @{ Product = 'Jira'; Name = 'work'; Uri = 'https://jira.example.com/'; Secret = 'one' }
                @{ Product = 'Jira'; Name = 'lab'; Uri = 'https://lab.example.com/'; Secret = 'two' }
                @{ Product = 'Confluence'; Name = 'work'; Uri = 'https://wiki.example.com/'; Secret = 'three' }
            )
        }

        AfterEach {
            $script:CredentialFile = $script:originalCredentialFile
        }

        It 'removes only the credential of the product and name' {
            Remove-SavedCredential -Name WORK -Product jira

            (Import-SavedCredential).Secret | Should -Be 'two', 'three'
        }

        It 'removes every credential from the pipeline' {
            Get-SavedCredential | Remove-SavedCredential

            Import-SavedCredential | Should -BeNullOrEmpty
        }

        It 'reports a credential that is not saved' {
            { Remove-SavedCredential -Name missing -Product Jira -ErrorAction Stop } | Should -Throw "*No Jira credential named 'missing'*"
        }

        It 'removes nothing with -WhatIf' {
            Remove-SavedCredential -Name work -Product Jira -WhatIf

            Import-SavedCredential | Should -HaveCount 3
        }
    }
}
