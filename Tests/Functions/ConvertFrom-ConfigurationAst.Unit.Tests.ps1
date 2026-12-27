#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'ConvertFrom-ConfigurationAst' -Tag Unit {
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

        It 'loads the other types that the PoshCode modules saved' {
            $settings = Read-SettingText @'
@{
  Null = ""
  Number = -3
  One = @('x')
  Id = (Guid '11111111-2222-3333-4444-555555555555')
  Date = (DateTime '2026-01-02T03:04:05.0000000')
  Color = (ConsoleColor Red)
  Block = (ScriptBlock ' Get-Date ')
  Object = (PSObject @{
    P = 1
Q = 'two'
} -TypeName 'Example.Label','System.Object')
}
'@

            $settings.Null | Should -BeExactly ''
            $settings.Number | Should -Be -3
            , $settings.One | Should -BeOfType [Array]
            $settings.Id | Should -Be ([Guid]'11111111-2222-3333-4444-555555555555')
            $settings.Date | Should -Be ([DateTime]'2026-01-02T03:04:05')
            $settings.Color | Should -Be ([ConsoleColor]::Red)
            $settings.Object.Q | Should -Be 'two'
            $settings.Object.PSTypeNames[0] | Should -Be 'Example.Label'
            $settings.Block | Should -BeOfType [ScriptBlock]
        }

        # Versions before 0.2.6 accepted such an address; an error would keep the user from removing the server.
        It 'loads a server that was saved without a scheme' {
            $settings = Read-SettingText "@{ ServerList = @((AtlassianPSServerData -Id 1 -Name 'old' -Uri 'jira.example.com' -Type 'JIRA' -Headers '')) }"

            $settings.ServerList[0].Uri.OriginalString | Should -Be 'jira.example.com'
        }

        It 'rejects <Name> and names the file and line' -ForEach @(
            @{ Name = 'a command'; Text = "@{`nA = (Set-Content '{0}' x) }"; Line = 2 }
            @{ Name = 'a nested expression'; Text = "@{`nA = `"`$(Set-Content '{0}' x)`" }"; Line = 2 }
            @{ Name = 'a method call'; Text = "@{ A = [IO.File]::WriteAllText('{0}', 'x') }"; Line = 1 }
            @{ Name = 'a parameter without value'; Text = "@{`nA = (AtlassianPSMessageStyle -Indent 2 -TimeStamp) }"; Line = 2 }
            @{ Name = 'a parameter without value before another'; Text = "@{`nA = (AtlassianPSMessageStyle -TimeStamp -Indent 2) }"; Line = 2 }
            @{ Name = 'a parameter joined to its value'; Text = "@{`nA = (AtlassianPSMessageStyle -TimeStamp:`$true) }"; Line = 2 }
            @{ Name = 'a joined value before another'; Text = "@{`nA = (AtlassianPSMessageStyle -TimeStamp:`$false 3) }"; Line = 2 }
            @{ Name = 'a parameter that is set twice'; Text = "@{`nA = (AtlassianPSServerData -Id 1 -Name a -Uri 'https://a.example' -Uri 'https://b.example' -Type Jira) }"; Line = 2 }
            @{ Name = 'an unknown parameter'; Text = "@{`nA = (AtlassianPSServerData -Id 1 -Name a -Uri 'https://a.example' -Type Jira -Other 1) }"; Line = 2 }
            @{ Name = 'a common parameter'; Text = "@{`nA = (Guid '11111111-2222-3333-4444-555555555555' -OutVariable global:x) }"; Line = 2 }
            @{ Name = 'a surplus value'; Text = "@{`nA = (Guid '11111111-2222-3333-4444-555555555555' 'x') }"; Line = 2 }
            @{ Name = 'a type without its value'; Text = "@{`nA = (Guid) }"; Line = 2 }
            @{ Name = 'a type with an empty value'; Text = "@{`nA = (PSObject `$null) }"; Line = 2 }
            @{ Name = 'an invalid value'; Text = "@{`nA = (Guid 'x') }"; Line = 2 }
            @{ Name = 'damaged encrypted text'; Text = "@{`nA = (ConvertTo-SecureString bad) }"; Line = 2 }
            @{ Name = 'a damaged password'; Text = "@{`nA = (PSCredential 'user' 'bad') }"; Line = 2 }
            @{ Name = 'a redirection'; Text = "@{ A = 'x' > '{0}' }"; Line = 1 }
            @{ Name = 'a redirection of the hashtable'; Text = "@{ A = 1 } > '{0}'"; Line = 1 }
            @{ Name = 'a trap'; Text = "@{ A = @(trap {} 1) }"; Line = 1 }
            @{ Name = 'a variable'; Text = "@{ A = `$HOME }"; Line = 1 }
            @{ Name = 'a pipeline'; Text = "@{ A = 'x' | Set-Content '{0}' }"; Line = 1 }
        ) {
            $marker = Join-Path $TestDrive 'executed.txt'

            # The user's default, under which a cmdlet error does not stop the import by itself.
            $ErrorActionPreference = 'Continue'

            { Read-SettingText $Text.Replace('{0}', $marker) } | Should -Throw "*Configuration.psd1*line $Line*"
            $marker | Should -Not -Exist
        }

        It 'keeps secrets in <Name> out of the error' -ForEach @(
            @{ Name = 'an invalid address'; Text = "@{ A = (AtlassianPSServerData -Id 1 -Name a -Uri 'https://user:s3cret@a.example:99999/?token=s3cret' -Type Jira) }" }
            @{ Name = 'damaged encrypted text'; Text = "@{ A = (ConvertTo-SecureString 's3cret') }" }
            @{ Name = 'an address without quotes'; Text = "@{ A = https://user:s3cret@a.example/ }" }
            @{ Name = 'an unknown parameter'; Text = "@{ A = (AtlassianPSMessageStyle -s3cret) }" }
            @{ Name = 'text with a syntax error'; Text = "@{ A = 'x's3cret }" }
        ) {
            $global:Error.Clear()
            $message = try { Read-SettingText $Text } catch { "$_" }

            $message | Should -BeLike '*Configuration.psd1*line 1*'
            $message | Should -Not -BeLike '*s3cret*'
            $global:Error.Exception.Message | Should -Not -BeLike '*s3cret*'
        }
    }
}
