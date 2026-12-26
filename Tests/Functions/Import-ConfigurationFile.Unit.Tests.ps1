#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Import-ConfigurationFile' -Tag Unit {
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

        It 'loads a file that version 0.2.10 saved' {
            $settings = Read-SettingText @'

@{
  Message = (AtlassianPSMessageStyle -Indent '2' -TimeStamp $False -BreadCrumbs $True -FunctionName $True)
  ServerList = @((AtlassianPSServerData -Id 1 -Name 'jira' -Uri 'https://jira.example.com/jira' -Type 'JIRA' -Headers @{

      }),(AtlassianPSServerData -Id 2 -Name 'wiki' -Uri 'https://wiki.example.com/' -Type 'CONFLUENCE' -Headers @{
        'X-Route' = 'blue'
        Authorization = 'Basic x'
      }))
  Extra = @{
    b = 'c'
    a = 1
  }
}
'@

            $settings.Message | Should -BeOfType [AtlassianPS.MessageStyle]
            $settings.Message.Indent | Should -Be 2
            $settings.Message.TimeStamp | Should -BeFalse
            $settings.ServerList | Should -HaveCount 2
            $settings.ServerList[0].Uri | Should -Be 'https://jira.example.com/jira'
            $settings.ServerList[1].Type | Should -Be 'Confluence'
            @($settings.ServerList[1].Headers.Keys) | Should -Be 'X-Route'
            $settings.Extra.a | Should -Be 1
        }

        It 'treats an empty file as no settings' {
            (Read-SettingText '').Count | Should -Be 0
            (Read-SettingText "# only a comment`n").Count | Should -Be 0
        }

        It 'loads a file with a byte order mark, as Windows PowerShell writes it' {
            $file = Join-Path $TestDrive 'bom.psd1'
            [IO.File]::WriteAllText($file, "@{ A = 'M$([Char]0xFC)nchen' }", [Text.UTF8Encoding]::new($true))

            (Import-ConfigurationFile -Path $file).A | Should -BeExactly "M$([Char]0xFC)nchen"
        }

        It 'rejects bytes that are not UTF-8, <Name> a byte order mark' -ForEach @(
            @{ Name = 'without'; Mark = @() }
            @{ Name = 'with'; Mark = 0xEF, 0xBB, 0xBF }
        ) {
            $file = Join-Path $TestDrive 'ansi.psd1'
            [IO.File]::WriteAllBytes($file, [Byte[]]($Mark + [Text.Encoding]::GetEncoding('iso-8859-1').GetBytes("@{ A = 'M$([Char]0xFC)nchen' }")))

            { Import-ConfigurationFile -Path $file } | Should -Throw '*ansi.psd1*'
        }

        It 'names the file and line of a syntax error' {
            { Read-SettingText "@{`nA = " } | Should -Throw '*Configuration.psd1*line 2*'
        }

        It 'rejects a file that is not one hashtable' -ForEach "'text'", "@{ A = 1 }`n@{ B = 2 }", 'begin { @{ A = 1 } }', "param(`$X)`n@{ A = 1 }" {
            { Read-SettingText $_ } | Should -Throw '*must contain one hashtable*'
        }
    }
}
