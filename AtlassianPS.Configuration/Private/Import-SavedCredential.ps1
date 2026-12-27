function Import-SavedCredential {
    <#
    .SYNOPSIS
        Read the entries of the credentials file.

    .DESCRIPTION
        Returns the entries as hashtables with the text of the secret as it was saved.
        Reading the file on every call keeps a file that cannot be read from blocking the import of the module, and sees what other sessions saved.

    .EXAMPLE
        Import-SavedCredential

        Returns one hashtable per saved credential, or nothing without a file.
    #>
    [CmdletBinding()]
    [OutputType([Hashtable])]
    param()

    if (-not (Test-Path -LiteralPath $script:CredentialFile)) { return }

    foreach ($entry in (Import-ConfigurationFile -Path $script:CredentialFile)['Credentials']) {
        # The next save would drop an entry that cannot be understood.
        if ($entry -isnot [Hashtable] -or -not $entry['Product'] -or -not $entry['Name'] -or -not $entry['Uri']) {
            throw "Cannot read credentials file '$script:CredentialFile': it holds an entry without a product, name or address."
        }
        $entry
    }
}
