#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Profile persistence in a fresh process' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:manifest = Resolve-ModuleSource
        $script:engine = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    }

    It 'round trips apostrophes through actual Configuration metadata storage' {
        $runner = Join-Path $TestDrive 'profile-roundtrip.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
$null = Add-AtlassianServerConfiguration -Name "O'Brien" -Uri https://jira.example.com -Type Jira
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$profile = Get-AtlassianServerConfiguration -Name "O'Brien"
if (-not $profile -or $profile.Name -cne "O'Brien" -or $profile.Uri.Host -ne 'jira.example.com') { exit 1 }
exit 0
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'profiles')

        $LASTEXITCODE | Should -Be 0
    }

    It 'loads profiles saved with headers and saves only endpoint settings' {
        $runner = Join-Path $TestDrive 'profile-projection.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
Add-AtlassianServerConfiguration -Name legacy -Uri https://jira.example.com/jira -Type Jira
Add-AtlassianServerConfiguration -Name other -Uri https://other.example.com -Type Jira
# Rewrite the saved entry the way 0.2.x stored it, with its headers.
$file = Get-ChildItem -LiteralPath $Root -File -Recurse | Select-String -Pattern "AtlassianPSServerData .*'legacy'" -List
$content = (Get-Content -LiteralPath $file.Path -Raw) -replace "(AtlassianPSServerData [^)]*'legacy'[^)]*)", "`$1 -Headers @{ Authorization = 'header-sentinel' }"
Set-Content -LiteralPath $file.Path -Value $content
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$legacy = Get-AtlassianServerConfiguration -Name legacy
if ($legacy.Uri.AbsoluteUri -ne 'https://jira.example.com/jira') { throw 'A profile saved with headers did not load.' }
$legacy.Uri = [Uri]'https://profile-user:password-sentinel@jira.example.com/jira?token=query-sentinel#fragment'
Set-AtlassianConfiguration -Name Message -Value (Get-AtlassianConfiguration -Name Message -ValueOnly)
if ($legacy.Uri.UserInfo -notmatch 'password-sentinel') { throw 'Saving changed the live profile.' }
$saved = (Get-ChildItem -LiteralPath $Root -File -Recurse | Get-Content -Raw) -join ''
if ($saved -match 'header-sentinel|password-sentinel|query-sentinel') { throw 'Secret fields were persisted.' }
$before = @(Get-AtlassianServerConfiguration).Count
try {
    Add-AtlassianServerConfiguration -Name invalid -Uri 'https://jira.example.com?token=value' -Type Jira
    throw 'Invalid endpoint was accepted.'
}
catch [System.Management.Automation.ParameterBindingException] { }
if (@(Get-AtlassianServerConfiguration).Count -ne $before) { throw 'Rejected profile changed live state.' }
try {
    Set-AtlassianServerConfiguration -Id $legacy.Id -Uri 'https://jira.example.com#fragment'
    throw 'Invalid endpoint update was accepted.'
}
catch [System.Management.Automation.ParameterBindingException] { }
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$stored = Get-AtlassianServerConfiguration -Name legacy
if ($stored.Uri.AbsoluteUri -ne 'https://jira.example.com/jira') { throw 'Stored profile did not contain only endpoint settings.' }
if (@(Get-AtlassianServerConfiguration).Count -ne $before) { throw 'Valid profiles were lost.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'profile-projection')

        $LASTEXITCODE | Should -Be 0
    }
}
