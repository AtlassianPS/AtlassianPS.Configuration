#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConfigurationTypeDefinition' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        # Saved files depend on the order: their values can come without a name.
        It 'keeps the fields of <TypeName> in the order <Fields>' -ForEach @(
            @{ TypeName = 'AtlassianPSMessageStyle'; Fields = 'Indent, TimeStamp, BreadCrumbs, FunctionName' }
            @{ TypeName = 'AtlassianPSServerData'; Fields = 'Id, Name, Uri, Type, Headers' }
            @{ TypeName = 'ConvertTo-SecureString'; Fields = 'EncryptedText' }
            @{ TypeName = 'PSCredential'; Fields = 'UserName, EncryptedText' }
            @{ TypeName = 'PSObject'; Fields = 'Property, TypeName' }
            @{ TypeName = 'Guid'; Fields = 'Value' }
            @{ TypeName = 'DateTime'; Fields = 'Value' }
            @{ TypeName = 'DateTimeOffset'; Fields = 'Value' }
            @{ TypeName = 'ConsoleColor'; Fields = 'Value' }
            @{ TypeName = 'ScriptBlock'; Fields = 'Value' }
        ) {
            $definition = (Get-ConfigurationTypeDefinition)[$TypeName]

            ($definition.Required + $definition.Optional) -join ', ' | Should -BeExactly $Fields
        }
    }
}
