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

            Get-ChildItem -LiteralPath (Split-Path $script:CredentialFile) | Should -BeNullOrEmpty
        }

        It 'does not write new secrets to a file that another user has open' -Skip:(-not ($IsLinux -or $IsMacOS)) {
            Export-SavedCredential -Entry $entry
            $reader = [IO.StreamReader]::new($script:CredentialFile)
            try {
                Export-SavedCredential -Entry @{ Product = 'Jira'; Name = 'new'; Uri = 'https://jira.example.com/'; Secret = 'sentinel' }

                $reader.ReadToEnd() | Should -Not -Match 'sentinel'
            }
            finally { $reader.Dispose() }
        }

        It 'keeps the old file when writing fails' {
            Export-SavedCredential -Entry $entry
            Mock Set-Content { throw 'The disk is full.' }

            { Export-SavedCredential -Entry @() } | Should -Throw 'The disk is full.'

            (Import-SavedCredential).Name | Should -Be "O'Brien"
            Get-ChildItem -LiteralPath (Split-Path $script:CredentialFile) | Should -HaveCount 1
        }
    }
}
