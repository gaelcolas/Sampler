BeforeAll {
    $script:moduleName = 'Sampler'

    # If the module is not found, run the build task 'noop'.
    if (-not (Get-Module -Name $script:moduleName -ListAvailable))
    {
        # Redirect all streams to $null, except the error stream (stream 2)
        & "$PSScriptRoot/../../build.ps1" -Tasks 'noop' 2>&1 4>&1 5>&1 6>&1 > $null
    }

    # Re-import the module using force to get any code changes between runs.
    Import-Module -Name $script:moduleName -Force -ErrorAction 'Stop'

    $PSDefaultParameterValues['InModuleScope:ModuleName'] = $script:moduleName
    $PSDefaultParameterValues['Mock:ModuleName'] = $script:moduleName
    $PSDefaultParameterValues['Should:ModuleName'] = $script:moduleName
}

AfterAll {
    $PSDefaultParameterValues.Remove('Mock:ModuleName')
    $PSDefaultParameterValues.Remove('InModuleScope:ModuleName')
    $PSDefaultParameterValues.Remove('Should:ModuleName')

    Remove-Module -Name $script:moduleName
}

BeforeDiscovery {
    $mockGitVersionCases = @(
        @{
            MockVersion = '{"MajorMinorPatch":"2.1.3","SemVer":"2.1.3","InformationalVersion":"2.1.3+Sha.abc"}'
            MockExpected = '2.1.3'
        }
        @{
            MockVersion = '{"MajorMinorPatch":"2.1.3","SemVer":"2.1.3-preview.9","InformationalVersion":"2.1.3-preview0009+Sha.abc"}'
            MockExpected = '2.1.3-preview0009'
        }
        @{
            MockVersion = '{"MajorMinorPatch":"2.1.3","SemVer":"2.1.3-preview.10","InformationalVersion":"2.1.3-preview0010"}'
            MockExpected = '2.1.3-preview0010'
        }
        @{
            MockVersion = '{"MajorMinorPatch":"2.1.3","SemVer":"2.1.3-AddFoo.1","InformationalVersion":"2.1.3-addfoo0001+Sha.abc"}'
            MockExpected = '2.1.3-addfoo0001'
        }
    )

    $mockInvalidVersions = @(
        @{ MockInformationalVersion = '2.1.3' }
        @{ MockInformationalVersion = '2.1.3-add-foo0001' }
        @{ MockInformationalVersion = '2.1.3-addfoo.1+Sha.abc' }
        @{ MockInformationalVersion = '2.1.3-addfoo' }
    )
}

