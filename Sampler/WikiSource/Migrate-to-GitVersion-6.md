# Migrate a Sampler project from GitVersion 5 to 6

Use this guide if your project uses the Sampler GitVersion 5 template and
you want to keep the same preview numbering. You can continue to use
GitVersion 5 with your existing configuration.

## What should the next build produce?

Suppose the last tag is `v0.121.0-preview0002`. Two commits later on
`main`, with no new tag or change to the base version, you want preview 3.

| GitVersion | Mode | Package version in this example |
| --- | --- | --- |
| 5 | `ContinuousDelivery` | `0.121.0-preview0003` |
| 6 | `ManualDeployment` | `0.121.0-preview0003` |
| 6 | `ContinuousDelivery` | `0.121.0-preview0004` |

GitVersion renamed the old mode to `ManualDeployment`. In version 6,
`ContinuousDelivery` counts both commits toward the preview number.
Use `ManualDeployment` to advance one preview from the last preview tag.
Azure Pipelines still decides when to publish.

With the updated Sampler template, the same build has two version formats.

| Where to look | Example | What it means |
| --- | --- | --- |
| Azure run number | `0.121.0-preview.3+2` | Preview 3, two commits after the tag |
| PowerShell package | `0.121.0-preview0003` | Preview 3 with a four-digit counter |

GitVersion calculates both values. Sampler uses the package version to
write `ModuleVersion = '0.121.0'` and `Prerelease = 'preview0003'` in the
built manifest. A stable tag such as `v1.0.0` gives version `1.0.0` with
no prerelease label.

## Before you start

