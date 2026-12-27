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

    It 'keeps showing the address the user named after discovery: <Case>' -ForEach @(
        @{ Case = 'Cloud API gateway'; BaseUri = 'https://api.atlassian.com/ex/confluence/id/wiki'; SiteUri = 'https://example.atlassian.net/wiki'; CloudId = 'id' }
        @{ Case = 'site behind a custom domain'; BaseUri = 'https://another.atlassian.net/wiki'; SiteUri = 'https://example.atlassian.net/wiki'; CloudId = $null }
        @{ Case = 'server that reports another address'; BaseUri = 'https://example.atlassian.net/wiki'; SiteUri = 'https://production.example.com/wiki'; CloudId = $null }
    ) {
        $candidate.SetEndpoint($BaseUri, $SiteUri, $CloudId)

        $candidate.Uri.AbsoluteUri | Should -Be 'https://example.atlassian.net/wiki'
        "$candidate" | Should -Be 'Confluence:test (https://example.atlassian.net/wiki)'
        ($candidate | Format-Table | Out-String -Width 300) | Should -Match ' https://example\.atlassian\.net/wiki '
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

    It 'sends custom headers only to the authority of its original endpoint' {
        $routed = $registry.NewCandidate('routed', 'https://jira.example.com/jira', 'Anonymous', $null, $null, $null, @{ 'X-Route' = 'blue' })
        $routed.SetEndpoint('https://api.atlassian.com/ex/jira/1111/', 'https://jira.example.com/jira', '1111')

        $routed.GetRequestHeaders('https://JIRA.example.com:443/other/rest')['x-route'] | Should -Be 'blue'
        $routed.GetRequestHeaders('https://api.atlassian.com/ex/jira/1111/rest').Count | Should -Be 0
        $routed.GetRequestHeaders('http://jira.example.com/jira/rest').Count | Should -Be 0
        $routed.GetRequestHeaders('https://jira.example.com:8443/jira/rest').Count | Should -Be 0
        $routed.GetRequestHeaders('https://jira.example.com.evil.test/jira').Count | Should -Be 0
        { $routed.GetRequestHeaders('/jira/rest') } | Should -Throw '*absolute URI*'

        $routed.GetRequestHeaders('https://jira.example.com')['X-Route'] = 'changed'

        $routed.GetRequestHeaders('https://jira.example.com')['X-Route'] | Should -Be 'blue'

        $routed.Dispose()

        { $routed.GetRequestHeaders('https://jira.example.com') } | Should -Throw '*disconnected*'
    }

    It 'has no custom headers unless the candidate received some' {
        $candidate.GetRequestHeaders('https://example.atlassian.net/wiki').Count | Should -Be 0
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

    It 'returns what the user signed in with: <Mode>' -ForEach @(
        @{ Mode = 'Credential'; Email = $null; Username = 'user'; Token = $null }
        @{ Mode = 'ApiToken'; Email = 'me@example.com'; Username = 'me@example.com'; Token = 'secret' }
        @{ Mode = 'PersonalAccessToken'; Email = $null; Username = $null; Token = 'secret' }
    ) {
        $credential = if ($Mode -eq 'Credential') { [PSCredential]::new('user', (ConvertTo-SecureString 'secret' -AsPlainText -Force)) }
        $connection = $registry.NewCandidate('login', 'https://example.com', $Mode, $Email, $credential, $Token)
        $connection.SetValidationResult('Server', 'validated-account')

        $secret = $connection.GetSecret()
        [PSCredential]::new('any', $secret).GetNetworkCredential().Password | Should -Be 'secret'
        $connection.AuthenticationUsername | Should -Be $Username
        $connection.Username | Should -Be 'validated-account'

        $secret.Dispose()
        $connection.GetAuthorizationHeader() | Should -Not -BeNullOrEmpty

        $connection.Dispose()
        { $connection.GetSecret() } | Should -Throw '*disconnected*'
    }

    It 'has no secret when it is anonymous' {
        $candidate.GetSecret() | Should -BeNullOrEmpty
    }
}
