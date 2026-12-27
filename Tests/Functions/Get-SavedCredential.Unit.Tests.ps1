#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'Nonsecret unit-test credential fixture.')]
param()

Describe 'Get-SavedCredential' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $secret = ConvertTo-SecureString 'secret' -AsPlainText -Force | ConvertFrom-SecureString
            $script:savedEntries = @(
                @{ Product = 'Jira'; Name = 'work'; Uri = 'https://example.com/jira'; AuthenticationMode = 'ApiToken'; Username = 'me@example.com'; Secret = $secret }
                @{ Product = 'Jira'; Name = 'lab'; Uri = 'https://lab.example.com/'; AuthenticationMode = 'PersonalAccessToken'; Username = ''; Secret = 'saved on another computer' }
                @{ Product = 'Confluence'; Name = 'work'; Uri = 'https://example.com/wiki'; AuthenticationMode = 'ApiToken'; Username = 'me@example.com'; Secret = $secret }
            )
            Mock Import-SavedCredential { $script:savedEntries }
        }

        It 'returns every credential, or the ones of a name and product' {
            Get-SavedCredential | Should -HaveCount 3
            (Get-SavedCredential -Name WORK).Product | Should -Be 'Jira', 'Confluence'
            (Get-SavedCredential -Product jira).Name | Should -Be 'work', 'lab'
            Get-SavedCredential -Name missing | Should -BeNullOrEmpty
        }

        It 'returns a credential for its own address <Uri>' -ForEach @(
            @{ Uri = 'https://example.com/jira' }
            @{ Uri = 'https://EXAMPLE.com:443/jira/' }
        ) {
            (Get-SavedCredential -Uri $Uri).Name | Should -Be 'work'
        }

        It 'returns no credential for <Uri>' -ForEach @(
            @{ Uri = 'https://example.com' }
            @{ Uri = 'https://example.com/jira2' }
            @{ Uri = 'https://example.com/jira/other' }
            @{ Uri = 'http://example.com/jira' }
            @{ Uri = 'https://example.com:8443/jira' }
            @{ Uri = 'https://example.com.evil.example/jira' }
        ) {
            Get-SavedCredential -Uri $Uri | Should -BeNullOrEmpty
        }

        It 'returns a credential that cannot be decrypted without its secret' {
            $lab = Get-SavedCredential -Name lab

            $lab.Name | Should -Be 'lab'
            $lab.Secret | Should -BeNullOrEmpty
        }

        It 'does not take a secret encrypted on Windows for a readable one' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            $script:savedEntries[0]['Encrypted'] = $true

            (Get-SavedCredential -Uri 'https://example.com/jira').Secret | Should -BeNullOrEmpty
        }

        It 'does not list the secret' {
            $listing = Get-SavedCredential | Out-String

            $listing | Should -Match 'me@example.com'
            $listing | Should -Not -Match 'Secret'
        }
    }
}
