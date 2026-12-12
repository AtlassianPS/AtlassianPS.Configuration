#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.2.0"; MaximumVersion = "6.999" }

Describe 'AtlassianPS.Connection' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"

        $script:moduleToTest = Initialize-TestEnvironment
    }

    It 'records only the shared deployment types' {
        foreach ($deploymentType in @('Cloud', 'Server', 'Data Center')) {
            $candidate = New-AtlassianConnectionContext -Product Confluence -BaseUri https://example.atlassian.net/wiki -Anonymous
            $candidate.SetValidationResult($deploymentType, $null)

            $candidate.DeploymentType | Should -BeExactly $deploymentType
            $candidate.Dispose()
        }

        $candidate = New-AtlassianConnectionContext -Product Confluence -BaseUri https://example.atlassian.net/wiki -Anonymous
        foreach ($deploymentType in @('DataCenter', 'cloud', '', $null)) {
            { $candidate.SetValidationResult($deploymentType, 'user') } | Should -Throw
        }
        $candidate.DeploymentType | Should -BeNullOrEmpty
        $candidate.Username | Should -BeNullOrEmpty
        $candidate.Dispose()
    }

    It 'freezes registered metadata and invalidates on runtime unload' {
        $candidate = New-AtlassianConnectionContext -Name test -Product Jira -BaseUri https://jira.example.com -Anonymous
        $candidate.SetValidationResult('Server', $null)
        $active = Register-AtlassianConnection -Connection $candidate

        { $active.BaseUri = [Uri]'https://another.example.com' } | Should -Throw
        { $active.SetValidationResult('Cloud', 'another') } | Should -Throw
        $temporary = New-AtlassianConnectionContext -Name temporary -Product Jira -BaseUri https://jira.example.com -PersonalAccessToken temporary
        $temporary.SetValidationResult('Server', $null)
        $temporary.MakeStandalone()
        Remove-Module AtlassianPS.Configuration -Force

        $active.State | Should -Be 'Disconnected'
        $temporary.State | Should -Be 'Disconnected'
        Import-Module $moduleToTest

        { Resolve-AtlassianRequestContext -Product Jira -Connection $active } | Should -Throw
    }
}
