function Remove-SavedCredential {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( ConfirmImpact = 'Low', SupportsShouldProcess = $true )]
    [OutputType( [void] )]
    param(
        [Parameter( Mandatory, Position = 0, ValueFromPipelineByPropertyName )]
        [ValidateNotNullOrEmpty()]
        [String]
        $Name,

        [Parameter( Mandatory, ValueFromPipelineByPropertyName )]
        [ValidateNotNullOrEmpty()]
        [String]
        $Product
    )

    begin {
        Write-Verbose "Function started"
    }

    process {
        Write-DebugMessage -BoundParameters $PSBoundParameters

        $others = @()
        $existing = $null
        foreach ($entry in Import-SavedCredential) {
            if (($entry['Product'] -eq $Product) -and ($entry['Name'] -eq $Name)) { $existing = $entry }
            else { $others += $entry }
        }
        if (-not $existing) {
            $writeErrorSplat = @{
                ExceptionType = "System.ApplicationException"
                Message       = "No $Product credential named '$Name' is saved."
                ErrorId       = "AtlassianPS.SavedCredential.NotFound"
                Category      = "ObjectNotFound"
                TargetObject  = $Name
            }
            WriteError @writeErrorSplat
            return
        }

        if ($PSCmdlet.ShouldProcess("${Product}:$Name", "Remove saved credential")) {
            Export-SavedCredential -Entry $others
        }
    }

    end {
        Write-Verbose "Function ended"
    }
}
