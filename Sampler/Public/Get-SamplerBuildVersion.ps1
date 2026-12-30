
<#
    .SYNOPSIS
        Calculates or retrieves the version of the Repository.

    .DESCRIPTION
        Uses an explicit version first, then GitVersion 5 or 6 if available.
        For GitVersion 6, use the GitVersion.yml template to format the
        informational version as a package version with optional metadata.
        Without GitVersion, use the source manifest or default to 0.0.1.

    .PARAMETER ModuleManifestPath
        Path to the Module Manifest that should determine the version if GitVersion is not available.

    .PARAMETER ModuleVersion
        Use this version instead of GitVersion or the module manifest.

    .EXAMPLE
        Get-SamplerBuildVersion -ModuleManifestPath source\MyModule.psd1

#>
function Get-SamplerBuildVersion
{
    [CmdletBinding()]
    [OutputType([System.String])]
    param
    (
        [Parameter()]
        [System.String]
        $ModuleManifestPath,

        [Parameter()]
        [System.String]
        $ModuleVersion
    )

    if ([System.String]::IsNullOrEmpty($ModuleVersion))
    {
        Write-Verbose -Message 'Module version is not determined yet. Evaluating methods to get new module version.'

        $gitVersionCommand = if (Get-Command -Name 'gitversion' -ErrorAction 'Ignore')
        {
            'gitversion'
        }
        elseif (Get-Command -Name 'dotnet-gitversion' -ErrorAction 'Ignore')
        {
            'dotnet-gitversion'
        }

        if ($gitVersionCommand)
        {
            Write-Verbose -Message "Using the version from $gitVersionCommand."

            $outputLines = & $gitVersionCommand
            if (-not $?)
            {
                throw "$gitVersionCommand failed. $($outputLines -join [System.Environment]::NewLine)"
            }

            $version = ($outputLines -join [System.Environment]::NewLine) | ConvertFrom-Json -ErrorAction 'Stop'

            if (-not $version)
            {
                throw 'GitVersion returned no version information.'
            }

            if ($version.PSObject.Properties['NuGetVersionV2'] -and $version.NuGetVersionV2)
            {
                # Keep the GitVersion 5 package version.
                $ModuleVersion = $version.NuGetVersionV2
            }
            else
            {
                # GitVersion 6 formats the package version. Split-ModuleVersion removes the metadata.
                $ModuleVersion = $version.InformationalVersion
                $baseVersion = $version.MajorMinorPatch
                if ($baseVersion -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$')
                {
                    throw 'GitVersion did not return a valid MajorMinorPatch.'
                }

                # Reject dotted or dashed labels before Split-ModuleVersion can truncate them.
                $pattern = '^' + [regex]::Escape($baseVersion)
                if ($version.SemVer -ne $baseVersion)
                {
                    $pattern += '-[A-Za-z0-9]+[0-9]{4,}'
                }

                if ($ModuleVersion -cnotmatch ($pattern + '(\+|$)'))
                {
                    throw 'Check assembly-informational-format and branch labels in GitVersion.yml against the Sampler template.'
                }
            }
        }
        elseif (-not [System.String]::IsNullOrEmpty($ModuleManifestPath))
        {
            Write-Verbose -Message (
                "GitVersion is not installed. Trying to use the version from module manifest in path '{0}'." -f $ModuleManifestPath
            )

            $moduleInfo = Import-PowerShellDataFile -Path $ModuleManifestPath -ErrorAction 'Stop'

            $ModuleVersion = $moduleInfo.ModuleVersion

            if ($moduleInfo.PrivateData.PSData.Prerelease)
            {
                $ModuleVersion = $ModuleVersion + '-' + $moduleInfo.PrivateData.PSData.Prerelease
            }
        }
        else
        {
            Write-Verbose -Message 'GitVersion is not installed and no module manifest was provided. Using the default repository version.'

            $ModuleVersion = '0.0.1'
        }
    }

    $moduleVersionParts = Split-ModuleVersion -ModuleVersion $ModuleVersion

    Write-Verbose -Message (
        "Current module version is '{0}'." -f $moduleVersionParts.ModuleVersion
    )

    return $moduleVersionParts.ModuleVersion
}
