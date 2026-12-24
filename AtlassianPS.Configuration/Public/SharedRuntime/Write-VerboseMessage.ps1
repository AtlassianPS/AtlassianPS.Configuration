function Write-VerboseMessage {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( DefaultParameterSetName = 'Message' )]
    param(
        [Parameter( Mandatory, Position = 0, ValueFromPipeline, ParameterSetName = 'Message' )]
        [String]
        $Message,

        [Parameter( Mandatory, ParameterSetName = 'BoundParameters' )]
        [System.Collections.IDictionary]
        $BoundParameters,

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
        Import-MqcnAlias -Alias "WriteVerbose" -Command "Microsoft.PowerShell.Utility\Write-Verbose"
        if (-not $PSBoundParameters.ContainsKey('Verbose')) {
            # Preference variables do not cross module boundaries, so a caller's -Verbose would not reach this scope.
            # GetVariableValue reads them from the caller's scope, as compiled cmdlets do.
            $VerbosePreference = $PSCmdlet.GetVariableValue('VerbosePreference', $VerbosePreference)
        }
    }

    process {
        if ($VerbosePreference -in 'SilentlyContinue', 'Ignore') { return }

        if ($PSCmdlet.ParameterSetName -eq 'BoundParameters') {
            $parameters = Protect-BoundParameter -BoundParameters $BoundParameters
            # One line per parameter: a table cuts or drops values to fit the console width.
            $lines = foreach ($entry in $parameters.GetEnumerator()) { "    $($entry.Key): $($entry.Value)" }
            $parameterSet = if ($Cmdlet -ne $PSCmdlet -and $Cmdlet.ParameterSetName -ne '__AllParameterSets') { " (parameter set $($Cmdlet.ParameterSetName))" }
            $Message = @("PSBoundParameters:$parameterSet") + $lines -join [Environment]::NewLine
        }

        Format-MessageStyle -Message $Message -Cmdlet $Cmdlet | ForEach-Object { WriteVerbose $_ }
    }
}
