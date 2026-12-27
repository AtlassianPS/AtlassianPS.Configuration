#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Set-OwnerOnlyPermission' -Tag Unit -Skip:(-not ($IsLinux -or $IsMacOS)) {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        It 'removes the access of other users' {
            $file = New-Item -Path (Join-Path $TestDrive 'a file') -ItemType File
            chmod 666 $file

            Set-OwnerOnlyPermission -Path $file -Mode 600

            (Get-Item -LiteralPath $file).UnixMode | Should -Be '-rw-------'
        }

        It 'fails when chmod cannot start, whatever the error preference' {
            $file = New-Item -Path (Join-Path $TestDrive 'other') -ItemType File
            $ErrorActionPreference = 'Continue'
            $path = $env:PATH
            try {
                $env:PATH = ''
                { Set-OwnerOnlyPermission -Path $file -Mode 600 } | Should -Throw '*chmod*'
            }
            finally { $env:PATH = $path }
        }

        It 'fails when the permissions cannot be set' {
            { Set-OwnerOnlyPermission -Path (Join-Path $TestDrive 'missing') -Mode 600 2> $null } | Should -Throw 'Cannot restrict*'
        }
    }
}