1. Check the version of Sampler that the project restores from
   `RequiredModules.psd1`. Use a release that includes the fix for
   [Sampler #477](https://github.com/gaelcolas/Sampler/issues/477).
   Sampler 0.120.1 and 0.121.0-preview0002 still expect the v5 output.
1. Record the current branch, commit and version from a successful v5
   build. Compare the same commit and tags after the change.
1. Use GitVersion 6 locally and in CI for the examples below.
   If both `gitversion` and `dotnet-gitversion` are on your path, Sampler
   uses `gitversion` first.

## 1. Update GitVersion.yml

These examples use a default branch called `main`. Keep your project's
`next-version`, commit keywords and any custom branch rules. If your
project is below 1.0, read the section after the example before you build.

### Before, with GitVersion 5

```yaml
mode: ContinuousDelivery
next-version: 0.0.1
major-version-bump-message: '(breaking\schange|breaking|major)\b'
minor-version-bump-message: '(adds?|features?|minor)\b'
patch-version-bump-message: '\s?(fix|patch)'
no-bump-message: '\+semver:\s?(none|skip)'
assembly-informational-format: '{NuGetVersionV2}+Sha.{Sha}.Date.{CommitDate}'
branches:
  master:
    tag: preview
    regex: ^main$
  pull-request:
    tag: PR
  feature:
    tag: useBranchName
    increment: Minor
    regex: f(eature(s)?)?[\/-]
    source-branches: ['master']
  hotfix:
    tag: fix
    increment: Patch
    regex: (hot)?fix(es)?[\/-]
    source-branches: ['master']

ignore:
  sha: []
merge-message-formats: {}
```

### After, with GitVersion 6

```yaml
# Migration guide: https://github.com/gaelcolas/Sampler/wiki/Migrate-to-GitVersion-6

# GitVersion 6 renamed ContinuousDelivery to ManualDeployment.
# Use this mode to keep the same preview numbering as GitVersion 5.
# Despite its name, this mode still allows automatic releases.
mode: ManualDeployment
next-version: 0.0.1

# Choose how a commit marked "breaking" changes the version.
# Leave one pair of rules active. To switch pairs, add # to the start of
# both active lines and remove # from the other two lines.

# Before 1.0, use this pair to increase the minor version.
# For example, a breaking change takes 0.3.1 to 0.4.0.
# major-version-bump-message: '(?!)'
# minor-version-bump-message: '(adds?|features?|minor|breaking\schange|breaking|major)\b'

# After you tag v1.0.0, use this pair to increase the major version.
# For example, a breaking change takes 1.2.3 to 2.0.0.
major-version-bump-message: '(breaking\schange|breaking|major)\b'
minor-version-bump-message: '(adds?|features?|minor)\b'

patch-version-bump-message: '\s?(fix|patch)'
no-bump-message: '\+semver:\s?(none|skip)'

# GitVersion 6 no longer supplies the package version that Sampler used in
# GitVersion 5. This format turns preview.9 into preview0009. Sampler removes
# the + sign and everything after it before it creates the package.
assembly-informational-format: '{MajorMinorPatch}{PreReleaseLabelWithDash:l}{PreReleaseNumber:D4}+Sha.{Sha}.Date.{CommitDate}'
branches:
  # GitVersion calls this rule main. Keep that name in source-branches too.
  # If your default branch is called trunk, change only regex to ^trunk$.
  main:
    label: preview
    regex: ^main$

  # Include the pull request number so each pull request has its own label.
  # For example, pull request 42 gets the label PR42.
  pull-request:
    label: 'PR{Number}'

  # Sampler uses a dash to separate the version number from the label.
  # Use :c to remove extra dashes from the label. For example, GitVersion
  # turns add-foo into AddFoo. The package uses lowercase, as in addfoo0001.
  unknown:
    label: '{BranchName:c}'
  feature:
    label: '{BranchName:c}'
    increment: Minor
    regex: ^f(eature(s)?)?[\/-](?<BranchName>.+)
    source-branches: ['main']
  hotfix:
    label: fix
    increment: Patch
    regex: ^(hot)?fix(es)?[\/-]
    source-branches: ['main']

ignore:
  sha: []
merge-message-formats: {}

# These examples match the rules under branches above.
# Both [/-] and [\/-] match a slash or a dash in a branch name.
# feature:
#   label: '{BranchName:c}'
#   increment: Minor
#   regex: ^f(eature(s)?)?[/-](?<BranchName>.+)
#   source-branches: ['main']
# hotfix:
#   label: fix
#   increment: Patch
#   regex: ^(hot)?fix(es)?[/-]
#   source-branches: ['main']
```

### Choose how breaking changes affect your version

GitVersion 5 treated a major change below 1.0 as a minor change.
In version 6, use the first pair to keep that behavior. GitVersion reads
these rules from your file each time it runs. It cannot switch pairs for you.

Keep exactly one pair of `major-version-bump-message` and
`minor-version-bump-message` lines active. A line that starts with `#`
is a comment. GitVersion ignores it.

- **Before 1.0**, if you want to keep v5 behavior, remove `# ` from the
  first pair and add `# ` to the second pair. The expression `(?!)` never
  matches. A commit containing `breaking` or `major` then increases the
  minor version. For example, after `v0.3.1`, the next preview would be
  `0.4.0-preview0001`. Sampler itself uses this setting.
- **From 1.0 onward**, use the second pair as shown. A breaking change
  after `v1.0.0` gives `2.0.0-preview0001`. This is the default for new
  projects. If you used the first pair, switch back after tagging `v1.0.0`.

### Which settings does GitVersion 6 change?

**Branch labels.** A Git tag marks a commit, such as the one you released.
A label is the text in a version such as `preview` or `fix`. GitVersion 5
used the word `tag` for both. In version 6, change the YAML property to
`label`. Leave your Git tags in place.

| GitVersion 5 | GitVersion 6 | What this does |
| --- | --- | --- |
| `tag: preview` | `label: preview` | Keeps the preview label on the default branch. |
| `tag: fix` | `label: fix` | Keeps the fix label on hotfix branches. |
| `tag: PR` | `label: 'PR{Number}'` | Includes the pull request number, for example `PR606`. |
| `tag: useBranchName` | `label: '{BranchName:c}'` | Takes the label from the branch name. GitVersion 6 removed `useBranchName`. |

**Branch names.** Sampler now uses the built-in `main` rule. The `regex`
line tells GitVersion which branch names match that rule. For example,
if your default branch is called `trunk`, use this configuration.

```yaml
branches:
  main:
    label: preview
    regex: ^trunk$
```

Change `source-branches: ['master']` to `source-branches: ['main']` under
both `feature` and `hotfix`. These lines refer to the rule name, so use
`main` even when your branch is called `trunk`.

For a branch named `feature/add-foo`, the new part of the feature
pattern, `(?<BranchName>.+)`, saves `add-foo` as `BranchName`. The label
can then use that text. The next section explains why Sampler adds `:c`.

**Package version.** GitVersion 6 removed `NuGetVersionV2`. Sampler now
reads `InformationalVersion`. The `assembly-informational-format` line
tells GitVersion how to build that value.

| Part of the format | Example | Meaning |
| --- | --- | --- |
| `{MajorMinorPatch}` | `0.121.0` | The three numbers in the module version. |
| `{PreReleaseLabelWithDash:l}` | `-preview` | The label in lowercase with a leading dash. |
| `{PreReleaseNumber:D4}` | `0003` | The preview number with at least four digits. |
| `+Sha.{Sha}.Date.{CommitDate}` | `+Sha.…` | The commit and date, which Sampler drops before packaging. |

The result is `0.121.0-preview0003`. The extra zeros keep `preview0009`
before `preview0010` when a feed sorts labels as text.

### Which branch rules can I change?

The following choices come from the Sampler template. GitVersion 6 does
not require them for every project.

- The leading `^` makes the feature and hotfix patterns match only at the
  start of a branch name. For example, `chore/fix-issue` now uses the
  `unknown` rule. Keep the old matching scope if you intentionally treat
  that branch as a hotfix.
- The `unknown` rule applies when no other rule matches. It and the
  `feature` rule use `{BranchName:c}` to keep separators out of the label.
  For example, `feature/add-foo` and `feature/add-bar` give `addfoo0001`
  and `addbar0001` for their first previews. An internal dash could cause
  Sampler's version parser to drop everything after `add`. The v6 path
  rejects that input. Names such as `add-foo` and `addfoo` can still give
  the same label.

## 2. Update azure-pipelines.yml

In the `Package_Module` job, replace the old GitVersion step and remove
the version override from the package step. Keep any unrelated environment
variables and the steps that publish the build artifact.

### Old package step in Azure Pipelines

The old job installs `GitVersion.Tool` with `--version 5.*` and passes
this variable to the package step.

```yaml
env:
  ModuleVersion: $(NuGetVersionV2)
```

### Updated steps in Azure Pipelines

Use these steps at the start of the job. Merge them into your existing
`steps` list. Keep a single checkout step.

```yaml
steps:
  # GitVersion uses tags to find the last release or preview.
  # Without them, it can reuse a version number we already published.
  - checkout: self
    fetchDepth: 0
    fetchTags: true
  - pwsh: |
      # GitVersion is optional in generated projects.
      if (-not (Test-Path -LiteralPath 'GitVersion.yml')) { return }

      dotnet tool install --global GitVersion.Tool --version 6.*
      if ($LASTEXITCODE -ne 0) { throw 'Could not install GitVersion.' }

      $fullSemVer = dotnet-gitversion /showvariable FullSemVer
      if ($LASTEXITCODE -ne 0 -or -not $fullSemVer) { throw "GitVersion failed. $fullSemVer" }

      Write-Host "##vso[build.updatebuildnumber]$fullSemVer"
    displayName: Set build number (GitVersion)

  - task: PowerShell@2
    name: package
    displayName: 'Build & Package Module'
    inputs:
      filePath: './build.ps1'
      arguments: '-ResolveDependency -tasks pack'
      pwsh: true
```

The `6.*` setting selects the latest stable GitVersion 6 release. The
pipeline picks up minor and patch releases automatically. Moving to
GitVersion 7 requires changing this setting.

The checkout retrieves full history and tags. Without the tags, GitVersion
can start from `next-version` and calculate a version below the last
release. Azure uses `FullSemVer` for the run number. Sampler reads the
package version during `pack`. If your own tasks use other variables from
the old GitVersion step, keep the assignments those tasks need.

## 3. Check the result before publishing

From the repository root, run the following commands. Use `gitversion`
in place of `dotnet-gitversion` if you installed the standalone tool.

```powershell
dotnet-gitversion /showvariable FullSemVer
dotnet-gitversion /showvariable InformationalVersion
./build.ps1 -ResolveDependency -Tasks pack
```

1. Compare the version before `+` in `InformationalVersion` with the
   package filename and the built module manifest. For a preview, the
   counter must be present. For a stable release, the label must be empty.
1. Check the previous and next previews, a stable tag and a feature branch.
   Use the same history and tags for both versions of GitVersion.
1. Run the pipeline with deployment disabled. Check that the test jobs
   download the build artifact. Confirm that the release job uses that
   same artifact. Enable publishing after the checks pass.

## If the version looks wrong

| What you see | What to check |
| --- | --- |
| The version starts over at `0.0.1` | Check that the build fetched the release tags and full history. |
| The preview jumps from 2 to 4 | Check the mode in the file that the build uses. |
| The build still asks for `NuGetVersionV2` | Check the restored Sampler version, the format line and any pipeline overrides. |
| A breaking change takes you from 0.x to 1.0 | Check which pair of commit rules is active. |

For more detail, see the [GitVersion 6 migration notes][changes] and
[format string reference][formats].

[changes]: https://github.com/GitTools/GitVersion/blob/6.8.2/BREAKING_CHANGES.md
[formats]: https://github.com/GitTools/GitVersion/blob/6.8.2/docs/input/docs/reference/custom-formatting.md
