# Tracking

## Roadmap — unified verification architecture (2026-12-27)

Status: P0 implementation and Windows verification complete at
[`ee14eac`](https://github.com/Fraggis/ProjectVerification/commit/ee14eaca52875f9511faa1cfa8892e82811c883c).
The original audit remains **Blocked**: independently observed applied clean
context and complete candidate-bound audit evidence were not established.
P1 integration, managed configuration distribution, and scoped legacy
retirement are complete; see the P1 closeout below. Candidate acceptance
is separate from unsupported audit-only observations. AgentAudit's prospective
MVP was released; retrospective evaluation remains deferred and the original
audit verdict is unchanged. P2 hosted Mocha has a verified feature candidate; see below.

### Branch strategy and acceptance checkpoints

The P0 and P1 implementation was developed on `feature/unified-verification`
and delivered through reviewed pull requests. During P0, consumer configurations
and pins stayed on their supported revisions. The final reconciliation carries
forward the remaining branch history without merging the obsolete implementation.

The P0 acceptance checkpoints were:

1. **Architecture:** define and review the public interface, versioned result
   contract and agreed hierarchy before implementing the shared orchestration.
2. **Implementation:** all three existing adapters work through the unified
   entry point; verify behavioral equivalence and legacy compatibility within
   the baselines below using existing acceptance scenarios and focused regression tests.
3. **Integration readiness:** verify isolated module installation and
   representative consumer invocation/compatibility without changing live
   consumer configurations. Record environmental limitations separately from
   failures; missing evidence is not a pass.

P0 implementation and verification are complete and independently re-reviewed.
AgentAudit
[PR #1](https://github.com/Fraggis/AgentAudit/pull/1) released the prospective
MVP on `main` at [`ae473829`](https://github.com/Fraggis/AgentAudit/commit/ae473829b9574410c7046934944ff42782a84196); retrospective re-evaluation remains deferred. Preserve the historic verdict and native verification
and independent review evidence; do not rerun unchanged product checks merely
to observe unavailable context isolation. Record only the separate derived
acceptance result and any remaining material blocker when available.

Adopt the [canonical AgentAudit rolling version resolution](https://github.com/Fraggis/DeveloperEnvironment.Configurations/blob/feature/user-scoped-configurations/Docs/MultiAgentEngineeringWorkflow.md#p0-agentaudit-rolling-version-resolution-and-consumer-adoption)
for ordinary future engineering invocations now that the AgentAudit main
release is verified. Start with the exact released revision as an isolated
fixture; use shared rolling main discovery and bind the actual revision for
final integration, not a local permanent pin. Check actual dependencies and
any legacy acceptance checks. Dependent discovery and activation use verified shared configuration. No new ProjectVerification-local resolver. The existing pinned link to the AgentAudit README documents a historical
ProjectVerification consumer dependency, not an instruction to fetch the old
AgentAudit. No independent product-code migration is established or required
solely for the shared policy change. Retain the distinct P1 runtime and consumer
migration gates and all existing explicit release pins. P0/P1 acceptance, live
configuration changes, stable pins, release and merge require applicable material
gates and approvals; audit-only unsupported telemetry alone is not a blocker.
Promote changes to `main` only through an approved pull request.

### Target architecture

Use one installable PowerShell module, `ProjectVerification`, with one
framework-independent public verification entry point,
`Invoke-ProjectVerification`. PowerShell owns shared orchestration; adapters
invoke native test frameworks and retain their structured result semantics.
Require additional runtimes only for adapters that need them. Do not retain
a parallel cross-language orchestrator as a second permanent public interface.

The agreed target repository hierarchy is:

```text
ProjectVerification/
├── .github/
│   └── workflows/
│       └── verify.yml
├── Source/
│   └── ProjectVerification/
│       ├── ProjectVerification.psd1
│       ├── ProjectVerification.psm1
│       ├── Public/
│       │   └── Invoke-ProjectVerification.ps1
│       ├── Private/
│       └── Adapters/
│           ├── Pester/
│           ├── PythonUnittest/
│           └── NodeTest/
├── Tests/
│   ├── Core/
│   └── Adapters/
│       ├── Pester/
│       ├── PythonUnittest/
│       └── NodeTest/
├── Docs/
│   └── ResultContract.md
├── .gitignore
├── LICENSE
├── README.md
├── Development.md
└── Tracking.md
```

Source contains the installable module and native adapter helpers, not separate
language-specific products. Tests are grouped by responsibility. README is
consumer-facing, Development records development and contribution guidance,
ResultContract is the authoritative shared result contract, and Tracking records
milestones and outstanding work. Avoid duplicating canonical guidance between
documents. Add new framework directories as their implementations arrive.

### P0 — foundation and migration

Architecture review accepted the [versioned interface and result contract](Docs/ResultContract.md)
before implementation. The review tightened selection evidence, literal
paths, timeout handling, and native-result precedence. The new module and
adapter fixtures live in the agreed source and test hierarchy; the legacy
launchers and their installation files are unchanged.

The provisional checkpoint stopped after three unsuccessful cycles; the last
Windows run was 27/30, with all three process-tree timeout cases failing.
In the authorized recovery, a bounded native diagnostic showed that attaching
only the supervisor did not capture the actual Node or Python descendants.
The Windows launcher now starts the native worker suspended, verifies its
membership in the same verification job, and resumes it only after that
check. The same three probes then confirmed membership and termination,
including an exited Python worker whose child still held the output pipes.

The seven-file wrapped Windows suite passed **32/32** (exit 0; PowerShell
7.7.1, Pester 6.2.0, Python 3.15.2, Node 26.15.0), including the isolated
module install, legacy Pester harness, live and exited-worker timeout cases,
and the metadata and bounded-diagnostic regressions. A rejected native start
also verifies that the supervisor's exit is not exposed as a native exit.
The unified Node suite separately
passed **5/5** on an isolated checksum-verified Node 24.24.0, including its
timeout case. PowerShell parsing and whitespace checks passed.

The unchanged legacy cross-language launcher passed 6/10 on Windows with
Node 24.24.0. A separate literal-file reproduction confirmed that Node
rejects the legacy drive-letter custom-reporter argument
(`ERR_UNSUPPORTED_ESM_URL_SCHEME`); the unified adapter uses a file URL
and passed. This is a frozen legacy Windows limitation, not a unified
regression. No Linux runtime was available to repeat the historical
Node 24 baseline below. The legacy launcher and consumer pins remain unchanged.

#### Runtime compatibility and consumer dependencies

- Retain Node 24 as the supported minimum for the unified native Node adapter;
  verify the new interface on Node 24 and Node 26. Provision an isolated,
  verified runtime if needed, within the applicable tooling authorization.
- Freeze both legacy launchers at their existing supported baselines. Use
  Node 24 for legacy Node regression/equivalence evidence; do not extend
  `VerifyProject.py` to Node 26 or treat failures outside its supported baseline
  as P0 defects. Preserve existing Pester and Python unittest behavior.
- [WorkflowOrchestrator](https://github.com/Fraggis/WorkflowOrchestrator/blob/0643e1e4c532ca5c249e4da35bd42a3f01df0589/Scheduler/ValidateRecommendationCandidate.js)
  directly fetches a SHA-pinned `VerifyProject.py` and its adapters, invokes
  `python3`, and consumes the structured result, counts and native exit codes.
  Its [verification evidence](https://github.com/Fraggis/WorkflowOrchestrator/blob/0643e1e4c532ca5c249e4da35bd42a3f01df0589/IMPROVEMENTS.md)
  records Node 24.24.0 and Python 3.12.16; 126 JavaScript and 53 Python tests
  passed for the recorded watchdog candidate.
- [JobSearch](https://github.com/Fraggis/JobSearch/blob/bd796d8958a8e8ddbe9458a3911b5130ebeed6c9/Candidates/ALERT_INTAKE_VALIDATION.md)
  uses the cross-language harness for Node and Python checks, including via
  WorkflowOrchestrator's candidate-validation scripts.
- [AgentAudit](https://github.com/Fraggis/AgentAudit/blob/7f366b5bcecbeb892db419a68d469ab7a2b67087/README.md)
  uses the installed legacy `PowerShellVerification` 0.1.0 module at its
  reviewed public pin. No Python-launcher dependency was established there.

These are evidenced consumer dependencies, not an exhaustive inventory of
untracked local or external usage. Keep current pins and deployments unchanged
in P0. Legacy retirement requires verified consumer migration in P1.

#### Implementation checklist

- [x] Design the public command and versioned result contract. Define outcome,
  exit-code, count, diagnostic, logging and compatibility semantics, including
  framework-specific extensions and unavailable counts. Preserve explicit
  framework-specific test selection and required build prerequisites.
- [x] Evaluate optional framework resolution as part of the command design:
  explicit `-Framework` wins, then explicit project configuration (if supported),
  then unambiguous deterministic evidence from the selected tests and project
  metadata. Do not guess from ambiguous filename extensions, installed tools
  or broad project dependencies; block with actionable guidance if unresolved.
  Report the selected framework and resolution method. Never expand test
  selection as a side effect of framework detection. Cover explicit override,
  unambiguous detection, ambiguity, conflict and missing evidence with focused
  tests. Configuration format and exact selection parameters remain design
  decisions.
- [x] Establish the agreed module and repository hierarchy, preserving existing
  consumer installation and invocation contracts during the transition.
- [x] Consolidate and verify shared deterministic orchestration: project/selection
  validation, runtime availability, process lifecycle/isolation, timeouts,
  log management, structured-result validation, outcome/exit codes and JSON
  serialization. Keep native runner invocation, selection and interpretation
  in reusable framework adapters.
- [x] Migrate Pester, Python unittest and native Node tests incrementally, reusing
  existing implementation and acceptance tests. Keep `Invoke-PesterVerification`
  and `VerifyProject.py` compatible within their frozen baselines until consumer
  migration is verified.
  Strengthen Pester count/selected-file reconciliation and retained stack-trace
  assertions; verify Windows behavior for cross-language execution including
  process-tree termination. Do not claim existing runtime evidence for the
  migrated implementation.

### P1 — public project and consumer integration

**Completed 31 December 2026, within the verified scope below.** The unified
module is integrated, applicable managed Windows worktrees have the unified
verification guidance, and the obsolete root launchers and one installed
legacy module version were retired. This does not claim migration of
untracked callers, a production scheduling or pin change, or a stable package
release. P1 acceptance does not turn a blocked or incomplete independent
process audit into a pass.

#### ProjectVerification packaging and retirement

- [PR #1](https://github.com/Fraggis/ProjectVerification/pull/1) merged as
  `17a3497`, with the exact independently reviewed `42d3f2c` tree.
  [Windows CI](https://github.com/Fraggis/ProjectVerification/actions/runs/52639420042)
  passed 37/37 per Node matrix leg. The ZIP contained exactly 15 byte-matching
  Git files (14 runtime files and the license). Building from an exact,
  conversion-disabled Git archive fixed Windows checkout line-ending drift.
  The archive fixture changed from 0/16 to 16/16 exact source blobs,
  including the builder and license. The accepted inner SHA-256 is
  `be2c94bf1d0a6aee43a7c5f927c084f1d7d31fe1ed1fecd29373fae9dfc33a86`.
- [PR #2](https://github.com/Fraggis/ProjectVerification/pull/2) merged as
  `309f87f55ab13e71bcc3325cf3a8c606f5b4870c`, with the exact independently reviewed
  `38beed417e85c7e8410adf7749e774a22205c814` tree. It removed the root
  legacy launchers and obsolete harnesses, retained unified regression
  coverage, and pinned CI's independent bootstrap to
  [`e741b3b`](https://github.com/Fraggis/ProjectVerification/commit/e741b3b8a20dedf30cf71868c902c25ef4312939).
  The [affected Windows matrix](https://github.com/Fraggis/ProjectVerification/actions/runs/52966254377)
  passed 41/41 on both Node 24 and 26, with zero native and wrapper exits,
  no failures, skips, not-run tests, or timeouts. Its ZIP again matched
  all 15 Git entries and the accepted SHA-256. No legacy files were in it.

Earlier isolated Windows comparisons used the same checksum-verified module:
DeveloperEnvironment 6/6 and an installed Pester consumer 19/19, matching
their legacy wrappers. These are comparison results, not deployments. An
earlier 36/36 local Node 26 suite did not retain the outer exit; subsequent
affected package suites passed 5/5 on each Node version with both exits
retained. The exact hosted results above are the acceptance evidence.

#### Consumer integration history

- A short Linux host probe found Node and Python but no PowerShell. A later
  non-interactive Codex Cloud probe demonstrated transport and JSONL delivery,
  not candidate verification. The isolated pinned host bootstrap then passed
  173/173 checks in both the attended and unattended contexts. Runtime
  provisioning remains the execution host's responsibility, not the module's.
- The reconciled cloud validator pair subsequently passed 241/241 unique
  attended checks and 53/53 additional tool checks, with acceptable focused
  independent review. An unattended attempt stopped before native admission;
  the separately approved fresh run passed 241/241 unique native checks,
  all exits zero, with no failures, skips, or not-run tests. The exact
  candidate was accepted with documented timeout-evidence and cross-host
  audit coverage warnings. The domain documentation pull request merged first,
  followed by the central validator integration; both merged trees matched
  the accepted candidates. The ordinary tracked validators
  now use the unified path; immutable, explicit rollback remains supported.
- The approved sequencing exception allowed DeveloperEnvironment's migration
  to reach main after cloud acceptance but before legacy retirement, so
  adoption could be verified.
  An earlier Windows candidate run stopped before an aggregate result after
  journal-test StrictMode count errors; downstream package checks were not
  reached and an export expectation remained open. That historical attempt
  is not passing evidence. The later exact prerequisite merged at
  [`3b6d8af`](https://github.com/Fraggis/DeveloperEnvironment/commit/3b6d8afe1cb1ee31921b9c3b35198c1fc1033eff)
  with the identical tree tested by
  [successful Windows CI](https://github.com/Fraggis/DeveloperEnvironment/actions/runs/52872413014):
  751 passed. This superseded the old prerequisite blocker.
- The audit tool's tracked development procedure adopted the pinned unified
  module. Its four isolated suites passed 112/112 and the staged package was
  independently reviewed. There was no normal verifier call in its tracked
  runtime to migrate. The separate installed-module check confirmed the
  reviewed module's actual discoverability and invocation entry point.

#### Managed rollout and rollback

The reviewed configuration promotion and source selector cutover put unified
verification guidance on the canonical main branch. Five existing, receipt-owned
project package updates changed 13 personal files and passed exact hash and
receipt postflight. Three other managed worktrees already resolved the same
guidance through their existing links and unchanged user bootstrap. All eight
applicable worktrees in the rollout were accounted for; no extra package was
installed, no tracked project files changed, and active client reload was not
inferred. Unrelated role refreshes were outside this scope.

After adoption, the single installed legacy `PowerShellVerification` 0.1.0
version was moved to reversible, non-discoverable quarantine. All three rollback
files retained their exact hashes. Fresh PowerShell discovery no longer found
the legacy module and successfully imported `Invoke-ProjectVerification`
from unified 0.1.0; its 15 installed files were unchanged. Existing supported
rollback pins and
[historical launcher instructions](https://github.com/Fraggis/ProjectVerification/blob/17a3497cfb5042eb7e01a48382509b1519602ed4/Docs/LegacyLaunchers.md)
remain available at immutable revisions. This closeout did not rerun product
tests or change production pins. Later framework expansion, broader distribution
or stable release requires its own applicable acceptance and authorization.

### P2 — framework expansion and additional verification

- [ ] Add pytest support.
- [ ] Add LLVM lit and GoogleTest adapters, preserving focused selection,
  build/rebuild requirements and native structured results.
- **Hosted Mocha MVP — verified feature candidate.** On `feature/mocha-adapter`,
  the [hosted launcher contract](Docs/ResultContract.md#hosted-mocha) uses the
  existing process supervisor and an opt-in Mocha 11 reporter. Literal file
  selection, native outcomes, exit and bounded diagnostics are preserved;
  native Node Test remains separate. No runtime installation or release.
  Independent review of `4cd2bc9` closed dry-run, extra hook-only registration,
  and duplicate terminal outcome findings. The named Tester passed 36/36
  initial selected cases (Mocha, selection, process, package and NodeTest),
  then 16/16 packaged Mocha cases after the corrections, with both exits
  zero in both runs. These are separate runs, not additive. Verified on
  Windows with PowerShell 7.7.1, Pester 6.2.0, Node 26.15.0 and Mocha 11.7.5.
  Subsequent consumer verification against this exact adapter revision established
  hosted CMake Tools focused suites (47/47), an actual packaged Windows extension
  matrix (8/8), and a stacked consumer's focused hosted (4/4) and local coverage
  workflow (3/3), with independent semantic review reported. These are separate
  consumer checks, not additive adapter test counts or a substitute for the
  adapter's own regression suite. The consumer results use Node 26 and Mocha 11.
  The existing Windows Node 24/26 full regression and package jobs passed
  [CI run 53303111936](https://github.com/Fraggis/ProjectVerification/actions/runs/53303111936)
  on `09a2a8f`. The hosted Mocha fixture subsequently passed **16/16** on
  Windows with Node 24.24.0, Mocha 11.7.5, PowerShell 7.7.1 and Pester 6.2.0
  via the pinned bootstrap: all native/wrapper/outer exits zero, no skips,
  not-run tests, or timeout. The runtime tree (`e4020e5`), fixture and package
  builder identities match the reviewed candidate. The Node 26 focused
  evidence remains bound to the same runtime; no independent process-audit
  Pass is claimed. [PR #4](https://github.com/Fraggis/ProjectVerification/pull/4)
  is the authoritative promotion record, including final CI after this
  documentation-only reconciliation. No stable release or installed-module
  update is authorized or claimed.
- [ ] Investigate reusable static analysis and other deterministic verification
  capabilities without expanding the shared test contract prematurely.

### Acceptance and migration requirements

For every migrated or new adapter, retain native structured evidence, validated
counts and outcomes, compact machine-readable results, bounded failure diagnostics,
local detailed logs, timeout and exit-code handling. Missing, empty, unverified
or inconsistent results cannot pass. Verify representative pass, fail, skip,
empty/missing results, runner errors and timeouts as applicable. Preserve
existing public interfaces and output behavior until the verified migration;
exercise installed-module use independently of source checkout and consumers.
Use focused tests during incremental changes and broader regression verification
at migration and release checkpoints. Do not silently fall back to raw runners
or introduce project-local copies of reusable adapters. Consumer-specific
selection/build policy stays in the consuming project.

## Historical verification and adoption

### Publication preparation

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

### PowerShell module extraction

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

### Cross-language verification MVP (2026-12-25)

- Added `VerifyProject.py` with native Node 24 and Python unittest adapters, compact JSON
  result, bounded diagnostics, retained detailed logs, timeout and exit-code handling.
- Verified on Linux with Python 3.12.16 and Node 24.24.0: 10 acceptance scenarios passed
  (success, skipped, failure, missing/empty discovery, import/load errors, timeout).
- The launchers share an outcome/count contract without changing the existing
  PowerShell module name, manifest, worker or consumer interfaces.

### Consumer adoption (2026-12-25)

The shared guidance has been adopted by consumers. Policy deployment is not
evidence that consumer test suites ran. Existing Pester entry points do not
require a new adapter.
