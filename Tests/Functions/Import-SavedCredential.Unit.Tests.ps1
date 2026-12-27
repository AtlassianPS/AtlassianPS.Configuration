#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Import-SavedCredential' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $script:originalCredentialFile = $script:CredentialFile
            $script:CredentialFile = Join-Path $TestDrive 'credentials.psd1'
        }

        AfterEach {
            $script:CredentialFile = $script:originalCredentialFile
            Remove-Item -Path (Join-Path $TestDrive '*')
        }

        It 'returns nothing without a file' {
            Import-SavedCredential | Should -BeNullOrEmpty
        }

        It 'returns every entry with the text of its secret' {
            Set-Content -LiteralPath $script:CredentialFile -Value @'
@{ Credentials = @(
    @{ Product = 'Jira'; Name = 'work'; Uri = 'https://jira.example.com/'; Secret = '0100' }
    @{ Product = 'Jira'; Name = 'lab'; Uri = 'https://lab.example.com/'; Secret = 'text that cannot be decrypted' }
) }
'@

            $entries = @(Import-SavedCredential)

            $entries.Name | Should -Be 'work', 'lab'
            $entries.Secret | Should -Be '0100', 'text that cannot be decrypted'
        }

        It 'fails for <Case> without repeating the file' -ForEach @(
            @{ Case = 'an entry without an address'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Secret = 'sentinel' }) }" }
            @{ Case = 'an address that is not valid'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'https://user:sentinel@bad host' }) }" }
            @{ Case = 'an address with a password'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'https://user:sentinel@example.com' }) }" }
            @{ Case = 'an address with a query'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'https://example.com/?token=sentinel' }) }" }
            @{ Case = 'an address with a fragment'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'https://example.com/#sentinel' }) }" }
            @{ Case = 'an address that is not HTTP'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'ftp://sentinel.example.com' }) }" }
            @{ Case = 'a relative address'; Text = "@{ Credentials = @(@{ Product = 'Jira'; Name = 'work'; Uri = 'sentinel' }) }" }
            @{ Case = 'another list'; Text = "@{ Credential = @(@{ Name = 'sentinel' }) }" }
            @{ Case = 'an entry that is not a table'; Text = "@{ Credentials = @('sentinel') }" }
            @{ Case = 'a syntax error'; Text = "@{ Credentials = @(@{ Secret = 'sentinel }) }" }
            @{ Case = 'a command'; Text = "@{ Credentials = @(sentinel) }" }
        ) {
            Set-Content -LiteralPath $script:CredentialFile -Value $Text

            $failure = { Import-SavedCredential } | Should -Throw -ExpectedMessage '*credentials.psd1*' -PassThru

            "$failure" | Should -Not -Match 'sentinel'
        }
    }
}
