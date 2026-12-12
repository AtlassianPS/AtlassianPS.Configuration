#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2.0"; MaximumVersion = "6.999" }

Describe 'Resolve-RequestContext' -Tag Unit {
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

    It 'keeps diagnostic and context parameters available in completion' {
        $inputScript = 'Resolve-AtlassianRequestContext -'
        $completion = TabExpansion2 -InputScript $inputScript -CursorColumn $inputScript.Length

        foreach ($parameter in @('-Verbose', '-Debug', '-RequestContext')) {
            $completion.CompletionMatches.CompletionText | Should -Contain $parameter
        }
    }

    It 'rejects wrong products, deserialized objects and combined selectors' {
        $connection = Register-TestConnection work

        { Resolve-AtlassianRequestContext -Product TestProduct -Connection $connection } | Should -Throw
        { Resolve-AtlassianRequestContext -Product Jira -Connection $connection -ConnectionName work } | Should -Throw
        { Resolve-AtlassianRequestContext -Product Jira -RequestContext $connection -Connection $connection } | Should -Throw
        $deserialized = [Management.Automation.PSSerializer]::Deserialize([Management.Automation.PSSerializer]::Serialize($connection))

        { Resolve-AtlassianRequestContext -Product Jira -Connection $deserialized } | Should -Throw
    }

    It 'reuses a validated standalone context without registering it' {
        $connection = Register-TestConnection work
        $standalone = New-AtlassianConnectionContext -Product Jira -BaseUri https://another.example.com -Anonymous
        { $standalone.MakeStandalone() } | Should -Throw
        $standalone.SetValidationResult('Server', $null)
        $standalone.MakeStandalone()

        $resolved = Resolve-AtlassianRequestContext -Product Jira -RequestContext $standalone

        [Object]::ReferenceEquals($resolved, $standalone) | Should -BeTrue
        $resolved.GetAuthorizationHeader() | Should -BeNullOrEmpty
        @(Get-AtlassianConnection).Count | Should -Be 1
        (Get-AtlassianConnection -Default).InstanceId | Should -Be $connection.InstanceId
        $standalone.Dispose()

        { Resolve-AtlassianRequestContext -Product Jira -RequestContext $standalone } | Should -Throw
    }
}
