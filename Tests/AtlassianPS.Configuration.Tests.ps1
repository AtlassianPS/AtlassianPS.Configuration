#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "General project validation" -Tag Build {
    BeforeAll {
        . "$PSScriptRoot/Helpers/TestTools.ps1"
        $script:moduleToTest = Initialize-TestEnvironment

        Remove-Module $env:BHProjectName -ErrorAction SilentlyContinue
        $script:manifest = Test-ModuleManifest -Path $script:moduleToTest -ErrorAction Stop -WarningAction SilentlyContinue

        $script:manifestData = Import-PowerShellDataFile -Path $env:BHManifestToTest
    }

    It "passes Test-ModuleManifest" {
        { Test-ModuleManifest -Path $env:BHManifestToTest -ErrorAction Stop } | Should -Not -Throw
    }

    It "imports '$env:BHProjectName' cleanly" {
        { Import-Module $script:moduleToTest -ErrorAction Stop } | Should -Not -Throw

        $module = Get-Module $env:BHProjectName
        $module | Should -BeOfType [PSModuleInfo]
    }

    It "asks for a fresh session when the types of an older version are loaded" {
        $runner = Join-Path $TestDrive 'older-types.ps1'
        Set-Content $runner @'
param($Manifest)
Add-Type 'namespace AtlassianPS { public class ServerData {} public class Connection {} public class HeadersTransformationAttribute {} }' -WarningAction SilentlyContinue
try { Import-Module $Manifest -ErrorAction Stop }
catch { "$_" }
'@
        $engine = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName

        & $engine -NoLogo -NonInteractive -NoProfile -File $runner $script:moduleToTest | Should -BeLike '*Start a fresh PowerShell session*'
    }

    It "has public functions" {
        Import-Module $script:moduleToTest
        (Get-Command -Module $env:BHProjectName | Measure-Object).Count | Should -BeGreaterThan 0
    }

    It "uses the correct root module" {
        $manifest.RootModule | Should -Be 'AtlassianPS.Configuration.psm1'
    }

    It "uses the correct guid" {
        $manifest.Guid | Should -Be 'f946e1f7-ed4f-43da-aa24-6d57a25117cb'
    }

    It "uses a valid version" {
        $manifest.Version | Should -Not -BeNullOrEmpty
        [Version]$manifest.Version | Should -BeOfType [Version]
    }

    It "requires no other module" {
        $manifestData.RequiredModules | Should -BeNullOrEmpty
    }

    It "module is imported with default prefix" {
        $prefix = $manifestData.DefaultCommandPrefix

        Import-Module $env:BHManifestToTest -Force -ErrorAction Stop
        (Get-Command -Module $env:BHProjectName -CommandType Function).Name | ForEach-Object {
            $_ | Should -Match "\-$prefix"
        }
    }

    It "module is imported with custom prefix" {
        $prefix = "Test"

        Import-Module $env:BHManifestToTest -Prefix $prefix -Force -ErrorAction Stop
        (Get-Command -Module $env:BHProjectName -CommandType Function).Name | ForEach-Object {
            $_ | Should -Match "\-$prefix"
        }
    }
}
