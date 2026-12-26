function Remove-UriSecret {
    <#
    .SYNOPSIS
        Get a copy of an absolute URI without user information, query and fragment.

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

    $builder = [UriBuilder]::new($Uri)
    $builder.UserName = ''
    $builder.Password = ''
    $builder.Query = ''
    $builder.Fragment = ''
    $builder.Uri
}
