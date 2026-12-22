#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'AtlassianPS.EndpointTransformationAttribute' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
        $script:transformation = [AtlassianPS.EndpointTransformationAttribute]::new()
    }

    It 'converts an endpoint string to a Uri' {
        $result = $transformation.Transform($null, 'https://example.com/wiki')

        $result | Should -BeOfType [Uri]
        $result.AbsoluteUri | Should -Be 'https://example.com/wiki'
    }

    It 'leaves a pipeline object unchanged so that its Uri property can bind' {
        $profileData = [PSCustomObject]@{ Uri = 'https://example.com' }

        [Object]::ReferenceEquals($transformation.Transform($null, $profileData), $profileData) | Should -BeTrue
    }

    It 'rejects a missing endpoint' {
        { $transformation.Transform($null, $null) } | Should -Throw '*absolute HTTP(S) URI*'
    }
}
