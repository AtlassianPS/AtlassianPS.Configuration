#requires -modules @{ ModuleName = "Pester"; ModuleVersion = "6.3.0"; MaximumVersion = "6.999" }

Describe 'AtlassianPS.HeadersTransformationAttribute' -Tag Unit {
    BeforeAll {
        . "$PSScriptRoot/../Helpers/TestTools.ps1"
        Import-Module (Initialize-TestEnvironment)
        $script:transformation = [AtlassianPS.HeadersTransformationAttribute]::new()
    }

    It 'returns a case-insensitive copy with text values' {
        $headers = @{ 'X-Route' = 'blue'; 'X-Shard' = 7; 'X-Empty' = '' }

        $result = $transformation.Transform($null, $headers)
        $headers['X-Route'] = 'changed'

        $result | Should -BeOfType [Hashtable]
        $result['x-route'] | Should -Be 'blue'
        $result['X-Shard'] | Should -BeExactly '7'
        $result['X-Empty'] | Should -BeExactly ''
    }

    It 'returns an empty table for no headers' {
        $transformation.Transform($null, $null).Count | Should -Be 0
    }

    It 'rejects <Case> without repeating the value' -ForEach @(
        @{ Case = 'Authorization in any case'; Headers = @{ 'aUtHoRiZaTiOn' = 'sentinel' } }
        @{ Case = 'Proxy-Authorization'; Headers = @{ 'Proxy-Authorization' = 'sentinel' } }
        @{ Case = 'a cookie'; Headers = @{ 'Cookie' = 'sentinel' } }
        @{ Case = 'an API key'; Headers = @{ 'X-API-Key' = 'sentinel' } }
        @{ Case = 'an auth token'; Headers = @{ 'X-Auth-Token' = 'sentinel' } }
        @{ Case = 'a client secret'; Headers = @{ 'CF-Access-Client-Secret' = 'sentinel' } }
        @{ Case = 'Host'; Headers = @{ 'HOST' = 'sentinel' } }
        @{ Case = 'a framing header'; Headers = @{ 'Content-Length' = 'sentinel' } }
        @{ Case = 'a name with a space'; Headers = @{ 'X Route' = 'sentinel' } }
        @{ Case = 'a name with a line break'; Headers = @{ "X-Route`r`nX-Other" = 'sentinel' } }
        @{ Case = 'an empty name'; Headers = @{ '' = 'sentinel' } }
        @{ Case = 'a value with a line break'; Headers = @{ 'X-Route' = "blue`r`nCookie: sentinel" } }
        @{ Case = 'a non-ASCII value'; Headers = @{ 'X-Route' = "sentinel$([char]0x00E9)" } }
        @{ Case = 'a value that is not text'; Headers = @{ 'X-Route' = @('sentinel') } }
        @{ Case = 'input that is not a table'; Headers = 'sentinel' }
    ) {
        $failure = { $transformation.Transform($null, $Headers) } | Should -Throw -PassThru

        $failure.Exception.InnerException | Should -BeOfType [System.Management.Automation.ArgumentTransformationMetadataException]
        $failure.Exception.Message | Should -Not -Match 'sentinel'
    }

    It 'rejects a name supplied twice in different case' {
        $headers = [Hashtable]::new([StringComparer]::Ordinal)
        $headers['X-Route'] = 'blue'
        $headers['x-route'] = 'green'

        { $transformation.Transform($null, $headers) } | Should -Throw '*more than once*'
    }
}
