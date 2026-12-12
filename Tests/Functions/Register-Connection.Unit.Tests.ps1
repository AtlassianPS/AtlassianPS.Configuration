#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2.0"; MaximumVersion = "6.999" }

Describe 'Register-Connection' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"

        $script:moduleToTest = Initialize-TestEnvironment
        function Register-TestConnection {
            param(
                [String]$Name,

                [String]$Product = 'Jira',

                [Switch]$Default
            )

            $candidate = New-AtlassianConnectionContext -Name $Name -Product $Product -BaseUri https://jira.example.com -PersonalAccessToken original
            $candidate.SetValidationResult('Server', 'test-user')
            Register-AtlassianConnection -Connection $candidate -Default:$Default
        }
    }

    BeforeEach {
        Get-AtlassianConnection | Disconnect-AtlassianConnection
        Mock Save-Configuration { throw 'Lifecycle must not save profiles.' } -ModuleName AtlassianPS.Configuration
    }

    AfterEach {
        Get-AtlassianConnection | Disconnect-AtlassianConnection
        Should -Invoke Save-Configuration -ModuleName AtlassianPS.Configuration -Times 0 -Exactly
    }

    It 'selects only the first success unless Default is requested' {
        $first = Register-TestConnection work
        $second = Register-TestConnection admin

        (Get-AtlassianConnection -Product Jira -Default).InstanceId | Should -Be $first.InstanceId

        $third = Register-TestConnection third -Default

        (Get-AtlassianConnection -Product Jira -Default).InstanceId | Should -Be $third.InstanceId
        $second.BaseUri | Should -Be $first.BaseUri
    }

    It 'rejects duplicate names without changing the existing default' {
        $first = Register-TestConnection work

        { Register-TestConnection WORK -Default } | Should -Throw
        (Get-AtlassianConnection -Product Jira -Default).InstanceId | Should -Be $first.InstanceId
    }

    It 'keeps context paths and gateway metadata through registration' {
        $cloudId = '11111111-2222-3333-4444-555555555555'
        $candidateParameters = @{
            Name         = 'work'
            Product      = 'Confluence'
            BaseUri      = "https://api.atlassian.com/ex/confluence/$cloudId/wiki/"
            SiteUri      = 'https://example.atlassian.net/wiki'
            CloudId      = $cloudId
            EmailAddress = 'user@example.com'
            ApiToken     = 'token'
        }
        $candidate = New-AtlassianConnectionContext @candidateParameters
        $candidate.SetValidationResult('Cloud', 'account-id')
        $null = Register-AtlassianConnection -Connection $candidate

        $resolved = Resolve-AtlassianRequestContext -Product Confluence -ConnectionName work

        $resolved.BaseUri.AbsoluteUri | Should -Be "https://api.atlassian.com/ex/confluence/$cloudId/wiki"
        $resolved.SiteUri.AbsoluteUri | Should -Be 'https://example.atlassian.net/wiki'
        $resolved.CloudId | Should -Be $cloudId
        $resolved.DeploymentType | Should -Be 'Cloud'
    }

    It 'requires successful validation before registration' {
        $candidate = New-AtlassianConnectionContext -Name work -Product Jira -BaseUri https://jira.example.com -Anonymous

        { Register-AtlassianConnection -Connection $candidate } | Should -Throw
        @(Get-AtlassianConnection).Count | Should -Be 0
        $candidate.Dispose()
    }

    It 'reuses a disposed connection name and selects a new default' {
        $first = Register-TestConnection work
        $second = Register-TestConnection admin
        $first.Dispose()

        $replacement = Register-TestConnection WORK

        @(Get-AtlassianConnection -Product Jira).Count | Should -Be 2
        (Get-AtlassianConnection -Product Jira -Default).InstanceId | Should -Be $replacement.InstanceId
        $replacement.InstanceId | Should -Not -Be $first.InstanceId
        $second.State | Should -Be 'Active'
    }
}
