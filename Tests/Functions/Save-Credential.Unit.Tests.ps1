#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'Nonsecret unit-test credential fixture.')]
param()

Describe 'Save-Credential' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeAll {
            function script:New-TestConnection ([String]$Name, [Uri]$Uri, [String]$Mode, [String]$Email, [PSCredential]$Credential, [Object]$Token, [Switch]$Candidate) {
                $connection = $script:registry.NewCandidate($Name, $Uri, $Mode, $Email, $Credential, $Token)
                $connection.SetValidationResult('Server', 'validated-account')
                if (-not $Candidate) { $null = $script:registry.Register($connection, $false) }
                $connection
            }
        }

        BeforeEach {
            $script:originalCredentialFile = $script:CredentialFile
            $script:CredentialFile = Join-Path $TestDrive "$([Guid]::NewGuid())/credentials.psd1"
            $script:registry = [AtlassianPS.ConnectionRegistry]::new('Jira')
        }

        AfterEach {
            $script:CredentialFile = $script:originalCredentialFile
            $script:registry.Dispose()
        }

        It 'saves what the user signed in with: <Mode>' -ForEach @(
            @{ Mode = 'ApiToken'; Email = 'me@example.com'; Token = "se'cret"; Username = 'me@example.com' }
            @{ Mode = 'PersonalAccessToken'; Token = "se'cret"; Username = '' }
            @{ Mode = 'Credential'; Credential = [PSCredential]::new('admin', (ConvertTo-SecureString "se'cret" -AsPlainText -Force)); Username = 'admin' }
        ) {
            $connection = New-TestConnection -Name work -Uri 'https://jira.example.com/jira/' -Mode $Mode -Email $Email -Credential $Credential -Token $Token

            $connection | Save-Credential -WarningAction SilentlyContinue

            $saved = Get-SavedCredential
            $saved.Product | Should -Be 'Jira'
            $saved.Name | Should -Be 'work'
            $saved.Uri | Should -Be 'https://jira.example.com/jira'
            $saved.AuthenticationMode | Should -Be $Mode
            $saved.Username | Should -Be $Username
            [PSCredential]::new('any', $saved.Secret).GetNetworkCredential().Password | Should -BeExactly "se'cret"
            Get-Content -LiteralPath $script:CredentialFile -Raw | Should -Not -Match "se'+cret"
            $connection.GetAuthorizationHeader() | Should -Not -BeNullOrEmpty
        }

        It 'warns only where the file is not encrypted' {
            New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token first |
                Save-Credential -WarningVariable warnings -WarningAction SilentlyContinue

            @($warnings).Count | Should -Be ([Int]($IsLinux -or $IsMacOS))
        }

        It 'replaces the credential of the same name and address, and keeps the others' {
            New-TestConnection -Name lab -Uri 'https://lab.example.com' -Mode PersonalAccessToken -Token lab | Save-Credential -WarningAction SilentlyContinue
            New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token old | Save-Credential -WarningAction SilentlyContinue
            New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token new | Save-Credential -WarningAction SilentlyContinue

            (Get-SavedCredential).Name | Should -Be 'lab', 'work'
            [PSCredential]::new('any', (Get-SavedCredential -Name work).Secret).GetNetworkCredential().Password | Should -Be 'new'
        }

        It 'keeps the credential saved under the same name for another address' {
            $first = New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token first
            $first | Save-Credential -WarningAction SilentlyContinue
            $script:registry.Disconnect($first)
            $second = New-TestConnection -Name work -Uri 'https://other.example.com' -Mode PersonalAccessToken -Token second

            { $second | Save-Credential -ErrorAction Stop } | Should -Throw '*already saved for https://jira.example.com/*'

            (Get-SavedCredential).Uri | Should -Be 'https://jira.example.com/'
        }

        It 'rejects <Case>' -ForEach @(
            @{ Case = 'an anonymous connection'; Mode = 'Anonymous'; Token = $null; Candidate = $false }
            @{ Case = 'a connection that was not validated'; Mode = 'PersonalAccessToken'; Token = 'secret'; Candidate = $true }
        ) {
            $connection = New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode $Mode -Token $Token -Candidate:$Candidate

            { $connection | Save-Credential -ErrorAction Stop } | Should -Throw '*no credential to save*'

            $script:CredentialFile | Should -Not -Exist
            $connection.Dispose()
        }

        It 'writes nothing with -WhatIf' {
            New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token secret | Save-Credential -WhatIf

            $script:CredentialFile | Should -Not -Exist
        }

        It 'keeps a file that cannot be read' {
            $null = New-Item -Path $script:CredentialFile -Value 'not a table' -Force
            $connection = New-TestConnection -Name work -Uri 'https://jira.example.com' -Mode PersonalAccessToken -Token secret

            { $connection | Save-Credential } | Should -Throw 'Cannot read*'

            Get-Content -LiteralPath $script:CredentialFile | Should -Be 'not a table'
        }
    }
}
