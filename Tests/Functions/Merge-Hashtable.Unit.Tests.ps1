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

        It 'merges custom objects and keeps their type name' {
            $base = @{ A = [PSCustomObject]@{ PSTypeName = 'Example.Label'; Region = 'EU'; Empty = $null; Inner = [PSCustomObject]@{ B = 1; C = 1 } } }

            Merge-Hashtable -Base $base -Update @{ A = [PSCustomObject]@{ Color = 'Blue'; Inner = [PSCustomObject]@{ C = 2 } } }

            $base.A.Region, $base.A.Color | Should -Be 'EU', 'Blue'
            $base.A.PSObject.Properties.Name | Should -Contain 'Empty'
            $base.A.Inner.B, $base.A.Inner.C | Should -Be 1, 2
            $base.A.PSTypeNames[0] | Should -Be 'Example.Label'
        }
    }
}
