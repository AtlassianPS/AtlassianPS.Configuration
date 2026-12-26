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
} -TypeName 'System.Management.Automation.PSCustomObject','System.Object')
}
'@

            $settings.Null | Should -BeExactly ''
            $settings.Number | Should -Be -3
            , $settings.One | Should -BeOfType [Array]
            $settings.Id | Should -Be ([Guid]'11111111-2222-3333-4444-555555555555')
            $settings.Date | Should -Be ([DateTime]'2026-01-02T03:04:05')
            $settings.Color | Should -Be ([ConsoleColor]::Red)
            $settings.Object.Q | Should -Be 'two'
            $settings.Block | Should -BeOfType [ScriptBlock]
        }

        It 'rejects <Name> and names the file and line' -ForEach @(
            @{ Name = 'a command'; Text = "@{`nA = (Set-Content '{0}' x) }"; Line = 2 }
            @{ Name = 'a nested expression'; Text = "@{`nA = `"`$(Set-Content '{0}' x)`" }"; Line = 2 }
            @{ Name = 'a method call'; Text = "@{ A = [IO.File]::WriteAllText('{0}', 'x') }"; Line = 1 }
            @{ Name = 'a pipeline'; Text = "@{ A = 'x' | Set-Content '{0}' }"; Line = 1 }
        ) {
            $marker = Join-Path $TestDrive 'executed.txt'

            { Read-SettingText $Text.Replace('{0}', $marker) } | Should -Throw "*Configuration.psd1*line $Line*"
            $marker | Should -Not -Exist
        }
    }
}
