# Tracking

## Roadmap — unified verification architecture (2026-12-27)

Status: P0 implementation and Windows verification complete at
[`ee14eac`](https://github.com/Fraggis/ProjectVerification/commit/ee14eaca52875f9511faa1cfa8892e82811c883c).
The original audit remains **Blocked**: independently observed applied clean
context and complete candidate-bound audit evidence were not established.
Provisional P1 tooling and isolated migration candidates are implemented. The
revised shared policy separates candidate acceptance from unsupported audit-only
observations. AgentAudit prospective MVP is released; retrospective evaluation
remains deferred and the original audit verdict is unchanged. No live consumer migration
or P2 work has started.

### Branch strategy and acceptance checkpoints

Implement the roadmap on `feature/unified-verification`, branching from the
current `main` containing this roadmap. Preserve any existing work on that
branch; do not reset or recreate it if it already exists. Keep `main` stable
and off-limits for implementation changes until explicit merge approval.
Do not update consumers, their configuration mappings or published revision
pins during P0. Keep existing installations usable on the supported revision.

Work incrementally through P0 in the order below and record evidence in Tracking.
Use these acceptance checkpoints:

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
Proceed with the existing isolated P1 and cloud runtime work. AgentAudit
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
any legacy acceptance checks. Proceed in parallel with selector reconciliation
in an isolated worktree; final dependent discovery/activation must use verified
shared configuration. No new ProjectVerification-local resolver. The existing pinned link to the AgentAudit README documents a historical
ProjectVerification consumer dependency, not an instruction to fetch the old
AgentAudit. No independent product-code migration is established or required
solely for the shared policy change. Retain the distinct P1 runtime and consumer
migration gates and all existing explicit release pins. P0/P1 acceptance, live
configuration changes, stable pins, release and merge require applicable material
gates and approvals; audit-only unsupported telemetry alone is not a blocker.
Keep `main` untouched.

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

Status: The independently accepted packaging candidate is merged as
[`17a3497`](https://github.com/Fraggis/ProjectVerification/commit/17a3497cfb5042eb7e01a48382509b1519602ed4),
with the same tree as `42d3f2c`. The separate pre-promotion retirement
candidate on `feature/p1-legacy-retirement` replaces the CI bootstrap with
the exact reviewed unified module and removes the obsolete root entry
points from the candidate only. Existing installed modules and immutable
consumer rollback pins remain unchanged. Candidate-bound CI, archive
verification and final independent review are separate from prior
packaging acceptance; no live retirement, promotion, or release is implied.

The merged DeveloperEnvironment prerequisite is `3b6d8af`, whose tree is
identical to its successful Windows CI candidate. The accepted cloud
validator pair is integrated and the tracked normal paths use unified
verification; explicit legacy rollback remains available. AgentAudit's
tracked development path on `fae8441` uses the pinned unified module with
retained 112/112 isolated evidence, and a verified side-by-side installation
preserves the prior module. This does not claim coverage of untracked or
external invocations.

The Windows CI matrix uses the reviewed bootstrap wrapper and pinned runtimes.
The workflow gates the versioned ZIP and its checksum on both Node 24 and
Node 26 jobs. Local native evidence: the full suite passed 36/36 on Node 26
before the packaging link check was added; the affected package suite then
passed 5/5 on each of Node 24 and Node 26 with wrapper and outer exit 0.
The full local run's outer exit was not retained. The final package SHA-256
matched the artifact used for both read-only consumer snapshot comparisons:
DeveloperEnvironment 6/6 and an installed Pester consumer 19/19, matching
their legacy wrappers. No real deployment or provider operations ran.

Before the archive correction, at `62bff47`, the successful
[Windows push workflow](https://github.com/Fraggis/ProjectVerification/actions/runs/52620209036)
produced a ZIP with SHA-256
`856fee3574f698ec749a82b27eca63f8edab4072574802f23efc3c0d764165f4`.
The 14 module files and the license matched the corresponding Git blobs after
CRLF-to-LF normalization. Both isolated Windows consumer comparisons used the
ZIP built from Git archive bytes, with
SHA-256 `be2c94bf1d0a6aee43a7c5f927c084f1d7d31fe1ed1fecd29373fae9dfc33a86`.
The package job now builds from the exact workflow commit's Git archive,
with command-scoped `core.autocrlf=false`, retaining the existing builder,
pinned runtime and Windows matrix. In a local Git fixture with all 16 exact
source blobs (including builder and license), ordinary archive under
`core.autocrlf=true` matched 0/16 blobs; the corrected archive matched 16/16.
The module source pin remains `e741b3b8a20dedf30cf71868c902c25ef4312939`.
The exact corrected checkpoint `42d3f2c` passed both Windows matrix legs
(37/37 each) and packaging. The downloaded ZIP matched its checksum and all
15 expected entries byte-for-byte, and independent review accepted this
checkpoint before the identical-tree merge. Do not change the consumer
checksum to accommodate checkout conversion.

The [migration recipes](Docs/ConsumerMigration.md) preserve literal or curated
test selection and per-framework native evidence, without assuming the old
aggregate JSON layout. Local Windows evidence alone cannot establish availability in the actual
attended or unattended verification hosts; separate cloud evidence is recorded
below. Consumer pins are unchanged; live configuration changes, entry-point
retirement and stable release remain subject to applicable acceptance and
authorization.

#### Cloud runtime availability and provisioning ownership

An attended ChatGPT execution shell was probed on 2026-12-29: Linux x86-64,
Node 24.24.0 and Python 3.12.16 were available; `pwsh` did not resolve on
`PATH`. This is direct evidence for that shell, not proof that PowerShell is
absent from every attended host or from WorkflowOrchestrator's unattended
runtime. Probe the actual candidate-validation execution contexts, including
executable resolution, supported version, minimal launch and artifact access.

ProjectVerification owns its runtime requirements, deterministic availability
checks and unified verification behavior; it must not become a runtime
installer. Runtime provisioning belongs to the execution host/integration
layer: WorkflowOrchestrator owns the immediate cloud candidate-validator
bootstrap and unattended feasibility check, using a supported host-provided
runtime or an explicitly authorized isolated, version-pinned and
integrity-verified PowerShell distribution. No implicit downloads, system
installation, live schedule changes or duplicate project-specific installers.
The [DeveloperEnvironment external development-tool provisioning roadmap](https://github.com/Fraggis/DeveloperEnvironment/blob/feature/user-scoped-configurations/Docs/Tracking.md#provision-external-development-tools)
remains the long-term shared orchestration owner. Its current Windows/PowerShell
prerequisites cannot bootstrap a Linux host on which PowerShell is unavailable.
Keep initial host runtime bootstrap separate from tools that require PowerShell
and avoid making the full provisioning roadmap a P1 prerequisite.

The [ORCH-19 host integration](https://github.com/Fraggis/WorkflowOrchestrator/blob/feature/cloud-verification-runtime/IMPROVEMENTS.md#cloud-verification-runtime-feasibility-and-bootstrap-orch-19)
now demonstrates this route in both actual ChatGPT verification contexts.
The opted-in validator at `09952b6` used the exact ProjectVerification P1
candidate `e741b3b`, materialized its manifest FileList by verified Git blob
identity, and provisioned an isolated integrity-verified PowerShell 7.7.1
on Linux x86-64 with Node 24.24.0 and Python 3.12.16. Both attended and
fresh unattended candidate runs passed **173/173** (109 central Node, 42
central Python, 22 JobSearch Node), with no failures, skips or not-run tests
and all native, wrapper and process exits zero. The unattended result was
read back from the completed, disabled one-off task. The current candidate
`a85bc9d` differs from `e741b3b` only in `Tracking.md`; this runtime/module
evidence remains applicable. The hosted Windows package evidence remains
separate. No need to rerun unchanged passing checks solely for a documentation
change or missing audit-only observations.

This completes representative isolated cloud-host compatibility evidence,
not live migration or formal acceptance. Keep the Python launcher and pins
until separately authorized, verified migration. Work in consumer or
provisioning repositories requires separate scoped authorization.

- [x] Improve the public-facing README, establish Development guidance, add
  deterministic CI and repository ignore rules. Present the project as reusable
  native verification for human and AI-assisted development, not as a collection
  of internal tools.
- [ ] Migrate existing consumers to reviewed unified entry points, including
  DeveloperEnvironment's repository-local launchers. Preserve project-specific
  test selection, build prerequisites, package checks and CI behavior. Update
  configuration mappings and verified revision pins as needed. Retire legacy
  entry points and duplicate launchers only after equivalent behavior and
  consumer installation are demonstrated. Confirm stronger physical
  source-checkout isolation if required.
- [x] For WorkflowOrchestrator and JobSearch, establish PowerShell availability
  via isolated provisioning in actual attended and unattended ChatGPT
  verification hosts; verify pinned installation/invocation, compact JSON
  result consumption, counts/outcomes and exit-code handling against the
  representative existing candidate-validator contract (ORCH-19 above).
- [ ] Migrate the live consumer pins only after separately authorized migration
  and applicable acceptance. Retain the frozen legacy pins until then. Migrate
  AgentAudit's installed PowerShell module separately.
- [x] Prepare versioned candidate archives and documented module installation.
  Evaluate PowerShell Gallery and provisioning; stable publication remains gated.
- [x] Define diagnostic retention management.

#### P1 migration sequencing and completion gate

The remaining P1 MVP is adoption of the single unified command and removal of
duplicated legacy implementation after adoption is verified. The reviewed
module candidate is `e741b3b8a20dedf30cf71868c902c25ef4312939`; subsequent changes through `62bff47`
are tracker-only. The distribution correction changes only packaging workflow
and guidance, not the module pin or runtime inputs. Use an exact immutable
candidate (or a separately reviewed successor), not a moving feature head.
Reuse the Windows isolated module and cloud compatibility evidence above;
reverify only affected consumer surfaces.

Prepare the independent consumer migration candidates in parallel: the public
DeveloperEnvironment Pester integration, the separate installed Pester consumer,
and the cloud Node/unittest validator and its domain consumer. The latter two
cloud-side repositories share one runtime bootstrap/result contract and should
be coordinated as one workstream; do not introduce a second provisioning path.
Keep each repository on its separately designated feature branch. Preserve
existing CI, static analysis, release/package checks, literal test selections,
counts, native/normalized exit semantics and rollback pins. A candidate branch
or documentation change is not live adoption.

Record the actual migrated consumer revisions and working installation or
invocation evidence before marking their individual gates complete. Prepare
migration candidates now regardless of unsupported historical audit-only
observations; assess candidate acceptance separately using the current shared
policy. Promote the reviewed module candidate and consumer changes only with
applicable explicit authorization, in dependency order; publish a versioned
module artifact first if consumers require it. Update shared verification
guidance to prefer the unified command once the approved distribution and
consumer path are established. Only after all known consumers have demonstrably
migrated, remove the root legacy launchers, duplicate adapters/workers, obsolete
legacy-specific tests, docs and packaging references; retain meaningful
behavioral regression tests under the unified hierarchy. Preserve prior
immutable revision rollback access and communicate the breaking change. Verify
the resulting package, CI and absence of live legacy references. This is the
final P1 checkpoint; do not start P2 or broader provisioning work.

### Prioritized follow-up — project-owned test telemetry and focused selection (approved design)

A shared verification tool must collect and normalize native evidence, but
each consuming project owns and retains its own test execution history.
ProjectVerification owns the common versioned result/history contract,
framework adapters, reusable collection and analysis, and deterministic
selection/execution mechanisms. The project owns the retained data, storage
location and lifecycle, test definitions, grouping, prerequisites, criticality
and selection policy. AgentAudit references the existing run evidence for
execution and engineering cost attribution; it does not duplicate that history.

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
