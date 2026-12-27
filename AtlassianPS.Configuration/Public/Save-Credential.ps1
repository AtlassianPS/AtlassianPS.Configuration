function Save-Credential {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding( ConfirmImpact = 'Low', SupportsShouldProcess = $true )]
    [OutputType( [void] )]
    param(
        [Parameter( Mandatory, Position = 0, ValueFromPipeline )]
        [AtlassianPS.Connection]
        $Connection
    )

    begin {
        Write-Verbose "Function started"
    }

    process {
        Write-DebugMessage -BoundParameters $PSBoundParameters

        # Only a registered connection has a credential that the product accepted.
        if (($Connection.State -ne 'Active') -or ($Connection.AuthenticationMode -eq 'Anonymous')) {
            $writeErrorSplat = @{
                ExceptionType = "System.ArgumentException"
                Message       = "The connection '$($Connection.Name)' is not active or has no credential to save."
                ErrorId       = "AtlassianPS.SavedCredential.NothingToSave"
                Category      = "InvalidArgument"
                TargetObject  = $Connection
            }
            WriteError @writeErrorSplat
            return
        }

        $others = @()
        $existing = $null
        foreach ($entry in Import-SavedCredential) {
            if (($entry['Product'] -eq $Connection.Product) -and ($entry['Name'] -eq $Connection.Name)) { $existing = $entry }
            else { $others += $entry }
        }
        if ($existing -and ([Uri]$existing['Uri'] -ne $Connection.Uri)) {
            $writeErrorSplat = @{
                ExceptionType = "System.InvalidOperationException"
                Message       = "A $($Connection.Product) credential named '$($Connection.Name)' is already saved for $($existing['Uri']). Connect with another name, or remove the saved credential first."
                ErrorId       = "AtlassianPS.SavedCredential.NameInUse"
                Category      = "ResourceExists"
                TargetObject  = $Connection
            }
            WriteError @writeErrorSplat
            return
        }

        if ($PSCmdlet.ShouldProcess("$Connection", "Save credential to $script:CredentialFile")) {
            $secret = $Connection.GetSecret()
            try {
                $entry = @{
                    Product            = $Connection.Product
                    Name               = $Connection.Name
                    Uri                = $Connection.Uri.AbsoluteUri
                    AuthenticationMode = $Connection.AuthenticationMode
                    Username           = $Connection.AuthenticationUsername
                    # Plain text for the reader, so that one secret that cannot be decrypted does not block the others.
                    Encrypted          = -not ($IsLinux -or $IsMacOS)
                    Secret             = ConvertFrom-SecureString -SecureString $secret -ErrorAction Stop
                }
            }
            finally { $secret.Dispose() }

            Export-SavedCredential -Entry ($others + $entry)
            if ($IsLinux -or $IsMacOS) {
                Write-Warning "The credential is saved without encryption in $script:CredentialFile. Only your user account can open the file."
            }
        }
    }

    end {
        Write-Verbose "Function ended"
    }
}
