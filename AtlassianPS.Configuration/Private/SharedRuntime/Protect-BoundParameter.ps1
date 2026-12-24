function Protect-BoundParameter {
    <#
    .SYNOPSIS
        Returns a redacted copy of bound command parameters.

    .DESCRIPTION
        Redacts values whose parameter names contain Credential, Password, Token, Secret, Cookie, Authorization, Headers or Body.
        A Headers dictionary becomes one line that lists its valid HTTP header names.
        Only Accept and Content-Type show their values, and only when those are single-line printable ASCII strings.
        PSCredential and SecureString values are redacted regardless of their parameter names.
        Values typed as Uri omit user information, queries and fragments.
        Network-relative URIs are redacted entirely.
        Other strings, primitive and enum values, switches and nulls are preserved; complex objects become type names.
        The input dictionary remains unchanged, and the calling writer formats the returned copy.

    .PARAMETER BoundParameters
        Dictionary of command inputs to sanitize before diagnostic formatting.

    .EXAMPLE
        $parameters = Protect-BoundParameter -BoundParameters $PSBoundParameters

        Creates an ordered copy suitable for a debug or verbose parameter trace.

    .OUTPUTS
        System.Collections.Specialized.OrderedDictionary
    #>
    [CmdletBinding()]
    [OutputType([System.Collections.IDictionary])]
    param(
        [Parameter( Mandatory )]
        [System.Collections.IDictionary]
        $BoundParameters
    )

    $parameters = [Ordered]@{}
    foreach ($key in $BoundParameters.Keys) {
        $value = $BoundParameters[$key]
        if ($key -eq 'Headers' -and $value -is [System.Collections.IDictionary]) {
            # GetEnumerator, because member access would return the values of headers named Keys or Values.
            $headers = foreach ($entry in $value.GetEnumerator()) {
                $name = $entry.Key
                if ($name -isnot [String] -or $name -cnotmatch '\A[0-9A-Za-z!#$%&''*+.^_`|~-]+\z') {
                    '[INVALID NAME]=[REDACTED]'
                }
                elseif ($name -in 'Accept', 'Content-Type' -and
                    $entry.Value -is [String] -and $entry.Value -cmatch '\A[\t\x20-\x7E]*\z'
                ) {
                    "$name='$($entry.Value -replace "'", "''")'"
                }
                else { "$name=[REDACTED]" }
            }
            $parameters[$key] = "@{$($headers -join '; ')}"
        }
        elseif ($key -match 'Credential|Password|Token|Secret|Cookie|Authorization|Headers|Body' -or
            $value -is [PSCredential] -or $value -is [SecureString]
        ) {
            $parameters[$key] = '[REDACTED]'
        }
        elseif ($null -eq $value) { $parameters[$key] = $null }
        elseif ($value -is [Uri]) {
            if ($value.IsAbsoluteUri) {
                $parameters[$key] = $value.GetComponents([UriComponents]'SchemeAndServer, Path', [UriFormat]::UriEscaped)
            }
            elseif ($value.OriginalString.StartsWith('//')) { $parameters[$key] = '[REDACTED]' }
            else { $parameters[$key] = ($value.OriginalString -split '[?#]', 2)[0] }
        }
        elseif ($value -is [String] -or $value.GetType().IsPrimitive -or $value -is [Switch] -or $value -is [Enum]) {
            $parameters[$key] = $value
        }
        else { $parameters[$key] = "[$($value.GetType().FullName)]" }
    }

    return $parameters
}
