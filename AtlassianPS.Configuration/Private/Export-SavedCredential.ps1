function Export-SavedCredential {
    <#
    .SYNOPSIS
        Write the entries of the credentials file.

    .DESCRIPTION
        On Linux and macOS, only the user can open the folder and the file.
        Nothing is written if these permissions cannot be set.

    .EXAMPLE
        Export-SavedCredential -Entry $entries

        Replaces the content of the file with these entries.
    #>
    [CmdletBinding()]
    param(
        [Parameter( Mandatory )]
        [AllowEmptyCollection()]
        [Hashtable[]]
        $Entry
    )

    # The calling command has already asked for confirmation.
    $folder = Split-Path $script:CredentialFile
    $null = New-Item -Path $folder -ItemType Directory -Force -Confirm:$false -ErrorAction Stop
    if ($IsLinux -or $IsMacOS) { Set-OwnerOnlyPermission -Path $folder -Mode 700 }

    if (-not (Test-Path -LiteralPath $script:CredentialFile)) {
        $null = New-Item -Path $script:CredentialFile -ItemType File -Confirm:$false -ErrorAction Stop
    }
    if ($IsLinux -or $IsMacOS) { Set-OwnerOnlyPermission -Path $script:CredentialFile -Mode 600 }

    $text = ConvertTo-ConfigurationText -InputObject @{ Credentials = $Entry }
    Set-Content -LiteralPath $script:CredentialFile -Value $text -Encoding UTF8 -Confirm:$false -ErrorAction Stop
}
