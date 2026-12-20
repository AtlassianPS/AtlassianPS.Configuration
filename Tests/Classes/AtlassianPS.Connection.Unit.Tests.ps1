#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingConvertToSecureStringWithPlainText', '', Justification = 'Nonsecret unit-test credential fixture.')]
param()

Describe 'AtlassianPS.Connection' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"

        $script:moduleToTest = Initialize-TestEnvironment
    }

    BeforeEach {
        $script:registry = Get-AtlassianConnectionRegistry -Product Confluence
        foreach ($connection in $registry.List()) { $connection.Dispose() }
        $script:candidate = $registry.NewCandidate('test', 'https://example.atlassian.net/wiki/', 'Anonymous', $null, $null, $null)
    }

    AfterEach {
        $candidate.Dispose()
    }

    It 'cannot be created outside a registry' {
        [AtlassianPS.Connection].GetConstructors() | Should -BeNullOrEmpty
    }

    It 'starts as a candidate at the supplied endpoint' {
        $candidate.State | Should -Be 'Candidate'
        $candidate.Product | Should -Be 'Confluence'
        $candidate.BaseUri.AbsoluteUri | Should -Be 'https://example.atlassian.net/wiki'
        $candidate.SiteUri | Should -BeNullOrEmpty
    }

    It 'records only the shared deployment types' {
        foreach ($deploymentType in @('DataCenter', 'cloud', '', $null)) {
            { $candidate.SetValidationResult($deploymentType, 'user') } | Should -Throw
        }
        $candidate.DeploymentType | Should -BeNullOrEmpty

        foreach ($deploymentType in @('Cloud', 'Server', 'Data Center')) {
            $candidate.SetValidationResult($deploymentType, $null)

            $candidate.DeploymentType | Should -BeExactly $deploymentType
        }
    }

    It 'takes a discovered endpoint while it is a candidate' {
        $cloudId = '11111111-2222-3333-4444-555555555555'

        $candidate.SetEndpoint("https://api.atlassian.com/ex/confluence/$cloudId/wiki/", 'https://example.atlassian.net/wiki', $cloudId)

        $candidate.BaseUri.AbsoluteUri | Should -Be "https://api.atlassian.com/ex/confluence/$cloudId/wiki"
        $candidate.SiteUri.AbsoluteUri | Should -Be 'https://example.atlassian.net/wiki'
        $candidate.CloudId | Should -Be $cloudId
        { $candidate.SetEndpoint('https://another.example.com', 'https://user:secret@example.com', $null) } | Should -Throw
        $candidate.BaseUri.AbsoluteUri | Should -Be "https://api.atlassian.com/ex/confluence/$cloudId/wiki"
    }

    It 'rejects a new endpoint after validation' {
        $candidate.SetValidationResult('Server', $null)

        { $candidate.SetEndpoint('https://another.example.com', $null, $null) } | Should -Throw '*before the validation result*'
    }

    It 'freezes its metadata once registered' {
        $candidate.SetValidationResult('Cloud', $null)
        $active = $registry.Register($candidate, $false)

        { $active.SetEndpoint('https://another.example.com', $null, $null) } | Should -Throw
        { $active.SetValidationResult('Server', 'another') } | Should -Throw
        { $active.BaseUri = [Uri]'https://another.example.com' } | Should -Throw
    }

    It 'clears headers and cookies even when callers retain the web session' {
        $session = $candidate.GetWebSession()
        $session.Headers['Authorization'] = 'Bearer sentinel'
        $session.Cookies.SetCookies($candidate.BaseUri, 'session=sentinel')

        $candidate.Dispose()

        $session.Headers.Count | Should -Be 0
        $session.Cookies.Count | Should -Be 0
    }

    It 'builds the authorization header of each method' {
        $credential = [PSCredential]::new('user', (ConvertTo-SecureString 'password' -AsPlainText -Force))
        $basic = $registry.NewCandidate('basic', 'https://example.com', 'Credential', $null, $credential, $null)
        $apiToken = $registry.NewCandidate('token', 'https://example.com', 'ApiToken', 'me@example.com', $null, 'secret')
        $bearer = $registry.NewCandidate('bearer', 'https://example.com', 'PersonalAccessToken', $null, $null, 'secret')

        $basic.GetAuthorizationHeader() | Should -Be ('Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('user:password')))
        $apiToken.GetAuthorizationHeader() | Should -Be ('Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('me@example.com:secret')))
        $bearer.GetAuthorizationHeader() | Should -Be 'Bearer secret'

        $bearer.Dispose()

        { $bearer.GetAuthorizationHeader() } | Should -Throw '*disconnected*'
        $basic.Dispose()
        $apiToken.Dispose()
    }
}
