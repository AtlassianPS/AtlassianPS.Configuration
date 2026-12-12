function Resolve-RequestContext {
    # .ExternalHelp ..\AtlassianPS.Configuration-help.xml
    [CmdletBinding()]
    [OutputType( [AtlassianPS.Connection] )]
    param(
        [Parameter( Mandatory )]
        [String]
        $Product,

        [AtlassianPS.Connection]
        $RequestContext,

        [AtlassianPS.Connection]
        $Connection,

        [String]
        $ConnectionName
    )

    Write-DebugMessage -BoundParameters $PSBoundParameters

    $selectors = @(
        'Connection',
        'ConnectionName' |
            Where-Object { $PSBoundParameters.ContainsKey($_) }
    )

    if ($PSBoundParameters.ContainsKey('RequestContext')) {
        if (-not $RequestContext -or $RequestContext.Product -ne $Product -or
            $RequestContext.RegistryGeneration -ne $script:RegistryGeneration -or
            $RequestContext.State -eq 'Disconnected' -or $selectors.Count
        ) {
            throw 'Invalid internal request context.'
        }

        if ($RequestContext.State -eq 'Active') {
            Assert-ConnectionActive -Connection $RequestContext -Product $Product
        }

        return $RequestContext
    }

    if ($selectors.Count -gt 1) { throw 'Connection and ConnectionName are mutually exclusive.' }
    if ($PSBoundParameters.ContainsKey('Connection') -and -not $Connection) { throw 'Connection cannot be null.' }
    if ($PSBoundParameters.ContainsKey('ConnectionName') -and [string]::IsNullOrWhiteSpace($ConnectionName)) {
        throw 'ConnectionName cannot be empty.'
    }

    if ($ConnectionName) { $Connection = Get-Connection -Product $Product -Name $ConnectionName }
    elseif (-not $PSBoundParameters.ContainsKey('Connection')) { $Connection = Get-Connection -Product $Product -Default }
    if (-not $Connection) { throw "No $Product connection selected. Connect or select a connection first." }

    Assert-ConnectionActive -Connection $Connection -Product $Product

    $Connection
}
