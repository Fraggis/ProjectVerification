# Unified verification contract (version 1)

Import the `ProjectVerification` module and call its only exported command:

```powershell
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Pester -TestPath './Tests/Example.Tests.ps1'
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework NodeTest -TestPath './tests/example.test.cjs'
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework PythonUnittest -DiscoverPath './tests'
```

`-ProjectRoot` is an existing filesystem directory. Select literal files with
`-TestPath` (Pester, NodeTest and Mocha) or one literal discovery directory with
`-DiscoverPath` (unittest's native `test*.py` discovery). Relative paths resolve
against the project root, not the caller's working directory. Do not mix the
two selections. Duplicate file paths are rejected. Node paths containing glob
metacharacters (`*?[]{}!()`) are rejected rather than expanded. The caller retains its
normal build or rebuild prerequisites. As with the legacy launchers, Node and
unittest run from the project root; Pester runs from the isolated request
directory, with wildcard-escaped literal file paths. `-TimeoutSeconds` defaults to 120
(range 1–3600) for the test process.

## Framework resolution

1. A supplied `-Framework` wins, including over malformed project configuration.
2. Otherwise an optional root `.project-verification.json` must be a JSON
   object containing only `"framework"` with one supported name. This file
   selects an adapter, not tests or commands.
3. Otherwise use deterministic evidence: the explicit discovery-directory
   selection denotes unittest; selected `*.Tests.ps1` files denote Pester;
   root `package.json` with `scripts.test` exactly `node --test` denotes native
   Node only alongside selected `*.test.js`, `*.test.cjs`, or `*.test.mjs`
   files. All files must meet the inferred adapter's naming convention.
   Pester and qualifying Node evidence together are a conflict; partial
   matches are ambiguous. Conflict, ambiguity, or no evidence block implicit
   selection with guidance to specify `-Framework`. A malformed package
   manifest does not supply evidence.

The selected framework must still support the supplied selection. Detection
never widens it or depends on installed executables or generic extensions.

## Hosted Mocha

Use Node 24+ and the project's existing Mocha 11 installation. Build first, then
pass the Node launcher and the exact built test files:

```powershell
Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Mocha `
    -MochaLauncher './out/launch-tests.js' -TestPath './out/example.test.js'
```

The launcher runs from the project root and must wait for the hosted test
process. Preserve the environment when starting that process. The hosted
entry point must opt in: when `PROJECT_VERIFICATION_MOCHA_REPORTER` is set,
use that absolute path as Mocha's `reporter` option and register **only** the
absolute files in the JSON array `PROJECT_VERIFICATION_MOCHA_FILES`. Use the
existing runner configuration, hooks and host setup. Outside verification,
keep the project's usual selection and reporting. For example, inside an
existing CommonJS Mocha entry point:

```js
const reporter = process.env.PROJECT_VERIFICATION_MOCHA_REPORTER;
if (reporter) {
    mocha.reporter(reporter);
    for (const file of JSON.parse(process.env.PROJECT_VERIFICATION_MOCHA_FILES)) {
        mocha.addFile(file);
    }
} else {
    // Keep the host's ordinary selection and reporter.
}
```

The host must run one serial Mocha runner. Do not mix this selection with
grep, `.only`, dry run, delayed discovery or additional file registration. Mocha
loads test files before creating the reporter, so the host must register only
the requested files; the reporter rejects mismatched registration before test
bodies or hooks run. It records native runnable outcomes in a fresh run-owned
result file.
A partial file selection, runner or hook error, missing result, or conflicting
exit cannot pass. An empty or entirely skipped run with a clean exit is blocked.
The launcher forwards host success as exit 0 and completed test failure as
exit 1; the wrapper preserves the observed launcher exit separately. Test
failures retain full errors in the native stderr log and bounded JSON diagnostics.

## Result and exit status

The command emits one compact JSON string and sets `$LASTEXITCODE` without
exiting the caller. A script entry point can forward it with
`exit $LASTEXITCODE`. PowerShell's own invocation/binding errors (for example
an unknown parameter) are outside the result contract.

| Field | Meaning |
| --- | --- |
| `schemaVersion` | `1`; breaking changes require a new version. |
| `framework`, `resolution` | Adapter name and `explicit`, `configuration`, or `inferred`; null until resolved. |
| `outcome`, `exitCode` | `passed`/0, `failed`/1, `execution-error`/2, or `blocked`/3. |
| `nativeExitCode`, `timedOut` | Observed adapter-process exit code (including after termination; null when unavailable), and whether the execution deadline expired. |
| `counts` | Null without trustworthy evidence; otherwise nonnegative integer `discovered`, `passed`, `failed`, `skipped`, `notRun`, with discovery equal to their sum excluding itself. |
| `durationSeconds` | Elapsed wall time including setup, validation and reporting. |
| `logPath`, `stderrLogPath`, `resultPath` | Run-owned temporary files outside the project, or null before logging is established. May contain sensitive output; retain locally. |
| `diagnostics`, `omittedDiagnostics` | Up to five bounded entries (`message`, optional `name`, `path`, `line`); number omitted where known. |
| `details` | Adapter-specific evidence; Pester file discovery and versions, Node missing file count, Python runtime version. Consumers should ignore unknown keys. |

A run passes only with completed, reconciled, nonempty native evidence,
at least one pass, no failures or not-run tests, and a successful native exit.
Skips do not count as passes. Native assertion failures report `failed` when
the evidence and exit agree. No tests, an entirely skipped selection, missing
prerequisites, invalid selection and unresolved framework are `blocked`.
Invalid/missing results after launch, runner errors, inconsistent status and
timeouts are `execution-error`. A waiting launcher establishes a Windows job
or POSIX process group before running tests. On Windows the native worker is
created suspended and its membership is verified before it runs. On timeout, stop that execution
scope even if the worker has exited, bound teardown and retain logs. If a
scope cannot be established, the native runner is not started. A termination
exit from the supervisor is not reported as the native worker's exit.
Never interpret a partial result
after a timeout. A selected Node file without a per-file summary alongside a
valid aggregate is blocked on a clean exit and otherwise an execution error.
Node or unittest not-run tests take precedence over assertion failures. Pester
treats runner errors and missing selected containers as execution errors even
when tests fail; an empty container blocks unless a real assertion failed.
Native exit codes never replace the normalized
wrapper code. Full stdout/stderr and the worker result stay local; successful
runs do not embed per-test output. Isolation protects the calling session,
not the machine from untrusted test code.

## Migration boundaries

Only the directory under `Source/ProjectVerification` is the new installable
module. It has no dependency on the checkout, the legacy module, or the legacy
Python launcher. It requires PowerShell 7.7.1 and only the selected adapter's
additional runtime: Pester 6.2.0, Node 24+ (plus project-supplied Mocha 11 for hosted Mocha), or Python 3.11+.

Retain the root legacy launchers and their existing companion files unchanged
while consumers migrate. Native helpers are reused in the new package; any
transitional copies go away with the legacy installation contracts. Legacy JSON,
exit behavior, and installation paths are not redefined by version 1. No
consumer pins, installer mappings, or release infrastructure change in P0.
