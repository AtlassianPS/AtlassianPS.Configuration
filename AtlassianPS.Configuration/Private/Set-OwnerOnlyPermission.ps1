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
    # macOS keeps access rules inherited from the folder next to the mode; a chmod from GNU coreutils cannot remove them.
    if ($IsMacOS) {
        /bin/chmod -N $Path
        if ($LASTEXITCODE) { throw "Cannot remove the access rules of '$Path'." }
    }
    # [IO.File]::SetUnixFileMode needs PowerShell 7.3.
    chmod $Mode $Path
    if ($LASTEXITCODE) { throw "Cannot restrict '$Path' to your user account." }

    # Some network drives report success and keep the old permissions.
    $item = Get-Item -LiteralPath $Path -Force
    # chmod changes the target of a linked folder; the link itself always shows full access.
    # With the slash, the system follows the link like chmod does; ResolveLinkTarget can return another folder.
    if ($item.LinkType -eq 'SymbolicLink') { $item = Get-Item -LiteralPath "$Path/" -Force }
    # A folder can also have the setgid or sticky bit, shown as S or T.
    if ($item.UnixMode -cnotmatch '--[-S]--[-T]$') { throw "Cannot restrict '$Path' to your user account." }
}