Describe 'Get-SamplerBuildVersion' {
    Context 'When a value for parameter ModuleVersion is passed' {
        Context 'When passing a module version' {
            It 'Should return the correct module version' {
                $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion '2.1.3'

                $result | Should -Be '2.1.3'
            }
        }

        Context 'When passing a preview module version' {
            It 'Should return the correct module version' {
                $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion '2.1.3-preview0023'

                $result | Should -Be '2.1.3-preview0023'
            }
        }
    }

    Context 'When an empty string is passed as value for parameter ModuleVersion' {
        Context 'When gitversion is not available' {
            BeforeAll {
                Mock -CommandName Get-Command
            }

            Context 'When passing a module version' {
                BeforeAll {
                    Mock -CommandName Import-PowerShellDataFile -MockWith {
                        return @{
                            ModuleVersion = '2.1.3'
                            PrivateData = @{
                                PSData = @{
                                    Prerelease = ''
                                }
                            }
                        }
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion ''

                    $result | Should -Be '2.1.3'
                }
            }

            Context 'When passing a preview module version' {
                BeforeAll {
                    Mock -CommandName Import-PowerShellDataFile -MockWith {
                        return @{
                            ModuleVersion = '2.1.3'
                            PrivateData = @{
                                PSData = @{
                                    Prerelease = 'preview0023'
                                }
                            }
                        }
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion ''

                    $result | Should -Be '2.1.3-preview0023'
                }
            }
        }

        Context 'When gitversion is available' {
            BeforeAll {
                Mock -CommandName Get-Command -MockWith {
                    return $true
                }

                InModuleScope -ScriptBlock {
                    # Stub for gitversion.exe so we can mock the result.
                    function script:gitversion
                    {
                        throw '{0}: StubNotImplemented' -f $MyInvocation.MyCommand
                    }
                }
            }

            AfterAll {
                InModuleScope -ScriptBlock {
                    Remove-Item -Path 'function:gitversion' -Force
                }
            }

            Context 'When GitVersion 6 returns a stable or numbered version' -ForEach $mockGitVersionCases {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith { $MockVersion }
                }

                It 'Should return <MockExpected> for the module package' {
                    Sampler\Get-SamplerBuildVersion | Should -BeExactly $MockExpected
                }
            }

            Context 'When GitVersion returns <MockInformationalVersion> for a prerelease' -ForEach $mockInvalidVersions {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith {
                        @{
                            MajorMinorPatch = '2.1.3'
                            SemVer = '2.1.3-AddFoo.1'
                            InformationalVersion = $MockInformationalVersion
                        } | ConvertTo-Json
                    }
                }

                It 'Should reject an invalid package version before splitting the label' {
                    { Sampler\Get-SamplerBuildVersion } | Should -Throw '*assembly-informational-format*'
                }
            }

            Context 'When GitVersion returns no base version' {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith { '{}' }
                }

                It 'Should stop instead of using the source manifest' {
                    { Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive } | Should -Throw '*MajorMinorPatch*'
                }
            }

            Context 'When passing a module version' {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith {
                        return '{"NuGetVersionV2": "2.1.3"}'
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion ''

                    $result | Should -Be '2.1.3'
                }
            }

            Context 'When passing a preview module version' {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith {
                        return '{"NuGetVersionV2": "2.1.3-preview0023"}'
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive -ModuleVersion ''

                    $result | Should -Be '2.1.3-preview0023'
                }
            }
        }
    }

    Context 'When no value is passed for parameter ModuleVersion' {
        Context 'When gitversion is not available' {
            BeforeAll {
                Mock -CommandName Get-Command
            }

            Context 'When passing a module version' {
                BeforeAll {
                    Mock -CommandName Import-PowerShellDataFile -MockWith {
                        return @{
                            ModuleVersion = '2.1.3'
                            PrivateData = @{
                                PSData = @{
                                    Prerelease = ''
                                }
                            }
                        }
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive

                    $result | Should -Be '2.1.3'
                }
            }

            Context 'When passing a preview module version' {
                BeforeAll {
                    Mock -CommandName Import-PowerShellDataFile -MockWith {
                        return @{
                            ModuleVersion = '2.1.3'
                            PrivateData = @{
                                PSData = @{
                                    Prerelease = 'preview0023'
                                }
                            }
                        }
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive

                    $result | Should -Be '2.1.3-preview0023'
                }
            }
        }

        Context 'When gitversion is available' {
            BeforeAll {
                Mock -CommandName Get-Command -MockWith {
                    return $true
                }

                InModuleScope -ScriptBlock {
                    # Stub for gitversion.exe so we can mock the result.
                    function script:gitversion
                    {
                        throw '{0}: StubNotImplemented' -f $MyInvocation.MyCommand
                    }
                }
            }

            AfterAll {
                InModuleScope -ScriptBlock {
                    Remove-Item -Path 'function:gitversion' -Force
                }
            }

            Context 'When passing a module version' {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith {
                        return '{"NuGetVersionV2": "2.1.3"}'
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive

                    $result | Should -Be '2.1.3'
                }
            }

            Context 'When passing a preview module version' {
                BeforeAll {
                    Mock -CommandName gitversion -MockWith {
                        return '{"NuGetVersionV2": "2.1.3-preview0023"}'
                    }
                }

                It 'Should return the correct module version' {
                    $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $TestDrive

                    $result | Should -Be '2.1.3-preview0023'
                }
            }
        }
    }

    Context 'When only the .NET tool is available' {
        BeforeAll {
            Mock -CommandName Get-Command -MockWith { $Name -contains 'dotnet-gitversion' }

            InModuleScope -ScriptBlock {
                function script:dotnet-gitversion
                {
                    '{"MajorMinorPatch":"2.1.3","SemVer":"2.1.3-PR42.3","InformationalVersion":"2.1.3-pr420003"}'
                }
            }
        }

        AfterAll {
            InModuleScope -ScriptBlock {
                Remove-Item -Path 'function:dotnet-gitversion' -Force
            }
        }

        It 'Should return a package version with the pull request number' {
            Sampler\Get-SamplerBuildVersion | Should -BeExactly '2.1.3-pr420003'
        }
    }

    Context 'When no value is passed for parameter -ModuleManifestPath' {
        BeforeAll {
            Mock -CommandName Get-Command -MockWith {
                return $false
            }
        }

        Context 'When $null value is passed for parameter ModuleManifestPath' {
            It 'Should return the default repository version' {
                $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath $null

                $result | Should -Be '0.0.1'
            }
        }

        Context 'When empty value is passed for parameter ModuleManifestPath' {
            It 'Should return the default repository version' {
                $result = Sampler\Get-SamplerBuildVersion -ModuleManifestPath ''

                $result | Should -Be '0.0.1'
            }
        }
    }
}
