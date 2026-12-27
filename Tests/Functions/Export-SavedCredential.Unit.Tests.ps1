#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Export-SavedCredential' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeEach {
            $script:originalCredentialFile = $script:CredentialFile
            $script:CredentialFile = Join-Path $TestDrive "$([Guid]::NewGuid())/credentials.psd1"
            $script:entry = @{ Product = 'Jira'; Name = "O'Brien"; Uri = 'https://jira.example.com/'; Secret = '0100' }
        }

        AfterEach {
            $script:CredentialFile = $script:originalCredentialFile
        }

        It 'creates the file and replaces its content' {
            Export-SavedCredential -Entry $entry, @{ Product = 'Jira'; Name = 'lab'; Uri = 'https://lab.example.com/' }
            (Import-SavedCredential).Name | Should -Be "O'Brien", 'lab'

            Export-SavedCredential -Entry $entry
            (Import-SavedCredential).Name | Should -Be "O'Brien"

            Export-SavedCredential -Entry @()
            Import-SavedCredential | Should -BeNullOrEmpty
        }

        It 'lets only the user open the folder and the file' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            $folder = Split-Path $script:CredentialFile
            $null = New-Item -Path $script:CredentialFile -ItemType File -Force
            chmod 755 $folder
            chmod 644 $script:CredentialFile

            Export-SavedCredential -Entry $entry

            (Get-Item -LiteralPath $folder).UnixMode | Should -Be 'drwx------'
            (Get-Item -LiteralPath $script:CredentialFile).UnixMode | Should -Be '-rw-------'
        }

        It 'writes no secret when the permissions cannot be set' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            Mock Set-OwnerOnlyPermission { if ($Mode -eq '600') { throw 'Cannot restrict' } }

            { Export-SavedCredential -Entry $entry } | Should -Throw 'Cannot restrict*'

            Get-Content -LiteralPath $script:CredentialFile | Should -BeNullOrEmpty
        }
    }
}
