#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'ConvertTo-ConfigurationText' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        BeforeAll {
            function Read-SettingText ([String]$Text) {
                $file = Join-Path $TestDrive 'Configuration.psd1'
                [IO.File]::WriteAllText($file, $Text)
                Import-ConfigurationFile -Path $file
            }
        }

        It 'round trips <Name>' -ForEach @(
            @{ Name = 'quotes'; Value = "it's ’quoted’ `$HOME ``" }
            @{ Name = 'several lines'; Value = "a`nb" }
            @{ Name = 'a decimal number'; Value = 1.5 }
            @{ Name = 'a Boolean'; Value = $false }
            @{ Name = 'an empty list'; Value = @() }
            @{ Name = 'a nested list'; Value = @(@(1, 2), @(3, 4)) }
            @{ Name = 'a time'; Value = [DateTimeOffset]'2026-01-02T03:04:05+02:00' }
        ) {
            $settings = Read-SettingText (ConvertTo-ConfigurationText -InputObject @{ "k'ey" = $Value })

            ConvertTo-Json $settings["k'ey"] | Should -BeExactly (ConvertTo-Json $Value)
        }

        It 'round trips credentials without writing the password in plain text' {
            $password = [Net.NetworkCredential]::new('', 'sentinel').SecurePassword
            $text = ConvertTo-ConfigurationText -InputObject @{ C = [PSCredential]::new('dom\u$er', $password); S = $password }

            $settings = Read-SettingText $text

            $text | Should -Not -Match 'sentinel'
            $settings.C.UserName | Should -BeExactly 'dom\u$er'
            $settings.C.GetNetworkCredential().Password | Should -BeExactly 'sentinel'
            [Net.NetworkCredential]::new('', $settings.S).Password | Should -BeExactly 'sentinel'
        }
    }
}
