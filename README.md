# ProjectVerification

Run focused native tests from one PowerShell command. ProjectVerification
returns compact, machine-readable counts and exit status, while keeping
full runner output in local logs. Use the same command interactively, in
CI, or from an AI-assisted development workflow.

## Quick start

Use PowerShell 7.7.1 or later. Each run needs only its selected framework's
runtime: Pester 6.2.0, Node 24 or later, or Python 3.11 or later.

1. Obtain a module ZIP and SHA-256 from the same reviewed verification
   checkpoint, or [build one locally](Development.md#build-and-install-a-candidate).
   The feature-branch CI artifact is a **candidate**, not a stable release.
2. In a fresh PowerShell session, verify the SHA-256 against the reviewed
   checksum. Extract the ZIP into a fresh directory and add that directory to
   this session's module search path.
3. Run any project-specific build prerequisites, then select the tests:

~~~powershell
$zip = (Resolve-Path -LiteralPath './ProjectVerification-0.1.0.zip').Path
$expected = '<SHA-256 pinned by your reviewed source>'
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $expected) {
    throw 'Package checksum mismatch.'
}

$moduleRoot = Join-Path ([IO.Path]::GetTempPath()) ('pv-modules-' + [guid]::NewGuid().ToString('N'))
Expand-Archive -LiteralPath $zip -DestinationPath $moduleRoot
$env:PSModulePath = $moduleRoot + [IO.Path]::PathSeparator + $env:PSModulePath
Import-Module ProjectVerification -RequiredVersion 0.1.0 -ErrorAction Stop

Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Pester -TestPath './Tests/Example.Tests.ps1'
$verificationExit = $LASTEXITCODE
~~~

For hosted Mocha, see the [launcher and reporter contract](Docs/ResultContract.md#hosted-mocha).
For Node use `-Framework NodeTest -TestPath './tests/example.test.cjs'`. For
unittest use `-Framework PythonUnittest -DiscoverPath './tests'`. Select one
framework per invocation. Test paths are literal and relative to the project,
not the installation. See the [result contract](Docs/ResultContract.md) for
framework resolution, outcome codes, and extension fields.

## Use in CI or an agent workflow

Capture the JSON line and process exit separately. Pass only if the expected
native test selection completed, the result says `passed`, and the codes and
counts agree. An empty, blocked, or partially executed suite is not a pass.
When invoking from a script, forward the captured code with
`exit $verificationExit`.

Read `logPath` and `stderrLogPath` locally for failure investigation. Logs may
contain sensitive test output; share bounded, redacted diagnostics instead.
These wrappers execute test code with your permissions, not in a security
sandbox. See the [retention guidance](Development.md#diagnostic-retention).

## Compatibility and development

Use `Invoke-ProjectVerification` for new work. This tree no longer contains
the root PowerShellVerification module or `VerifyProject.py`. Existing
installations and consumers with a rollback requirement can keep their
exact supported pins; the
[historical launcher guide](https://github.com/Fraggis/ProjectVerification/blob/17a3497cfb5042eb7e01a48382509b1519602ed4/Docs/LegacyLaunchers.md)
remains available at the last pre-retirement mainline revision. Follow the
[consumer migration guide](Docs/ConsumerMigration.md) before changing any
live pin or installed module.

See [Development](Development.md) for tests, CI and package creation, and
[Tracking](Tracking.md) for current acceptance status. Report reproducible
issues with the revision, tool versions, and a redacted result.

## License

[MIT](LICENSE)
