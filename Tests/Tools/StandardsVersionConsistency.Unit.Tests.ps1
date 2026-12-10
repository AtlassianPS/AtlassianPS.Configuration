#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'AtlassianPS.Standards version consistency' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:projectRoot = Resolve-ProjectRoot

        $requirementsPath = Join-Path $script:projectRoot 'Tools/build.requirements.psd1'
        $requirements = Import-PowerShellDataFile -Path $requirementsPath
        $standardsRequirement = $requirements |
            Where-Object ModuleName -EQ 'AtlassianPS.Standards' |
            Select-Object -First 1
        $script:standardsVersion = [string]$standardsRequirement.RequiredVersion
    }

    # Renovate moves the workflow pins and the build pin in one pull request,
    # but the GitHub tag and the Gallery release can clear the release-age wait on different days,
    # so a pull request can arrive with only one of them moved.
    It 'pins every Standards workflow dependency to one commit of the released build dependency' {
        $workflowRoot = Join-Path $script:projectRoot '.github/workflows'
        $matches = foreach ($workflow in Get-ChildItem $workflowRoot -Filter '*.yml') {
            $content = Get-Content -LiteralPath $workflow.FullName -Raw
            [regex]::Matches(
                $content,
                'AtlassianPS/AtlassianPS\.Standards/[^\s@]+@(?<ref>\S+)(?:[^\S\r\n]+#[^\S\r\n]+v(?<version>\S+))?'
            )
        }

        @($matches).Count | Should -BeGreaterThan 0
        foreach ($match in $matches) {
            $match.Groups['ref'].Value | Should -Match '^[0-9a-f]{40}$' -Because $match.Value
            $match.Groups['version'].Value | Should -Be $script:standardsVersion -Because $match.Value
        }
        @($matches | ForEach-Object { $_.Groups['ref'].Value } | Select-Object -Unique).Count |
            Should -Be 1
    }

    It 'grants the shared release workflow issue read access' {
        $workflow = Get-Content (Join-Path $script:projectRoot '.github/workflows/continuous_release.yml') -Raw

        $workflow | Should -Match 'issues:\s+read'
        $workflow | Should -Match 'prerelease_branch:'
        $workflow | Should -Match 'prerelease-branch: \$\{\{ inputs.prerelease_branch \}\}'
        $workflow | Should -Match 'workflows/module_release\.yml@[0-9a-f]{40}'
    }

    It 'reads the Standards version from build.requirements in setup' {
        $setupScript = Get-Content (Join-Path $script:projectRoot 'Tools/setup.ps1') -Raw

        $setupScript | Should -Match '\$buildRequirements\s*=\s*Import-PowerShellDataFile'
        $setupScript | Should -Match '-RequiredVersion\s+\$standardsVersion'
        $setupScript | Should -Match 'Install-AtlassianPSDependencyRequirement'
        $setupScript | Should -Not -Match "Install-Module -Name 'Configuration'"
    }

    It 'loads Standards and Pester in the build script at the versions pinned in build.requirements' {
        $buildScript = Get-Content (Join-Path $script:projectRoot 'AtlassianPS.Configuration.build.ps1') -Raw

        $buildScript | Should -Match "Import-Module AtlassianPS\.Standards -RequiredVersion \(Get-BuildRequirementVersion -ModuleName 'AtlassianPS\.Standards'\)"
        $buildScript | Should -Match "Import-Module Pester -RequiredVersion \(Get-BuildRequirementVersion -ModuleName 'Pester'\)"
        $buildScript | Should -Not -Match '#requires[^\r\n]+AtlassianPS\.Standards'
    }
}
