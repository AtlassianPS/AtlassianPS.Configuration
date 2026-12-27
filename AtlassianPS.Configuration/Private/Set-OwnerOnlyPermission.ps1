function Set-OwnerOnlyPermission {
    <#
    .SYNOPSIS
        Set the permissions of a file or folder on Linux and macOS.

    .DESCRIPTION
        Fails if the permissions cannot be set.

    .EXAMPLE
        Set-OwnerOnlyPermission -Path $file -Mode 600

        Lets only the user read and write the file.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute( 'PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The calling command asks for confirmation.' )]
    [CmdletBinding()]
    param(
        [Parameter( Mandatory )]
        [String]
        $Path,

        [Parameter( Mandatory )]
        [ValidateSet( '600', '700' )]
        [String]
        $Mode
    )

    # Without Stop, a chmod that cannot start leaves $LASTEXITCODE as it was.
    $ErrorActionPreference = 'Stop'
    # [IO.File]::SetUnixFileMode needs PowerShell 7.3.
    chmod $Mode $Path
    if ($LASTEXITCODE) { throw "Cannot restrict '$Path' to your user account." }
}
