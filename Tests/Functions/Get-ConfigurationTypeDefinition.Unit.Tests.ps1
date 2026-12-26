#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'Get-ConfigurationTypeDefinition' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
    }

    InModuleScope 'AtlassianPS.Configuration' {
        # Saved files depend on the order: their values can come without a name.
        It 'keeps the fields of <TypeName> in order' -ForEach @(
            @{ TypeName = 'AtlassianPSMessageStyle'; Required = ''; Optional = 'Indent, TimeStamp, BreadCrumbs, FunctionName' }
            @{ TypeName = 'AtlassianPSServerData'; Required = 'Id, Name, Uri, Type'; Optional = 'Headers' }
            @{ TypeName = 'ConvertTo-SecureString'; Required = 'EncryptedText'; Optional = '' }
            @{ TypeName = 'PSCredential'; Required = 'UserName, EncryptedText'; Optional = '' }
            @{ TypeName = 'PSObject'; Required = 'Property'; Optional = 'TypeName' }
            @{ TypeName = 'Guid'; Required = 'Value'; Optional = '' }
            @{ TypeName = 'DateTime'; Required = 'Value'; Optional = '' }
            @{ TypeName = 'DateTimeOffset'; Required = 'Value'; Optional = '' }
            @{ TypeName = 'ConsoleColor'; Required = 'Value'; Optional = '' }
            @{ TypeName = 'ScriptBlock'; Required = 'Value'; Optional = '' }
        ) {
            $definition = (Get-ConfigurationTypeDefinition)[$TypeName]

            $definition.Required -join ', ' | Should -BeExactly $Required
            $definition.Optional -join ', ' | Should -BeExactly $Optional
        }
    }
}
