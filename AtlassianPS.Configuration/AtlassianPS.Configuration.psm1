#region Dependencies
Import-Module Metadata -MinimumVersion 1.5.7 -MaximumVersion '1.*' -Global -ErrorAction Stop

$incompatibleConfiguration = @(
    Get-Module Configuration -All |
        Where-Object { $_.Version -lt [Version]'1.6.0' -or $_.Version.Major -ne 1 }
)
if ($incompatibleConfiguration.Count) {
    throw 'An incompatible Configuration dependency is loaded. Start a fresh process with Configuration >=1.6.0 within major 1.'
}

if (('AtlassianPS.ServerData' -as [Type]) -and -not ('AtlassianPS.HeadersTransformationAttribute' -as [Type])) {
    throw 'An older Configuration type assembly is loaded. Start a fresh PowerShell session before importing this version.'
}

# Load the Module's namespace from C#
if (-not("AtlassianPS.ServerData" -as [Type])) {
    $assemblyReferences = @(
        'Microsoft.CSharp'
        'Microsoft.PowerShell.Commands.Utility'
        'System.Management.Automation'
        'System.Runtime.Extensions'
        'System.Security.Cryptography.X509Certificates'
    )

    if ($PSVersionTable.PSEdition -eq 'Core') {
        $assemblyReferences += 'System.Collections', 'System.Net.Primitives', 'System.Security.Cryptography'
    }

    Add-Type -Path (Join-Path $PSScriptRoot AtlassianPS.Configuration.Types.cs) -ReferencedAssemblies $assemblyReferences
}
if ($PSVersionTable.PSVersion.Major -lt 5) {
    Add-Type -Path (Join-Path $PSScriptRoot AtlassianPS.Configuration.Attributes.cs) -ReferencedAssemblies Microsoft.CSharp,
    Microsoft.PowerShell.Commands.Utility,
    System.Management.Automation,
    System.Runtime.Extensions,
    System.Security.Cryptography.X509Certificates
}

#endregion Dependencies

if ($env:ATLASSIANPS_CONFIGURATION_ROOT) {
    $configurationRoot = $env:ATLASSIANPS_CONFIGURATION_ROOT
    if (-not [IO.Path]::IsPathRooted($configurationRoot)) { throw 'Configuration root must be an absolute disposable path.' }
    $null = New-Item -Path $configurationRoot -ItemType Directory -Force
    if ((Get-Module Configuration).PrivateData.AtlassianPSTestRoot -ne $configurationRoot) {
        Import-Module Configuration -MinimumVersion 1.6.0 -MaximumVersion '1.*' -Global -Force -ArgumentList @{}, $configurationRoot, $configurationRoot, $configurationRoot -ErrorAction Stop
        (Get-Module Configuration).PrivateData.AtlassianPSTestRoot = $configurationRoot
    }
}

#region ModuleConfig
# One AtlassianPS.ConnectionRegistry per product; module scope keeps connections per runspace and per import.
$script:ConnectionRegistries = @{}

$ExecutionContext.SessionState.Module.OnRemove = {
    foreach ($registry in @($script:ConnectionRegistries.Values)) {
        $registry.Dispose()
    }

    $script:ConnectionRegistries.Clear()
}

# Add our own Converters for serialization
Add-MetadataConverter @{
    [AtlassianPS.MessageStyle] = {
        "AtlassianPSMessageStyle -Indent {0} -TimeStamp {1} -BreadCrumbs {2} -FunctionName {3}" -f (ConvertTo-Metadata $_.Indent),
        (ConvertTo-Metadata $_.TimeStamp),
        (ConvertTo-Metadata $_.BreadCrumbs),
        (ConvertTo-Metadata $_.FunctionName)
    }
    AtlassianPSMessageStyle    = {
        param(
            $Indent,

            $TimeStamp,

            $BreadCrumbs,

            $FunctionName
        )

        [AtlassianPS.MessageStyle]$PSBoundParameters
    }
    [AtlassianPS.ServerData]   = {
        $metadata = "AtlassianPSServerData -Id {0} -Name {1} -Uri {2} -Type {3}" -f $_.Id,
        (ConvertTo-Metadata $_.Name),
        (ConvertTo-Metadata $_.Uri.AbsoluteUri),
        (ConvertTo-Metadata $_.Type.ToString())
        # ConvertTo-Metadata on the whole table reads .Keys, which a header named Keys shadows,
        # writes names without escaping apostrophes, and leaves numeric names unquoted, so they load as numbers.
        $headers = @(
            $_.Headers.GetEnumerator() | Sort-Object Key | ForEach-Object {
                "{0} = {1}" -f (ConvertTo-Metadata ([String]$_.Key)), (ConvertTo-Metadata ([String]$_.Value))
            }
        )
        if ($headers.Count) {
            $metadata += " -Headers @{ $($headers -join '; ') }"
        }
        $metadata
    }
    AtlassianPSServerData      = {
        # Files saved by 0.2.x pass -Headers too; ServerData drops the ones that carry credentials.
        param(
            $Id,

            $Name,

            $Uri,

            $Type,

            $Headers
        )

        # Older versions saved URIs with user information, queries and fragments; drop them before anything shows the profile.
        $endpoint = $null
        if ([Uri]::TryCreate($Uri, [UriKind]::Absolute, [ref]$endpoint)) {
            $profileUri = [UriBuilder]::new($endpoint)
            $profileUri.UserName = ''
            $profileUri.Password = ''
            $profileUri.Query = ''
            $profileUri.Fragment = ''
            $Uri = $profileUri.Uri
        }

        [AtlassianPS.ServerData]@{
            Id      = $Id
            Name    = $Name
            Uri     = $Uri
            Type    = $Type
            Headers = $Headers
        }
    }
}

#region LoadFunctions
$PublicFunctions = @(
    Get-ChildItem -Path "$PSScriptRoot/Public" -Recurse -File -Filter "*.ps1" -ErrorAction SilentlyContinue |
        Sort-Object -Property FullName
)

$PrivateFunctions = @(
    Get-ChildItem -Path "$PSScriptRoot/Private" -Recurse -File -Filter "*.ps1" -ErrorAction SilentlyContinue |
        Sort-Object -Property FullName
)

# Dot source the functions
foreach ($file in @($PublicFunctions + $PrivateFunctions)) {
    try {
        . $file.FullName
    }
    catch {
        $errorItem = [System.Management.Automation.ErrorRecord]::new(
            ([System.ArgumentException]"Function not found"),
            'Load.Function',
            [System.Management.Automation.ErrorCategory]::ObjectNotFound,
            $file
        )

        $errorItem.ErrorDetails = "Failed to import function $($file.BaseName)"
        throw $errorItem
    }
}
Export-ModuleMember -Function $PublicFunctions.BaseName -Alias *
#endregion LoadFunctions

# Load configuration using
# https://github.com/PoshCode/Configuration
[Hashtable]$script:Configuration = Import-Configuration -CompanyName "AtlassianPS" -Name "AtlassianPS.Configuration"
if (-not $script:Configuration) { $script:Configuration = @{} }
if (-not $script:Configuration.ContainsKey("ServerList")) {
    $script:Configuration.Add("ServerList", [System.Collections.Generic.List[AtlassianPS.ServerData]]::new())
}
#endregion ModuleConfig
