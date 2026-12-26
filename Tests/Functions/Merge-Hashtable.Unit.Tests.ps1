#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Merge-Hashtable' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        It 'adds and replaces entries and keeps the others, at every level' {
            $base = @{ A = 1; Extra = @{ Region = 'EU'; Color = 'Red' }; List = @(1, 2) }

            Merge-Hashtable -Base $base -Update @{ B = 2; Extra = @{ Color = 'Blue' }; List = @(3) }

            $base.A, $base.B | Should -Be 1, 2
            $base.Extra.Region, $base.Extra.Color | Should -Be 'EU', 'Blue'
            $base.List | Should -Be 3
        }
    }
}
