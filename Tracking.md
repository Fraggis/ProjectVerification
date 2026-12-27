# Tracking

## Publication preparation

The public candidate preserves the two implementation milestones and uses
the MIT license. The installation contract and runtime files are unchanged.
Historical verification results below describe the corresponding
implementation, not a new suite run for the publication candidate.

The public revision `0538f453668678529bba597e742a222514f0f57a` is the
verified pin for a downstream consumer. Independent review confirmed its module
manifest, module code, worker, and acceptance harness Git blobs match the
previously accepted implementation. The installed module code and worker
match the public pin byte-for-byte; the installed manifest has equivalent
data with a line-ending difference. The existing installation was not
changed and no runtime tests were rerun.

The workflow rollout found both existing local configuration installations
already current. Six CodexAgents files and four OpenSource project files
matched their sources and receipt baselines and remained excluded from Git.
The shared Codex registration was valid, with no pending transaction.
No local configuration files were added to this repository.

## PowerShell module extraction

The initial extraction and corrections were verified and accepted after
independent review. Existing launchers and consumers remain unchanged.

The extraction resolves literal test paths against the explicit project root,
validates worker results, emits compact JSON diagnostics while retaining stacks in
the local log, and documents retention and process isolation.

PowerShell 7.7.1 and PSScriptAnalyzer 1.25.0: the worker, module and acceptance
harness passed parsing and analysis with zero findings before the final harness
correction. The corrected harness separately passed parsing (1/1, exit 0) and
analysis (1/1, zero findings, exit 0). All 17 acceptance scenarios passed their
assertions; the direct harness process exited 0 after its execution session was
polled. These include the intentional failing, blocked and worker-exit scenarios.

The earlier isolated user-style import and execution check passed its assertions,
but did not make the DeveloperEnvironment checkout physically inaccessible. Its
cleanup initially failed because the current directory was in use; the owned
temporary directory was subsequently removed successfully.

Next integration milestone: user-scoped module installation and consumer
integration. Confirm stronger physical source-checkout isolation if required. Static verification
extraction and automatic provisioning remain deferred.

Non-blocking follow-ups:
- Strengthen reconciliation of worker-result counts and selected-file identities.
- Make the retained diagnostic stack-trace acceptance assertion more precise.
- Define future diagnostic retention management.


## Cross-language verification MVP (2026-12-25)

- Added `VerifyProject.py` with native Node 24 and Python unittest adapters, compact JSON
  result, bounded diagnostics, retained detailed logs, timeout and exit-code handling.
- Verified on Linux with Python 3.12.16 and Node 24.24.0: 10 acceptance scenarios passed
  (success, skipped, failure, missing/empty discovery, import/load errors, timeout).
- The launchers share an outcome/count contract without changing the existing
  PowerShell module name, manifest, worker or consumer interfaces.
- Windows acceptance for the cross-language launcher, unified Pester invocation
  and automatic provisioning remain follow-ups.

## Consumer adoption and adapter gaps (2026-12-25)

The shared guidance has been adopted by consumers. Policy deployment is not
evidence that consumer test suites ran. Existing Pester entry points do not
require a new adapter.

Non-blocking roadmap:

- [ ] **DeveloperEnvironment:** migrate repository-local verification launchers
  to reviewed ProjectVerification entry points, preserving project-specific
  test selection, build prerequisites, package checks and existing CI behavior.
  Retire duplicate launchers only after equivalent behavior is verified.
- [ ] **LLVM:** add reusable adapters for lit and GoogleTest. Preserve LLVM's
  focused test selection and build/rebuild requirements and native structured
  results. Keep LLVM-specific policy in the consuming project.
- [ ] **VS Code CMake Tools:** add a reusable Mocha adapter. The existing native
  Node test adapter does not cover Mocha; preserve both frameworks and their
  distinct discovery, exit-status and reporting semantics.

For each new adapter, retain the shared contract: native structured evidence,
compact machine-readable counts and outcomes, bounded failure diagnostics,
local detailed logs, timeout and exit-code handling. Verify representative
pass, fail, skip, empty/missing results and runner-error cases before adoption.
Do not silently fall back to raw test runners or introduce project-local copies
of reusable adapters.

No implementation or test execution is implied by this roadmap.
