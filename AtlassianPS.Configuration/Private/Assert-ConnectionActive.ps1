function Assert-ConnectionActive {
    <#
    .SYNOPSIS
        Validates a connection against the current runtime registry.

    .DESCRIPTION
        Requires an active registration from the current runtime generation.
        Throws when the connection is disconnected, unregistered or belongs to another requested product.

    .PARAMETER Connection
        Registered connection to validate.

    .PARAMETER Product
        Expected product name when product matching is required.

    .EXAMPLE
        Assert-ConnectionActive -Connection $connection -Product Jira

        Validates an active Jira registration before changing its default selection.

    .OUTPUTS
        None.
    #>
    [CmdletBinding()]
    param(
        [Parameter( Mandatory )]
        [AtlassianPS.Connection]
        $Connection,

        [String]
        $Product
    )

    $registered = $script:Connections[$Connection.InstanceId]

    if ($Connection.RegistryGeneration -ne $script:RegistryGeneration -or
        $Connection.State -ne 'Active' -or
        -not [Object]::ReferenceEquals($registered, $Connection)
    ) {
        throw 'Connection is not active in this runtime. Connect again in this PowerShell session.'
    }

    if ($Product -and $Connection.Product -ne $Product) { throw "Connection belongs to another product; expected $Product." }
}
