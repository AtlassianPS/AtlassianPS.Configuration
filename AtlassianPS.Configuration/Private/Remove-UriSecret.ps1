function Remove-UriSecret {
    <#
    .SYNOPSIS
        Get a copy of a URI without user information, query and fragment.

    .DESCRIPTION
        A URI without a scheme is returned as it is.
        Versions before 0.2.6 saved such addresses.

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

    if (-not $Uri.IsAbsoluteUri) { return $Uri }

    $builder = [UriBuilder]::new($Uri)
    $builder.UserName = ''
    $builder.Password = ''
    $builder.Query = ''
    $builder.Fragment = ''
    $builder.Uri
}
