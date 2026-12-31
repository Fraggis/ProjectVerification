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
audit verdict is unchanged. P2 has not started.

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

### Prioritized follow-up — project-owned test telemetry and focused selection (approved design)

The first Pester candidate records native per-case timing and outcomes, explicit
serial mode, actual runner count, and opt-in per-attempt history outside Git.
Exact individual and group selectors are deferred: a discovery-only preview
followed by rediscovery cannot guarantee the cases validated are the cases run.
Failure attribution remains unclassified until triage, and history does not
assert stable case identity across revisions. No parallel scaling was added.

The follow-up adds opt-in stable case IDs, single-actual-discovery selection
for Pester 6.2.0, and a history summary with project-owned failure attribution.
IDs are permanent author-assigned tags, not derived from file position or
display name. The selector checks its actual native discovery before any
selected body runs. Group selection remains separate. Confirmed test-side
concurrency failures count against reliability, not defect effectiveness.

Focused Windows verification of `9f444125` passed all eight telemetry and
installation checks (35.896 s wrapper; native, wrapper and process exits zero).
The prior 7/8 result exposed a no-match count discrepancy: Pester retains
unselected cases in its aggregate but reports zero for their filtered-out
container. The exact single-file path now reconciles both views; the rerun
verified a blocked outcome with zero selected and two discovered.

One matched serial overhead pair on that candidate ran the same 250-case
fixture with collection off and on, in that order. Both passed 250/250 with
one worker. End-to-end wall time was 4.023 s off and 3.903 s on, including
startup and optional history persistence. This single ordered pair does not
establish a speedup or a general overhead bound. No full suite was run.

A shared verification tool must collect and normalize native evidence, but
each consuming project owns and retains its own test execution history.
ProjectVerification owns the common versioned result/history contract,
framework adapters, reusable collection and analysis, and deterministic
selection/execution mechanisms. The project owns the retained data, storage
location and lifecycle, test definitions, grouping, prerequisites, criticality
and selection policy. AgentAudit references the existing run evidence for
execution and engineering cost attribution; it does not duplicate that history.
Provide an explicit single-worker serial measurement mode through the same
deterministic entry point; record actual worker count, mode and comparable
workload/environment in run evidence. Keep serial cost/fixture optimization
comparisons separate from normal concurrent results and dedicated worker
scaling benchmarks. Do not mix per-case timing distributions across modes
or infer reduced aggregate work from lower concurrent wall time. Optimize
avoidable work first; evaluate parallel scaling separately afterward.

Plan the smallest useful implementation: extend native structured per-test
results and exact individual-test/group selection with reconciled selected,
executed and outcome counts, including explicit no-match/error handling.
Collect immutable per-run records with stable project-scoped test identity
(including parameterized instances), revision, framework/toolchain,
environment, run identity, execution context/selection, elapsed time and native
outcome. Preserve attempts and re-runs distinctly; failed assertions,
skips/not-run, timeout/runner error and unknown must not be conflated.
Classify reproducible regression, flaky test, fixture defect or infrastructure
failure only from evidence; otherwise retain unknown. Separate effectiveness
(confirmed genuine product defect detection, including product concurrency
defects), reliability (confirmed test-side concurrency interference, fixture
defects and flaky tests) and execution cost (all attempts/diagnostics/retries).
Test-side concurrency failures count against reliability, never as product
defect detections; a serial pass alone does not establish cause. Preserve
runner/infrastructure attribution separately and unknown classifications;
report classification coverage and actual execution denominators, exclude
skips/not-run, distinguish repeated known defect detections from distinct
regressions where evidence permits. Do not silently interpret unknowns as
zero or equate no observed product defects with no verification value.
Demonstrate deterministic classification/aggregation controls for these cases
in the focused adapter/history acceptance, not a new whole-suite gate.

History must survive branch switches and worktrees of the same repository,
without conflating distinct revisions or environments. Use project-owned
persistent ignored local storage (reuse an existing suitable location;
decide the exact path/retention in design), private raw native logs/result
files, and tracked configuration only for intentional policies. Keep raw
results, machine-specific paths, identifiers and sensitive details out of Git
and public publication. CI emits the same versioned records as existing
artifacts; an explicitly supported project-owned import path can deduplicate
by run identity. Independent runs write separate complete records atomically;
avoid a global shared mutable history, concurrent append corruption or silent
replacement. Use existing tools; no new service/database, scheduler,
central history in ProjectVerification or default telemetry upload.

Initial consumers: DeveloperEnvironment performance investigation. Before
changing selection defaults, demonstrate native data/identity, history
persistence, isolation and count/outcome integrity on representative focused
Pester cases. Validate other supported adapters proportionately as the
contract is adopted. Then use history, measured cost, affected code,
criticality and last-run coverage to recommend test selection within project
policy; historical frequency alone must never remove or suppress required
tests. P1 concurrent execution: provide a bounded, configurable serial/parallel
execution path through the existing public verification interface, reusing
safe framework-native facilities or isolated workers where necessary. Begin
with non-overlapping Pester file groups; consuming projects own resource
isolation, grouping and declared exclusive/serial restrictions. Preserve
exact selection and reconcile shard identities, counts, native outcomes,
missing/duplicate results, errors and timeouts; do not mask missing cases or
failures. Include worker count and execution context in project-owned run
evidence; compare representative equivalent serial and concurrent workloads
(2, 4, 8 workers only where capacity/budget permit), correctness, wall time,
resource use and attributable cost. Keep serial available and set concurrency
by measured environment capability; no second scheduler, unapproved default
or blanket adapter migration. Keep required acceptance and full-suite gates
unchanged until explicitly reviewed and authorized. Default to bounded
concurrency for eligible groups on validated runners, honoring declared
serial/exclusive restrictions. Retain the original failed run and support
focused serial diagnostic selection when evidence suggests interference;
keep attempts distinct and never turn a failed acceptance into a pass by
fallback. Fix isolation or justify an explicit narrow serial exception.

Support incremental adoption rather than an all-or-nothing concurrency
switch: reuse existing project selection/configuration to identify eligible
and exclusive groups, retain exact serial execution for existing constraints,
and expose run evidence sufficient to identify collisions and reconcile
per-group outcomes. Keep classification and remediation backlog in each
consumer's tracker; do not centralize another inventory in the verifier.
Start with DeveloperEnvironment's representative safe Pester groups, then
extend only on demonstrated need and evidence for each supported adapter.
Maintain focused regression coverage for concurrent isolation, failures,
missing results, and serial restrictions. Adoption and remediation are
continuous, with measured checkpoints; no new orchestrator or mandatory
framework-wide retrofit.
Apply telemetry-first comparable
before/after measurement; reuse existing evidence and avoid full-suite runs
solely for diagnostics. This is a prioritized planned capability, not an
implemented schema, benchmark, new runtime or P2 expansion authorization.

### P2 — framework expansion and additional verification

- [ ] Add pytest support.
- [ ] Add LLVM lit and GoogleTest adapters, preserving focused selection,
  build/rebuild requirements and native structured results.
- [ ] Add a Mocha adapter for VS Code CMake Tools; preserve native Node test
  support and each framework's distinct discovery and reporting semantics.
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
