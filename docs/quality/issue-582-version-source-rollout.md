# Issue #582: exact source, in two releases

Keep the current promotion in draft. Stage A is an additive release; it does **not** close A-587-001 or certify the existing promotion. Stage B is a second release with separate exact-SHA validation and independent audit.

## Why the proof is private

Creation, update and review responses and the operational Library list can return ordinary Prisma rows; progress/workout reads nest those rows, and revisions serialize the exercise row into JSON. The predecessor and expected revision are therefore stored as scalars **only** on `ExerciseLibraryVersionProvenance`, not on the public exercise. Prisma ignores relations in ordinary reads unless they are selected explicitly. Keep the existing explicit exercise-detail/snapshot projections and do not add the proof relation to any public include or route DTO. Tests cover approved list/detail, the candidate response and revision snapshot.

## A — expand, then upgrade the application

1. In an isolated PostgreSQL 16 environment, apply only the expansion migration to a pre-change database. Read back that `issue582_requires_version_source()` is false, the candidate and source FKs are initially deferred, and the existing exercise row/HTTP shape is unchanged. Check a normal exercise creation and an old-shaped version creation while running the actual pre-A image. An old-shaped draft has no proof, never gains an invented predecessor and may still follow the old workflow during A only.
2. If runtime and migration roles are different, verify the runtime can SELECT and INSERT the private proof in the intended schema and can perform the existing catalog transaction from the real runtime role. Do not assume the GitHub PostgreSQL owner role represents this deployment, open privileges to PUBLIC, or use secrets in logs. If suitable scoped rights are not already in place, stop for the approved repository/environment access path. Abort or roll back to the previous application if the A canary fails; keep the additive schema and no enforcement claim.
3. Deploy the A application (the startup script applies migrations before opening the API). Check the SHA and role of each version-writing instance, workers and pending deployments. In A, positive v1 → v2 → v3 writes private proof before the candidate in the same transaction; a divergent supplied proof fails. Retain health checks and full critical test/audit evidence. Do not combine the A and B migration files in this rollout.

## B — enforce after the A writers are live

1. Once the A application is healthy everywhere, fence or drain any pre-A version write path, and finish the allowed disposition of existing unproven **pending** successors. Check `issue582_no_unproven_pending_successors()` using counts/boolean only. A stale unproven draft or in-review row can be deactivated through normal curatorial workflow and recreated from an eligible source, without assigning lineage or rewriting history. If a curator cannot safely dispose of a row, keep B blocked. Historic approved/inactive rows remain readable and provenance-unknown.
2. Apply the B migration separately. Under an exclusive ExerciseLibrary lock the migration rechecks the pending condition, then enables enforcement atomically. If the condition changes or the lock cannot be acquired, the transaction fails: read back the effective mode before resuming writes. Use the repository migration recovery procedure only after confirming rollback. Do not mark a failed migration applied.
3. Confirm the guarded mode, and prove with the real runtime identity that an A binary succeeds, a pre-A creation attempt is rejected without new row/revision, and an attempted promotion of a historical unproven successor cannot become approved. The safety rollback target is the **A application**, not the pre-A version or resetting the DB law: A already provides proof and works under the stricter database. Do not turn enforcement off to recover a pre-A writer.
4. Preserve exact-SHA, PostgreSQL migration/test and independent audit evidence. Promotion and production action remain separate decisions. No existing detail serializer, permission, media rule or historical linkage is rewritten by this split.

## Role/cluster preflight evidence (does not authorize a rollout)

The isolated rehearsal can import the tracked `apps/api/scripts/lib/role-cluster-preflight.mjs`
and its `role-cluster-guard.mjs` from the exact material tree. Pin both Git
blobs; the fixture must not embed replacement copies. Both routes must be
admitted by a trusted caller **before** a scoped read-only Prisma lease opens.
The preflight compares only same-batch, seal-bound receipts from the injected
verifier and returns status only. It takes no connection string, reads no
environment configuration and is not called by API startup, migrations or
deployment. The repository does not install live providers or an issuer.

Synthetic evidence can validate the product source and its controlled call path
(B-587-01), not live Render/Actions route identity, the physical provider target,
real credential handling (B-587-03 through B-587-06), or the pre-A image. Do not
use the production deployment or diagnostic workflows as rehearsal entrypoints.
Keep the promotion in draft through the separate rollout decisions above.
