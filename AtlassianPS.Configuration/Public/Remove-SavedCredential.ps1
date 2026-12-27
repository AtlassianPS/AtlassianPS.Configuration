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

    process {
        Write-DebugMessage -BoundParameters $PSBoundParameters

        $saved = @(Import-SavedCredential)
        $remaining = @($saved | Where-Object { $_['Product'] -ne $Product -or $_['Name'] -ne $Name })
        if ($remaining.Count -eq $saved.Count) {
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
            Export-SavedCredential -Entry $remaining
        }
    }
}
