function Get-ConfigurationTypeDefinition {
    <#
    .SYNOPSIS
        Get the types that a settings file can hold, with the fields of each.

    .DESCRIPTION
        A value without a name belongs to the next field: the required ones first, then the optional ones, in the order listed.

    .EXAMPLE
        (Get-ConfigurationTypeDefinition)['PSCredential'].Required

        Returns UserName and EncryptedText.
    #>
    [CmdletBinding()]
    [OutputType([Hashtable])]
    param()

    @{
        'AtlassianPSMessageStyle' = @{ Required = @(); Optional = @('Indent', 'TimeStamp', 'BreadCrumbs', 'FunctionName') }
        'AtlassianPSServerData'   = @{ Required = @('Id', 'Name', 'Uri', 'Type'); Optional = @('Headers') }
        'ConvertTo-SecureString'  = @{ Required = @('EncryptedText'); Optional = @() }
        'PSCredential'            = @{ Required = @('UserName', 'EncryptedText'); Optional = @() }
        'PSObject'                = @{ Required = @('Property'); Optional = @('TypeName') }
        'Guid'                    = @{ Required = @('Value'); Optional = @() }
        'DateTime'                = @{ Required = @('Value'); Optional = @() }
        'DateTimeOffset'          = @{ Required = @('Value'); Optional = @() }
        'ConsoleColor'            = @{ Required = @('Value'); Optional = @() }
        'ScriptBlock'             = @{ Required = @('Value'); Optional = @() }
    }
}
