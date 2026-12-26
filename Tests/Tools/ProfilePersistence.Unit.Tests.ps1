#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Profile persistence in a fresh process' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:manifest = Resolve-ModuleSource
        $script:engine = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    }

    It 'saves and loads with no other module available' {
        $runner = Join-Path $TestDrive 'no-modules.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:PSModulePath = Join-Path $PSHOME Modules
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
Add-AtlassianServerConfiguration -Name work -Uri https://jira.example.com -Type Jira
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
if ((Get-AtlassianServerConfiguration -Name work).Uri.Host -ne 'jira.example.com') { throw 'The profile did not load.' }
if (Get-Module Metadata, Configuration) { throw 'A third-party module was loaded.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'no-modules')

        $LASTEXITCODE | Should -Be 0
    }

    It 'saves to the file it loaded after the environment changed' {
        $runner = Join-Path $TestDrive 'moved-root.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
$env:ATLASSIANPS_CONFIGURATION_ROOT = "$Root-other"
Add-AtlassianServerConfiguration -Name work -Uri https://jira.example.com -Type Jira
if (Test-Path "$Root-other") { throw 'The profile was saved to another file.' }
if (-not (Get-ChildItem $Root -Recurse -Filter Configuration.psd1)) { throw 'The profile was not saved.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'moved-root')

        $LASTEXITCODE | Should -Be 0
    }

    It 'round trips apostrophes' {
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

    It 'round trips custom headers' {
        $runner = Join-Path $TestDrive 'header-roundtrip.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
$headers = @{ 'X-Route' = "blue'green"; 'X-Shard' = 7; Keys = 'k'; Values = 'v'; Count = 'c'; "X-O'Brien" = 'o'; '42' = 'n' }
Add-AtlassianServerConfiguration -Name routed -Uri https://jira.example.com -Type Jira -Headers $headers
Add-AtlassianServerConfiguration -Name plain -Uri https://other.example.com -Type Jira
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$routed = Get-AtlassianServerConfiguration -Name routed
# Headers named Keys, Values and Count shadow those members, so the checks go through PSBase and GetEnumerator.
if (-not $routed -or $routed.Headers.PSBase.Count -ne $headers.PSBase.Count) { throw 'Headers did not round trip.' }
foreach ($header in $headers.GetEnumerator()) {
    if ($routed.Headers[$header.Key] -cne [String]$header.Value) { throw "Header $($header.Key) did not round trip." }
}
if (@($routed.Headers.GetEnumerator() | Where-Object { $_.Key -isnot [String] })) { throw 'A header name lost its string type.' }
if ((Get-AtlassianServerConfiguration -Name plain).Headers.Count -ne 0) { throw 'A profile without headers gained some.' }
Set-AtlassianServerConfiguration -Id $routed.Id -Uri https://moved.example.com
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
if ((Get-AtlassianServerConfiguration -Name routed).Headers.Count -ne 0) { throw 'Headers followed the profile to another server.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'header-roundtrip')

        $LASTEXITCODE | Should -Be 0
    }

    It 'loads profiles saved with headers and saves only endpoint settings and safe headers' {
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
$content = (Get-Content -LiteralPath $file.Path -Raw) -replace "(AtlassianPSServerData [^)]*'legacy'[^)]*)", "`$1 -Headers @{ Authorization = 'header-sentinel'; 'X-Route' = 'blue' }"
Set-Content -LiteralPath $file.Path -Value $content
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$legacy = Get-AtlassianServerConfiguration -Name legacy
if ($legacy.Uri.AbsoluteUri -ne 'https://jira.example.com/jira') { throw 'A profile saved with headers did not load.' }
if (@($legacy.Headers.Keys) -join ',' -ne 'X-Route') { throw 'Legacy headers were not filtered.' }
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
if ($stored.Uri.AbsoluteUri -ne 'https://jira.example.com/jira') { throw 'Stored profile kept URI secrets or lost its endpoint.' }
if ($stored.Headers['X-Route'] -ne 'blue') { throw 'A safe legacy header was lost.' }
if (@(Get-AtlassianServerConfiguration).Count -ne $before) { throw 'Valid profiles were lost.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'profile-projection')

        $LASTEXITCODE | Should -Be 0
    }

    It 'loads profiles saved with URI secrets without them' {
        $runner = Join-Path $TestDrive 'legacy-uri.ps1'
        Set-Content $runner @'
param($Manifest, $Root)
$ErrorActionPreference = 'Stop'
$env:ATLASSIANPS_CONFIGURATION_ROOT = $Root
Import-Module $Manifest
Add-AtlassianServerConfiguration -Name legacy -Uri https://jira.example.com:8443/jira -Type Jira -Headers @{ 'X-Route' = 'blue' }
$saved = Get-AtlassianServerConfiguration -Name legacy
# Rewrite the saved URI the way earlier versions stored it.
$file = Get-ChildItem -LiteralPath $Root -File -Recurse | Select-String -Pattern 'https://jira.example.com:8443/jira' -SimpleMatch -List
$content = (Get-Content -LiteralPath $file.Path -Raw).Replace(
    'https://jira.example.com:8443/jira',
    'https://profile-user:password-sentinel@jira.example.com:8443/jira?token=query-sentinel#fragment-sentinel')
Set-Content -LiteralPath $file.Path -Value $content
Remove-Module AtlassianPS.Configuration -Force
Import-Module $Manifest
$legacy = Get-AtlassianServerConfiguration -Name legacy
if ($legacy.Uri.AbsoluteUri -cne 'https://jira.example.com:8443/jira') { throw 'Loaded URI kept secrets or lost its endpoint.' }
if ($legacy.Id -ne $saved.Id -or $legacy.Type -ne 'Jira' -or $legacy.Headers['X-Route'] -cne 'blue') { throw 'Loading lost profile fields.' }
if ((Get-AtlassianServerConfiguration | Out-String) -match 'sentinel') { throw 'Displayed profiles show URI secrets.' }
'@
        & $script:engine -NoLogo -NonInteractive -NoProfile -File $runner $script:manifest (Join-Path $TestDrive 'legacy-uri')

        $LASTEXITCODE | Should -Be 0
    }
}
