function Write-DebugMessage {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( DefaultParameterSetName = 'Message' )]
    param(
        [Parameter( Position = 0, ValueFromPipeline, ParameterSetName = 'Message' )]
        [String]
        $Message,

        [Parameter( Mandatory, ParameterSetName = 'BoundParameters' )]
        [System.Collections.IDictionary]
        $BoundParameters,

        [Parameter()]
        [Switch]
        $BreakPoint,

        [Parameter( Position = 1, ParameterSetName = 'Message' )]
        [Parameter( ParameterSetName = 'BoundParameters' )]
        [ValidateNotNullOrEmpty()]
        [System.Management.Automation.PSCmdlet]
        $Cmdlet = $(
            try {
                (Get-Variable -Scope 1 -Name PSCmdlet -ErrorAction Stop).Value
            }
            catch {
                # A caller in another module is not a parent scope, but GetVariableValue reads its variables.
                $PSCmdlet.GetVariableValue('PSCmdlet', $PSCmdlet)
            }
        )
    )

    begin {
        Import-MqcnAlias -Alias "WriteDebug" -Command "Microsoft.PowerShell.Utility\Write-Debug"
        $oldDebugPreference = $DebugPreference
        if (-not $PSBoundParameters.ContainsKey('Debug')) {
            # Preference variables do not cross module boundaries, so a caller's -Debug would not reach this scope.
            # GetVariableValue reads them from the caller's scope, as compiled cmdlets do.
            $DebugPreference = $PSCmdlet.GetVariableValue('DebugPreference', $DebugPreference)
        }
        if (-not $BreakPoint -and $DebugPreference -ne 'SilentlyContinue') {
            $DebugPreference = 'Continue'
        }
    }

    process {
        if ($DebugPreference -eq 'SilentlyContinue') { return }

        if ($PSCmdlet.ParameterSetName -eq 'BoundParameters') {
            $parameters = Protect-BoundParameter -BoundParameters $BoundParameters
            # One line per parameter: a table cuts or drops values to fit the console width.
            $lines = foreach ($entry in $parameters.GetEnumerator()) { "    $($entry.Key): $($entry.Value)" }
            $parameterSet = if ($Cmdlet -ne $PSCmdlet -and $Cmdlet.ParameterSetName -ne '__AllParameterSets') { " (parameter set $($Cmdlet.ParameterSetName))" }
            $Message = @("PSBoundParameters:$parameterSet") + $lines -join [Environment]::NewLine
        }

        Format-MessageStyle -Message $Message -Cmdlet $Cmdlet | ForEach-Object { WriteDebug $_ }
    }

    end {
        $DebugPreference = $oldDebugPreference
    }
}
