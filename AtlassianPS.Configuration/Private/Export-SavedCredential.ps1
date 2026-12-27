function Export-SavedCredential {
    <#
    .SYNOPSIS
        Write the entries of the credentials file.

    .DESCRIPTION
        Writes a new file and then replaces the old one with it, so a failure leaves the old one as it was.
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

    $newFile = "$script:CredentialFile.$([Guid]::NewGuid())"
    try {
        $null = New-Item -Path $newFile -ItemType File -Confirm:$false -ErrorAction Stop
        if ($IsLinux -or $IsMacOS) { Set-OwnerOnlyPermission -Path $newFile -Mode 600 }

        $text = ConvertTo-ConfigurationText -InputObject @{ Credentials = $Entry }
        Set-Content -LiteralPath $newFile -Value $text -Encoding UTF8 -Confirm:$false -ErrorAction Stop

        if (Test-Path -LiteralPath $script:CredentialFile) {
            # PowerShell would pass $null as an empty path.
            [IO.File]::Replace($newFile, $script:CredentialFile, [NullString]::Value)
        }
        else { [IO.File]::Move($newFile, $script:CredentialFile) }
    }
    finally {
        if (Test-Path -LiteralPath $newFile) { Remove-Item -LiteralPath $newFile -Confirm:$false }
    }
}
