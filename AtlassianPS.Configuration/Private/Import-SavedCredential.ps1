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

    # The next save would drop everything that cannot be understood.
    $content = Import-ConfigurationFile -Path $script:CredentialFile
    if (-not $content.ContainsKey('Credentials')) { throw "Cannot read credentials file '$script:CredentialFile': it has no list named Credentials." }

    foreach ($entry in $content['Credentials']) {
        # A failed -as leaves no error with the address in $Error.
        $uri = if ($entry -is [Hashtable]) { $entry['Uri'] -as [Uri] }
        $isEndpoint = ($uri.Scheme -in 'http', 'https') -and -not ($uri.UserInfo -or $uri.Query -or $uri.Fragment)
        if (-not $isEndpoint -or -not $entry['Product'] -or -not $entry['Name']) {
            throw "Cannot read credentials file '$script:CredentialFile': it holds an entry without a product, name or valid address."
        }
        $entry
    }
}
