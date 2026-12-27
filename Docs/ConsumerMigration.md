# Consumer migration candidates

These are provisional handoff recipes. They are not changes to consumer
repositories, configuration mappings, deployment pins or live workflows.
Keep the legacy pins until each consumer has passed its own acceptance and
has scoped authorization to migrate.

## Common installation and invocation

In the consumer's verification scratch directory, materialize the approved
package by exact revision and SHA-256. Verify the archive before extraction
and add the fresh module directory to the subprocess's module path. Use
`Import-Module ProjectVerification -RequiredVersion <version>` and verify
that the loaded module comes from that directory. The consumer's test files,
builds, and package checks stay inside its own checkout.

Capture one JSON result and the subprocess exit per invocation. Check
`schemaVersion: 1`, framework, selected scope, required counts, `outcome`,
and agreement between the emitted and process exit codes. A nonzero
`nativeExitCode` is valuable evidence but is not the normalized shell exit.
Do not treat the presence of JSON, a missing count, or partial results as
success. Forward the normalized code from an outer PowerShell script.

## DeveloperEnvironment and installed Pester consumers

- **DeveloperEnvironment:** the candidate replacement for its repository-local
  Pester launcher is `Invoke-ProjectVerification -ProjectRoot <checkout>
  -Framework Pester -TestPath $selectedFiles`. Keep the literal files and
  the verified PowerShell/Pester prerequisites from its development guidance.
  Preserve its separate parsing/static-analysis and module-package checks, and
  keep its existing CI coverage. Map legacy `files`, skip, and failure
  consumption to the documented unified fields before replacing the launcher.
  The unified result does not provide legacy structured grouped skip reasons;
  its log contains detailed failure stacks and whatever skip details Pester
  emits. Verify this difference against the caller's needs. Verify the
  consumer's missing-result and nonzero-worker cases: the unified command
  keeps the worker code in `nativeExitCode` and uses normalized shell codes.
- **Installed Pester consumers:** stage the unified package alongside, not over, the
  `PowerShellVerification` 0.1.0 install. Keep its explicit Pester file list
  and existing Node/SQLite prerequisites for tests that need them. Compare the
  pinned legacy wrapper and installed candidate using the same reviewed
  checkout, cwd, and selection. Change neither the installed module nor its
  documented pin as part of this candidate.

## Pinned cross-language validators

A validator that materializes exact Git objects in private scratch and
invokes the frozen Python launcher should preserve its commit/tree/blob
verification and read-only test purpose. The candidate adapts only
installation and verification:

1. In both the actual attended **and** unattended ChatGPT verification
   executors, resolve PowerShell 7.7.1+ and test a minimal process launch.
   Verify Node and Python separately in the same execution context. Local
   Codex or GitHub Actions availability is not evidence for those hosts.
2. Verify and stage the reviewed module package. If the executor has only
   the existing UTF-8 Git fetch transport, verify the exact ProjectVerification
   commit and tree, materialize the manifest's runtime `FileList` by matching
   each blob ID, and place the files in the versioned module directory. Do not
   try to pass a binary ZIP through the existing text-file fetch helper.
   Invoke Node once per existing literal JavaScript selection and unittest
   separately for the existing discovery scope, in the corresponding
   fixture checkout.
3. If an existing Python check selects only specific test modules, do not
   substitute discovery over their entire parent directory. Verify the
   consumer-approved module identities and curate a scratch discovery
   directory with just those test modules and unchanged sibling dependencies.
   Reconcile the selected fixtures and expected counts. If the historical
   evidence does not establish the exact selection, mark that check unverified.
4. Validate each result before summing counts. Keep the expected totals
   attached to the exact consumer pins and selections. Require each result to report
   `passed` with process and wrapper exit 0 and zero failures, skips, and
   not-run tests. For the existing report, project verified framework results
   to its `checks` fields explicitly: map framework names to the existing
   language labels and carry native codes and durations. Do not pass a
   unified result off as the old aggregate JSON layout.
5. Demonstrate the exact candidate validation, rejection paths, and no
   live workflow or repository mutation on both executors before requesting
   a pin change. If a host cannot run the required PowerShell, retain its
   existing legacy pin; do not install tools implicitly or switch to raw
   runners.

## Evidence and rollout

ProjectVerification verifies the packaged module in a temporary module
directory and a separate fixture project: Pester, independent Node and
unittest invocations, count reconciliation, and failure propagation.
This tests the installation and caller boundary, not the actual consumer
suites or unattended executors. The original source checkout is not on
the test module search path; stronger physical denial of access has not
been established.

After isolated consumer verification, get scoped authorization for the
consumer branch and proposed configuration changes. Keep the prior pin
available for rollback. Retire a duplicate launcher only after each affected
consumer has migrated and demonstrated equivalent operation.
