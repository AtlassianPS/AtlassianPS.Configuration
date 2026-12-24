#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe "Write-DebugMessage" -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        $script:moduleToTest = Initialize-TestEnvironment
        Import-Module $script:moduleToTest
    }

    It "honors a caller's debug switch across the module boundary" {
        function Invoke-ExternalDebugMessage {
            [CmdletBinding()]
            param([Switch] $Suppress)

            if ($Suppress) {
                Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters -Cmdlet $PSCmdlet -Debug:$false
            }
            else {
                Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters -Cmdlet $PSCmdlet
            }
        }

        (Invoke-ExternalDebugMessage -Debug 5>&1 | Out-String) | Should -Match 'PSBoundParameters:'
        Invoke-ExternalDebugMessage -Debug -Suppress 5>&1 | Should -BeNullOrEmpty
    }

    It "names the parameter set that PowerShell selected for the piped input" {
        function Invoke-ExternalParameterSet {
            [CmdletBinding(DefaultParameterSetName = 'ByName')]
            param(
                [Parameter(ValueFromPipeline, ParameterSetName = 'ById')] [Int] $Id,
                [Parameter(ValueFromPipeline, ParameterSetName = 'ByDate')] [DateTime] $Date,
                [Parameter(ParameterSetName = 'ByName')] [String] $Name
            )

            process { Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters }
        }

        $messages = (Invoke-ExternalParameterSet -Name x -Debug 5>&1), (7 | Invoke-ExternalParameterSet -Debug 5>&1), ([DateTime]::Now | Invoke-ExternalParameterSet -Debug 5>&1)

        $messages[0].Message | Should -Match 'PSBoundParameters: \(parameter set ByName\)'
        $messages[1].Message | Should -Match 'PSBoundParameters: \(parameter set ById\)'
        $messages[2].Message | Should -Match 'PSBoundParameters: \(parameter set ByDate\)'
    }

    It "names no parameter set for a caller that has none" {
        function Invoke-ExternalWithoutSet {
            [CmdletBinding()]
            param([String] $Name)

            Write-AtlassianDebugMessage -BoundParameters $PSBoundParameters
        }

        (Invoke-ExternalWithoutSet -Name x -Debug 5>&1).Message | Should -Not -Match 'parameter set'
    }

    Context "external caller without -Cmdlet" {
        BeforeAll {
            function Invoke-ExternalPlainDebugMessage {
                [CmdletBinding()]
                param([Switch] $BreakPoint)

                Write-AtlassianDebugMessage 'plain-message' -BreakPoint:$BreakPoint
            }
        }

        It "writes when the caller has -Debug" {
            (Invoke-ExternalPlainDebugMessage -Debug 5>&1 | Out-String) | Should -Match 'plain-message'
        }

        It "names the caller" {
            (Invoke-ExternalPlainDebugMessage -Debug 5>&1 | Out-String) | Should -Match '\[Invoke-ExternalPlainDebugMessage\]'
        }

        It "stays silent without -Debug" {
            Invoke-ExternalPlainDebugMessage 5>&1 | Should -BeNullOrEmpty
        }

        It "honors the caller's -Debug:`$false over a debug-enabled session" {
            $DebugPreference = 'Continue'

            Invoke-ExternalPlainDebugMessage -Debug:$false 5>&1 | Should -BeNullOrEmpty
        }

        It "keeps the caller's debug preference for a breakpoint" {
            # Without -BreakPoint the writer would lower Stop to Continue; Stop proves the preference passed through.
            $DebugPreference = 'Stop'

            { Invoke-ExternalPlainDebugMessage 5>$null } | Should -Not -Throw
            { Invoke-ExternalPlainDebugMessage -BreakPoint 5>$null } | Should -Throw
        }
    }

    InModuleScope "AtlassianPS.Configuration" {
        #region Mocking
        #endregion Mocking

        #region Arrange
        #endregion Arrange

        Context "Sanity checking" {
            BeforeAll {
                $script:command = Get-Command -Name Write-DebugMessage
            }

            It "has a [String] -Message parameter" {
                $command.Parameters.ContainsKey("Message")
                $command.Parameters["Message"].ParameterType | Should -Be "String"
            }

            It "has a [Switch] -BreakPoint parameter" {
                $command.Parameters.ContainsKey("BreakPoint")
                $command.Parameters["BreakPoint"].ParameterType | Should -Be "Switch"
            }

            It "has a [System.Management.Automation.PSCmdlet] -Cmdlet parameter" {
                $command.Parameters.ContainsKey("Cmdlet")
                $command.Parameters["Cmdlet"].ParameterType | Should -Be "System.Management.Automation.PSCmdlet"
            }
        }

        Context "Behavior checking" {
            It "skips redaction and formatting when explicitly suppressed" {
                Mock Protect-BoundParameter { throw 'Unexpected redaction' }
                Mock Format-MessageStyle { throw 'Unexpected formatting' }

                Write-DebugMessage -BoundParameters @{ ApiToken = 'sentinel-token' } -Debug:$false 5>&1 | Should -BeNullOrEmpty

                Should -Invoke Protect-BoundParameter -Times 0 -Exactly
                Should -Invoke Format-MessageStyle -Times 0 -Exactly
            }

            It "keeps positional message and cmdlet arguments compatible" {
                function Invoke-PositionalDebugMessage {
                    [CmdletBinding()]
                    param()

                    Write-DebugMessage 'positional-message' $PSCmdlet
                }

                $output = Invoke-PositionalDebugMessage -Debug 5>&1 | Out-String

                $output | Should -Match 'positional-message'
            }

            It "accepts pipeline messages without sanitizing arbitrary text" {
                $output = 'sentinel-message', 'second-message' | Write-DebugMessage -Debug 5>&1

                @($output).Count | Should -Be 2
                ($output | Out-String) | Should -Match 'sentinel-message'
                ($output | Out-String) | Should -Match 'second-message'
            }

            It "honors an explicit false Debug switch inside a debug-enabled caller" {
                function Invoke-QuietDebugMessage {
                    [CmdletBinding()]
                    param()

                    Write-DebugMessage -Message 'suppressed-message' -Debug:$false
                }

                Invoke-QuietDebugMessage -Debug 5>&1 | Should -BeNullOrEmpty
            }

            It "retains parameter values without exposing authentication or request payloads" {
                $password = [SecureString]::new()
                foreach ($character in 'sentinel-credential'.ToCharArray()) { $password.AppendChar($character) }
                $parameters = @{
                    Key                 = 'TEST-1'
                    ApiToken            = 'sentinel-token'
                    PersonalAccessToken = 'sentinel-pat'
                    Password            = 'sentinel-password'
                    Credential          = [PSCredential]::new('sentinel-user', $password)
                    SecretValue         = 'sentinel-secret'
                    Headers             = @{ Authorization = 'sentinel-header' }
                    Body                = 'sentinel-body'
                    GetParameter        = @{ token = 'sentinel-query' }
                    Uri                 = [Uri]'https://sentinel-user:sentinel-password@example.com/path?token=sentinel-uri'
                    RelativeUri         = [Uri]'/rest/api/2/issue?token=sentinel-relative'
                }

                $output = Write-DebugMessage -BoundParameters $parameters -Debug 5>&1 | Out-String

                $output | Should -Match 'PSBoundParameters:'
                $output | Should -Match 'TEST-1'
                $output | Should -Match 'https://example.com/path'
                $output | Should -Match '/rest/api/2/issue'
                $output | Should -Match '\[REDACTED\]'
                $output | Should -Not -Match 'sentinel-'
                $parameters.ApiToken | Should -Be 'sentinel-token'
                $parameters.Uri.UserInfo | Should -Be 'sentinel-user:sentinel-password'
            }

            It "writes every header name on the debug stream without other header values" {
                $headers = [Ordered]@{ Accept = 'application/json'; Authorization = 'sentinel-authorization' }
                1..20 | ForEach-Object { $headers["X-Routing-Header-With-A-Long-Name-$_"] = "sentinel-$_" }

                $records = Write-DebugMessage -BoundParameters @{ Headers = $headers } -Debug 5>&1
                $message = ($records | ForEach-Object Message) -join "`n"

                $records | Should -BeOfType [System.Management.Automation.DebugRecord]
                $message | Should -Match "(?m)^\s*Headers: @\{Accept='application/json'; Authorization=\[REDACTED\]; "
                foreach ($name in $headers.Keys) { $message | Should -Match "[{ ]$name[=']" }
                $message | Should -Not -Match 'sentinel-'
                $headers.PSBase.Count | Should -Be 22
            }

            It "writes debug output and preserves debug preference" {
                $originalPreference = $DebugPreference
                $DebugPreference = 'Continue'

                try {
                    $debugOutput = Write-DebugMessage -Message 'debug-message' 5>&1

                    $DebugPreference | Should -Be 'Continue'
                    ($debugOutput | Out-String) | Should -Match 'debug-message'
                }
                finally {
                    $DebugPreference = $originalPreference
                }
            }

            It "honors message style breadcrumbs and indentation" {
                $originalPreference = $DebugPreference
                $originalMessageStyle = $script:Configuration["Message"]
                $DebugPreference = 'Continue'
                $script:Configuration["Message"] = [AtlassianPS.MessageStyle]::new(2, $false, $true, $false)

                try {
                    function Invoke-TestWriteDebugMessage {
                        [CmdletBinding()]
                        param()

                        Write-DebugMessage -Message 'crumb-message'
                    }

                    $debugOutput = (Invoke-TestWriteDebugMessage 5>&1 | Out-String)

                    $debugOutput | Should -Match '(?s)\[.*>.*\]:'
                    $debugOutput | Should -Match '\s{2}crumb-message'
                }
                finally {
                    $script:Configuration["Message"] = $originalMessageStyle
                    $DebugPreference = $originalPreference
                }
            }

            It "uses the caller command name for function-name formatting" {
                $originalPreference = $DebugPreference
                $originalMessageStyle = $script:Configuration["Message"]
                $DebugPreference = 'Continue'
                $script:Configuration["Message"] = [AtlassianPS.MessageStyle]::new(0, $false, $false, $true)

                try {
                    function Invoke-TestWriteDebugMessageFunctionName {
                        [CmdletBinding()]
                        param()

                        Write-DebugMessage -Message 'function-name-message'
                    }

                    $debugOutput = (Invoke-TestWriteDebugMessageFunctionName 5>&1 | Out-String)

                    $debugOutput | Should -Match '\[Invoke-TestWriteDebugMessageFunctionName\] function-name-message'
                }
                finally {
                    $script:Configuration["Message"] = $originalMessageStyle
                    $DebugPreference = $originalPreference
                }
            }
        }
    }
}
