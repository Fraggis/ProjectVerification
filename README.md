# ProjectVerification

Shared deterministic development verification for Pester, Node.js native tests,
and Python unittest. The wrappers report native test results as compact JSON and
keep detailed diagnostics in local logs.

Clone or download an exact revision of [ProjectVerification](https://github.com/Fraggis/ProjectVerification)
that you have reviewed. Keep the checkout separate from the project under test.
The wrappers run test code with your permissions; subprocess isolation is not a
security sandbox. Share only redacted diagnostics, not raw logs or worker results.

## Unified module (P0 preview)

For isolated evaluation, copy the contents of
`Source/ProjectVerification` into `ProjectVerification/0.1.0` under a
PowerShell module directory. This does not replace the legacy installations
below. From the project under test:

```powershell
Import-Module ProjectVerification -RequiredVersion 0.1.0
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Pester -TestPath './Tests/Example.Tests.ps1'
$verificationExit = $LASTEXITCODE
```

See the [versioned result contract](Docs/ResultContract.md) for Node and
unittest selections, runtime requirements, and diagnostic retention.
This feature-branch preview is not a release or a migration of existing consumers.
The unified module passed the Windows timeout fixtures on the tested runtimes.
The frozen legacy launcher has a separate Windows Node reporter limitation.
See [Tracking](Tracking.md) for verification scope and audit status.

## PowerShellVerification

A development module for running explicitly selected Pester files in an isolated,
sequential process. Requires PowerShell 7.7.1 or later and
[Pester 6.2.0](https://www.powershellgallery.com/packages/Pester/6.2.0).

Copy `PowerShellVerification.psd1`, `PowerShellVerification.psm1` and
`PesterWorker.ps1` into `PowerShellVerification/0.1.0` under a user module
directory on `$env:PSModulePath`. The installed module directory must remain
`PowerShellVerification`, regardless of the checkout name. Install Pester 6.2.0
separately in a module directory discoverable by PowerShell 7.7.1 or later.
From the project under test, replace the example path with an existing Pester file:

```powershell
Import-Module PowerShellVerification
Invoke-PesterVerification -ProjectRoot (Get-Location).Path -TestPath @('./Tests/Example.Tests.ps1')
$verificationExit = $LASTEXITCODE
```

Test paths are literal; relative paths are resolved against the existing filesystem directory supplied as `ProjectRoot`. Absolute paths remain unchanged. The JSON result includes counts,
per-file discovery, grouped skips and failure diagnostics. Detailed output is in
`logPath` outside the project. Exit codes: 0 passed, 1 failed, 2 execution error,
3 blocked; unexpected nonzero worker exit codes are preserved. Forward the captured
code with `exit $verificationExit` when invoking from an outer process.

The module starts a launcher process so the caller session is not terminated by
process exit handling. The launcher starts a separate worker to isolate Pester and
unexpected test-process termination while retaining the exit-code contract.

Each run retains a uniquely named temporary directory outside the project with
request, structured worker result and `pester.log`. The log contains detailed output
and stack traces; the default JSON omits stack traces. These files are not cleaned
up automatically and may contain sensitive test data. Review and remove them
manually when no longer needed, according to your local retention policy.


## Cross-language launcher (Python and JavaScript)

The existing PowerShell module and its installation contract are unchanged. The separate
cross-language launcher uses Python 3.11+ (standard library only), and Node.js 24 for JavaScript.
It emits one compact JSON object using compatible outcome/exit-code/count fields and retains
detailed test output in a uniquely named temporary directory outside the project. It does not
invoke an AI model or network service. Select tests explicitly; it never runs by default in production.

No pip or npm installation is required for the launcher itself. Keep
`VerifyProject.py` and its sibling `Adapters/` directory together. From the
project under test, substitute the launcher path and the test selection for
your project. Omit the option for a framework you do not use:

```bash
python3 ../ProjectVerification/VerifyProject.py --project-root . \
  --node-test tests/example.test.cjs \
  --python-discover tests
```

JavaScript uses the native Node test event summary (no human-output parsing); Python uses
native unittest result objects. Pass summaries contain counts, duration, and log paths only.
Failed checks include up to five bounded diagnostic messages; more details remain in the local
log. Native runner output and the structured worker result may contain sensitive test data.
Temporary logs are retained for manual cleanup. Python discovery supports unittest's
`test*.py` convention; pytest and Pester invocation through this launcher are not implemented.
The existing Pester module remains independently usable.

A blocked, missing, inconsistent, cancelled, or errored run is not a pass. Counts are null
where runner evidence cannot establish them. The aggregate exit code is 0 for passed,
1 for failed, 2 for execution error, 3 for blocked. Timeouts default to 120 seconds per
runner and attempt process-tree termination. Windows process-tree behavior remains unverified.

Self-test (requires Node 24 for JavaScript cases):

```bash
python3 VerifyProject.py --project-root . --python-discover Tests
```

## Shared adapter policy

Use the supported wrapper for agent-triggered test runs. Select the actual test
framework and focused tests, preserve the native runner's behavior and required
build prerequisites, and emit a compact machine-readable result. Keep verbose
logs outside the project and out of successful model responses. Do not treat
missing, empty, unverified or inconsistent results as passing.

New reusable test framework adapters belong in this repository rather than in
individual projects; project-specific test selection stays with its project.
Prefer native structured output, validate counts and exit status, retain bounded
failure diagnostics, and test success, failure, skips, runner errors, missing
results and timeouts as applicable. If there is no suitable adapter or the
required executables are unavailable, report the exact blocker and seek approval
before using a raw-runner fallback. LLVM lit, GoogleTest and pytest adapters are
not implemented here yet. Avoid personal paths, credentials, private fixtures or
logs in tracked files.

## Contributing and reporting problems

Use the repository's issue tracker for non-sensitive bug reports and proposals.
Include the launcher revision, tool versions, selected framework and a minimal,
sanitized reproduction. For suspected security issues, use GitHub's private
vulnerability reporting if enabled; do not post secrets or full logs publicly.

## License

[MIT](LICENSE).
