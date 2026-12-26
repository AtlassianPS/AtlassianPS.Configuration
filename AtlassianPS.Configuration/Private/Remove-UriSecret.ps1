function Remove-UriSecret {
    <#
    .SYNOPSIS
        Get a copy of a URI without user information, query and fragment.

    .DESCRIPTION
        Also accepts an address without a scheme, because versions before 0.2.6 saved such servers.

    .EXAMPLE
        Remove-UriSecret -Uri 'https://user:password@jira.example.com/jira?token=value'

        Returns https://jira.example.com/jira
    #>
    [CmdletBinding()]
    [OutputType([Uri])]
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Returns a changed copy.')]
    param(
        [Parameter( Mandatory )]
        [Uri]
        $Uri
    )

    if (-not $Uri.IsAbsoluteUri) { return [Uri]($Uri.OriginalString -replace '[?#].*' -replace '^(//)?[^/]*@', '$1') }

    $builder = [UriBuilder]::new($Uri)
    $builder.UserName = ''
    $builder.Password = ''
    $builder.Query = ''
    $builder.Fragment = ''
    $builder.Uri
}
