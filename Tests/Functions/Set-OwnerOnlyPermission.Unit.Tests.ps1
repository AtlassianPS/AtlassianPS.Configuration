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

        It 'removes the access rules that macOS inherits from the folder' -Skip:(-not $IsMacOS) {
            $folder = New-Item -Path (Join-Path $TestDrive 'shared') -ItemType Directory
            /bin/chmod +a 'everyone allow read,search,file_inherit,directory_inherit' $folder
            $file = New-Item -Path (Join-Path $folder 'file') -ItemType File
            (/bin/ls -le $file) -join ' ' | Should -Match 'everyone'

            Set-OwnerOnlyPermission -Path $file -Mode 600
            Set-OwnerOnlyPermission -Path $folder -Mode 700

            (/bin/ls -le $file) -join ' ' | Should -Not -Match 'everyone'
            (/bin/ls -lde $folder) -join ' ' | Should -Not -Match 'everyone'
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
            { Set-OwnerOnlyPermission -Path (Join-Path $TestDrive 'missing') -Mode 600 2> $null } | Should -Throw 'Cannot *missing*'
        }

        It 'fails when chmod succeeds but changes nothing' {
            $file = New-Item -Path (Join-Path $TestDrive 'share') -ItemType File
            chmod 644 $file
            Mock chmod { $global:LASTEXITCODE = 0 }

            { Set-OwnerOnlyPermission -Path $file -Mode 600 } | Should -Throw 'Cannot restrict*'
        }

        It 'restricts the target of a linked folder' {
            $target = New-Item -Path (Join-Path $TestDrive 'dotfiles') -ItemType Directory
            chmod 755 $target
            $link = Join-Path $TestDrive '.linked'
            ln -s $target $link

            Set-OwnerOnlyPermission -Path $link -Mode 700

            (Get-Item -LiteralPath $target).UnixMode | Should -Be 'drwx------'
        }

        It 'checks the folder that chmod changes when a link leads through another link' {
            $null = New-Item -Path (Join-Path $TestDrive 'real/nest'), (Join-Path $TestDrive 'real/folder'), (Join-Path $TestDrive 'home/folder') -ItemType Directory
            chmod 755 (Join-Path $TestDrive 'real/folder')
            chmod 700 (Join-Path $TestDrive 'home/folder')
            ln -s ../real/nest (Join-Path $TestDrive 'home/hop')
            $link = Join-Path $TestDrive 'home/.linked'
            ln -s hop/../folder $link
            Mock chmod { $global:LASTEXITCODE = 0 }

            { Set-OwnerOnlyPermission -Path $link -Mode 700 } | Should -Throw 'Cannot restrict*'
        }

        It 'accepts a folder with the setgid and sticky bits' {
            $folder = New-Item -Path (Join-Path $TestDrive '.group') -ItemType Directory
            chmod 3755 $folder

            { Set-OwnerOnlyPermission -Path $folder -Mode 700 } | Should -Not -Throw
        }
    }
}
