function Get-SavedCredential {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding()]
    [OutputType( 'AtlassianPS.SavedCredential' )]
    param(
        [Parameter( Position = 0 )]
        [ValidateNotNullOrEmpty()]
        [String]
        $Name,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [String]
        $Product,

        [Parameter()]
        [AtlassianPS.EndpointTransformation()]
        [Uri]
        $Uri
    )

    begin {
        Write-Verbose "Function started"
    }

    process {
        Write-DebugMessage -BoundParameters $PSBoundParameters

        foreach ($entry in Import-SavedCredential) {
            if ($Name -and ($entry['Name'] -ne $Name)) { continue }
            if ($Product -and ($entry['Product'] -ne $Product)) { continue }
            # Compare the whole address: another site can share the host.
            if ($Uri -and ([Uri]$entry['Uri'] -ne [Uri]$Uri.AbsoluteUri.TrimEnd('/'))) { continue }

            # Windows decrypts only what the same user saved on the same computer; the entry stays visible so that it can be removed.
            $secret = $null
            try {
                # Linux and macOS would return encrypted text as if it were the secret.
                if ($entry['Encrypted'] -and ($IsLinux -or $IsMacOS)) { throw 'The secret was encrypted on Windows.' }
                $secret = ConvertTo-SecureString -String $entry['Secret'] -ErrorAction Stop
            }
            catch { Write-Verbose "The secret of '$($entry['Name'])' cannot be decrypted" }

            [PSCustomObject]@{
                PSTypeName         = 'AtlassianPS.SavedCredential'
                Product            = $entry['Product']
                Name               = $entry['Name']
                Uri                = [Uri]$entry['Uri']
                AuthenticationMode = $entry['AuthenticationMode']
                Username           = $entry['Username']
                Secret             = $secret
            }
        }
    }

    end {
        Write-Verbose "Function ended"
    }
}
