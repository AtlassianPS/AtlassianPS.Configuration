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
            @{ Name = 'a list with one list'; Value = @(, @(1, 2)) }
            @{ Name = 'a list with an empty list'; Value = @(, @()) }
            @{ Name = 'a time'; Value = [DateTimeOffset]'2026-01-02T03:04:05+02:00' }
            @{ Name = 'a date'; Value = [DateTime]'2026-01-02T03:04:05' }
            @{ Name = 'a GUID'; Value = [Guid]'11111111-2222-3333-4444-555555555555' }
            @{ Name = 'a color'; Value = [ConsoleColor]::Red }
        ) {
            $settings = Read-SettingText (ConvertTo-ConfigurationText -InputObject @{ "k'ey" = $Value })

            ConvertTo-Json $settings["k'ey"] | Should -BeExactly (ConvertTo-Json $Value)
        }

        It 'keeps the type of numeric keys' {
            $settings = Read-SettingText (ConvertTo-ConfigurationText -InputObject @{ 1 = 'a'; 12345678900 = 'b'; 1.5 = 'c'; '2' = 'd' })

            $settings[1], $settings[12345678900], $settings[1.5], $settings['2'] | Should -Be 'a', 'b', 'c', 'd'
        }

        It 'keeps the type name of a custom object' {
            $settings = Read-SettingText (ConvertTo-ConfigurationText -InputObject @{ A = [PSCustomObject]@{ PSTypeName = 'Example.Label'; B = 1 } })

            $settings.A.PSTypeNames[0] | Should -Be 'Example.Label'
            $settings.A.B | Should -Be 1
        }

        It 'writes a server without the secrets in its URI, under any key' {
            $server = [AtlassianPS.ServerData]@{ Id = 1; Name = 'a'; Type = 'Jira'; Uri = 'https://user:sentinel@jira.example.com/jira?token=sentinel#sentinel' }

            $text = ConvertTo-ConfigurationText -InputObject @{ Extra = $server }

            $text | Should -Match 'https://jira.example.com/jira'
            $text | Should -Not -Match 'sentinel'
            $server.Uri.UserInfo | Should -Be 'user:sentinel'
        }

        It 'keeps the address <_> of a server that was saved without a scheme' -ForEach 'jira.example.com', 'jira.example.com:8443/jira' {
            $server = [AtlassianPS.ServerData]@{ Id = 1; Name = 'old'; Type = 'Jira'; Uri = $_ }

            $settings = Read-SettingText (ConvertTo-ConfigurationText -InputObject @{ A = $server })

            $settings.A.Uri.OriginalString | Should -BeExactly $_
        }

        # Only Windows encrypts the password; on Linux and macOS the text can be decoded.
        It 'round trips credentials with an encoded password' {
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
