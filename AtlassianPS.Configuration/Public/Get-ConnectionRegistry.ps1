function Get-ConnectionRegistry {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding()]
    [OutputType( [AtlassianPS.ConnectionRegistry] )]
    param(
        [Parameter( Mandatory )]
        [ValidateNotNullOrEmpty()]
        [String]
        $Product
    )

    if (-not $script:ConnectionRegistries.ContainsKey($Product)) {
        $script:ConnectionRegistries[$Product] = [AtlassianPS.ConnectionRegistry]::new($Product)
    }

    $script:ConnectionRegistries[$Product]
}
