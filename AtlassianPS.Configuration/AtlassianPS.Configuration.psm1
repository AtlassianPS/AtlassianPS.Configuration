#region Dependencies
# GetSecret is the newest member that the module calls.
$connectionType = 'AtlassianPS.Connection' -as [Type]
if (('AtlassianPS.ServerData' -as [Type]) -and -not ($connectionType -and $connectionType.GetMethod('GetSecret'))) {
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

#region ModuleConfig
# One AtlassianPS.ConnectionRegistry per product; module scope keeps connections per runspace and per import.
$script:ConnectionRegistries = @{}

$ExecutionContext.SessionState.Module.OnRemove = {
    foreach ($registry in @($script:ConnectionRegistries.Values)) {
        $registry.Dispose()
    }

    $script:ConnectionRegistries.Clear()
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

# Saves go to the file that was read, even if the environment changes during the session.
$configurationPath = Get-ConfigurationPath
$script:SettingsFile = Join-Path $configurationPath 'config.psd1'
# Credentials have their own file, so that settings can be backed up and shared, and saving a setting never rewrites a secret.
$script:CredentialFile = Join-Path $configurationPath 'credentials.psd1'
[Hashtable]$script:Configuration = Import-ConfigurationFile -Path "$PSScriptRoot/Configuration.psd1"
if (Test-Path -LiteralPath $script:SettingsFile) {
    foreach ($setting in (Import-ConfigurationFile -Path $script:SettingsFile).GetEnumerator()) {
        $script:Configuration[$setting.Key] = $setting.Value
    }
}
if (-not $script:Configuration.ContainsKey("ServerList")) {
    $script:Configuration.Add("ServerList", [System.Collections.Generic.List[AtlassianPS.ServerData]]::new())
}
#endregion ModuleConfig
