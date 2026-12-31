# Development

The installable module is under [Source/ProjectVerification](Source/ProjectVerification).
New orchestration belongs there; framework-specific invocation and interpretation
belong in its adapters. Keep historical rollback pins used by existing
consumers available; see [consumer migration](Docs/ConsumerMigration.md).

## Verification

Use PowerShell 7.7.1+, Pester 6.2.0, Node 24+ and Python 3.11+ for the full
Windows suite. Resolve and verify the actual executables and Pester module in
the context that runs the checks. No build is required before these fixture
tests. Bootstrap verification with the reviewed unified module at
[`e741b3b`](https://github.com/Fraggis/ProjectVerification/commit/e741b3b8a20dedf30cf71868c902c25ef4312939),
not the module under test.

For a focused check, stage that reviewed package outside the checkout, verify
its SHA-256, then import the exact manifest and pass only the affected files:

```powershell
Import-Module '<reviewed-module-directory>/ProjectVerification.psd1' -ErrorAction Stop
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Pester -TestPath './Tests/Core/Package.Tests.ps1'
$verificationExit = $LASTEXITCODE
```

For the full check, call [Invoke-ProjectChecks.ps1](Build/Invoke-ProjectChecks.ps1)
with the verified PowerShell executable. It archives the pinned bootstrap
into a private temporary directory, confirms each file matches the reviewed
Git blob, and imports that exact manifest. The checkout must contain the
pinned Git object. The explicit fixture suite must fully execute and pass;
skipped, missing, or incomplete tests do not satisfy CI.
The [Windows workflow](.github/workflows/verify.yml) runs this with pinned
Node 24 and 26 and Python, and verifies the PowerShell and Pester archive
hashes before extracting them into runner-owned storage.

## Build and install a candidate

Build from an exact reviewed revision or an explicitly identified local
candidate. A ZIP built from a working tree does not itself establish a Git
provenance claim.

```powershell
$output = (New-Item -ItemType Directory -Path './artifacts').FullName
$package = & ./Build/New-ProjectVerificationPackage.ps1 -OutputDirectory $output
$package | ConvertTo-Json -Compress
```

The builder creates `ProjectVerification-<version>.zip`, reports its
SHA-256, and refuses to replace an existing ZIP. It uses the manifest's
explicit runtime file list, the license, sorted entry names and fixed
timestamps. The archive contains `ProjectVerification/<version>/` and no
repository checkout, tests, build tooling or legacy launcher. Use the
[README installation procedure](README.md#quick-start) to evaluate it in a
fresh module directory. The package tests invoke the installed module outside
the checkout, covering all three frameworks and an unsuccessful process exit.

CI attaches the ZIP and checksum only after both Node matrix legs succeed.
The package job checks its checkout against the workflow commit and builds from
a `git -c core.autocrlf=false archive` snapshot of that commit, not Windows
checkout-converted files. The setting is scoped to the archive command.
For checksum comparison with a CI candidate, use the same pinned runtime and
build from the extracted Git archive rather than a platform-converted working
tree. The builder preserves the input file bytes.
An accepted release should bind a reviewed commit, a version matching the manifest, a package
checksum, and verification for its advertised runtimes. Increment the module
version for a changed release and the result schema version for a breaking
result change. This workflow does not tag or publish a release.

PowerShell Gallery distribution would simplify installation by name, but
requires accepted release identity, publisher credentials and independent
validation of Gallery packaging and dependency behavior. Keep the verified
ZIP as the provisional route. Tool provisioning is automatic only on the
disposable CI runner; consumer hosts should not silently install PowerShell
or an adapter runtime.

## Diagnostic retention

For focused Pester measurements, opt into a project-owned history directory
outside all of the project's Git worktrees. Reuse that same existing absolute
directory across branches. Each attempt writes a separate JSON file:

```powershell
Invoke-ProjectVerification -ProjectRoot $PWD.Path -TestPath './Tests/Example.Tests.ps1' `
    -Serial -HistoryDirectory $projectHistory
```

Selection is by literal test file. Individual-case and group execution
selection are not supported by this slice. Compare measurements with
equivalent selection and mode.

History keeps the original runner outcome, native case outcomes and timing,
and does not retry or classify assertion failures automatically. A failed
case is unclassified until triage establishes a product defect (effectiveness),
test-side interference or flakiness (reliability), or an infrastructure issue.
Timing and execution counts are independent of that attribution. Keep the
directory private; test names and paths can contain project data.

The **caller** owns retained diagnostics. Keep the run directory referenced by
`logPath`, `stderrLogPath` and `resultPath` while investigating or until an
evidence handoff is complete. A retry creates its own directory; keep the runs
needed to explain the eventual result. Save compact, redacted results when
longer retention is needed. Do not commit raw logs, requests or worker results.

For local cleanup, wait for the run and its descendants to stop, identify the
exact run directory from the result, and remove only that directory when it is
no longer required. Never purge the entire system temporary directory or
remove another process's logs. There is no background deletion policy.

On disposable CI runners the raw logs remain in the runner's temp storage.
CI prints the machine-readable result and shares only the candidate ZIP and
SHA-256 artifact (seven-day retention); raw logs are not uploaded.
