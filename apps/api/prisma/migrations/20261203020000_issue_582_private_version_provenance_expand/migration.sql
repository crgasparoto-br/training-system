-- #582 / A-587-001 stage A. Expand the private provenance contract before enforcing it.
-- Existing ExerciseLibrary rows, columns and revision snapshots are not rewritten.
BEGIN;
CREATE TABLE "ExerciseLibraryVersionProvenance" (
  "candidateId" TEXT NOT NULL,
  "sourceId" TEXT NOT NULL,
  "sourceExpectedVersion" INTEGER NOT NULL,
  CONSTRAINT "ExerciseLibraryVersionProvenance_pkey" PRIMARY KEY ("candidateId"),
  CONSTRAINT "ExerciseLibraryVersionProvenance_revision" CHECK (
    "candidateId" <> "sourceId" AND "sourceExpectedVersion" > 0
  ),
  CONSTRAINT "ExerciseLibraryVersionProvenance_candidateId_fkey" FOREIGN KEY ("candidateId")
    REFERENCES "ExerciseLibrary"("id") ON DELETE CASCADE ON UPDATE NO ACTION
    DEFERRABLE INITIALLY DEFERRED,
  CONSTRAINT "ExerciseLibraryVersionProvenance_sourceId_fkey" FOREIGN KEY ("sourceId")
    REFERENCES "ExerciseLibrary"("id") ON DELETE NO ACTION ON UPDATE NO ACTION
    DEFERRABLE INITIALLY DEFERRED
);
CREATE INDEX "ExerciseLibraryVersionProvenance_sourceId_idx" ON "ExerciseLibraryVersionProvenance" ("sourceId");

CREATE FUNCTION issue582_requires_version_source()
RETURNS BOOLEAN LANGUAGE plpgsql VOLATILE AS $requires_version_source$
BEGIN RETURN FALSE; END;
$requires_version_source$;

CREATE FUNCTION issue582_no_unproven_pending_successors()
RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM "ExerciseLibrary" candidate
    WHERE candidate."versionRootId" IS NOT NULL AND candidate."curationStatus" IN ('draft', 'in_review')
      AND NOT EXISTS (
        SELECT 1 FROM "ExerciseLibraryVersionProvenance" proof WHERE proof."candidateId" = candidate."id"
      )
  )
$$;

CREATE FUNCTION issue582_lock_version_candidate(candidate_id TEXT)
RETURNS VOID LANGUAGE SQL AS $$
  SELECT pg_advisory_xact_lock(hashtext('issue582-exercise-source-proof'), hashtext(candidate_id))
$$;

CREATE FUNCTION issue582_protect_version_provenance()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    RAISE EXCEPTION 'Exercise version provenance is immutable' USING ERRCODE = '23514';
  ELSIF TG_OP = 'DELETE' THEN
    IF EXISTS (SELECT 1 FROM "ExerciseLibrary" WHERE "id" = OLD."candidateId") THEN
      RAISE EXCEPTION 'Exercise version provenance may only be removed with its candidate' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;
  PERFORM issue582_lock_version_candidate(NEW."candidateId");
  IF EXISTS (SELECT 1 FROM "ExerciseLibrary" WHERE "id" = NEW."candidateId") THEN
    RAISE EXCEPTION 'Exercise version provenance cannot be added retrospectively' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER issue582_protect_version_provenance
BEFORE INSERT OR UPDATE OR DELETE ON "ExerciseLibraryVersionProvenance"
FOR EACH ROW EXECUTE FUNCTION issue582_protect_version_provenance();

CREATE FUNCTION issue582_check_version_provenance()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  proof "ExerciseLibraryVersionProvenance"%ROWTYPE;
  source_row "ExerciseLibrary"%ROWTYPE;
BEGIN
  IF TG_OP = 'UPDATE' THEN
    -- Never recheck an already-attested source here: approval legitimately retires it first.
    -- Historical publications stay readable, but in strict mode an unproven prior state is not a route to publish.
    IF NEW."versionRootId" IS NOT NULL AND NEW."curationStatus" IS DISTINCT FROM OLD."curationStatus"
       AND NEW."curationStatus" IN ('draft', 'in_review', 'approved')
       AND issue582_requires_version_source()
       AND NOT EXISTS (SELECT 1 FROM "ExerciseLibraryVersionProvenance" p WHERE p."candidateId" = NEW."id")
    THEN
      RAISE EXCEPTION 'Exercise version provenance is required for this transition' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
  END IF;

  -- The existing name guard takes this family lock first; repeat the authoritative check here.
  IF NEW."versionRootId" IS NOT NULL THEN
    PERFORM 1 FROM "ExerciseLibrary"
      WHERE "id" = NEW."versionRootId" AND "contractId" = NEW."contractId" AND "versionRootId" IS NULL FOR UPDATE;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Invalid exercise version family' USING ERRCODE = '23514';
    END IF;
  END IF;
  PERFORM issue582_lock_version_candidate(NEW."id");
  SELECT * INTO proof FROM "ExerciseLibraryVersionProvenance" p WHERE p."candidateId" = NEW."id";
  IF NOT FOUND THEN
    IF NEW."versionRootId" IS NOT NULL AND issue582_requires_version_source() THEN
      RAISE EXCEPTION 'Exercise version provenance is required' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
  END IF;
  IF NEW."versionRootId" IS NULL THEN
    RAISE EXCEPTION 'An exercise root cannot carry successor provenance' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO source_row FROM "ExerciseLibrary"
    WHERE "id" = proof."sourceId" AND "contractId" = NEW."contractId"
      AND COALESCE("versionRootId", "id") = NEW."versionRootId" FOR UPDATE;
  IF NOT FOUND OR source_row."version" IS DISTINCT FROM proof."sourceExpectedVersion"
     OR source_row."curationStatus" NOT IN ('approved','inactive') OR source_row."supersededAt" IS NOT NULL THEN
    RAISE EXCEPTION 'Invalid exercise version source' USING ERRCODE = '23514';
  END IF;
  IF EXISTS (SELECT 1 FROM "ExerciseLibrary" e
    WHERE e."contractId" = NEW."contractId" AND COALESCE(e."versionRootId", e."id") = NEW."versionRootId"
      AND e."id" <> source_row."id" AND e."curationStatus" = 'approved' AND NOT e."legacyGrandfathered") THEN
    RAISE EXCEPTION 'Another exercise publication is already active' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER issue582_exercise_version_source_guard
BEFORE INSERT OR UPDATE OF "curationStatus" ON "ExerciseLibrary"
FOR EACH ROW EXECUTE FUNCTION issue582_check_version_provenance();
COMMIT;
