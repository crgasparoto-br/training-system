-- #559 candidate v1: exact-cut generated prototype (v2 catalog guard), isolated fixtures only.
BEGIN;
SET LOCAL standard_conforming_strings = on;
SET LOCAL search_path = pg_catalog, public;
SET LOCAL default_tablespace = '';
SET LOCAL default_table_access_method = heap;
DO $issue559_preflight$
DECLARE
  p pg_catalog.pg_roles%ROWTYPE;
  ledger_row_type oid;
  ledger_array_type oid;
BEGIN
  SELECT * INTO STRICT p FROM pg_catalog.pg_roles WHERE rolname = current_user;
  IF current_database() !~ '^i559_empty_[0-9a-f]{12}$'
     OR current_user !~ '^i559_owner_[0-9a-f]{12}$'
     OR current_database() !~ (right(current_user,12) || '$')
     OR current_user <> session_user OR p.rolsuper OR p.rolbypassrls OR p.rolcreaterole OR p.rolcreatedb OR p.rolreplication
     OR current_setting('server_version_num')::integer NOT BETWEEN 160000 AND 169999
     OR current_setting('check_function_bodies') <> 'on' OR current_setting('row_security') <> 'on'
     OR (SELECT datdba FROM pg_catalog.pg_database WHERE datname=current_database()) IS DISTINCT FROM p.oid
     OR EXISTS (SELECT FROM pg_catalog.pg_auth_members WHERE member=p.oid)
     OR EXISTS (SELECT FROM pg_catalog.pg_namespace WHERE nspname NOT IN ('public','pg_catalog','pg_toast','information_schema'))
     OR EXISTS (SELECT FROM pg_catalog.pg_extension WHERE extname <> 'plpgsql')
     OR EXISTS (SELECT FROM pg_catalog.pg_proc WHERE pronamespace='public'::regnamespace)
     OR EXISTS (SELECT FROM pg_catalog.pg_default_acl)
     OR EXISTS (SELECT FROM pg_catalog.pg_class WHERE relnamespace='public'::regnamespace
                  AND relname NOT IN ('_prisma_migrations','_prisma_migrations_pkey'))
     OR (SELECT count(*) FROM public._prisma_migrations) <> 1
     OR NOT EXISTS (SELECT FROM public._prisma_migrations
                    WHERE migration_name='20261223002000_issue_559_empty_install_v2' AND
                    rolled_back_at IS NULL AND finished_at IS NULL AND applied_steps_count=0)
  THEN RAISE EXCEPTION 'Issue 559: refusing non-fixture or non-empty lineage'; END IF;

  -- PostgreSQL creates both types itself when Prisma creates the ledger relation.
  -- Bind both catalog OIDs reciprocally; no wildcard type-name or category allowlist.
  SELECT row_t.oid, array_t.oid INTO ledger_row_type, ledger_array_type
  FROM pg_catalog.pg_class ledger
  JOIN pg_catalog.pg_type row_t
    ON row_t.oid=ledger.reltype AND row_t.typrelid=ledger.oid
   AND row_t.typnamespace=ledger.relnamespace AND row_t.typowner=ledger.relowner
   AND row_t.typtype='c' AND row_t.typisdefined
  JOIN pg_catalog.pg_type array_t
    ON array_t.oid=row_t.typarray AND array_t.typelem=row_t.oid
   AND array_t.typnamespace=row_t.typnamespace AND array_t.typowner=row_t.typowner
   AND array_t.typrelid=0 AND array_t.typtype='b' AND array_t.typcategory='A'
   AND array_t.typisdefined
  WHERE ledger.relname='_prisma_migrations' AND ledger.relnamespace='public'::regnamespace
    AND ledger.relowner=p.oid AND ledger.relkind='r' AND ledger.relpersistence='p';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Issue 559: invalid Prisma ledger type pair';
  END IF;
  IF EXISTS (
    SELECT FROM pg_catalog.pg_type t
    WHERE t.typnamespace='public'::regnamespace AND t.oid NOT IN (ledger_row_type, ledger_array_type)
  ) THEN
    RAISE EXCEPTION 'Issue 559: unexpected public catalog type';
  END IF;
END;
$issue559_preflight$;

CREATE TYPE public."AgendaBookingStatus" AS ENUM (
    'scheduled',
    'completed',
    'canceled',
    'no_show'
);

CREATE TYPE public."AgendaBookingType" AS ENUM (
    'free',
    'fixed_makeup'
);

CREATE TYPE public."AlunoSchedulePlan" AS ENUM (
    'free',
    'fixed'
);

CREATE TYPE public."AnthropometrySegmentType" AS ENUM (
    'principal',
    'opcional',
    'personalizado'
);

CREATE TYPE public."AnthropometrySexApplicability" AS ENUM (
    'masculino',
    'feminino',
    'ambos'
);

CREATE TYPE public."AssessmentAuditAction" AS ENUM (
    'update',
    'delete'
);

CREATE TYPE public."AssessmentScheduleType" AS ENUM (
    'fixed_interval',
    'after_type'
);

CREATE TYPE public."CollaboratorContractStatus" AS ENUM (
    'draft',
    'pending_signature',
    'active',
    'expired',
    'canceled',
    'terminated',
    'legacy'
);

CREATE TYPE public."ContractAuditAction" AS ENUM (
    'CREATED',
    'UPDATED',
    'GENERATED',
    'PDF_GENERATED',
    'SENT',
    'VIEWED',
    'SIGNED',
    'CANCELLED',
    'EXPIRED',
    'ADDENDUM_CREATED'
);

CREATE TYPE public."ContractLinkOrigin" AS ENUM (
    'ELECTRONIC',
    'LEGACY_PDF',
    'LEGACY_DECLARATION'
);

CREATE TYPE public."ContractPartyType" AS ENUM (
    'STUDENT',
    'COLLABORATOR'
);

CREATE TYPE public."ContractStatus" AS ENUM (
    'DRAFT',
    'GENERATED',
    'SENT',
    'VIEWED',
    'SIGNED',
    'CANCELLED',
    'EXPIRED'
);

CREATE TYPE public."ContractTemplateApplicability" AS ENUM (
    'STUDENT',
    'COLLABORATOR',
    'BOTH'
);

CREATE TYPE public."ContractTemplateStatus" AS ENUM (
    'DRAFT',
    'ACTIVE',
    'INACTIVE'
);

CREATE TYPE public."ContractType" AS ENUM (
    'academy',
    'personal'
);

CREATE TYPE public."CountingType" AS ENUM (
    'I',
    'T',
    'R'
);

CREATE TYPE public."ExerciseCurationStatus" AS ENUM (
    'draft',
    'in_review',
    'approved',
    'inactive'
);

CREATE TYPE public."Gender" AS ENUM (
    'male',
    'female',
    'other'
);

CREATE TYPE public."IntegrationType" AS ENUM (
    'garmin',
    'strava',
    'apple_health',
    'dieta_ia'
);

CREATE TYPE public."LoadType" AS ENUM (
    'H',
    'C',
    'E',
    'A',
    'P',
    'O'
);

CREATE TYPE public."MaritalStatus" AS ENUM (
    'single',
    'married',
    'stable_union',
    'divorced',
    'separated',
    'widowed',
    'other'
);

CREATE TYPE public."MovementType" AS ENUM (
    'U',
    'I',
    'O',
    'A'
);

CREATE TYPE public."NotificationType" AS ENUM (
    'new_athlete',
    'training_completed',
    'training_missed',
    'payment_received',
    'plan_expiring',
    'new_training',
    'training_reminder',
    'educator_feedback',
    'progress_achieved',
    'profile_review_requested',
    'profile_review_reminder',
    'profile_review_overdue',
    'assessment_due',
    'assessment_overdue'
);

CREATE TYPE public."Plan" AS ENUM (
    'free',
    'pro',
    'enterprise'
);

CREATE TYPE public."PreRegistrationInviteEventType" AS ENUM (
    'CREATED',
    'SUPERSEDED',
    'REVOKED',
    'FIRST_ACCESSED',
    'ACCESSED',
    'EXPIRED_ON_READ',
    'COMPLETED'
);

CREATE TYPE public."PreRegistrationInvitePurpose" AS ENUM (
    'PRE_REGISTRATION'
);

CREATE TYPE public."PreRegistrationInviteStatus" AS ENUM (
    'ACTIVE',
    'EXPIRED',
    'REVOKED',
    'SUPERSEDED',
    'COMPLETED'
);

CREATE TYPE public."ProfessorManualContext" AS ENUM (
    'avaliacao_fisica',
    'montagem_treino',
    'uso_sistema'
);

CREATE TYPE public."ProfessorManualFormat" AS ENUM (
    'dica_rapida',
    'alerta',
    'exemplo',
    'lembrete_metodo',
    'saiba_mais'
);

CREATE TYPE public."ProfessorRole" AS ENUM (
    'master',
    'professor'
);

CREATE TYPE public."ProfileAuditAction" AS ENUM (
    'update_profile',
    'submit_review',
    'approve_change',
    'reject_change',
    'request_review'
);

CREATE TYPE public."ProfileAuditSource" AS ENUM (
    'student_app',
    'web_admin',
    'system_review',
    'import'
);

CREATE TYPE public."ProntuarioActivityType" AS ENUM (
    'running',
    'strength',
    'mobility',
    'sport',
    'occupational',
    'other'
);

CREATE TYPE public."ProntuarioItemStatus" AS ENUM (
    'active',
    'monitoring',
    'resolved',
    'archived'
);

CREATE TYPE public."ProntuarioMedicationProcedureType" AS ENUM (
    'medication',
    'supplement',
    'procedure',
    'exam',
    'therapy',
    'other'
);

CREATE TYPE public."ProntuarioPainCaseStatus" AS ENUM (
    'active',
    'monitoring',
    'resolved',
    'archived'
);

CREATE TYPE public."ProntuarioRecordStatus" AS ENUM (
    'open',
    'closed',
    'archived'
);

CREATE TYPE public."SessionType" AS ENUM (
    'easy',
    'moderate',
    'threshold',
    'vo2max',
    'anaerobic',
    'recovery',
    'long_run',
    'strength',
    'cross_training'
);

CREATE TYPE public."StudentAssessmentRecordStatus" AS ENUM (
    'draft',
    'completed',
    'superseded',
    'archived'
);

CREATE TYPE public."StudentContractStatus" AS ENUM (
    'draft',
    'pending_signature',
    'active',
    'expired',
    'canceled',
    'terminated'
);

CREATE TYPE public."StudentExternalConnectionStatus" AS ENUM (
    'pending',
    'connected',
    'error',
    'revoked'
);

CREATE TYPE public."StudentLifecycleEventType" AS ENUM (
    'LEAD_CREATED',
    'IDENTIFIER_NORMALIZED_CHANGED',
    'STATUS_CHANGED',
    'ACCOUNT_LINKED',
    'ACCOUNT_UNLINKED',
    'PRE_REGISTRATION_COMPLETED',
    'PRIVACY_CONSENT_RECORDED',
    'ADMIN_REVIEWED',
    'DISCARDED',
    'REOPENED',
    'CONVERTED_TO_ACTIVE_STUDENT',
    'HEALTH_INTAKE_STARTED',
    'HEALTH_INTAKE_SAVED',
    'HEALTH_INTAKE_COMPLETED',
    'HEALTH_INTAKE_MIGRATED',
    'PARQ_STARTED',
    'PARQ_SAVED',
    'PARQ_COMPLETED',
    'PARQ_MIGRATED',
    'PARQ_REVIEWED',
    'PARQ_CONSENT_ACCEPTED',
    'PARQ_CONSENT_REVOKED'
);

CREATE TYPE public."StudentLifecycleStatus" AS ENUM (
    'LEAD',
    'INVITED',
    'PRE_REGISTRATION_IN_PROGRESS',
    'PRE_REGISTRATION_COMPLETED',
    'READY_FOR_ENROLLMENT',
    'ACTIVE_STUDENT',
    'DISCARDED'
);

CREATE TYPE public."StudentMeasurementValueType" AS ENUM (
    'text',
    'number',
    'boolean',
    'json'
);

CREATE TYPE public."StudentOnboardingModuleStatus" AS ENUM (
    'NOT_STARTED',
    'IN_PROGRESS',
    'COMPLETED'
);

CREATE TYPE public."StudentProfileReviewStatus" AS ENUM (
    'pending',
    'completed_no_changes',
    'completed_with_changes',
    'expired',
    'canceled'
);

CREATE TYPE public."StudentRecordSourceType" AS ENUM (
    'student',
    'professional',
    'integration',
    'system'
);

CREATE TYPE public."SubjectiveScaleType" AS ENUM (
    'PSE',
    'PSR'
);

CREATE TYPE public."TrainingPhase" AS ENUM (
    'base',
    'build',
    'peak',
    'recovery',
    'taper'
);

CREATE TYPE public."UserType" AS ENUM (
    'professor',
    'aluno'
);

CREATE TYPE public."WorkoutDayStatus" AS ENUM (
    'planned',
    'in_progress',
    'completed'
);

CREATE TYPE public."WorkoutResistanceRestStatus" AS ENUM (
    'active',
    'completed',
    'skipped',
    'interrupted'
);

CREATE TYPE public."WorkoutSessionExecutionStatus" AS ENUM (
    'not_started',
    'in_progress',
    'paused',
    'completed',
    'partial',
    'not_performed'
);

CREATE TYPE public."WorkoutSubstitutionContext" AS ENUM (
    'planning',
    'review',
    'execution'
);

CREATE TYPE public."WorkoutSubstitutionKind" AS ENUM (
    'exercise',
    'session'
);

CREATE TYPE public."WorkoutSubstitutionStatus" AS ENUM (
    'approved',
    'pending_review',
    'rejected'
);

CREATE TABLE public."AccessPermission" (
    id text NOT NULL,
    "collaboratorFunctionId" text NOT NULL,
    "screenKey" text NOT NULL,
    "blockKey" text DEFAULT ''::text NOT NULL,
    "canView" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "dataScope" text
);

CREATE TABLE public."AdipometryAssessment" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "professorId" text NOT NULL,
    "sequenceNumber" integer NOT NULL,
    code text NOT NULL,
    "assessmentDate" timestamp(3) without time zone NOT NULL,
    status text DEFAULT 'DRAFT'::text NOT NULL,
    "weightKg" numeric(8,2),
    "tricepsMm" numeric(8,2),
    "subscapularMm" numeric(8,2),
    "suprailiacMm" numeric(8,2),
    "abdominalMm" numeric(8,2),
    "thighMm" numeric(8,2),
    "skinfoldTotalMm" numeric(8,4),
    "bodyFatPercentage" numeric(8,4),
    "fatMassKg" numeric(8,4),
    "leanMassKg" numeric(8,4),
    "protocolId" text,
    "protocolCode" text,
    "protocolVersion" integer,
    "calculationSnapshot" jsonb,
    "anthropometryAssessmentId" text,
    notes text,
    "completedAt" timestamp(3) without time zone,
    "correctsAssessmentId" text,
    "correctedByAssessmentId" text,
    "correctionReason" text,
    "correctionAuthorUserId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "protocolSex" text,
    "profileSexSnapshot" text,
    "protocolSexSource" text,
    "protocolSexConfirmedByUserId" text,
    "protocolSexConfirmedAt" timestamp(3) without time zone,
    "protocolSexOverrideReason" text,
    "skinfoldCapacityWarningConfirmedByUserId" text,
    "skinfoldCapacityWarningConfirmedAt" timestamp(3) without time zone,
    "revisionStatus" text DEFAULT 'DRAFT'::text NOT NULL,
    "rootAssessmentId" text NOT NULL,
    "revisionNumber" integer DEFAULT 1 NOT NULL,
    "previousRevisionId" text,
    "correctionCategory" text,
    "correctionStartedAt" timestamp(3) without time zone,
    "correctionCancelledAt" timestamp(3) without time zone,
    "correctionCancelledByUserId" text,
    "correctionCancellationReason" text,
    "protocolChangeConfirmedByUserId" text,
    "protocolChangeConfirmedAt" timestamp(3) without time zone,
    "voidedAt" timestamp(3) without time zone,
    "voidedByUserId" text,
    "voidReason" text,
    "beforeSnapshot" jsonb,
    "afterSnapshot" jsonb,
    "changedFields" jsonb
);

CREATE TABLE public."AdipometryAuditEvent" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "assessmentId" text NOT NULL,
    "actorUserId" text NOT NULL,
    action text NOT NULL,
    reason text,
    "beforeSnapshot" jsonb,
    "afterSnapshot" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."AdipometryClinicalResponsibility" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    domain text NOT NULL,
    "professorId" text NOT NULL,
    "effectiveFrom" timestamp(3) without time zone NOT NULL,
    "effectiveTo" timestamp(3) without time zone,
    "designatedByUserId" text NOT NULL,
    "designatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "endedByUserId" text,
    "endedAt" timestamp(3) without time zone,
    "endReason" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AdipometryProtocol" (
    id text NOT NULL,
    code text NOT NULL,
    version integer NOT NULL,
    name text NOT NULL,
    status text NOT NULL,
    "definitionSnapshot" jsonb NOT NULL,
    reference text,
    "approvedAt" timestamp(3) without time zone,
    "approvedByUserId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AdipometryProtocolApproval" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "protocolId" text NOT NULL,
    "protocolCode" text NOT NULL,
    "protocolVersion" integer NOT NULL,
    "responsibilityId" text NOT NULL,
    "approvedByProfessorId" text NOT NULL,
    "approvedByUserId" text NOT NULL,
    "approvedAt" timestamp(3) without time zone NOT NULL,
    "approvalStatement" text NOT NULL,
    "approvedByNameSnapshot" text NOT NULL,
    "approvedByCrefSnapshot" text NOT NULL,
    "approvedSpecificationHash" text NOT NULL,
    "protocolDefinitionSnapshot" jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "revokedAt" timestamp(3) without time zone,
    "revokedByProfessorId" text,
    "revokedByUserId" text,
    "revocationReason" text,
    "protocolReferenceSnapshot" text NOT NULL
);

CREATE TABLE public."AdipometrySequence" (
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "lastValue" integer DEFAULT 0 NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AgendaBooking" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "professorId" text NOT NULL,
    "spaceId" text,
    "fixedSlotId" text,
    "bookingType" public."AgendaBookingType" NOT NULL,
    status public."AgendaBookingStatus" DEFAULT 'scheduled'::public."AgendaBookingStatus" NOT NULL,
    "bookingDate" timestamp(3) without time zone NOT NULL,
    "startTime" text NOT NULL,
    "endTime" text NOT NULL,
    notes text,
    "canceledReason" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "bookingCivilDate" date,
    "bookingTimeZone" text
);

CREATE TABLE public."Aluno" (
    id text NOT NULL,
    "userId" text,
    "professorId" text,
    age integer,
    weight double precision,
    height double precision,
    "bodyFatPercentage" double precision,
    "vo2Max" double precision,
    "anaerobicThreshold" double precision,
    "maxHeartRate" integer,
    "restingHeartRate" integer,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "lastPasswordResetAt" timestamp(3) without time zone,
    "schedulePlan" public."AlunoSchedulePlan" DEFAULT 'free'::public."AlunoSchedulePlan" NOT NULL,
    "systolicPressure" integer,
    "diastolicPressure" integer,
    "serviceId" text,
    "currentStudentContractId" text,
    "contractId" text NOT NULL,
    status public."StudentLifecycleStatus" DEFAULT 'LEAD'::public."StudentLifecycleStatus" NOT NULL,
    "leadName" text,
    "leadPhone" text,
    "leadPhoneNormalized" text,
    "leadEmail" text,
    "leadEmailNormalized" text,
    "leadCpf" text,
    "leadCpfNormalized" text,
    "birthDate" timestamp(3) without time zone,
    "leadOrigin" text,
    "createdByProfessorId" text,
    "invitedAt" timestamp(3) without time zone,
    "readyForEnrollmentAt" timestamp(3) without time zone,
    "activatedAt" timestamp(3) without time zone,
    "discardedAt" timestamp(3) without time zone,
    "discardReason" text,
    "discardedByProfessorId" text,
    "lastActivityAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "leadAdditionalPhone" text,
    "leadAdditionalPhoneNormalized" text,
    "leadAdditionalEmail" text,
    "leadAdditionalEmailNormalized" text,
    "currentPreRegistrationInviteStatus" public."PreRegistrationInviteStatus",
    "currentPreRegistrationInviteExpiresAt" timestamp(3) without time zone,
    "parqRequiresProfessionalReview" boolean DEFAULT false NOT NULL,
    "canonicalAlunoId" text
);

CREATE TABLE public."AlunoAssessmentPlanItem" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "assessmentTypeId" text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "isRequired" boolean DEFAULT true NOT NULL,
    "cadenceMonths" integer,
    "startDate" timestamp(3) without time zone,
    "nextDueDate" timestamp(3) without time zone,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "lastAssessmentAt" timestamp(3) without time zone
);

CREATE TABLE public."AlunoExerciseProgress" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "exerciseId" text NOT NULL,
    "lastLoad" double precision,
    "maxLoad" double precision,
    "lastUpdated" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."AlunoIntakeForm" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "assessmentDate" timestamp(3) without time zone,
    "mainGoal" text,
    "medicalHistory" text,
    "currentMedications" text,
    "injuriesHistory" text,
    "trainingBackground" text,
    observations text,
    "parqResponses" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "formResponses" jsonb
);

CREATE TABLE public."AlunoProfileReviewSettings" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "reviewPeriodMonths" integer,
    "nextReviewAt" timestamp(3) without time zone,
    "isReviewRequired" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AnthropometryAssessment" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "professorId" text,
    code text NOT NULL,
    "assessmentDate" timestamp(3) without time zone NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AnthropometryAssessmentCorrection" (
    id text NOT NULL,
    "assessmentId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "actorUserId" text,
    "actorProfessorId" text,
    reason text NOT NULL,
    "beforeSnapshot" jsonb NOT NULL,
    "afterSnapshot" jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."AnthropometryAssessmentLifecycle" (
    "assessmentId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    status text DEFAULT 'DRAFT'::text NOT NULL,
    "completedAt" timestamp(3) without time zone,
    "completedByUserId" text,
    "requirementsSnapshot" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."AnthropometryAssessmentValue" (
    id text NOT NULL,
    "assessmentId" text NOT NULL,
    "segmentId" text NOT NULL,
    value text,
    unit text DEFAULT 'cm'::text NOT NULL,
    observation text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AnthropometryObservation" (
    id text NOT NULL,
    "assessmentId" text NOT NULL,
    "segmentId" text,
    text text NOT NULL,
    importable boolean DEFAULT false NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AnthropometrySegment" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    description text,
    "technicalDescription" text,
    "sexApplicability" public."AnthropometrySexApplicability" DEFAULT 'ambos'::public."AnthropometrySexApplicability" NOT NULL,
    type public."AnthropometrySegmentType" DEFAULT 'principal'::public."AnthropometrySegmentType" NOT NULL,
    "order" integer DEFAULT 0 NOT NULL,
    active boolean DEFAULT true NOT NULL,
    "importByDefault" boolean DEFAULT true NOT NULL,
    "importObservationByDefault" boolean DEFAULT false NOT NULL,
    "femaleImageUrl" text,
    "maleImageUrl" text,
    "tutorialVideoUrl" text,
    "formulaHint" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."AnthropometrySegmentCompletionRequirement" (
    "segmentId" text NOT NULL,
    "contractId" text NOT NULL,
    "isRequired" boolean DEFAULT false NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "configuredAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."Assessment" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "typeId" text NOT NULL,
    "assessmentDate" timestamp(3) without time zone NOT NULL,
    "filePath" text NOT NULL,
    "originalFileName" text NOT NULL,
    "mimeType" text NOT NULL,
    "fileSize" integer NOT NULL,
    "extractedData" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "professorId" text,
    title text,
    "uploadSource" text
);

CREATE TABLE public."AssessmentAuditLog" (
    id text NOT NULL,
    "assessmentId" text NOT NULL,
    "professorId" text NOT NULL,
    action public."AssessmentAuditAction" NOT NULL,
    "beforeData" jsonb,
    "afterData" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."AssessmentType" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    code text NOT NULL,
    description text,
    "scheduleType" public."AssessmentScheduleType" NOT NULL,
    "intervalMonths" integer,
    "afterTypeId" text,
    "offsetMonths" integer,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Bank" (
    id text NOT NULL,
    code text NOT NULL,
    description text NOT NULL,
    ispb text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CapacityPlanningCycle" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "responsibleProfessorId" text NOT NULL,
    "parentId" text,
    level text NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    objective text,
    "startDate" timestamp(3) without time zone,
    "endDate" timestamp(3) without time zone,
    "loadCode" text,
    volume text,
    frequency text,
    "capacityParameters" jsonb DEFAULT '{}'::jsonb NOT NULL,
    status text DEFAULT 'planned'::text NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CapacityPrescription" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    capacity text NOT NULL,
    status text DEFAULT 'planned'::text NOT NULL,
    "currentVersion" integer DEFAULT 0 NOT NULL,
    "createdByProfessorId" text NOT NULL,
    "updatedByProfessorId" text NOT NULL,
    "publishesTodayWorkout" boolean DEFAULT false NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CapacityPrescriptionAlertRecord" (
    id text NOT NULL,
    "versionId" text NOT NULL,
    code text NOT NULL,
    message text NOT NULL,
    severity text NOT NULL,
    "sourceRefId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."CapacityPrescriptionGoalLink" (
    id text NOT NULL,
    "versionId" text NOT NULL,
    "goalId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."CapacityPrescriptionParameterSet" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    capacity text NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    version integer NOT NULL,
    "methodologyVersion" text NOT NULL,
    parameters jsonb NOT NULL,
    "isCurrent" boolean DEFAULT true NOT NULL,
    "createdByProfessorId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CapacityPrescriptionSource" (
    id text NOT NULL,
    "versionId" text NOT NULL,
    "sourceType" text NOT NULL,
    "sourceId" text NOT NULL,
    label text NOT NULL,
    "assessedAt" timestamp(3) without time zone,
    origin text,
    "sourceVersion" text,
    "responsibleProfessorId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."CapacityPrescriptionVersion" (
    id text NOT NULL,
    "prescriptionId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "responsibleProfessorId" text NOT NULL,
    capacity text NOT NULL,
    status text NOT NULL,
    version integer NOT NULL,
    "technicalJustification" text NOT NULL,
    "professorSummary" text NOT NULL,
    "studentMessage" text,
    "methodologyVersion" text,
    "parameterSetIds" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    parameters jsonb,
    "publishesTodayWorkout" boolean DEFAULT false NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."CapacityTechnicalCatalogItem" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    category text NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "isCurrent" boolean DEFAULT true NOT NULL,
    "createdByProfessorId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CollaboratorContract" (
    id text NOT NULL,
    "collaboratorId" text NOT NULL,
    "contractId" text,
    status public."CollaboratorContractStatus" DEFAULT 'draft'::public."CollaboratorContractStatus" NOT NULL,
    origin public."ContractLinkOrigin" DEFAULT 'ELECTRONIC'::public."ContractLinkOrigin" NOT NULL,
    "startDate" timestamp(3) without time zone,
    "endDate" timestamp(3) without time zone,
    "signedAt" timestamp(3) without time zone,
    "canceledAt" timestamp(3) without time zone,
    "cancellationReason" text,
    notes text,
    "legacyDocumentUrl" text,
    "legacySourceKey" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."CollaboratorFunctionOption" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    code text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "isSystem" boolean DEFAULT false NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ConsolidatedPrescription" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "currentVersion" integer DEFAULT 1 NOT NULL,
    "currentStatus" text DEFAULT 'draft'::text NOT NULL,
    "createdByProfessorId" text NOT NULL,
    "updatedByProfessorId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ConsolidatedPrescriptionCapacityBlock" (
    id text NOT NULL,
    "assemblyVersionId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "capacityPrescriptionVersionId" text NOT NULL,
    capacity text NOT NULL,
    "capacityVersion" integer NOT NULL,
    "capacityStatus" text NOT NULL,
    "position" integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ConsolidatedPrescriptionDataRef" (
    id text NOT NULL,
    "assemblyVersionId" text NOT NULL,
    role text NOT NULL,
    "sourceType" text NOT NULL,
    "sourceId" text NOT NULL,
    label text,
    "assessedAt" timestamp(3) without time zone,
    origin text,
    "sourceVersion" text,
    "responsibleProfessorId" text,
    context jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ConsolidatedPrescriptionOperationalRelease" (
    id text NOT NULL,
    "assemblyId" text NOT NULL,
    "sourceAssemblyVersionId" text NOT NULL,
    "sourceAssemblyVersion" integer NOT NULL,
    "releasedAssemblyVersionId" text NOT NULL,
    "releasedAssemblyVersion" integer NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "trainingPlanId" text NOT NULL,
    "workoutTemplateId" text NOT NULL,
    "requestFingerprint" text NOT NULL,
    "releasedByProfessorId" text NOT NULL,
    "releasedAt" timestamp(3) without time zone NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ConsolidatedPrescriptionVersion" (
    id text NOT NULL,
    "assemblyId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    version integer NOT NULL,
    "previousVersionId" text,
    status text NOT NULL,
    "responsibleProfessorId" text NOT NULL,
    "technicalObservation" text,
    "professorJustification" text NOT NULL,
    "studentInstruction" text,
    "reviewedByProfessorId" text,
    "reviewedAt" timestamp(3) without time zone,
    "approvedByProfessorId" text,
    "approvedAt" timestamp(3) without time zone,
    "blockedByProfessorId" text,
    "blockedAt" timestamp(3) without time zone,
    "blockReason" text,
    "createdByProfessorId" text NOT NULL,
    conflicts jsonb DEFAULT '[]'::jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."Contract" (
    id text NOT NULL,
    type public."ContractType" NOT NULL,
    document text NOT NULL,
    name text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    cref text,
    "addressStreet" text,
    "addressNumber" text,
    "addressNeighborhood" text,
    "addressCity" text,
    "addressState" text,
    "addressComplement" text,
    "addressZipCode" text,
    "logoUrl" text,
    "tradeName" text
);

CREATE TABLE public."ContractAuditLog" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "actorUserId" text,
    action public."ContractAuditAction" NOT NULL,
    details jsonb,
    "ipAddress" text,
    "userAgent" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ContractDataCloneLog" (
    id text NOT NULL,
    "sourceContractId" text NOT NULL,
    "targetContractId" text NOT NULL,
    "professorId" text,
    "parametersCreated" integer NOT NULL,
    "parametersSkipped" integer NOT NULL,
    "exercisesCreated" integer NOT NULL,
    "exercisesSkipped" integer NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "assessmentTypesCreated" integer DEFAULT 0 NOT NULL,
    "assessmentTypesSkipped" integer DEFAULT 0 NOT NULL
);

CREATE TABLE public."ContractSignature" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "signerName" text NOT NULL,
    "signerCpf" text NOT NULL,
    "signerEmail" text,
    "ipAddress" text,
    "userAgent" text,
    "acceptedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "documentHash" text NOT NULL,
    method text DEFAULT 'INTERNAL_ELECTRONIC_ACCEPTANCE'::text NOT NULL
);

CREATE TABLE public."ContractTemplate" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    description text,
    "serviceId" text,
    version integer DEFAULT 1 NOT NULL,
    status public."ContractTemplateStatus" DEFAULT 'DRAFT'::public."ContractTemplateStatus" NOT NULL,
    "headerHtml" text DEFAULT ''::text NOT NULL,
    "footerHtml" text DEFAULT ''::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    applicability public."ContractTemplateApplicability" DEFAULT 'STUDENT'::public."ContractTemplateApplicability" NOT NULL
);

CREATE TABLE public."ContractTemplateClause" (
    id text NOT NULL,
    "templateId" text NOT NULL,
    "order" integer NOT NULL,
    title text NOT NULL,
    "bodyHtml" text NOT NULL,
    required boolean DEFAULT true NOT NULL,
    editable boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."CyclicStimulus" (
    id text NOT NULL,
    "matrixId" text NOT NULL,
    "mesocycleNumber" integer NOT NULL,
    "weekNumber" integer NOT NULL,
    "totalVolumeMinutes" double precision,
    "totalVolumeKm" double precision,
    "runningVolumeKm" double precision,
    "countZ1" integer,
    "countZ2" integer,
    "countZ3" integer,
    "countZ4" integer,
    "countZ5" integer,
    "minutesZ1" double precision,
    "minutesZ2" double precision,
    "minutesZ3" double precision,
    "minutesZ4" double precision,
    "minutesZ5" double precision,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ExerciseLibrary" (
    id text NOT NULL,
    name text NOT NULL,
    "videoUrl" text,
    "loadType" public."LoadType",
    "movementType" public."MovementType",
    "countingType" public."CountingType",
    category text,
    "muscleGroup" text,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "contractId" text NOT NULL,
    aliases text[] DEFAULT ARRAY[]::text[] NOT NULL,
    capacity text,
    equipment text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "primaryMuscleGroups" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "secondaryMuscleGroups" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "movementPattern" text,
    joints text[] DEFAULT ARRAY[]::text[] NOT NULL,
    laterality text,
    difficulty text,
    instructions text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "commonErrors" text[] DEFAULT ARRAY[]::text[] NOT NULL,
    regressions text[] DEFAULT ARRAY[]::text[] NOT NULL,
    progressions text[] DEFAULT ARRAY[]::text[] NOT NULL,
    alternatives text[] DEFAULT ARRAY[]::text[] NOT NULL,
    restrictions text[] DEFAULT ARRAY[]::text[] NOT NULL,
    alerts text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "mediaOrigin" text,
    "mediaLicense" text,
    "mediaAuthor" text,
    "curationStatus" public."ExerciseCurationStatus" DEFAULT 'draft'::public."ExerciseCurationStatus" NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "createdByUserId" text,
    "reviewedByUserId" text,
    "reviewedAt" timestamp(3) without time zone,
    "lastModifiedByUserId" text,
    "lastCurationAction" text,
    "legacyGrandfathered" boolean DEFAULT false NOT NULL,
    "contentVersion" integer DEFAULT 1 NOT NULL,
    "systemDefault" boolean DEFAULT false NOT NULL,
    "versionRootId" text,
    "supersededAt" timestamp(3) without time zone
);

CREATE TABLE public."ExerciseLibraryRevision" (
    id text NOT NULL,
    "exerciseId" text NOT NULL,
    "contractId" text NOT NULL,
    version integer NOT NULL,
    "actorUserId" text,
    action text NOT NULL,
    snapshot jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ExerciseLibraryVersionProvenance" (
    "candidateId" text NOT NULL,
    "sourceId" text NOT NULL,
    "sourceExpectedVersion" integer NOT NULL
);

CREATE TABLE public."FixedScheduleSlot" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "professorId" text NOT NULL,
    "spaceId" text,
    "dayOfWeek" integer NOT NULL,
    "startTime" text NOT NULL,
    "endTime" text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."GeneratedContract" (
    id text NOT NULL,
    "companyContractId" text NOT NULL,
    "templateId" text NOT NULL,
    "templateVersion" integer NOT NULL,
    "alunoId" text,
    "responsavelName" text,
    "responsavelCpf" text,
    "responsavelEmail" text,
    "serviceId" text,
    "professorId" text,
    status public."ContractStatus" DEFAULT 'DRAFT'::public."ContractStatus" NOT NULL,
    title text NOT NULL,
    "renderedHtml" text NOT NULL,
    "dataSnapshot" jsonb NOT NULL,
    "pdfPath" text,
    "publicTokenHash" text,
    "publicTokenExpiresAt" timestamp(3) without time zone,
    "externalProvider" text,
    "externalEnvelopeId" text,
    "documentHash" text,
    "signedAt" timestamp(3) without time zone,
    "cancelledAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "partyType" public."ContractPartyType" DEFAULT 'STUDENT'::public."ContractPartyType" NOT NULL,
    "collaboratorId" text,
    origin public."ContractLinkOrigin" DEFAULT 'ELECTRONIC'::public."ContractLinkOrigin" NOT NULL
);

CREATE TABLE public."HourlyRateLevel" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    code text NOT NULL,
    label text NOT NULL,
    "minValue" numeric(10,2),
    "maxValue" numeric(10,2),
    "order" integer NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Integration" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    type public."IntegrationType" NOT NULL,
    "accessToken" text,
    "refreshToken" text,
    "expiresAt" timestamp(3) without time zone,
    "lastSync" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Macrocycle" (
    id text NOT NULL,
    "planId" text NOT NULL,
    name text NOT NULL,
    phase public."TrainingPhase" NOT NULL,
    "weekStart" integer NOT NULL,
    "weekEnd" integer NOT NULL,
    "focusAreas" text[],
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Macronutrients" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "carbohydratesPercentage" double precision NOT NULL,
    "proteinsPercentage" double precision NOT NULL,
    "lipidsPercentage" double precision NOT NULL,
    "dailyCalories" integer,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Mesocycle" (
    id text NOT NULL,
    "macrocycleId" text NOT NULL,
    "weekNumber" integer NOT NULL,
    "startDate" timestamp(3) without time zone NOT NULL,
    "endDate" timestamp(3) without time zone NOT NULL,
    focus text,
    "volumeTarget" double precision,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Microcycle" (
    id text NOT NULL,
    "mesocycleId" text NOT NULL,
    "dayOfWeek" integer NOT NULL,
    "sessionType" public."SessionType" NOT NULL,
    "durationMinutes" integer NOT NULL,
    "distanceKm" double precision,
    "intensityPercentage" double precision NOT NULL,
    "paceMinPerKm" double precision,
    "heartRateZone" integer,
    instructions text,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Notification" (
    id text NOT NULL,
    "userId" text NOT NULL,
    type public."NotificationType" NOT NULL,
    title text NOT NULL,
    message text NOT NULL,
    data jsonb,
    "emailSent" boolean DEFAULT false NOT NULL,
    "smsSent" boolean DEFAULT false NOT NULL,
    "whatsappSent" boolean DEFAULT false NOT NULL,
    "emailError" text,
    "smsError" text,
    "whatsappError" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "sentAt" timestamp(3) without time zone
);

CREATE TABLE public."NotificationPreferences" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "emailEnabled" boolean DEFAULT true NOT NULL,
    "smsEnabled" boolean DEFAULT true NOT NULL,
    "whatsappEnabled" boolean DEFAULT true NOT NULL,
    "emailFrequency" text NOT NULL,
    "smsFrequency" text NOT NULL,
    "whatsappFrequency" text NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."NutritionPlan" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    plan jsonb NOT NULL,
    source text NOT NULL,
    "rawResponse" text,
    "validFrom" timestamp(3) without time zone NOT NULL,
    "validUntil" timestamp(3) without time zone NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."NutritionWeekly" (
    id text NOT NULL,
    "matrixId" text NOT NULL,
    "mesocycleNumber" integer NOT NULL,
    "weekNumber" integer NOT NULL,
    "dailyCalories" double precision,
    "carbohydratesG" double precision,
    "proteinsG" double precision,
    "lipidsG" double precision,
    "hydrationLiters" double precision,
    supplements text,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Payment" (
    id text NOT NULL,
    "professorId" text NOT NULL,
    "stripeId" text NOT NULL,
    amount double precision NOT NULL,
    currency text NOT NULL,
    status text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."PeriodizationMatrix" (
    id text NOT NULL,
    "planId" text NOT NULL,
    "totalMesocycles" integer NOT NULL,
    "weeksPerMesocycle" integer NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."PeriodizationTemplate" (
    id text NOT NULL,
    "professorId" text,
    name text NOT NULL,
    description text,
    category text NOT NULL,
    "totalMesocycles" integer NOT NULL,
    "weeksPerMesocycle" integer NOT NULL,
    "templateData" jsonb NOT NULL,
    "isPublic" boolean DEFAULT false NOT NULL,
    "usageCount" integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."PostWorkoutFeedbackOperation" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "scopeKey" text NOT NULL,
    "operationKey" text NOT NULL,
    "payloadFingerprint" text NOT NULL,
    action text NOT NULL,
    "baseRevisionId" text,
    "resultingRevisionId" text NOT NULL,
    "lifecycleEventId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."PostWorkoutFeedbackRevision" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "executionId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "scopeKey" text DEFAULT 'session'::text NOT NULL,
    capacity text,
    "revisionNumber" integer NOT NULL,
    "previousRevisionId" text,
    "perceptionAuthorActor" text NOT NULL,
    "perceptionAuthorUserId" text,
    "revisedByActor" text NOT NULL,
    "revisedByUserId" text,
    "correctionReason" text,
    "values" jsonb NOT NULL,
    signals jsonb NOT NULL,
    "ruleSetVersion" text NOT NULL,
    "originReleaseId" text NOT NULL,
    "originWorkoutTemplateId" text NOT NULL,
    "originTrainingPlanId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."PreRegistrationGuardianAuthorization" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "guardianUserId" text NOT NULL,
    purpose text DEFAULT 'PRE_REGISTRATION'::text NOT NULL,
    relationship text,
    status text DEFAULT 'PENDING'::text NOT NULL,
    "validatedAt" timestamp(3) without time zone,
    "validatedByUserId" text,
    "revokedAt" timestamp(3) without time zone,
    "revokedByUserId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."PreRegistrationInvite" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    purpose public."PreRegistrationInvitePurpose" DEFAULT 'PRE_REGISTRATION'::public."PreRegistrationInvitePurpose" NOT NULL,
    "tokenHash" text NOT NULL,
    status public."PreRegistrationInviteStatus" DEFAULT 'ACTIVE'::public."PreRegistrationInviteStatus" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "expiresAt" timestamp(3) without time zone NOT NULL,
    "createdByProfessorId" text,
    "createdByUserId" text,
    "firstAccessedAt" timestamp(3) without time zone,
    "lastAccessAt" timestamp(3) without time zone,
    "completedAt" timestamp(3) without time zone,
    "revokedAt" timestamp(3) without time zone,
    "revokedByProfessorId" text,
    "revocationReason" text,
    "supersededAt" timestamp(3) without time zone,
    "replacesInviteId" text
);

CREATE TABLE public."PreRegistrationInviteEvent" (
    id text NOT NULL,
    "inviteId" text NOT NULL,
    "eventType" public."PreRegistrationInviteEventType" NOT NULL,
    "actorUserId" text,
    "actorProfessorId" text,
    "actorIsPublic" boolean DEFAULT false NOT NULL,
    "ipAddress" text,
    "userAgent" text,
    metadata jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."PreWorkoutCheckIn" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    psr integer,
    "sleepQuality" integer,
    fatigue integer,
    "painLevel" integer,
    motivation integer,
    "availableMinutes" integer,
    notes text,
    "ruleSetVersion" text NOT NULL,
    "ruleSnapshot" jsonb NOT NULL,
    "createdByUserId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."PreWorkoutCheckInOperation" (
    id text NOT NULL,
    "checkInId" text NOT NULL,
    "operationKey" text NOT NULL,
    "payloadFingerprint" text NOT NULL,
    action text NOT NULL,
    "lifecycleEventId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ProfessionalActorMembership" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "contractId" text NOT NULL,
    "collaboratorFunctionId" text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."Professor" (
    id text NOT NULL,
    "userId" text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "contractId" text NOT NULL,
    role public."ProfessorRole" DEFAULT 'professor'::public."ProfessorRole" NOT NULL,
    "collaboratorFunctionId" text NOT NULL,
    "responsibleManagerId" text,
    "admissionDate" timestamp(3) without time zone,
    "currentStatus" text,
    "operationalRoleIds" text[] DEFAULT ARRAY[]::text[],
    "hourlyRates" jsonb,
    "hasSignedContract" boolean DEFAULT false NOT NULL,
    "signedContractDocumentUrl" text,
    "dismissalDate" timestamp(3) without time zone,
    "currentCollaboratorContractId" text
);

CREATE TABLE public."ProfessorAvailability" (
    id text NOT NULL,
    "professorId" text NOT NULL,
    "dayOfWeek" integer NOT NULL,
    "startTime" text NOT NULL,
    "endTime" text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProfessorManualItem" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    code text NOT NULL,
    title text NOT NULL,
    content text NOT NULL,
    format public."ProfessorManualFormat" NOT NULL,
    context public."ProfessorManualContext" NOT NULL,
    "servicoContratado" text,
    setor text,
    item text,
    frase text,
    "productArea" text NOT NULL,
    "productMoment" text,
    "linkLabel" text,
    "linkHref" text,
    "order" integer DEFAULT 0 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."Profile" (
    id text NOT NULL,
    "userId" text NOT NULL,
    name text NOT NULL,
    avatar text,
    phone text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "birthDate" timestamp(3) without time zone,
    gender public."Gender",
    cpf text,
    rg text,
    "maritalStatus" public."MaritalStatus",
    "addressStreet" text,
    "addressNumber" text,
    "addressComplement" text,
    "addressZipCode" text,
    "instagramHandle" text,
    cref text,
    "professionalSummary" text,
    "lattesUrl" text,
    "companyDocument" text,
    "bankName" text,
    "bankBranch" text,
    "bankAccount" text,
    "pixKey" text,
    "legalFinancialProvidedAt" timestamp(3) without time zone,
    "legalFinancialProvidedByProfessorId" text,
    "legalFinancialValidatedAt" timestamp(3) without time zone,
    "legalFinancialValidatedByProfessorId" text,
    "addressNeighborhood" text,
    "addressCity" text,
    "addressState" text,
    "bankCode" text
);

CREATE TABLE public."ProfileReviewPolicy" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "defaultReviewPeriodMonths" integer DEFAULT 4 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    sections jsonb NOT NULL,
    "reminderBeforeDays" integer,
    "reminderAfterDays" integer,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProgressMetric" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    date timestamp(3) without time zone NOT NULL,
    weight double precision,
    "bodyFatPercentage" double precision,
    "vo2MaxEstimated" double precision,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ProntuarioActivityHistory" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    "activityType" public."ProntuarioActivityType" DEFAULT 'other'::public."ProntuarioActivityType" NOT NULL,
    description text NOT NULL,
    frequency text,
    duration text,
    intensity text,
    "startedAt" timestamp(3) without time zone,
    "endedAt" timestamp(3) without time zone,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioAnamnesisFollowUp" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    "parqSubmissionId" text,
    "itemKey" text NOT NULL,
    "itemLabel" text NOT NULL,
    status public."ProntuarioItemStatus" DEFAULT 'active'::public."ProntuarioItemStatus" NOT NULL,
    "followUpNotes" text,
    "actionPlan" text,
    "closedAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioDiscomfortEntry" (
    id text NOT NULL,
    "snapshotId" text NOT NULL,
    "regionId" text NOT NULL,
    "regionName" text NOT NULL,
    "discomfortTypes" text[],
    intensity integer NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioDiscomfortSnapshot" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "snapshotAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "professorId" text
);

CREATE TABLE public."ProntuarioGoal" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    title text NOT NULL,
    description text,
    status public."ProntuarioItemStatus" DEFAULT 'active'::public."ProntuarioItemStatus" NOT NULL,
    priority integer DEFAULT 0 NOT NULL,
    "targetDate" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "closedAt" timestamp(3) without time zone
);

CREATE TABLE public."ProntuarioGoalCapacityClassification" (
    "goalId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    capacities text[] DEFAULT ARRAY[]::text[] NOT NULL,
    "relatesToAssessment" boolean DEFAULT false NOT NULL,
    "relatesToActionPlan" boolean DEFAULT false NOT NULL,
    "updatedByProfessorId" text NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioHistoryEvent" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    "contractId" text NOT NULL,
    "alunoId" text NOT NULL,
    "entityType" text NOT NULL,
    "entityId" text NOT NULL,
    version integer NOT NULL,
    action text NOT NULL,
    snapshot jsonb NOT NULL,
    "actorUserId" text,
    source text DEFAULT 'prnt-api'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ProntuarioMedicationProcedure" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    type public."ProntuarioMedicationProcedureType" NOT NULL,
    name text NOT NULL,
    dosage text,
    frequency text,
    "startDate" timestamp(3) without time zone,
    "endDate" timestamp(3) without time zone,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioPainCase" (
    id text NOT NULL,
    "recordId" text NOT NULL,
    title text NOT NULL,
    region text,
    status public."ProntuarioPainCaseStatus" DEFAULT 'active'::public."ProntuarioPainCaseStatus" NOT NULL,
    "onsetDate" timestamp(3) without time zone,
    description text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "closedAt" timestamp(3) without time zone
);

CREATE TABLE public."ProntuarioPainFollowUp" (
    id text NOT NULL,
    "painCaseId" text NOT NULL,
    "followUpAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    intensity integer,
    notes text,
    conduct text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."ProntuarioRecord" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "professorId" text,
    code text NOT NULL,
    status public."ProntuarioRecordStatus" DEFAULT 'open'::public."ProntuarioRecordStatus" NOT NULL,
    "recordDate" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    summary text,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "closedAt" timestamp(3) without time zone
);

CREATE TABLE public."ResistedStimulus" (
    id text NOT NULL,
    "matrixId" text NOT NULL,
    "mesocycleNumber" integer NOT NULL,
    "weekNumber" integer NOT NULL,
    "loadCycle" text,
    "repZone" integer,
    "loadPercentage" double precision,
    "seriesReference" integer,
    "seriesLowerBody" integer,
    "seriesUpperBody" integer,
    "seriesCore" integer,
    "repReserve" integer,
    assembly text,
    method text,
    "trainingDivision" text,
    "weeklyFrequency" integer,
    observations text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    objective text
);

CREATE TABLE public."ServiceCommercialOption" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "serviceId" text NOT NULL,
    code text NOT NULL,
    name text NOT NULL,
    frequency text,
    quantity numeric(10,2),
    unit text,
    "priceType" text NOT NULL,
    "priceAmount" numeric(12,2),
    "validFrom" timestamp(3) without time zone,
    "validUntil" timestamp(3) without time zone,
    "isActive" boolean DEFAULT true NOT NULL,
    "displayOrder" integer DEFAULT 0 NOT NULL,
    origin text DEFAULT 'manual'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ServiceOption" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    code text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "isSystem" boolean DEFAULT false NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    description text,
    "parentServiceId" text,
    "monthlyPrice" double precision,
    "validFrom" timestamp(3) without time zone,
    "validUntil" timestamp(3) without time zone,
    category text DEFAULT 'individual_service'::text NOT NULL,
    summary text,
    "whatIs" text,
    "targetAudience" text,
    "displayOrder" integer DEFAULT 0 NOT NULL,
    origin text DEFAULT 'legacy'::text NOT NULL
);

CREATE TABLE public."ServicePlanComponent" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "planServiceId" text NOT NULL,
    "targetServiceId" text,
    "targetOptionId" text,
    quantity numeric(10,2),
    unit text,
    notes text,
    "isActive" boolean DEFAULT true NOT NULL,
    "displayOrder" integer DEFAULT 0 NOT NULL,
    origin text DEFAULT 'manual'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."ServicePresentationItem" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    "serviceId" text NOT NULL,
    text text NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "displayOrder" integer DEFAULT 0 NOT NULL,
    origin text DEFAULT 'manual'::text NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentAssessmentMeasurement" (
    id text NOT NULL,
    "assessmentRecordId" text NOT NULL,
    "metricKey" text NOT NULL,
    "metricLabel" text,
    "valueType" public."StudentMeasurementValueType" DEFAULT 'text'::public."StudentMeasurementValueType" NOT NULL,
    "valueText" text,
    "valueNumber" numeric(12,4),
    "valueBoolean" boolean,
    "valueJson" jsonb,
    unit text,
    notes text,
    "sortOrder" integer DEFAULT 0 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentAssessmentRecord" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "assessmentCategory" text NOT NULL,
    "assessmentCode" text,
    title text,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'professional'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text,
    "performedByProfessorId" text,
    "performedAt" timestamp(3) without time zone NOT NULL,
    status public."StudentAssessmentRecordStatus" DEFAULT 'completed'::public."StudentAssessmentRecordStatus" NOT NULL,
    "summaryData" jsonb,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentContract" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "serviceId" text,
    status public."StudentContractStatus" DEFAULT 'draft'::public."StudentContractStatus" NOT NULL,
    "startDate" timestamp(3) without time zone,
    "endDate" timestamp(3) without time zone,
    "signedAt" timestamp(3) without time zone,
    "canceledAt" timestamp(3) without time zone,
    "cancellationReason" text,
    amount numeric(65,30),
    "paymentDay" integer,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."StudentExternalAccount" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    provider text NOT NULL,
    "externalUserId" text,
    "connectionStatus" public."StudentExternalConnectionStatus" DEFAULT 'pending'::public."StudentExternalConnectionStatus" NOT NULL,
    "lastSyncAt" timestamp(3) without time zone,
    metadata jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'integration'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text
);

CREATE TABLE public."StudentExternalActivity" (
    id text NOT NULL,
    "externalAccountId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    provider text NOT NULL,
    "externalActivityId" text NOT NULL,
    "activityType" text,
    "startedAt" timestamp(3) without time zone NOT NULL,
    "endedAt" timestamp(3) without time zone,
    "distanceMeters" numeric(12,2),
    "durationSeconds" integer,
    "paceSecondsPerKm" numeric(10,2),
    "averageHeartRate" integer,
    "maxHeartRate" integer,
    calories numeric(10,2),
    "elevationGainMeters" numeric(10,2),
    "rawPayload" jsonb,
    "importedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'integration'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text
);

CREATE TABLE public."StudentFinancialProfile" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'student'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text,
    "currentServiceName" text,
    "specialCondition" text,
    "monthlyAmount" numeric(10,2),
    "discountPercentage" numeric(5,2),
    "paymentDay" integer,
    "contractStartDate" timestamp(3) without time zone,
    "contractDueDate" timestamp(3) without time zone,
    "cameFromReferral" boolean,
    "referralPerson" text,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentHealthIntake" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'student'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text,
    "assessmentDate" timestamp(3) without time zone,
    "questionnaireParq" jsonb,
    "questionnaireAha" jsonb,
    "clinicalHistoryData" jsonb,
    "medicationData" jsonb,
    "injuryData" jsonb,
    "allergyData" jsonb,
    "rawFormResponses" jsonb,
    observations text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "formVersion" text,
    version integer DEFAULT 1 NOT NULL,
    status public."StudentOnboardingModuleStatus" DEFAULT 'NOT_STARTED'::public."StudentOnboardingModuleStatus" NOT NULL,
    "currentStep" text DEFAULT 'CONSENT'::text NOT NULL,
    "consentNoticeVersion" text,
    "consentAcceptedAt" timestamp(3) without time zone,
    "consentAcceptedByUserId" text,
    "consentAcceptedIp" text,
    "consentAcceptedUserAgent" text,
    "respondentRole" text,
    "respondentUserId" text,
    "lastSavedAt" timestamp(3) without time zone,
    "completedAt" timestamp(3) without time zone,
    "completedByUserId" text,
    "declarationAcceptedAt" timestamp(3) without time zone,
    "legacyIntakeId" text,
    "legacyMigratedAt" timestamp(3) without time zone,
    "migrationStatus" text,
    "migrationProvenance" jsonb,
    "migrationReviewRequired" boolean DEFAULT false NOT NULL,
    "migrationReviewData" jsonb
);

CREATE TABLE public."StudentHealthIntakeRevision" (
    id text NOT NULL,
    "intakeId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    revision integer NOT NULL,
    "sourceVersion" integer NOT NULL,
    "formVersion" text,
    "sourceType" public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "actorUserId" text,
    snapshot jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentLifecycleEvent" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "eventType" public."StudentLifecycleEventType" NOT NULL,
    "actorUserId" text,
    "actorProfessorId" text,
    metadata jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentOnboardingProcess" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "formVersion" text,
    "privacyNoticeVersion" text,
    "privacyAcceptedAt" timestamp(3) without time zone,
    "startedAt" timestamp(3) without time zone,
    "lastSavedAt" timestamp(3) without time zone,
    "completedAt" timestamp(3) without time zone,
    "reviewedAt" timestamp(3) without time zone,
    "reviewedByProfessorId" text,
    "convertedAt" timestamp(3) without time zone,
    "claimedByUserId" text,
    "claimedAt" timestamp(3) without time zone,
    "reopenedAt" timestamp(3) without time zone,
    "reopenReason" text,
    "healthModuleStatus" public."StudentOnboardingModuleStatus" DEFAULT 'NOT_STARTED'::public."StudentOnboardingModuleStatus" NOT NULL,
    "parqModuleStatus" public."StudentOnboardingModuleStatus" DEFAULT 'NOT_STARTED'::public."StudentOnboardingModuleStatus" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "currentStep" text DEFAULT 'IDENTIFICATION'::text NOT NULL,
    "claimRole" text DEFAULT 'STUDENT'::text NOT NULL,
    "privacyAcceptedIp" text,
    "privacyAcceptedUserAgent" text,
    "healthIntakeId" text,
    "healthStartedAt" timestamp(3) without time zone,
    "healthLastSavedAt" timestamp(3) without time zone,
    "healthCompletedAt" timestamp(3) without time zone,
    "parqSubmissionId" text,
    "parqConsentVersion" integer DEFAULT 1 NOT NULL,
    "parqConsentNoticeVersion" text,
    "parqConsentAcceptedAt" timestamp(3) without time zone,
    "parqConsentAcceptedByUserId" text,
    "parqConsentRevokedAt" timestamp(3) without time zone,
    "parqConsentRevokedByUserId" text
);

CREATE TABLE public."StudentParqDraft" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "catalogVersion" text NOT NULL,
    responses jsonb DEFAULT '{}'::jsonb NOT NULL,
    version integer DEFAULT 1 NOT NULL,
    "consentNoticeVersion" text NOT NULL,
    "consentAcceptedAt" timestamp(3) without time zone NOT NULL,
    "consentAcceptedByUserId" text NOT NULL,
    "lastSavedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentParqLegacyRecord" (
    id text NOT NULL,
    "sourceType" text NOT NULL,
    "sourceId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "rawResponses" jsonb NOT NULL,
    "observedAt" timestamp(3) without time zone,
    "sourceActorUserId" text,
    fingerprint text NOT NULL,
    "migrationStatus" text NOT NULL,
    "migrationReason" text,
    "mappedSubmissionId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentParqProfessionalReview" (
    id text NOT NULL,
    "submissionId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    status text DEFAULT 'PENDING'::text NOT NULL,
    "positiveCount" integer NOT NULL,
    "positiveItems" jsonb NOT NULL,
    "reviewedByProfessorId" text,
    "reviewedAt" timestamp(3) without time zone,
    "reviewNotes" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentParqSubmission" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'student'::public."StudentRecordSourceType" NOT NULL,
    "submittedByUserId" text,
    "submittedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    responses jsonb NOT NULL,
    "positiveItems" jsonb,
    "declarationAccepted" boolean DEFAULT false NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "catalogVersion" text NOT NULL,
    "positiveCount" integer DEFAULT 0 NOT NULL,
    "legacySourceType" text,
    "legacySourceId" text,
    "idempotencyKey" text
);

CREATE TABLE public."StudentProfile" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "sourceType" public."StudentRecordSourceType" DEFAULT 'student'::public."StudentRecordSourceType" NOT NULL,
    "sourceReference" text,
    "recordedByUserId" text,
    "identificationData" jsonb,
    "preferenceData" jsonb,
    "objectiveData" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentProfileAuditLog" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "userId" text,
    source public."ProfileAuditSource" NOT NULL,
    action public."ProfileAuditAction" NOT NULL,
    "beforeData" jsonb,
    "afterData" jsonb,
    "changedFields" jsonb,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."StudentProfileReview" (
    id text NOT NULL,
    "alunoId" text NOT NULL,
    "requestedByUserId" text,
    "requestedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "dueAt" timestamp(3) without time zone,
    "completedAt" timestamp(3) without time zone,
    status public."StudentProfileReviewStatus" DEFAULT 'pending'::public."StudentProfileReviewStatus" NOT NULL,
    "sectionsRequested" jsonb,
    "snapshotBefore" jsonb,
    "snapshotAfter" jsonb,
    "changedFields" jsonb,
    "requiresApproval" boolean DEFAULT false NOT NULL,
    "approvedByUserId" text,
    "approvedAt" timestamp(3) without time zone,
    "rejectedByUserId" text,
    "rejectedAt" timestamp(3) without time zone,
    "rejectionReason" text,
    "nextReviewAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."SubjectiveScaleItem" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    type public."SubjectiveScaleType" NOT NULL,
    value integer NOT NULL,
    label text,
    "order" integer NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."Subscription" (
    id text NOT NULL,
    "professorId" text NOT NULL,
    plan public."Plan" NOT NULL,
    status text NOT NULL,
    "stripeCustomerId" text,
    "stripeSubId" text,
    "currentPeriodStart" timestamp(3) without time zone NOT NULL,
    "currentPeriodEnd" timestamp(3) without time zone NOT NULL,
    "canceledAt" timestamp(3) without time zone,
    "cancelReason" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."TrainingExecution" (
    id text NOT NULL,
    "microcycleId" text NOT NULL,
    "alunoId" text NOT NULL,
    "plannedDate" timestamp(3) without time zone NOT NULL,
    "executedDate" timestamp(3) without time zone,
    completed boolean DEFAULT false NOT NULL,
    "durationActual" integer,
    "distanceActual" double precision,
    "heartRateAvg" integer,
    "heartRateMax" integer,
    pace double precision,
    pse integer,
    psr integer,
    notes text,
    "garminActivityId" text,
    "stravaActivityId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."TrainingLibrary" (
    id text NOT NULL,
    "professorId" text NOT NULL,
    name text NOT NULL,
    description text,
    "sessionType" public."SessionType" NOT NULL,
    "durationMinutes" integer NOT NULL,
    "intensityPercentage" double precision NOT NULL,
    instructions text,
    "isTemplate" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."TrainingParameter" (
    id text NOT NULL,
    category text NOT NULL,
    code text NOT NULL,
    description text NOT NULL,
    "order" integer NOT NULL,
    active boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "contractId" text NOT NULL
);

CREATE TABLE public."TrainingPlan" (
    id text NOT NULL,
    "professorId" text NOT NULL,
    "alunoId" text NOT NULL,
    name text NOT NULL,
    description text,
    "startDate" timestamp(3) without time zone NOT NULL,
    "endDate" timestamp(3) without time zone NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."TrainingSpace" (
    id text NOT NULL,
    "contractId" text NOT NULL,
    name text NOT NULL,
    capacity integer DEFAULT 1 NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."User" (
    id text NOT NULL,
    email text NOT NULL,
    "passwordHash" text NOT NULL,
    type public."UserType" NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "isActive" boolean DEFAULT true NOT NULL,
    "lastLoginAt" timestamp(3) without time zone,
    "mustChangePassword" boolean DEFAULT false NOT NULL
);

CREATE TABLE public."WorkoutCyclicStage" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "parentStageId" text,
    "position" integer NOT NULL,
    kind text NOT NULL,
    "durationUnit" text,
    "durationValue" double precision,
    "targetKind" text,
    "targetValue" double precision,
    "targetMin" double precision,
    "targetMax" double precision,
    "repeatCount" integer,
    "inclinePercent" double precision,
    "cadenceSpm" integer,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."WorkoutDay" (
    id text NOT NULL,
    "templateId" text NOT NULL,
    "dayOfWeek" integer NOT NULL,
    "workoutDate" timestamp(3) without time zone NOT NULL,
    "sessionDurationMin" integer,
    "stimulusDurationMin" integer,
    location text,
    method text,
    "numSessions" integer,
    "numSets" integer,
    "sessionTime" integer,
    "restTime" integer,
    "vo2maxIntervalPct" double precision,
    "iextIintTime" double precision,
    "vo2maxPct" double precision,
    "targetHrMin" text,
    "targetHrMax" text,
    "targetSpeedMin" text,
    "targetSpeedMax" text,
    "detailNotes" text,
    "complementNotes" text,
    "generalGuidelines" text,
    "psrQuestion" text DEFAULT 'Hoje recuperado você está se sentindo (PSR)?'::text,
    "psrResponse" integer,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "cyclicTimeMin" integer,
    "paceMax" double precision,
    "paceMin" double precision,
    "resistanceTimeMin" integer,
    intensity1 double precision,
    intensity2 double precision,
    "finishedAt" timestamp(3) without time zone,
    "pseResponse" integer,
    "startedAt" timestamp(3) without time zone,
    status public."WorkoutDayStatus" DEFAULT 'planned'::public."WorkoutDayStatus" NOT NULL
);

CREATE TABLE public."WorkoutDayCapacityOperationalBlock" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "capacityPrescriptionVersionId" text NOT NULL,
    capacity text NOT NULL,
    "contractVersion" integer DEFAULT 1 NOT NULL,
    parameters jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutDayCyclicOperationalBlock" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "capacityPrescriptionVersionId" text NOT NULL,
    capacity text DEFAULT 'cyclic'::text NOT NULL,
    "contractVersion" integer DEFAULT 1 NOT NULL,
    parameters jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutExecution" (
    id text NOT NULL,
    "workoutExerciseId" text NOT NULL,
    "alunoId" text NOT NULL,
    "executionDate" timestamp(3) without time zone NOT NULL,
    "setsCompleted" integer,
    "repsCompleted" integer,
    "loadUsed" double precision,
    "difficultyRating" integer,
    "repsInReserve" integer,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "setNumber" integer
);

CREATE TABLE public."WorkoutExercise" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "exerciseId" text NOT NULL,
    section text NOT NULL,
    "exerciseOrder" integer NOT NULL,
    system text,
    sets integer,
    reps integer,
    "intervalSec" integer,
    "cParam" integer,
    "eParam" integer,
    load double precision,
    "exerciseNotes" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "groupBreakBefore" boolean DEFAULT false NOT NULL
);

CREATE TABLE public."WorkoutExerciseBlock" (
    id text NOT NULL,
    "workoutExerciseId" text NOT NULL,
    "position" integer NOT NULL,
    kind text NOT NULL,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."WorkoutExercisePlannedSet" (
    id text NOT NULL,
    "blockId" text NOT NULL,
    "position" integer NOT NULL,
    "repsMin" integer,
    "repsMax" integer,
    "loadKg" double precision,
    "loadPercent" double precision,
    rir double precision,
    rpe double precision,
    tempo text,
    "restSec" integer,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."WorkoutReleasedExerciseSnapshot" (
    "workoutExerciseId" text NOT NULL,
    catalog jsonb NOT NULL,
    "capturedAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutResistanceGroup" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "position" integer NOT NULL,
    kind text NOT NULL,
    rounds integer,
    "restBetweenExercisesSec" integer,
    "restBetweenRoundsSec" integer,
    notes text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL
);

CREATE TABLE public."WorkoutResistanceGroupMember" (
    id text NOT NULL,
    "groupId" text NOT NULL,
    "workoutExerciseId" text NOT NULL,
    "position" integer NOT NULL
);

CREATE TABLE public."WorkoutSessionExecution" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "originReleaseId" text NOT NULL,
    "originWorkoutTemplateId" text NOT NULL,
    "originTrainingPlanId" text NOT NULL,
    status public."WorkoutSessionExecutionStatus" DEFAULT 'not_started'::public."WorkoutSessionExecutionStatus" NOT NULL,
    version integer DEFAULT 0 NOT NULL,
    "startedAt" timestamp(3) without time zone,
    "finishedAt" timestamp(3) without time zone,
    "interruptionReason" text,
    "currentPauseStartedAt" timestamp(3) without time zone,
    "pausedDurationMs" bigint DEFAULT 0 NOT NULL,
    "sessionValues" jsonb DEFAULT '{}'::jsonb NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "plannedSnapshot" jsonb
);

CREATE TABLE public."WorkoutSessionExecutionItem" (
    id text NOT NULL,
    "executionId" text NOT NULL,
    "plannedUnitId" text NOT NULL,
    "setNumber" integer DEFAULT 0 NOT NULL,
    "loadKg" double precision,
    repetitions integer,
    "durationSec" integer,
    "distanceKm" double precision,
    pace text,
    "heartRateBpm" integer,
    "heartRateZone" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    "plannedSetId" text,
    "completedAt" timestamp(3) without time zone,
    "completedByOperationId" text,
    outcome text,
    "substitutionNote" text,
    rir double precision,
    rpe double precision,
    tempo text,
    "restSec" integer,
    "substitutionId" text
);

CREATE TABLE public."WorkoutSessionExecutionOperation" (
    id text NOT NULL,
    "executionId" text NOT NULL,
    "operationKey" text NOT NULL,
    "payloadFingerprint" text NOT NULL,
    action text NOT NULL,
    "targetStatus" public."WorkoutSessionExecutionStatus",
    "expectedVersion" integer NOT NULL,
    "resultingVersion" integer NOT NULL,
    "lifecycleEventId" text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutSessionPauseInterval" (
    id text NOT NULL,
    "executionId" text NOT NULL,
    "startedAt" timestamp(3) without time zone NOT NULL,
    "endedAt" timestamp(3) without time zone,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutSessionResistanceRest" (
    id text NOT NULL,
    "executionId" text NOT NULL,
    "afterPlannedSetId" text NOT NULL,
    "plannedSeconds" integer NOT NULL,
    "extensionSeconds" integer DEFAULT 0 NOT NULL,
    "startedAt" timestamp(3) without time zone NOT NULL,
    "targetEndsAt" timestamp(3) without time zone NOT NULL,
    "pausedDurationMs" bigint DEFAULT 0 NOT NULL,
    "endedAt" timestamp(3) without time zone,
    "elapsedMs" bigint,
    status public."WorkoutResistanceRestStatus" DEFAULT 'active'::public."WorkoutResistanceRestStatus" NOT NULL
);

CREATE TABLE public."WorkoutSubstitution" (
    id text NOT NULL,
    "workoutDayId" text NOT NULL,
    "alunoId" text NOT NULL,
    "contractId" text NOT NULL,
    "originReleaseId" text NOT NULL,
    kind public."WorkoutSubstitutionKind" NOT NULL,
    context public."WorkoutSubstitutionContext" NOT NULL,
    status public."WorkoutSubstitutionStatus" NOT NULL,
    "originalUnitId" text NOT NULL,
    "replacementUnitId" text NOT NULL,
    "originalVersion" text NOT NULL,
    "replacementVersion" text NOT NULL,
    "originalSnapshot" jsonb NOT NULL,
    "replacementSnapshot" jsonb NOT NULL,
    reason text NOT NULL,
    "actorUserId" text NOT NULL,
    "operationKey" text NOT NULL,
    "requestFingerprint" text NOT NULL,
    "reviewedByUserId" text,
    "reviewedAt" timestamp(3) without time zone,
    "reviewReason" text,
    version integer DEFAULT 1 NOT NULL,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE public."WorkoutTemplate" (
    id text NOT NULL,
    "planId" text NOT NULL,
    "mesocycleNumber" integer NOT NULL,
    "weekNumber" integer NOT NULL,
    "weekStartDate" timestamp(3) without time zone NOT NULL,
    "cyclicFrequency" integer,
    "totalVolumeMin" integer,
    "totalVolumeKm" double precision,
    "resistanceFrequency" integer,
    "loadPercentage" double precision,
    "repZone" integer,
    "repReserve" integer,
    "trainingMethod" text,
    "trainingDivision" text,
    "studentGoal" text,
    "coachGoal" text,
    observation1 text,
    observation2 text,
    "createdAt" timestamp(3) without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    "updatedAt" timestamp(3) without time zone NOT NULL,
    released boolean DEFAULT false NOT NULL,
    "releasedAt" timestamp(3) without time zone
);

CREATE FUNCTION public."allocateAdipometryAssessmentIdentity"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_sequence INTEGER;
  v_parent "AdipometryAssessment"%ROWTYPE;
  v_next_revision INTEGER;
BEGIN
  IF NEW."correctsAssessmentId" IS NOT NULL OR NEW."previousRevisionId" IS NOT NULL THEN
    SELECT * INTO v_parent
    FROM "AdipometryAssessment"
    WHERE id = COALESCE(NEW."previousRevisionId", NEW."correctsAssessmentId")
    FOR UPDATE;

    IF NOT FOUND
       OR v_parent."contractId" <> NEW."contractId"
       OR v_parent."alunoId" <> NEW."alunoId"
       OR v_parent."revisionStatus" <> 'FINALIZED'
       OR v_parent."correctedByAssessmentId" IS NOT NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_INVALID_CORRECTION_TARGET' USING ERRCODE = '23514';
    END IF;

    SELECT COALESCE(MAX(assessment."revisionNumber"), 1) + 1
      INTO v_next_revision
    FROM "AdipometryAssessment" assessment
    WHERE assessment."rootAssessmentId" = v_parent."rootAssessmentId";

    NEW."sequenceNumber" := v_parent."sequenceNumber";
    NEW.code := v_parent.code;
    NEW."rootAssessmentId" := v_parent."rootAssessmentId";
    NEW."revisionNumber" := v_next_revision;
    NEW."previousRevisionId" := v_parent.id;
    NEW."correctsAssessmentId" := v_parent.id;
    NEW."revisionStatus" := CASE
      WHEN NEW.status = 'COMPLETED' THEN 'FINALIZED'
      ELSE 'DRAFT'
    END;
    RETURN NEW;
  END IF;

  INSERT INTO "AdipometrySequence" ("contractId", "alunoId", "lastValue", "updatedAt")
  VALUES (NEW."contractId", NEW."alunoId", 1, COALESCE(NEW."createdAt", CURRENT_TIMESTAMP))
  ON CONFLICT ("contractId", "alunoId")
  DO UPDATE SET
    "lastValue" = "AdipometrySequence"."lastValue" + 1,
    "updatedAt" = EXCLUDED."updatedAt"
  RETURNING "lastValue" INTO v_sequence;

  NEW."sequenceNumber" := v_sequence;
  NEW.code := "formatAdipometryCode"(v_sequence);
  NEW."rootAssessmentId" := NEW.id;
  NEW."revisionNumber" := 1;
  NEW."previousRevisionId" := NULL;
  NEW."revisionStatus" := CASE
    WHEN NEW.status = 'COMPLETED' THEN 'FINALIZED'
    ELSE 'DRAFT'
  END;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."assertAdipometryResponsibleProfessorAvailable"(p_contract_id text, p_professor_id text) RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  responsible_role TEXT;
  responsible_function_id TEXT;
BEGIN
  SELECT
    LOWER(professor."role"::text),
    professor."collaboratorFunctionId"
  INTO responsible_role, responsible_function_id
  FROM "Professor" professor
  JOIN "User" app_user ON app_user.id = professor."userId"
  JOIN "CollaboratorFunctionOption" collaborator_function
    ON collaborator_function.id = professor."collaboratorFunctionId"
  WHERE professor.id = p_professor_id
    AND professor."contractId" = p_contract_id
    AND app_user."isActive" = TRUE
    AND collaborator_function."isActive" = TRUE
    AND LOWER(TRIM(COALESCE(professor."currentStatus", 'active'))) NOT IN (
      'inactive', 'inativo', 'dismissed', 'desligado', 'terminated', 'encerrado'
    )
    AND (
      professor."dismissalDate" IS NULL
      OR professor."dismissalDate" > CURRENT_TIMESTAMP
    )
  FOR SHARE OF professor, app_user, collaborator_function;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBLE_NOT_AVAILABLE' USING ERRCODE = 'P0001';
  END IF;

  IF responsible_role <> 'master' THEN
    PERFORM 1
    FROM "AccessPermission" screen_permission
    WHERE screen_permission."collaboratorFunctionId" = responsible_function_id
      AND screen_permission."screenKey" = 'physicalAssessment.protocol'
      AND screen_permission."blockKey" = ''
      AND screen_permission."canView" = TRUE
    FOR SHARE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBLE_NOT_AVAILABLE' USING ERRCODE = 'P0001';
    END IF;

    PERFORM 1
    FROM "AccessPermission" manage_permission
    WHERE manage_permission."collaboratorFunctionId" = responsible_function_id
      AND manage_permission."screenKey" = 'physicalAssessment.protocol'
      AND manage_permission."blockKey" = 'physicalAssessment.adpt.actions.manage'
      AND manage_permission."canView" = TRUE
    FOR SHARE;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBLE_NOT_AVAILABLE' USING ERRCODE = 'P0001';
    END IF;
  END IF;

  RETURN TRUE;
END;
$$;

CREATE FUNCTION public.assign_capacity_catalog_item_version() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(
    hashtextextended(
      'CapacityTechnicalCatalogItem:' || NEW."contractId" || ':' || NEW."category" || ':' || NEW."code",
      0
    )
  );

  IF NEW."isCurrent" THEN
    UPDATE "CapacityTechnicalCatalogItem"
       SET "isCurrent" = false,
           "updatedAt" = CURRENT_TIMESTAMP
     WHERE "contractId" = NEW."contractId"
       AND "category" = NEW."category"
       AND "code" = NEW."code"
       AND "isCurrent" = true;
  END IF;

  SELECT COALESCE(MAX("version"), 0) + 1
    INTO NEW."version"
    FROM "CapacityTechnicalCatalogItem"
   WHERE "contractId" = NEW."contractId"
     AND "category" = NEW."category"
     AND "code" = NEW."code";

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.assign_capacity_planning_cycle_version() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(
    hashtextextended(
      'CapacityPlanningCycle:' || NEW."contractId" || ':' || NEW."alunoId" || ':' || NEW."level" || ':' || NEW."code",
      0
    )
  );

  SELECT COALESCE(MAX("version"), 0) + 1
    INTO NEW."version"
    FROM "CapacityPlanningCycle"
   WHERE "contractId" = NEW."contractId"
     AND "alunoId" = NEW."alunoId"
     AND "level" = NEW."level"
     AND "code" = NEW."code";

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."bindActiveAdipometryApprovalSnapshot"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_approval JSONB;
BEGIN
  IF NEW."status" <> 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  -- Completed assessments are immutable. Reciprocal revision-link updates must
  -- preserve the approval snapshot captured at the original completion instant.
  IF TG_OP = 'UPDATE' AND OLD."status" = 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  SELECT JSONB_BUILD_OBJECT(
           'id', approval.id,
           'responsibilityId', approval."responsibilityId",
           'approvedAt', TO_CHAR(
             approval."approvedAt" AT TIME ZONE 'UTC',
             'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'
           ),
           'approvedByProfessorId', approval."approvedByProfessorId",
           'approvedByName', approval."approvedByNameSnapshot",
           'approvedByCref', approval."approvedByCrefSnapshot",
           'approvedSpecificationHash', approval."approvedSpecificationHash",
           'protocolReference', approval."protocolReferenceSnapshot",
           'protocolDefinitionSnapshot', approval."protocolDefinitionSnapshot"
         )
    INTO v_approval
  FROM "AdipometryProtocolApproval" approval
  JOIN "AdipometryProtocol" protocol
    ON protocol.id = approval."protocolId"
   AND protocol.code = approval."protocolCode"
   AND protocol.version = approval."protocolVersion"
  WHERE approval."contractId" = NEW."contractId"
    AND approval."protocolId" = NEW."protocolId"
    AND approval."protocolCode" = NEW."protocolCode"
    AND approval."protocolVersion" = NEW."protocolVersion"
    AND approval."revokedAt" IS NULL
    AND protocol.status <> 'DISABLED'
    AND approval."approvedSpecificationHash" =
      "buildAdipometrySpecificationHash"(
        protocol.code,
        protocol.version,
        protocol.reference,
        protocol."definitionSnapshot"
      )
  ORDER BY approval."approvedAt" DESC, approval.id DESC
  LIMIT 1
  FOR SHARE OF approval;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_NOT_APPROVED_FOR_CONTRACT'
      USING ERRCODE = '23514';
  END IF;

  IF JSONB_TYPEOF(NEW."calculationSnapshot") IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_CALCULATION_SNAPSHOT_REQUIRED'
      USING ERRCODE = '23514';
  END IF;

  NEW."calculationSnapshot" := JSONB_SET(
    NEW."calculationSnapshot",
    '{protocolApproval}',
    v_approval,
    TRUE
  );

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.block_duplicate_consolidation_with_owned_health_data() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."status" = 'DISCARDED'
     AND COALESCE(NEW."discardReason", '') LIKE 'DUPLICATE_OF:%'
     AND (
       OLD."status" IS DISTINCT FROM NEW."status"
       OR OLD."discardReason" IS DISTINCT FROM NEW."discardReason"
       OR OLD."canonicalAlunoId" IS DISTINCT FROM NEW."canonicalAlunoId"
     )
     AND (
       NEW."weight" IS NOT NULL
       OR NEW."height" IS NOT NULL
       OR NEW."bodyFatPercentage" IS NOT NULL
       OR NEW."vo2Max" IS NOT NULL
       OR NEW."anaerobicThreshold" IS NOT NULL
       OR NEW."maxHeartRate" IS NOT NULL
       OR NEW."restingHeartRate" IS NOT NULL
       OR NEW."systolicPressure" IS NOT NULL
       OR NEW."diastolicPressure" IS NOT NULL
       OR EXISTS (
         SELECT 1 FROM "AgendaBooking" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "AnthropometryAssessment" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "AlunoExerciseProgress" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "AlunoIntakeForm" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "AlunoProfileReviewSettings" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "AlunoAssessmentPlanItem" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "Assessment" WHERE "alunoId" = NEW."id"
         -- O model Prisma Contract usa @@map("GeneratedContract").
         UNION ALL SELECT 1 FROM "GeneratedContract" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentContract" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "FixedScheduleSlot" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "Integration" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "Macronutrients" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "NutritionPlan" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "ProgressMetric" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "TrainingExecution" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "TrainingPlan" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "WorkoutExecution" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentHealthIntake" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentAssessmentRecord" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentFinancialProfile" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentExternalAccount" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentExternalActivity" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentParqSubmission" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentParqDraft" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentParqProfessionalReview" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "StudentParqLegacyRecord" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "ProntuarioRecord" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "ProntuarioDiscomfortSnapshot" WHERE "alunoId" = NEW."id"
         UNION ALL SELECT 1 FROM "PreRegistrationGuardianAuthorization" WHERE "alunoId" = NEW."id"
       )
     )
  THEN
    RAISE EXCEPTION 'CLINICAL_REASSOCIATION_REQUIRED'
      USING ERRCODE = 'P0001',
            DETAIL = 'A consolidacao exige reassociacao transacional dos dados pertencentes ao cadastro de origem.';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.bump_pre_registration_version_on_guardian_authorization_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  canonical_birth_date DATE;
  is_minor BOOLEAN;
  has_active_guardian BOOLEAN;
  linked_student_user_id TEXT;
BEGIN
  IF NEW."status" IS DISTINCT FROM OLD."status"
     OR NEW."guardianUserId" IS DISTINCT FROM OLD."guardianUserId"
     OR NEW."contractId" IS DISTINCT FROM OLD."contractId" THEN
    SELECT
      COALESCE(
        CASE
          WHEN COALESCE(profile."identificationData"->>'birthDate', '')
               ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}'
            THEN LEFT(profile."identificationData"->>'birthDate', 10)::date
          ELSE NULL
        END,
        student."birthDate"::date
      ),
      student."userId"
    INTO canonical_birth_date, linked_student_user_id
    FROM "Aluno" AS student
    LEFT JOIN "StudentProfile" AS profile ON profile."alunoId" = student."id"
    WHERE student."id" = NEW."alunoId"
      AND student."contractId" = NEW."contractId";

    is_minor := canonical_birth_date IS NOT NULL
      AND canonical_birth_date > (CURRENT_DATE - INTERVAL '18 years')::date;

    SELECT EXISTS (
      SELECT 1
      FROM "PreRegistrationGuardianAuthorization" AS active_authorization
      WHERE active_authorization."alunoId" = NEW."alunoId"
        AND active_authorization."contractId" = NEW."contractId"
        AND active_authorization."purpose" = 'PRE_REGISTRATION'
        AND active_authorization."status" = 'ACTIVE'
    )
    INTO has_active_guardian;

    UPDATE "StudentOnboardingProcess" AS onboarding
    SET "version" = onboarding."version" + 1,
        "claimedByUserId" = CASE
          WHEN onboarding."claimRole" = 'GUARDIAN'
               AND (
                 (
                   onboarding."claimedByUserId" = OLD."guardianUserId"
                   AND (
                     NEW."guardianUserId" IS DISTINCT FROM OLD."guardianUserId"
                     OR NEW."status" <> 'ACTIVE'
                   )
                 )
                 OR (
                   onboarding."claimedByUserId" = NEW."guardianUserId"
                   AND NEW."status" <> 'ACTIVE'
                 )
               ) THEN NULL
          WHEN onboarding."claimRole" = 'STUDENT'
               AND COALESCE(is_minor, FALSE)
               AND NOT COALESCE(has_active_guardian, FALSE) THEN NULL
          WHEN onboarding."claimRole" = 'STUDENT'
               AND COALESCE(is_minor, FALSE)
               AND COALESCE(has_active_guardian, FALSE)
               AND onboarding."claimedByUserId" IS NULL THEN linked_student_user_id
          ELSE onboarding."claimedByUserId"
        END,
        "claimedAt" = CASE
          WHEN onboarding."claimRole" = 'GUARDIAN'
               AND (
                 (
                   onboarding."claimedByUserId" = OLD."guardianUserId"
                   AND (
                     NEW."guardianUserId" IS DISTINCT FROM OLD."guardianUserId"
                     OR NEW."status" <> 'ACTIVE'
                   )
                 )
                 OR (
                   onboarding."claimedByUserId" = NEW."guardianUserId"
                   AND NEW."status" <> 'ACTIVE'
                 )
               ) THEN NULL
          WHEN onboarding."claimRole" = 'STUDENT'
               AND COALESCE(is_minor, FALSE)
               AND NOT COALESCE(has_active_guardian, FALSE) THEN NULL
          WHEN onboarding."claimRole" = 'STUDENT'
               AND COALESCE(is_minor, FALSE)
               AND COALESCE(has_active_guardian, FALSE)
               AND onboarding."claimedByUserId" IS NULL
               AND linked_student_user_id IS NOT NULL THEN CURRENT_TIMESTAMP
          ELSE onboarding."claimedAt"
        END,
        "updatedAt" = CURRENT_TIMESTAMP
    WHERE onboarding."alunoId" = NEW."alunoId"
      AND onboarding."contractId" = NEW."contractId";
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.bump_pre_registration_version_on_identity_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  new_birth_date DATE;
  new_is_minor BOOLEAN;
  has_active_guardian BOOLEAN;
  linked_student_user_id TEXT;
  student_status TEXT;
  locked_onboarding_id TEXT;
  professional_write BOOLEAN := COALESCE(NEW."sourceType"::text, '') <> 'student';
BEGIN
  IF NEW."identificationData" IS NOT DISTINCT FROM OLD."identificationData" THEN
    RETURN NEW;
  END IF;

  -- Escritas administrativas bloqueiam Aluno antes de chegar a este gatilho,
  -- enquanto escritas públicas bloqueiam onboarding primeiro. Mantém o NOWAIT
  -- para transformar a ordem inversa em conflito transacional, não deadlock.
  IF professional_write THEN
    BEGIN
      SELECT "id"
      INTO locked_onboarding_id
      FROM "StudentOnboardingProcess"
      WHERE "alunoId" = NEW."alunoId"
        AND "contractId" = NEW."contractId"
      FOR UPDATE NOWAIT;
    EXCEPTION
      WHEN lock_not_available THEN
        RAISE EXCEPTION 'O pré-cadastro está sendo alterado em outro acesso.'
          USING ERRCODE = '40001';
    END;
  END IF;

  IF COALESCE(NEW."identificationData"->>'birthDate', '')
       ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}' THEN
    new_birth_date := LEFT(NEW."identificationData"->>'birthDate', 10)::date;
  END IF;

  new_is_minor := new_birth_date IS NOT NULL
    AND new_birth_date > (CURRENT_DATE - INTERVAL '18 years')::date;

  SELECT student."userId", student."status"::text
  INTO linked_student_user_id, student_status
  FROM "Aluno" AS student
  WHERE student."id" = NEW."alunoId"
    AND student."contractId" = NEW."contractId";

  SELECT EXISTS (
    SELECT 1
    FROM "PreRegistrationGuardianAuthorization" AS guardian_auth
    WHERE guardian_auth."alunoId" = NEW."alunoId"
      AND guardian_auth."contractId" = NEW."contractId"
      AND guardian_auth."purpose" = 'PRE_REGISTRATION'
      AND guardian_auth."status" = 'ACTIVE'
  )
  INTO has_active_guardian;

  IF professional_write
     AND student_status IN ('PRE_REGISTRATION_COMPLETED', 'READY_FOR_ENROLLMENT') THEN
    PERFORM "invalidate_pre_registration_review_once"(NEW."alunoId", NEW."contractId");
  END IF;

  UPDATE "StudentOnboardingProcess" AS onboarding
  SET "version" = onboarding."version" + CASE
        -- Depois da conclusão, a função compartilhada acima é a única dona do bump.
        -- Antes da conclusão, preserva o comportamento histórico deste gatilho.
        WHEN professional_write
             AND COALESCE(
               student_status NOT IN ('PRE_REGISTRATION_COMPLETED', 'READY_FOR_ENROLLMENT'),
               TRUE
             )
          THEN 1
        ELSE 0
      END,
      "claimedByUserId" = CASE
        WHEN onboarding."claimRole" = 'STUDENT'
             AND COALESCE(new_is_minor, FALSE)
             AND NOT COALESCE(has_active_guardian, FALSE)
          THEN NULL
        WHEN onboarding."claimRole" = 'STUDENT'
             AND NOT COALESCE(new_is_minor, FALSE)
             AND onboarding."claimedByUserId" IS NULL
             AND linked_student_user_id IS NOT NULL
          THEN linked_student_user_id
        ELSE onboarding."claimedByUserId"
      END,
      "claimedAt" = CASE
        WHEN onboarding."claimRole" = 'STUDENT'
             AND COALESCE(new_is_minor, FALSE)
             AND NOT COALESCE(has_active_guardian, FALSE)
          THEN NULL
        WHEN onboarding."claimRole" = 'STUDENT'
             AND NOT COALESCE(new_is_minor, FALSE)
             AND onboarding."claimedByUserId" IS NULL
             AND linked_student_user_id IS NOT NULL
          THEN CURRENT_TIMESTAMP
        ELSE onboarding."claimedAt"
      END,
      "updatedAt" = CURRENT_TIMESTAMP
  WHERE (
      professional_write
      AND onboarding."id" = locked_onboarding_id
    ) OR (
      NOT professional_write
      AND onboarding."alunoId" = NEW."alunoId"
      AND onboarding."contractId" = NEW."contractId"
    );

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."cancelAdipometryCorrection"(p_assessment_id text, p_reason text, p_actor_user_id text, p_cancelled_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_revision "AdipometryAssessment"%ROWTYPE;
BEGIN
  IF NULLIF(BTRIM(p_reason), '') IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_CANCELLATION_REASON_REQUIRED' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_revision
  FROM "AdipometryAssessment"
  WHERE id = p_assessment_id
  FOR UPDATE;

  IF NOT FOUND OR v_revision."revisionNumber" <= 1 OR v_revision."revisionStatus" <> 'DRAFT' THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_NOT_CANCELLABLE' USING ERRCODE = '23514';
  END IF;

  PERFORM SET_CONFIG('app.adipometry_actor_user_id', p_actor_user_id, TRUE);
  PERFORM "requireAdipometryActorUserId"(v_revision."contractId", v_revision."professorId");

  UPDATE "AdipometryAssessment"
  SET "revisionStatus" = 'CANCELLED',
      "correctionCancelledAt" = p_cancelled_at,
      "correctionCancelledByUserId" = p_actor_user_id,
      "correctionCancellationReason" = p_reason,
      "updatedAt" = p_cancelled_at
  WHERE id = p_assessment_id;
END;
$$;

CREATE FUNCTION public.cancel_unsigned_generated_contract_from_student_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."status" = 'canceled' THEN
    UPDATE "GeneratedContract"
    SET "status" = 'CANCELLED',
        "cancelledAt" = COALESCE("cancelledAt", NEW."canceledAt", CURRENT_TIMESTAMP),
        "publicTokenHash" = NULL,
        "publicTokenExpiresAt" = NULL,
        "updatedAt" = CURRENT_TIMESTAMP
    WHERE "id" = NEW."contractId"
      AND "status" IN ('DRAFT', 'GENERATED', 'SENT', 'VIEWED', 'CANCELLED')
      AND (
        "status" IS DISTINCT FROM 'CANCELLED'
        OR "publicTokenHash" IS NOT NULL
        OR "publicTokenExpiresAt" IS NOT NULL
      );
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."canonicalizeAdipometryCompletion"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_definition JSONB;
  v_approval JSONB;
  v_profile JSONB;
  v_vector JSONB;
  v_actual JSONB;
  v_limit JSONB;
  v_age NUMERIC;
  v_profile_sex TEXT;
  v_protocol_sex_upper TEXT;
  v_measurement NUMERIC;
  v_field TEXT;
  v_required JSONB;
  v_total NUMERIC;
  v_body_fat NUMERIC;
  v_fat_mass NUMERIC;
  v_lean_mass NUMERIC;
  v_warning_required BOOLEAN := FALSE;
BEGIN
  IF NEW.status <> 'COMPLETED' THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'COMPLETED' THEN RETURN NEW; END IF;

  SELECT approval."protocolDefinitionSnapshot",
         JSONB_BUILD_OBJECT(
           'id', approval.id,
           'responsibilityId', approval."responsibilityId",
           'approvedAt', TO_CHAR(approval."approvedAt" AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
           'approvedByProfessorId', approval."approvedByProfessorId",
           'approvedByName', approval."approvedByNameSnapshot",
           'approvedByCref', approval."approvedByCrefSnapshot",
           'approvedSpecificationHash', approval."approvedSpecificationHash"
         )
    INTO v_definition, v_approval
  FROM "AdipometryProtocolApproval" approval
  JOIN "AdipometryProtocol" protocol
    ON protocol.id = approval."protocolId"
   AND protocol.code = approval."protocolCode"
   AND protocol.version = approval."protocolVersion"
  WHERE approval."contractId" = NEW."contractId"
    AND approval."protocolId" = NEW."protocolId"
    AND approval."protocolCode" = NEW."protocolCode"
    AND approval."protocolVersion" = NEW."protocolVersion"
    AND protocol.status <> 'DISABLED';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_NOT_APPROVED_FOR_CONTRACT' USING ERRCODE = '23514';
  END IF;

  IF JSONB_TYPEOF(NEW."calculationSnapshot") IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(NEW."calculationSnapshot" -> 'ageAtAssessment') IS DISTINCT FROM 'number'
     OR JSONB_TYPEOF(NEW."calculationSnapshot" -> 'profileCriteria') IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROFILE_REQUIRED' USING ERRCODE = '23514';
  END IF;

  v_age := (NEW."calculationSnapshot" ->> 'ageAtAssessment')::NUMERIC;
  v_profile := NEW."calculationSnapshot" -> 'profileCriteria';
  v_profile_sex := LOWER(NULLIF(BTRIM(v_profile ->> 'sex'), ''));
  IF v_profile_sex NOT IN ('male','female','other') THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROFILE_SEX_REQUIRED' USING ERRCODE = '23514';
  END IF;
  NEW."profileSexSnapshot" := v_profile_sex;

  IF NEW."protocolSex" NOT IN ('male','female')
     OR NEW."protocolSexSource" NOT IN ('profile','professional_confirmation','professional_override')
     OR NEW."protocolSexConfirmedByUserId" IS NULL
     OR NEW."protocolSexConfirmedAt" IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_CONFIRMATION_REQUIRED' USING ERRCODE = '23514';
  END IF;
  
IF NEW."protocolSexConfirmedByUserId" IS NOT NULL
   AND NOT "isAdipometryProtocolSexConfirmerInContract"(
     NEW."protocolSexConfirmedByUserId",
     NEW."contractId"
   )
THEN
  RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_CONFIRMER_OUTSIDE_CONTRACT'
    USING ERRCODE = '23514';
END IF;

  IF v_profile_sex <> NEW."protocolSex" THEN
    IF NEW."protocolSexSource" <> 'professional_override'
       OR NULLIF(BTRIM(NEW."protocolSexOverrideReason"), '') IS NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_DIVERGENCE_REQUIRES_REASON' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."protocolSexSource" = 'professional_override' THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_OVERRIDE_WITHOUT_DIVERGENCE' USING ERRCODE = '23514';
  END IF;

  IF v_age <> TRUNC(v_age)
     OR v_age < (v_definition #>> '{population,ageMinYears}')::NUMERIC
     OR v_age > (v_definition #>> '{population,ageMaxYears}')::NUMERIC THEN
    RAISE EXCEPTION 'ADIPOMETRY_AGE_NOT_APPLICABLE' USING ERRCODE = '23514';
  END IF;

  v_protocol_sex_upper := UPPER(NEW."protocolSex");
  v_required := v_definition #> ARRAY['calculationSkinfoldsBySex', v_protocol_sex_upper];
  IF JSONB_TYPEOF(v_required) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_NOT_APPLICABLE' USING ERRCODE = '23514';
  END IF;

  IF NEW."weightKg" IS NULL OR NEW."weightKg" <> ROUND(NEW."weightKg", 2) THEN
    RAISE EXCEPTION 'ADIPOMETRY_WEIGHT_PRECISION_INVALID' USING ERRCODE = '23514';
  END IF;
  v_limit := v_definition #> '{limits,blocking,weightKg}';
  IF NEW."weightKg" < (v_limit ->> 'min')::NUMERIC OR NEW."weightKg" > (v_limit ->> 'max')::NUMERIC THEN
    RAISE EXCEPTION 'ADIPOMETRY_MEASUREMENT_OUT_OF_RANGE: weightKg' USING ERRCODE = '23514';
  END IF;

  FOREACH v_field IN ARRAY ARRAY['tricepsMm','subscapularMm','suprailiacMm','abdominalMm','thighMm'] LOOP
    v_measurement := CASE v_field
      WHEN 'tricepsMm' THEN NEW."tricepsMm"
      WHEN 'subscapularMm' THEN NEW."subscapularMm"
      WHEN 'suprailiacMm' THEN NEW."suprailiacMm"
      WHEN 'abdominalMm' THEN NEW."abdominalMm"
      WHEN 'thighMm' THEN NEW."thighMm"
    END;

    IF (v_required @> JSONB_BUILD_ARRAY(v_field)) AND v_measurement IS NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_MEASUREMENT_REQUIRED: %', v_field USING ERRCODE = '23514';
    END IF;
    IF v_measurement IS NOT NULL THEN
      IF v_measurement <> ROUND(v_measurement, 1) THEN
        RAISE EXCEPTION 'ADIPOMETRY_SKINFOLD_PRECISION_INVALID: %', v_field USING ERRCODE = '23514';
      END IF;
      v_limit := v_definition #> ARRAY['limits','blocking',v_field];
      IF v_measurement < (v_limit ->> 'min')::NUMERIC OR v_measurement > (v_limit ->> 'max')::NUMERIC THEN
        RAISE EXCEPTION 'ADIPOMETRY_MEASUREMENT_OUT_OF_RANGE: %', v_field USING ERRCODE = '23514';
      END IF;
      IF v_measurement > 45 THEN v_warning_required := TRUE; END IF;
    END IF;
  END LOOP;

  IF v_warning_required AND (
    NEW."skinfoldCapacityWarningConfirmedByUserId" IS NULL
    OR NEW."skinfoldCapacityWarningConfirmedAt" IS NULL
  ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_SKINFOLD_CAPACITY_WARNING_CONFIRMATION_REQUIRED' USING ERRCODE = '23514';
  END IF;

  v_profile := v_profile || JSONB_BUILD_OBJECT(
    'profileSex', UPPER(v_profile_sex),
    'sex', v_protocol_sex_upper,
    'protocolSex', NEW."protocolSex",
    'protocolSexSource', NEW."protocolSexSource"
  );
  v_vector := JSONB_BUILD_OBJECT(
    'inputs', JSONB_BUILD_OBJECT(
      'ageAtAssessment', v_age,
      'profileCriteria', v_profile,
      'measurements', JSONB_BUILD_OBJECT(
        'weightKg', NEW."weightKg",
        'tricepsMm', NEW."tricepsMm",
        'subscapularMm', NEW."subscapularMm",
        'suprailiacMm', NEW."suprailiacMm",
        'abdominalMm', NEW."abdominalMm",
        'thighMm', NEW."thighMm"
      )
    )
  );

  v_actual := "evaluateAdipometryContractProtocolVector"(v_definition, v_vector);
  v_total := "roundAdipometryValue"((v_actual ->> 'skinfoldTotalMm')::NUMERIC, 1, 'HALF_UP');
  v_body_fat := "roundAdipometryValue"((v_actual ->> 'bodyFatPercentage')::NUMERIC, 2, 'HALF_UP');
  v_fat_mass := "roundAdipometryValue"((v_actual ->> 'fatMassKg')::NUMERIC, 2, 'HALF_UP');
  v_lean_mass := "roundAdipometryValue"((v_actual ->> 'leanMassKg')::NUMERIC, 2, 'HALF_UP');

  IF v_body_fat NOT BETWEEN 0 AND 100 OR v_fat_mass < 0 OR v_lean_mass < 0
     OR ABS((v_fat_mass + v_lean_mass) - NEW."weightKg") > 0.02 THEN
    RAISE EXCEPTION 'ADIPOMETRY_CALCULATED_RESULT_INVALID' USING ERRCODE = '23514';
  END IF;

  NEW."skinfoldTotalMm" := v_total;
  NEW."bodyFatPercentage" := v_body_fat;
  NEW."fatMassKg" := v_fat_mass;
  NEW."leanMassKg" := v_lean_mass;
  NEW."completedAt" := CURRENT_TIMESTAMP;
  NEW."calculationSnapshot" := JSONB_BUILD_OBJECT(
    'protocol', JSONB_BUILD_OBJECT('code', NEW."protocolCode", 'version', NEW."protocolVersion"),
    'protocolApproval', v_approval,
    'assessmentDate', TO_CHAR(NEW."assessmentDate", 'YYYY-MM-DD'),
    'ageAtAssessment', v_age,
    'profileCriteria', v_profile,
    'protocolSexDecision', JSONB_BUILD_OBJECT(
      'protocolSex', NEW."protocolSex",
      'profileSexSnapshot', NEW."profileSexSnapshot",
      'source', NEW."protocolSexSource",
      'confirmedByUserId', NEW."protocolSexConfirmedByUserId",
      'confirmedAt', TO_CHAR(NEW."protocolSexConfirmedAt" AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"'),
      'overrideReason', NEW."protocolSexOverrideReason"
    ),
    'inputs', v_vector #> '{inputs,measurements}',
    'rules', JSONB_BUILD_OBJECT(
      'calculationSkinfolds', v_required,
      'equations', v_definition -> 'equations',
      'limits', v_definition -> 'limits',
      'precision', v_definition -> 'precision',
      'rounding', v_definition -> 'rounding'
    ),
    'warningConfirmation', CASE WHEN v_warning_required THEN JSONB_BUILD_OBJECT(
      'confirmedByUserId', NEW."skinfoldCapacityWarningConfirmedByUserId",
      'confirmedAt', TO_CHAR(NEW."skinfoldCapacityWarningConfirmedAt" AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
    ) ELSE NULL END,
    'results', JSONB_BUILD_OBJECT(
      'skinfoldTotalMm', v_total,
      'bodyFatPercentage', v_body_fat,
      'fatMassKg', v_fat_mass,
      'leanMassKg', v_lean_mass
    ),
    'implementationVersion', 'db-adipometry-guedes-v1',
    'calculatedAt', TO_CHAR(CLOCK_TIMESTAMP() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"')
  );

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."canonicalizeAdipometryDemographics"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_canonical_profile JSONB;
BEGIN
  IF NEW."status" <> 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  -- Reciprocal correction linking is the only normal update to an already
  -- completed row. Its historical snapshot must remain unchanged.
  IF TG_OP = 'UPDATE' AND OLD."status" = 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  v_canonical_profile := "resolveAdipometryCanonicalProfile"(
    NEW."contractId",
    NEW."alunoId",
    NEW."assessmentDate"
  );

  -- The following canonicalization trigger consumes these two fields and then
  -- rebuilds the complete snapshot. Any demographic values supplied by the
  -- caller are therefore replaced before calculation and persistence.
  NEW."calculationSnapshot" := v_canonical_profile;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."canonicalizeAdipometrySpecificationJson"(p_value jsonb) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
  v_type TEXT;
  v_result TEXT;
BEGIN
  v_type := JSONB_TYPEOF(p_value);

  CASE v_type
    WHEN 'object' THEN
      SELECT '{' || COALESCE(
        STRING_AGG(
          TO_JSONB(entry.key)::TEXT || ':' ||
          "canonicalizeAdipometrySpecificationJson"(entry.value),
          ',' ORDER BY entry.key COLLATE "C"
        ),
        ''
      ) || '}'
      INTO v_result
      FROM JSONB_EACH(p_value) AS entry(key, value);
      RETURN v_result;

    WHEN 'array' THEN
      SELECT '[' || COALESCE(
        STRING_AGG(
          "canonicalizeAdipometrySpecificationJson"(item.value),
          ',' ORDER BY item.ordinality
        ),
        ''
      ) || ']'
      INTO v_result
      FROM JSONB_ARRAY_ELEMENTS(p_value) WITH ORDINALITY AS item(value, ordinality);
      RETURN v_result;

    WHEN 'number' THEN
      -- JSON.parse in the Node service materializes JSON numbers as IEEE-754
      -- values before JSON.stringify. Converting through double precision keeps
      -- the database representation aligned for the bounded clinical values.
      RETURN TO_JSONB((p_value #>> '{}')::DOUBLE PRECISION)::TEXT;

    ELSE
      RETURN p_value::TEXT;
  END CASE;
END;
$$;

CREATE FUNCTION public.capture_health_intake_revision() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  previous_payload JSONB;
  next_payload JSONB;
  next_revision INTEGER;
  revision_actor TEXT;
BEGIN
  revision_actor := NEW."recordedByUserId";
  next_payload := jsonb_build_object(
    'formVersion', NEW."formVersion", 'status', NEW."status",
    'assessmentDate', NEW."assessmentDate", 'questionnaireAha', NEW."questionnaireAha",
    'clinicalHistoryData', NEW."clinicalHistoryData", 'medicationData', NEW."medicationData",
    'injuryData', NEW."injuryData", 'allergyData', NEW."allergyData",
    'observations', NEW."observations", 'completedAt', NEW."completedAt"
  );
  IF TG_OP = 'UPDATE' THEN
    previous_payload := jsonb_build_object(
      'formVersion', OLD."formVersion", 'status', OLD."status",
      'assessmentDate', OLD."assessmentDate", 'questionnaireAha', OLD."questionnaireAha",
      'clinicalHistoryData', OLD."clinicalHistoryData", 'medicationData', OLD."medicationData",
      'injuryData', OLD."injuryData", 'allergyData', OLD."allergyData",
      'observations', OLD."observations", 'completedAt', OLD."completedAt"
    );
    IF previous_payload = next_payload THEN RETURN NEW; END IF;
    -- Completion can be performed by a different user than the respondent.
    -- Preserve the response author and attribute the completion to its actor.
    IF NEW."completedAt" IS DISTINCT FROM OLD."completedAt"
       AND NEW."completedAt" IS NOT NULL THEN
      revision_actor := COALESCE(NEW."completedByUserId", NEW."recordedByUserId");
    END IF;
  END IF;
  SELECT COALESCE(MAX("revision"),0)+1 INTO next_revision
    FROM "StudentHealthIntakeRevision" WHERE "intakeId"=NEW."id";
  INSERT INTO "StudentHealthIntakeRevision"
    ("id","intakeId","alunoId","contractId","revision","sourceVersion",
     "formVersion","sourceType","sourceReference","actorUserId","snapshot")
  VALUES (
    gen_random_uuid()::text,NEW."id",NEW."alunoId",NEW."contractId",
    next_revision,NEW."version",NEW."formVersion",NEW."sourceType",
    NEW."sourceReference",revision_actor,next_payload
  );
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."confirmAdipometryCorrectionProtocolChange"(p_assessment_id text, p_actor_user_id text, p_confirmed_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_revision "AdipometryAssessment"%ROWTYPE;
BEGIN
  SELECT * INTO v_revision
  FROM "AdipometryAssessment"
  WHERE id = p_assessment_id
  FOR UPDATE;

  IF NOT FOUND
     OR v_revision."revisionStatus" <> 'DRAFT'
     OR v_revision."revisionNumber" <= 1
     OR v_revision."correctionCategory" <> 'PROTOCOL_SELECTION_ERROR' THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_CHANGE_CONFIRMATION_NOT_ALLOWED' USING ERRCODE = '23514';
  END IF;

  PERFORM SET_CONFIG('app.adipometry_actor_user_id', p_actor_user_id, TRUE);
  PERFORM "requireAdipometryActorUserId"(v_revision."contractId", v_revision."professorId");

  UPDATE "AdipometryAssessment"
  SET "protocolChangeConfirmedByUserId" = p_actor_user_id,
      "protocolChangeConfirmedAt" = p_confirmed_at,
      "updatedAt" = p_confirmed_at
  WHERE id = p_assessment_id;
END;
$$;

CREATE FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date date, p_created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP) RETURNS TABLE("assessmentId" text, "sequenceNumber" integer, code text)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'ADIPOMETRY_ACTOR_REQUIRED' USING ERRCODE = '42501';
END;
$$;

CREATE FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date timestamp without time zone, p_created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS TABLE("assessmentId" text, "sequenceNumber" integer, code text)
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'ADIPOMETRY_ACTOR_REQUIRED' USING ERRCODE = '42501';
END;
$$;

CREATE FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date timestamp without time zone, p_actor_user_id text, p_created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS TABLE("assessmentId" text, "sequenceNumber" integer, code text)
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_sequence INTEGER;
  v_code TEXT;
BEGIN
  IF NULLIF(BTRIM(p_actor_user_id), '') IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_ACTOR_REQUIRED' USING ERRCODE = '42501';
  END IF;

  PERFORM SET_CONFIG('app.adipometry_actor_user_id', p_actor_user_id, TRUE);
  PERFORM "requireAdipometryActorUserId"(p_contract_id);

  INSERT INTO "AdipometryAssessment" AS assessment (
    "id", "contractId", "alunoId", "professorId", "sequenceNumber", "code",
    "assessmentDate", "status", "createdAt", "updatedAt"
  ) VALUES (
    p_id, p_contract_id, p_aluno_id, p_professor_id, 1, 'ADPT-001',
    p_assessment_date, 'DRAFT', p_created_at, p_created_at
  )
  RETURNING assessment."sequenceNumber", assessment."code"
    INTO v_sequence, v_code;

  RETURN QUERY SELECT p_id, v_sequence, v_code;
END;
$$;

CREATE FUNCTION public."currentAdipometryAuthenticatedActor"() RETURNS text
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  v_actor TEXT;
  v_is_superuser BOOLEAN;
BEGIN
  v_actor := NULLIF(BTRIM(CURRENT_SETTING('app.adipometry_actor_user_id', TRUE)), '');
  IF v_actor IS NOT NULL THEN
    RETURN v_actor;
  END IF;

  SELECT roles.rolsuper INTO v_is_superuser
  FROM pg_roles roles
  WHERE roles.rolname = CURRENT_USER;

  IF COALESCE(v_is_superuser, FALSE) THEN
    RETURN NULL;
  END IF;

  RAISE EXCEPTION 'ADIPOMETRY_AUTHENTICATED_ACTOR_CONTEXT_REQUIRED'
    USING ERRCODE = '28000';
END;
$$;

CREATE FUNCTION public."enforceAdipometryApprovalTemporalAuthority"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_actor TEXT;
  v_now TIMESTAMP(3) := CURRENT_TIMESTAMP;
BEGIN
  v_actor := "currentAdipometryAuthenticatedActor"();

  IF TG_OP = 'INSERT' THEN
    IF v_actor IS NOT NULL AND NEW."approvedByUserId" IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_ACTOR_CONTEXT_MISMATCH'
        USING ERRCODE = '23514';
    END IF;

    NEW."approvedAt" := v_now;
    RETURN NEW;
  END IF;

  IF NEW."revokedByUserId" IS NOT NULL THEN
    IF v_actor IS NOT NULL AND NEW."revokedByUserId" IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_ACTOR_CONTEXT_MISMATCH'
        USING ERRCODE = '23514';
    END IF;

    NEW."revokedAt" := v_now;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."enforceAdipometryResponsibilityTemporalAuthority"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_actor TEXT;
  v_now TIMESTAMP(3) := CURRENT_TIMESTAMP;
BEGIN
  v_actor := "currentAdipometryAuthenticatedActor"();

  IF TG_OP = 'INSERT' THEN
    IF v_actor IS NOT NULL AND NEW."designatedByUserId" IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_ACTOR_CONTEXT_MISMATCH'
        USING ERRCODE = '23514';
    END IF;

    NEW."designatedAt" := v_now;
    NEW."effectiveFrom" := v_now;
    RETURN NEW;
  END IF;

  IF NEW."endedByUserId" IS NOT NULL THEN
    IF v_actor IS NOT NULL AND NEW."endedByUserId" IS DISTINCT FROM v_actor THEN
      RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_ACTOR_CONTEXT_MISMATCH'
        USING ERRCODE = '23514';
    END IF;

    NEW."endedAt" := v_now;
    NEW."effectiveTo" := v_now;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.enforce_aluno_canonical_duplicate_link() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_contract_id TEXT;
  target_canonical_id TEXT;
BEGIN
  -- Serializa todas as alterações do grafo dentro do tenant. Isso fecha a
  -- janela entre duas escritas que seriam válidas isoladamente.
  PERFORM pg_advisory_xact_lock(hashtextextended(NEW."contractId", 274));

  -- Um destino já referenciado não pode mudar de tenant.
  IF NEW."canonicalAlunoId" IS NULL THEN
    IF TG_OP = 'UPDATE'
       AND OLD."contractId" IS DISTINCT FROM NEW."contractId"
       AND EXISTS (
         SELECT 1
         FROM "Aluno" source
         WHERE source."canonicalAlunoId" = NEW."id"
           AND source."contractId" <> NEW."contractId"
       )
    THEN
      RAISE EXCEPTION 'canonical duplicate target cannot move across tenants';
    END IF;
    RETURN NEW;
  END IF;

  IF NEW."canonicalAlunoId" = NEW."id" THEN
    RAISE EXCEPTION 'canonical duplicate link cannot reference itself';
  END IF;

  SELECT target."contractId", target."canonicalAlunoId"
  INTO target_contract_id, target_canonical_id
  FROM "Aluno" target
  WHERE target."id" = NEW."canonicalAlunoId"
  FOR UPDATE;

  IF target_contract_id IS NULL THEN
    RAISE EXCEPTION 'canonical duplicate target does not exist';
  END IF;
  IF target_contract_id <> NEW."contractId" THEN
    RAISE EXCEPTION 'canonical duplicate target must belong to the same tenant';
  END IF;
  IF target_canonical_id IS NOT NULL THEN
    RAISE EXCEPTION 'canonical duplicate chains are not allowed';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM "Aluno" source
    WHERE source."canonicalAlunoId" = NEW."id"
  ) THEN
    RAISE EXCEPTION 'a referenced canonical target cannot become a duplicate source';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.enforce_minor_student_claim_authorization() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  is_minor BOOLEAN;
  has_active_guardian BOOLEAN;
BEGIN
  IF NEW."claimedByUserId" IS NULL OR NEW."claimRole" <> 'STUDENT' THEN
    RETURN NEW;
  END IF;

  SELECT student."birthDate" IS NOT NULL
         AND student."birthDate"::date > (CURRENT_DATE - INTERVAL '18 years')::date
  INTO is_minor
  FROM "Aluno" AS student
  WHERE student."id" = NEW."alunoId"
    AND student."contractId" = NEW."contractId";

  IF NOT COALESCE(is_minor, FALSE) THEN
    RETURN NEW;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM "PreRegistrationGuardianAuthorization" AS guardian_auth
    WHERE guardian_auth."alunoId" = NEW."alunoId"
      AND guardian_auth."contractId" = NEW."contractId"
      AND guardian_auth."purpose" = 'PRE_REGISTRATION'
      AND guardian_auth."status" = 'ACTIVE'
  )
  INTO has_active_guardian;

  IF NOT has_active_guardian THEN
    RETURN NULL;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.enforce_student_contract_service_authority() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  authoritative_service_id TEXT;
BEGIN
  SELECT COALESCE(generated_contract."serviceId", aluno."serviceId")
    INTO authoritative_service_id
  FROM "GeneratedContract" AS generated_contract
  JOIN "Aluno" AS aluno ON aluno."id" = NEW."alunoId"
  WHERE generated_contract."id" = NEW."contractId";

  NEW."serviceId" := authoritative_service_id;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."evaluateAdipometryContractExpression"(p_expression jsonb, p_context jsonb) RETURNS numeric
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $_$
DECLARE
  v_op TEXT;
  v_item JSONB;
  v_value JSONB;
  v_result NUMERIC;
  v_divisor NUMERIC;
  v_path TEXT[];
BEGIN
  IF JSONB_TYPEOF(p_expression) = 'number' THEN
    RETURN (p_expression #>> '{}')::NUMERIC;
  END IF;
  IF JSONB_TYPEOF(p_expression) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_TYPE' USING ERRCODE = '22023';
  END IF;

  v_op := p_expression ->> 'op';
  CASE v_op
    WHEN 'constant' THEN
      IF JSONB_TYPEOF(p_expression -> 'value') IS DISTINCT FROM 'number' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_CONSTANT' USING ERRCODE = '22023';
      END IF;
      RETURN (p_expression ->> 'value')::NUMERIC;
    WHEN 'variable' THEN
      IF COALESCE(p_expression ->> 'name', '') !~ '^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)*$' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_VARIABLE' USING ERRCODE = '22023';
      END IF;
      v_path := STRING_TO_ARRAY(p_expression ->> 'name', '.');
      v_value := p_context #> v_path;
      IF JSONB_TYPEOF(v_value) IS DISTINCT FROM 'number' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_VARIABLE_NOT_NUMERIC: %', p_expression ->> 'name'
          USING ERRCODE = '22023';
      END IF;
      RETURN (v_value #>> '{}')::NUMERIC;
    WHEN 'add' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_ADD' USING ERRCODE = '22023';
      END IF;
      v_result := 0;
      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        v_result := v_result + "evaluateAdipometryContractExpression"(v_item, p_context);
      END LOOP;
      RETURN v_result;
    WHEN 'subtract' THEN
      RETURN "evaluateAdipometryContractExpression"(p_expression -> 'left', p_context)
        - "evaluateAdipometryContractExpression"(p_expression -> 'right', p_context);
    WHEN 'multiply' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_MULTIPLY' USING ERRCODE = '22023';
      END IF;
      v_result := 1;
      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        v_result := v_result * "evaluateAdipometryContractExpression"(v_item, p_context);
      END LOOP;
      RETURN v_result;
    WHEN 'divide' THEN
      v_divisor := "evaluateAdipometryContractExpression"(p_expression -> 'denominator', p_context);
      IF v_divisor = 0 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_DIVISION_BY_ZERO' USING ERRCODE = '22012';
      END IF;
      RETURN "evaluateAdipometryContractExpression"(p_expression -> 'numerator', p_context) / v_divisor;
    WHEN 'power' THEN
      RETURN POWER(
        "evaluateAdipometryContractExpression"(p_expression -> 'base', p_context),
        "evaluateAdipometryContractExpression"(p_expression -> 'exponent', p_context)
      );
    WHEN 'log10' THEN
      v_result := "evaluateAdipometryContractExpression"(p_expression -> 'value', p_context);
      IF v_result <= 0 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_LOG10_NON_POSITIVE' USING ERRCODE = '22023';
      END IF;
      RETURN LN(v_result) / LN(10::NUMERIC);
    WHEN 'negate' THEN
      RETURN -"evaluateAdipometryContractExpression"(p_expression -> 'value', p_context);
    WHEN 'ifEquals' THEN
      v_path := STRING_TO_ARRAY(p_expression ->> 'field', '.');
      IF p_context #> v_path IS NULL THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_CONDITIONAL_FIELD_MISSING' USING ERRCODE = '22023';
      END IF;
      IF (p_context #> v_path) = p_expression -> 'expected' THEN
        RETURN "evaluateAdipometryContractExpression"(p_expression -> 'then', p_context);
      END IF;
      RETURN "evaluateAdipometryContractExpression"(p_expression -> 'else', p_context);
    ELSE
      RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_UNSUPPORTED_OPERATOR: %', COALESCE(v_op, '<missing>')
        USING ERRCODE = '22023';
  END CASE;
END;
$_$;

CREATE FUNCTION public."evaluateAdipometryContractProtocolVector"(p_definition jsonb, p_vector jsonb) RETURNS jsonb
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
  v_context JSONB;
  v_equation JSONB;
  v_output TEXT;
  v_value NUMERIC;
  v_total NUMERIC := 0;
  v_field JSONB;
  v_sex TEXT;
  v_selected JSONB;
  v_seen TEXT[] := ARRAY[]::TEXT[];
BEGIN
  v_context := COALESCE(p_vector #> '{inputs,measurements}', '{}'::JSONB)
    || JSONB_BUILD_OBJECT(
      'ageAtAssessment', p_vector #> '{inputs,ageAtAssessment}',
      'profileCriteria', COALESCE(p_vector #> '{inputs,profileCriteria}', '{}'::JSONB)
    );
  v_sex := UPPER(BTRIM(p_vector #>> '{inputs,profileCriteria,sex}'));
  v_selected := p_definition #> ARRAY['calculationSkinfoldsBySex', v_sex];
  IF JSONB_TYPEOF(v_selected) IS DISTINCT FROM 'array' OR JSONB_ARRAY_LENGTH(v_selected) <> 3 THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_SEX_SKINFOLDS_INVALID' USING ERRCODE = '22023';
  END IF;

  FOR v_field IN SELECT value FROM JSONB_ARRAY_ELEMENTS(v_selected) LOOP
    IF JSONB_TYPEOF(v_context -> (v_field #>> '{}')) IS DISTINCT FROM 'number' THEN
      RAISE EXCEPTION 'ADIPOMETRY_MEASUREMENT_REQUIRED: %', v_field #>> '{}' USING ERRCODE = '22023';
    END IF;
    v_total := v_total + (v_context ->> (v_field #>> '{}'))::NUMERIC;
  END LOOP;
  IF v_total <= 0 THEN
    RAISE EXCEPTION 'ADIPOMETRY_SKINFOLD_TOTAL_INVALID' USING ERRCODE = '22023';
  END IF;
  v_context := v_context || JSONB_BUILD_OBJECT('skinfoldTotalMm', v_total);

  FOR v_equation IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'equations') LOOP
    v_output := v_equation ->> 'output';
    IF v_output NOT IN ('bodyFatPercentage', 'fatMassKg', 'leanMassKg') OR v_output = ANY(v_seen) THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_INVALID_EQUATION_OUTPUT' USING ERRCODE = '22023';
    END IF;
    v_value := "evaluateAdipometryContractExpression"(v_equation -> 'expression', v_context);
    v_context := v_context || JSONB_BUILD_OBJECT(v_output, v_value);
    v_seen := ARRAY_APPEND(v_seen, v_output);
  END LOOP;

  RETURN JSONB_BUILD_OBJECT(
    'skinfoldTotalMm', v_total,
    'bodyFatPercentage', v_context -> 'bodyFatPercentage',
    'fatMassKg', v_context -> 'fatMassKg',
    'leanMassKg', v_context -> 'leanMassKg'
  );
END;
$$;

CREATE FUNCTION public."evaluateAdipometryExpression"(p_expression jsonb, p_context jsonb) RETURNS numeric
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $_$
DECLARE
  v_op TEXT;
  v_item JSONB;
  v_value JSONB;
  v_result NUMERIC;
  v_divisor NUMERIC;
  v_path TEXT[];
BEGIN
  IF JSONB_TYPEOF(p_expression) = 'number' THEN
    RETURN (p_expression #>> '{}')::NUMERIC;
  END IF;

  IF JSONB_TYPEOF(p_expression) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_TYPE' USING ERRCODE = '22023';
  END IF;

  v_op := p_expression ->> 'op';

  CASE v_op
    WHEN 'constant' THEN
      IF JSONB_TYPEOF(p_expression -> 'value') IS DISTINCT FROM 'number' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_CONSTANT' USING ERRCODE = '22023';
      END IF;
      RETURN (p_expression ->> 'value')::NUMERIC;

    WHEN 'variable' THEN
      IF COALESCE(p_expression ->> 'name', '') !~ '^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)*$' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_VARIABLE' USING ERRCODE = '22023';
      END IF;
      v_path := STRING_TO_ARRAY(p_expression ->> 'name', '.');
      v_value := p_context #> v_path;
      IF JSONB_TYPEOF(v_value) IS DISTINCT FROM 'number' THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_VARIABLE_NOT_NUMERIC: %', p_expression ->> 'name'
          USING ERRCODE = '22023';
      END IF;
      RETURN (v_value #>> '{}')::NUMERIC;

    WHEN 'add' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_ADD' USING ERRCODE = '22023';
      END IF;
      v_result := 0;
      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        v_result := v_result + "evaluateAdipometryExpression"(v_item, p_context);
      END LOOP;
      RETURN v_result;

    WHEN 'subtract' THEN
      IF NOT (p_expression ? 'left') OR NOT (p_expression ? 'right') THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_SUBTRACT' USING ERRCODE = '22023';
      END IF;
      RETURN "evaluateAdipometryExpression"(p_expression -> 'left', p_context)
        - "evaluateAdipometryExpression"(p_expression -> 'right', p_context);

    WHEN 'multiply' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_MULTIPLY' USING ERRCODE = '22023';
      END IF;
      v_result := 1;
      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        v_result := v_result * "evaluateAdipometryExpression"(v_item, p_context);
      END LOOP;
      RETURN v_result;

    WHEN 'divide' THEN
      IF NOT (p_expression ? 'numerator') OR NOT (p_expression ? 'denominator') THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_DIVIDE' USING ERRCODE = '22023';
      END IF;
      v_divisor := "evaluateAdipometryExpression"(p_expression -> 'denominator', p_context);
      IF v_divisor = 0 THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_DIVISION_BY_ZERO' USING ERRCODE = '22012';
      END IF;
      RETURN "evaluateAdipometryExpression"(p_expression -> 'numerator', p_context) / v_divisor;

    WHEN 'power' THEN
      IF NOT (p_expression ? 'base') OR NOT (p_expression ? 'exponent') THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_POWER' USING ERRCODE = '22023';
      END IF;
      RETURN POWER(
        "evaluateAdipometryExpression"(p_expression -> 'base', p_context),
        "evaluateAdipometryExpression"(p_expression -> 'exponent', p_context)
      );

    WHEN 'negate' THEN
      IF NOT (p_expression ? 'value') THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_NEGATE' USING ERRCODE = '22023';
      END IF;
      RETURN -"evaluateAdipometryExpression"(p_expression -> 'value', p_context);

    WHEN 'ifEquals' THEN
      IF COALESCE(p_expression ->> 'field', '') !~ '^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)*$'
         OR NOT (p_expression ? 'expected')
         OR NOT (p_expression ? 'then')
         OR NOT (p_expression ? 'else') THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_INVALID_CONDITIONAL' USING ERRCODE = '22023';
      END IF;
      v_path := STRING_TO_ARRAY(p_expression ->> 'field', '.');
      IF p_context #> v_path IS NULL THEN
        RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_CONDITIONAL_FIELD_MISSING' USING ERRCODE = '22023';
      END IF;
      IF (p_context #> v_path) = p_expression -> 'expected' THEN
        RETURN "evaluateAdipometryExpression"(p_expression -> 'then', p_context);
      END IF;
      RETURN "evaluateAdipometryExpression"(p_expression -> 'else', p_context);

    ELSE
      RAISE EXCEPTION 'ADIPOMETRY_EXPRESSION_UNSUPPORTED_OPERATOR: %', COALESCE(v_op, '<missing>')
        USING ERRCODE = '22023';
  END CASE;
END;
$_$;

CREATE FUNCTION public."evaluateAdipometryProtocolVector"(p_definition jsonb, p_vector jsonb) RETURNS jsonb
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
  v_context JSONB;
  v_equation JSONB;
  v_output TEXT;
  v_value NUMERIC;
  v_total NUMERIC;
  v_seen TEXT[] := ARRAY[]::TEXT[];
BEGIN
  v_context := COALESCE(p_vector #> '{inputs,measurements}', '{}'::JSONB)
    || JSONB_BUILD_OBJECT(
      'ageAtAssessment', p_vector #> '{inputs,ageAtAssessment}',
      'profileCriteria', COALESCE(p_vector #> '{inputs,profileCriteria}', '{}'::JSONB)
    );

  v_total :=
    (v_context ->> 'tricepsMm')::NUMERIC
    + (v_context ->> 'subscapularMm')::NUMERIC
    + (v_context ->> 'suprailiacMm')::NUMERIC
    + (v_context ->> 'abdominalMm')::NUMERIC
    + (v_context ->> 'thighMm')::NUMERIC;
  v_context := v_context || JSONB_BUILD_OBJECT('skinfoldTotalMm', v_total);

  FOR v_equation IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'equations') LOOP
    v_output := v_equation ->> 'output';
    IF v_output NOT IN ('bodyFatPercentage', 'fatMassKg', 'leanMassKg')
       OR v_output = ANY(v_seen) THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_INVALID_EQUATION_OUTPUT' USING ERRCODE = '22023';
    END IF;

    v_value := "evaluateAdipometryExpression"(v_equation -> 'expression', v_context);
    v_context := v_context || JSONB_BUILD_OBJECT(v_output, v_value);
    v_seen := ARRAY_APPEND(v_seen, v_output);
  END LOOP;

  IF ARRAY_LENGTH(v_seen, 1) IS DISTINCT FROM 3
     OR NOT ('bodyFatPercentage' = ANY(v_seen))
     OR NOT ('fatMassKg' = ANY(v_seen))
     OR NOT ('leanMassKg' = ANY(v_seen)) THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_MISSING_EQUATION_OUTPUT' USING ERRCODE = '22023';
  END IF;

  RETURN JSONB_BUILD_OBJECT(
    'skinfoldTotalMm', v_total,
    'bodyFatPercentage', v_context -> 'bodyFatPercentage',
    'fatMassKg', v_context -> 'fatMassKg',
    'leanMassKg', v_context -> 'leanMassKg'
  );
END;
$$;

CREATE FUNCTION public."formatAdipometryCode"(p_sequence integer) RETURNS text
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
BEGIN
  IF p_sequence <= 0 THEN
    RAISE EXCEPTION 'Adipometry sequence must be a positive integer'
      USING ERRCODE = '22003';
  END IF;

  RETURN 'ADPT-' || LPAD(
    p_sequence::TEXT,
    GREATEST(3, LENGTH(p_sequence::TEXT)),
    '0'
  );
END;
$$;

CREATE FUNCTION public."freezeAdipometryProtocolAfterContractApproval"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_has_approval BOOLEAN;
BEGIN
  SELECT EXISTS (
    SELECT 1
    FROM "AdipometryProtocolApproval" approval
    WHERE approval."protocolId" = OLD.id
      AND approval."protocolCode" = OLD.code
      AND approval."protocolVersion" = OLD.version
  ) INTO v_has_approval;

  IF NOT v_has_approval THEN
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'Referenced adipometry protocol identity is immutable; create a new version'
      USING ERRCODE = '55000';
  END IF;

  IF (TO_JSONB(NEW) - ARRAY['status', 'updatedAt']) IS DISTINCT FROM
     (TO_JSONB(OLD) - ARRAY['status', 'updatedAt']) THEN
    RAISE EXCEPTION 'Referenced adipometry protocol identity is immutable; create a new version'
      USING ERRCODE = '55000';
  END IF;

  IF NEW.status NOT IN (OLD.status, 'DISABLED') THEN
    RAISE EXCEPTION 'Referenced adipometry protocol can only preserve status or become disabled'
      USING ERRCODE = '55000';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."guardAdipometryActiveContractApproval"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
      BEGIN
        IF NEW.status = 'COMPLETED'
           AND (
             TG_OP = 'INSERT'
             OR OLD.status IS DISTINCT FROM 'COMPLETED'
             OR NEW."contractId" IS DISTINCT FROM OLD."contractId"
             OR NEW."protocolId" IS DISTINCT FROM OLD."protocolId"
             OR NEW."protocolCode" IS DISTINCT FROM OLD."protocolCode"
             OR NEW."protocolVersion" IS DISTINCT FROM OLD."protocolVersion"
           )
           AND NOT EXISTS (
             SELECT 1
             FROM "AdipometryProtocolApproval" approval
             JOIN "AdipometryProtocol" protocol
               ON protocol.id = approval."protocolId"
              AND protocol.code = approval."protocolCode"
              AND protocol.version = approval."protocolVersion"
             WHERE approval."contractId" = NEW."contractId"
               AND approval."protocolId" = NEW."protocolId"
               AND approval."protocolCode" = NEW."protocolCode"
               AND approval."protocolVersion" = NEW."protocolVersion"
               AND approval."revokedAt" IS NULL
               AND approval."approvedSpecificationHash" =
                 "buildAdipometrySpecificationHash"(
                   protocol.code,
                   protocol.version,
                   protocol.reference,
                   protocol."definitionSnapshot"
                 )
           ) THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_NOT_APPROVED_FOR_CONTRACT' USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
      END;
      $$;

CREATE FUNCTION public."guardAdipometryApprovalHashAtCompletion"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.status = 'COMPLETED'
     AND (
       TG_OP = 'INSERT'
       OR OLD.status IS DISTINCT FROM 'COMPLETED'
       OR NEW."contractId" IS DISTINCT FROM OLD."contractId"
       OR NEW."protocolId" IS DISTINCT FROM OLD."protocolId"
       OR NEW."protocolCode" IS DISTINCT FROM OLD."protocolCode"
       OR NEW."protocolVersion" IS DISTINCT FROM OLD."protocolVersion"
     )
     AND NOT EXISTS (
       SELECT 1
       FROM "AdipometryProtocolApproval" approval
       JOIN "AdipometryProtocol" protocol
         ON protocol.id = approval."protocolId"
        AND protocol.code = approval."protocolCode"
        AND protocol.version = approval."protocolVersion"
       WHERE approval."contractId" = NEW."contractId"
         AND approval."protocolId" = NEW."protocolId"
         AND approval."protocolCode" = NEW."protocolCode"
         AND approval."protocolVersion" = NEW."protocolVersion"
         AND approval."revokedAt" IS NULL
         AND approval."approvedSpecificationHash" =
           "buildAdipometrySpecificationHash"(
             protocol.code,
             protocol.version,
             protocol.reference,
             protocol."definitionSnapshot"
           )
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_NOT_APPROVED_FOR_CONTRACT'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."guardAdipometryClinicalResponsibility"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
      DECLARE
        v_actor TEXT;
        v_now TIMESTAMP(3) := CURRENT_TIMESTAMP;
      BEGIN
        IF TG_OP = 'DELETE' THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_HISTORY_IMMUTABLE' USING ERRCODE = '23514';
        END IF;

        v_actor := "currentAdipometryAuthenticatedActor"();

        IF TG_OP = 'INSERT' THEN
          IF NEW."effectiveTo" IS NOT NULL OR NEW."endedAt" IS NOT NULL
             OR NEW."endedByUserId" IS NOT NULL OR NEW."endReason" IS NOT NULL THEN
            RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_MUST_START_ACTIVE' USING ERRCODE = '23514';
          END IF;
          IF v_actor IS NOT NULL AND NEW."designatedByUserId" IS DISTINCT FROM v_actor THEN
            RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_ACTOR_CONTEXT_MISMATCH'
              USING ERRCODE = '23514';
          END IF;

          NEW."designatedAt" := v_now;
          NEW."effectiveFrom" := v_now;

          IF NOT "isEligibleAdipometryClinicalDesignation"(
            NEW."contractId", NEW."professorId", v_now
          ) THEN
            RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBLE_NOT_ELIGIBLE' USING ERRCODE = '23514';
          END IF;
          IF NOT "isEligibleAdipometryResponsibilityActor"(
            NEW."contractId", NEW."designatedByUserId", v_now
          ) THEN
            RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_DESIGNATION_ACTOR_INVALID'
              USING ERRCODE = '23514';
          END IF;
          RETURN NEW;
        END IF;

        IF OLD."effectiveTo" IS NOT NULL THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_HISTORY_IMMUTABLE' USING ERRCODE = '23514';
        END IF;

        IF NEW.id IS DISTINCT FROM OLD.id
           OR NEW."contractId" IS DISTINCT FROM OLD."contractId"
           OR NEW.domain IS DISTINCT FROM OLD.domain
           OR NEW."professorId" IS DISTINCT FROM OLD."professorId"
           OR NEW."effectiveFrom" IS DISTINCT FROM OLD."effectiveFrom"
           OR NEW."designatedByUserId" IS DISTINCT FROM OLD."designatedByUserId"
           OR NEW."designatedAt" IS DISTINCT FROM OLD."designatedAt"
           OR NEW."createdAt" IS DISTINCT FROM OLD."createdAt" THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_IDENTITY_IMMUTABLE' USING ERRCODE = '23514';
        END IF;

        IF NEW."endedByUserId" IS NULL
           OR NULLIF(BTRIM(NEW."endReason"), '') IS NULL THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_END_INCOMPLETE' USING ERRCODE = '23514';
        END IF;
        IF v_actor IS NOT NULL AND NEW."endedByUserId" IS DISTINCT FROM v_actor THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_ACTOR_CONTEXT_MISMATCH'
            USING ERRCODE = '23514';
        END IF;

        NEW."endedAt" := v_now;
        NEW."effectiveTo" := v_now;

        IF NOT "isEligibleAdipometryResponsibilityActor"(
          NEW."contractId", NEW."endedByUserId", v_now
        ) THEN
          RAISE EXCEPTION 'ADIPOMETRY_RESPONSIBILITY_END_ACTOR_INVALID'
            USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
      END;
      $$;

CREATE FUNCTION public."guardAdipometryProtocolApproval"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
      DECLARE
        v_protocol "AdipometryProtocol"%ROWTYPE;
        v_responsibility "AdipometryClinicalResponsibility"%ROWTYPE;
        v_name TEXT;
        v_cref TEXT;
        v_user_id TEXT;
        v_actor TEXT;
        v_now TIMESTAMP(3) := CURRENT_TIMESTAMP;
      BEGIN
        IF TG_OP = 'DELETE' THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_APPROVAL_IMMUTABLE' USING ERRCODE = '23514';
        END IF;

        v_actor := "currentAdipometryAuthenticatedActor"();

        IF TG_OP = 'UPDATE' THEN
          IF OLD."revokedAt" IS NOT NULL
             OR NEW."revokedByProfessorId" IS NULL
             OR NEW."revokedByUserId" IS NULL
             OR LENGTH(BTRIM(COALESCE(NEW."revocationReason", ''))) < 10 THEN
            RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_REVOCATION_INCOMPLETE' USING ERRCODE = '23514';
          END IF;

          IF (TO_JSONB(NEW) - ARRAY[
                'revokedAt', 'revokedByProfessorId', 'revokedByUserId', 'revocationReason'
              ]) IS DISTINCT FROM
             (TO_JSONB(OLD) - ARRAY[
                'revokedAt', 'revokedByProfessorId', 'revokedByUserId', 'revocationReason'
              ]) THEN
            RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_APPROVAL_IMMUTABLE' USING ERRCODE = '23514';
          END IF;
          IF v_actor IS NOT NULL AND NEW."revokedByUserId" IS DISTINCT FROM v_actor THEN
            RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_ACTOR_CONTEXT_MISMATCH'
              USING ERRCODE = '23514';
          END IF;

          NEW."revokedAt" := v_now;

          SELECT * INTO v_responsibility
          FROM "AdipometryClinicalResponsibility"
          WHERE "contractId" = NEW."contractId"
            AND domain = 'ADIPOMETRY_CLINICAL_RESPONSIBLE'
            AND "professorId" = NEW."revokedByProfessorId"
            AND "effectiveFrom" <= v_now
            AND ("effectiveTo" IS NULL OR "effectiveTo" > v_now);

          IF NOT FOUND THEN
            RAISE EXCEPTION 'ADIPOMETRY_REVOCATION_REQUIRES_ACTIVE_RESPONSIBLE' USING ERRCODE = '23514';
          END IF;

          SELECT professor."userId" INTO v_user_id
          FROM "Professor" professor
          WHERE professor.id = NEW."revokedByProfessorId"
            AND professor."contractId" = NEW."contractId";

          IF v_user_id IS DISTINCT FROM NEW."revokedByUserId"
             OR NOT "isEligibleAdipometryClinicalResponsible"(
               NEW."contractId", NEW."revokedByProfessorId", v_now
             ) THEN
            RAISE EXCEPTION 'ADIPOMETRY_REVOCATION_ACTOR_INVALID' USING ERRCODE = '23514';
          END IF;

          RETURN NEW;
        END IF;

        IF NEW."revokedAt" IS NOT NULL
           OR NEW."revokedByProfessorId" IS NOT NULL
           OR NEW."revokedByUserId" IS NOT NULL
           OR NEW."revocationReason" IS NOT NULL THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_APPROVAL_MUST_START_ACTIVE' USING ERRCODE = '23514';
        END IF;
        IF v_actor IS NOT NULL AND NEW."approvedByUserId" IS DISTINCT FROM v_actor THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_ACTOR_CONTEXT_MISMATCH'
            USING ERRCODE = '23514';
        END IF;

        NEW."approvedAt" := v_now;

        SELECT * INTO v_protocol
        FROM "AdipometryProtocol"
        WHERE id = NEW."protocolId" AND code = NEW."protocolCode" AND version = NEW."protocolVersion";
        IF NOT FOUND OR v_protocol.status = 'DISABLED' THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_NOT_AVAILABLE_FOR_APPROVAL' USING ERRCODE = '23514';
        END IF;
        IF NEW."protocolDefinitionSnapshot" IS DISTINCT FROM v_protocol."definitionSnapshot"
           OR NOT "isValidAdipometryContractProtocolDefinition"(NEW."protocolDefinitionSnapshot") THEN
          RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_DEFINITION_INCOMPLETE' USING ERRCODE = '23514';
        END IF;

        SELECT * INTO v_responsibility
        FROM "AdipometryClinicalResponsibility"
        WHERE id = NEW."responsibilityId"
          AND "contractId" = NEW."contractId"
          AND domain = 'ADIPOMETRY_CLINICAL_RESPONSIBLE';
        IF NOT FOUND
           OR v_responsibility."professorId" <> NEW."approvedByProfessorId"
           OR v_responsibility."effectiveFrom" > v_now
           OR (v_responsibility."effectiveTo" IS NOT NULL AND v_responsibility."effectiveTo" <= v_now) THEN
          RAISE EXCEPTION 'ADIPOMETRY_APPROVAL_REQUIRES_ACTIVE_RESPONSIBLE' USING ERRCODE = '23514';
        END IF;

        SELECT profile.name, profile.cref, professor."userId"
          INTO v_name, v_cref, v_user_id
        FROM "Professor" professor
        JOIN "User" app_user ON app_user.id = professor."userId"
        JOIN "Profile" profile ON profile."userId" = app_user.id
        WHERE professor.id = NEW."approvedByProfessorId"
          AND professor."contractId" = NEW."contractId";

        IF v_user_id IS DISTINCT FROM NEW."approvedByUserId"
           OR BTRIM(v_name) IS DISTINCT FROM BTRIM(NEW."approvedByNameSnapshot")
           OR BTRIM(v_cref) IS DISTINCT FROM BTRIM(NEW."approvedByCrefSnapshot")
           OR NOT "isEligibleAdipometryClinicalResponsible"(
             NEW."contractId", NEW."approvedByProfessorId", v_now
           ) THEN
          RAISE EXCEPTION 'ADIPOMETRY_APPROVAL_ACTOR_INVALID' USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
      END;
      $$;

CREATE FUNCTION public."guardAdipometryProtocolApprovalHash"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_expected_hash TEXT;
BEGIN
  v_expected_hash := "buildAdipometrySpecificationHash"(
    NEW."protocolCode",
    NEW."protocolVersion",
    NEW."protocolReferenceSnapshot",
    NEW."protocolDefinitionSnapshot"
  );

  IF NEW."approvedSpecificationHash" IS DISTINCT FROM v_expected_hash THEN
    RAISE EXCEPTION 'ADIPOMETRY_SPECIFICATION_HASH_MISMATCH'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."guardAdipometryProtocolApprovalReferenceSnapshot"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_reference TEXT;
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW."protocolReferenceSnapshot" IS DISTINCT FROM OLD."protocolReferenceSnapshot" THEN
      RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_REFERENCE_SNAPSHOT_IMMUTABLE'
        USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
  END IF;

  SELECT protocol.reference INTO v_reference
  FROM "AdipometryProtocol" protocol
  WHERE protocol.id = NEW."protocolId"
    AND protocol.code = NEW."protocolCode"
    AND protocol.version = NEW."protocolVersion";

  IF NULLIF(BTRIM(v_reference), '') IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_REFERENCE_REQUIRED' USING ERRCODE = '23514';
  END IF;

  IF NEW."protocolReferenceSnapshot" IS NULL THEN
    NEW."protocolReferenceSnapshot" := v_reference;
  ELSIF BTRIM(NEW."protocolReferenceSnapshot") IS DISTINCT FROM BTRIM(v_reference) THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_REFERENCE_SNAPSHOT_MISMATCH'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_active_service_plan_component_target() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  resolved_service_id TEXT;
BEGIN
  IF NEW."isActive" = false THEN
    RETURN NEW;
  END IF;

  IF NEW."targetServiceId" IS NOT NULL THEN
    SELECT service."id"
      INTO resolved_service_id
      FROM "ServiceOption" service
     WHERE service."id" = NEW."targetServiceId"
       AND service."contractId" = NEW."contractId"
       AND service."parentServiceId" IS NULL
       AND service."isActive" = true
     FOR UPDATE;
  ELSE
    SELECT option."serviceId"
      INTO resolved_service_id
      FROM "ServiceCommercialOption" option
      INNER JOIN "ServiceOption" service
        ON service."id" = option."serviceId"
       AND service."contractId" = option."contractId"
     WHERE option."id" = NEW."targetOptionId"
       AND option."contractId" = NEW."contractId"
       AND option."isActive" = true
       AND service."isActive" = true
     FOR UPDATE OF option, service;
  END IF;

  IF resolved_service_id IS NULL THEN
    RAISE EXCEPTION 'O alvo da composição está inativo ou não pertence a este contrato';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_anthropometry_assessment_child_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  assessment_id TEXT;
  lifecycle_status TEXT;
BEGIN
  IF current_setting('app.anthropometry_correction', true) = 'true' THEN
    IF TG_OP = 'DELETE' THEN
      RETURN OLD;
    END IF;
    RETURN NEW;
  END IF;

  assessment_id := CASE
    WHEN TG_OP = 'DELETE' THEN OLD."assessmentId"
    ELSE NEW."assessmentId"
  END;

  -- Keep parent/cascade deletion behavior intact. A direct child delete still sees
  -- the parent and is guarded; a referential cascade after parent deletion does not.
  IF TG_OP = 'DELETE' THEN
    PERFORM 1
    FROM "AnthropometryAssessment"
    WHERE "id" = assessment_id;
    IF NOT FOUND THEN
      RETURN OLD;
    END IF;
  END IF;

  SELECT "status"
    INTO lifecycle_status
  FROM "AnthropometryAssessmentLifecycle"
  WHERE "assessmentId" = assessment_id
  FOR UPDATE;

  IF lifecycle_status IS NULL THEN
    RAISE EXCEPTION 'Estado da avaliação antropométrica não encontrado.'
      USING ERRCODE = 'P0001';
  END IF;

  IF lifecycle_status = 'COMPLETED' THEN
    RAISE EXCEPTION 'A avaliação antropométrica concluída é imutável. Use o fluxo de correção auditada.'
      USING ERRCODE = 'P0001';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_anthropometry_assessment_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  lifecycle_status TEXT;
BEGIN
  IF current_setting('app.anthropometry_correction', true) = 'true' THEN
    RETURN NEW;
  END IF;

  SELECT "status"
    INTO lifecycle_status
  FROM "AnthropometryAssessmentLifecycle"
  WHERE "assessmentId" = NEW."id"
    AND "contractId" = NEW."contractId"
  FOR UPDATE;

  IF lifecycle_status IS NULL THEN
    RAISE EXCEPTION 'Estado da avaliação antropométrica não encontrado.'
      USING ERRCODE = 'P0001';
  END IF;

  IF lifecycle_status = 'COMPLETED' THEN
    RAISE EXCEPTION 'A avaliação antropométrica concluída é imutável. Use o fluxo de correção auditada.'
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_consolidated_released_workout_capacity_block_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  linked_release BOOLEAN;
BEGIN
  SELECT EXISTS (
    SELECT 1
    FROM "WorkoutDay" day
    JOIN "ConsolidatedPrescriptionOperationalRelease" rel
      ON rel."workoutTemplateId" = day."templateId"
    WHERE day."id" = NEW."workoutDayId"
  ) INTO linked_release;

  IF linked_release THEN
    RAISE EXCEPTION 'consolidated released workout cannot receive new structured capacity blocks'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_consolidated_released_workout_day() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked BOOLEAN := FALSE;
  new_locked BOOLEAN := FALSE;
  planning_changed BOOLEAN;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    SELECT EXISTS (
      SELECT 1
      FROM "WorkoutTemplate" template
      WHERE template."id" = OLD."templateId"
        AND (
          template."released"
          OR EXISTS (
            SELECT 1 FROM "ConsolidatedPrescriptionOperationalRelease" rel
            WHERE rel."workoutTemplateId" = template."id"
          )
        )
    ) INTO old_locked;
  END IF;

  IF TG_OP <> 'DELETE' THEN
    SELECT EXISTS (
      SELECT 1
      FROM "WorkoutTemplate" template
      WHERE template."id" = NEW."templateId"
        AND (
          template."released"
          OR EXISTS (
            SELECT 1 FROM "ConsolidatedPrescriptionOperationalRelease" rel
            WHERE rel."workoutTemplateId" = template."id"
          )
        )
    ) INTO new_locked;
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF new_locked THEN
      RAISE EXCEPTION 'released workout cannot receive new planning days' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
  END IF;

  IF TG_OP = 'DELETE' THEN
    IF old_locked THEN
      RAISE EXCEPTION 'released workout day is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  IF old_locked OR new_locked THEN
    planning_changed := (to_jsonb(NEW) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse')
      IS DISTINCT FROM
      (to_jsonb(OLD) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse');
    IF planning_changed THEN
      RAISE EXCEPTION 'released workout day planning is immutable' USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_consolidated_released_workout_exercise() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked_release BOOLEAN := FALSE;
  new_locked_release BOOLEAN := FALSE;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    SELECT EXISTS (
      SELECT 1
      FROM "WorkoutDay" day
      JOIN "WorkoutTemplate" template ON template."id" = day."templateId"
      WHERE day."id" = OLD."workoutDayId"
        AND (
          template."released"
          OR EXISTS (
            SELECT 1
            FROM "ConsolidatedPrescriptionOperationalRelease" rel
            WHERE rel."workoutTemplateId" = day."templateId"
          )
        )
    ) INTO old_locked_release;
  END IF;

  IF TG_OP <> 'DELETE' THEN
    SELECT EXISTS (
      SELECT 1
      FROM "WorkoutDay" day
      JOIN "WorkoutTemplate" template ON template."id" = day."templateId"
      WHERE day."id" = NEW."workoutDayId"
        AND (
          template."released"
          OR EXISTS (
            SELECT 1
            FROM "ConsolidatedPrescriptionOperationalRelease" rel
            WHERE rel."workoutTemplateId" = day."templateId"
          )
        )
    ) INTO new_locked_release;
  END IF;

  IF TG_OP = 'INSERT' AND new_locked_release THEN
    RAISE EXCEPTION 'released workout cannot receive new exercises' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'DELETE' AND old_locked_release THEN
    RAISE EXCEPTION 'released workout exercise is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'UPDATE' AND (old_locked_release OR new_locked_release) THEN
    RAISE EXCEPTION 'released workout exercise is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_consolidated_released_workout_template() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  linked_release BOOLEAN;
  planning_changed BOOLEAN;
  publication_metadata_changed BOOLEAN;
BEGIN
  SELECT EXISTS (
    SELECT 1
    FROM "ConsolidatedPrescriptionOperationalRelease" rel
    WHERE rel."workoutTemplateId" = OLD."id"
  ) INTO linked_release;

  IF TG_OP = 'DELETE' THEN
    IF OLD."released" OR linked_release THEN
      RAISE EXCEPTION 'released workout template is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD."released" THEN
    RAISE EXCEPTION 'released workout template planning is immutable' USING ERRCODE = '23514';
  END IF;

  planning_changed := (to_jsonb(NEW) - 'updatedAt' - 'released' - 'releasedAt')
    IS DISTINCT FROM
    (to_jsonb(OLD) - 'updatedAt' - 'released' - 'releasedAt');
  publication_metadata_changed := NEW."released" IS DISTINCT FROM OLD."released"
    OR NEW."releasedAt" IS DISTINCT FROM OLD."releasedAt";

  IF linked_release OR publication_metadata_changed THEN
    IF planning_changed THEN
      RAISE EXCEPTION 'released workout template planning is immutable' USING ERRCODE = '23514';
    END IF;
    IF publication_metadata_changed AND NOT (
      OLD."released" = FALSE
      AND NEW."released" = TRUE
      AND OLD."releasedAt" IS NULL
      AND NEW."releasedAt" IS NOT NULL
    ) THEN
      RAISE EXCEPTION 'released workout publication metadata is immutable' USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.guard_workout_substitution_history() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    RAISE EXCEPTION 'WorkoutSubstitution is append only' USING ERRCODE = '23514';
  END IF;
  IF OLD."id" IS DISTINCT FROM NEW."id"
    OR OLD."workoutDayId" IS DISTINCT FROM NEW."workoutDayId"
    OR OLD."alunoId" IS DISTINCT FROM NEW."alunoId"
    OR OLD."contractId" IS DISTINCT FROM NEW."contractId"
    OR OLD."originReleaseId" IS DISTINCT FROM NEW."originReleaseId"
    OR OLD."kind" IS DISTINCT FROM NEW."kind"
    OR OLD."context" IS DISTINCT FROM NEW."context"
    OR OLD."originalUnitId" IS DISTINCT FROM NEW."originalUnitId"
    OR OLD."replacementUnitId" IS DISTINCT FROM NEW."replacementUnitId"
    OR OLD."originalVersion" IS DISTINCT FROM NEW."originalVersion"
    OR OLD."replacementVersion" IS DISTINCT FROM NEW."replacementVersion"
    OR OLD."originalSnapshot" IS DISTINCT FROM NEW."originalSnapshot"
    OR OLD."replacementSnapshot" IS DISTINCT FROM NEW."replacementSnapshot"
    OR OLD."reason" IS DISTINCT FROM NEW."reason"
    OR OLD."actorUserId" IS DISTINCT FROM NEW."actorUserId"
    OR OLD."operationKey" IS DISTINCT FROM NEW."operationKey"
    OR OLD."requestFingerprint" IS DISTINCT FROM NEW."requestFingerprint"
    OR OLD."createdAt" IS DISTINCT FROM NEW."createdAt"
    OR OLD."status" <> 'pending_review'
    OR NEW."status" NOT IN ('approved', 'rejected')
    OR NEW."version" <> OLD."version" + 1
    OR NEW."reviewedByUserId" IS NULL OR NEW."reviewedAt" IS NULL
  THEN
    RAISE EXCEPTION 'WorkoutSubstitution history is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."invalidateAdipometryCapacityWarningConfirmation"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF
    NEW."assessmentDate" IS DISTINCT FROM OLD."assessmentDate"
    OR NEW."weightKg" IS DISTINCT FROM OLD."weightKg"
    OR NEW."tricepsMm" IS DISTINCT FROM OLD."tricepsMm"
    OR NEW."subscapularMm" IS DISTINCT FROM OLD."subscapularMm"
    OR NEW."suprailiacMm" IS DISTINCT FROM OLD."suprailiacMm"
    OR NEW."abdominalMm" IS DISTINCT FROM OLD."abdominalMm"
    OR NEW."thighMm" IS DISTINCT FROM OLD."thighMm"
    OR NEW."protocolId" IS DISTINCT FROM OLD."protocolId"
    OR NEW."protocolCode" IS DISTINCT FROM OLD."protocolCode"
    OR NEW."protocolVersion" IS DISTINCT FROM OLD."protocolVersion"
    OR NEW."protocolSex" IS DISTINCT FROM OLD."protocolSex"
    OR NEW."protocolSexSource" IS DISTINCT FROM OLD."protocolSexSource"
    OR NEW."protocolSexOverrideReason" IS DISTINCT FROM OLD."protocolSexOverrideReason"
    OR NEW."anthropometryAssessmentId" IS DISTINCT FROM OLD."anthropometryAssessmentId"
    OR NEW."notes" IS DISTINCT FROM OLD."notes"
  THEN
    NEW."skinfoldCapacityWarningConfirmedByUserId" := NULL;
    NEW."skinfoldCapacityWarningConfirmedAt" := NULL;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.invalidate_pre_registration_review_on_commercial_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF OLD."identificationData" #> '{_leadCommercial}'
       IS DISTINCT FROM NEW."identificationData" #> '{_leadCommercial}'
  THEN
    UPDATE "StudentOnboardingProcess" onboarding
    SET "version" = onboarding."version" + 1,
        "reviewedAt" = NULL,
        "reviewedByProfessorId" = NULL,
        "updatedAt" = CURRENT_TIMESTAMP
    FROM "Aluno" student
    WHERE student."id" = NEW."alunoId"
      AND onboarding."alunoId" = student."id"
      AND onboarding."contractId" = student."contractId"
      AND student."status" IN ('PRE_REGISTRATION_COMPLETED', 'READY_FOR_ENROLLMENT')
      AND onboarding."reviewedAt" IS NOT NULL;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.invalidate_pre_registration_review_on_identity_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF OLD."status" IN ('PRE_REGISTRATION_COMPLETED', 'READY_FOR_ENROLLMENT')
     AND (
       OLD."leadName" IS DISTINCT FROM NEW."leadName"
       OR OLD."leadCpfNormalized" IS DISTINCT FROM NEW."leadCpfNormalized"
       OR OLD."leadPhoneNormalized" IS DISTINCT FROM NEW."leadPhoneNormalized"
       OR OLD."leadAdditionalPhoneNormalized" IS DISTINCT FROM NEW."leadAdditionalPhoneNormalized"
       OR OLD."leadEmailNormalized" IS DISTINCT FROM NEW."leadEmailNormalized"
       OR OLD."leadAdditionalEmailNormalized" IS DISTINCT FROM NEW."leadAdditionalEmailNormalized"
       OR OLD."birthDate" IS DISTINCT FROM NEW."birthDate"
       OR OLD."leadOrigin" IS DISTINCT FROM NEW."leadOrigin"
       OR OLD."professorId" IS DISTINCT FROM NEW."professorId"
     )
  THEN
    PERFORM "invalidate_pre_registration_review_once"(NEW."id", NEW."contractId");
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.invalidate_pre_registration_review_once(target_aluno_id text, target_contract_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  marker_name TEXT :=
    'app.issue274_review_invalidated.k_' || md5(target_contract_id || ':' || target_aluno_id);
BEGIN
  IF current_setting(marker_name, true) = '1' THEN
    RETURN;
  END IF;

  PERFORM 1
  FROM "StudentOnboardingProcess" onboarding
  JOIN "Aluno" student
    ON student."id" = onboarding."alunoId"
   AND student."contractId" = onboarding."contractId"
  WHERE onboarding."alunoId" = target_aluno_id
    AND onboarding."contractId" = target_contract_id
    AND student."status" IN ('PRE_REGISTRATION_COMPLETED', 'READY_FOR_ENROLLMENT')
  FOR UPDATE OF onboarding NOWAIT;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  UPDATE "StudentOnboardingProcess"
  SET "version" = "version" + 1,
      "reviewedAt" = NULL,
      "reviewedByProfessorId" = NULL,
      "updatedAt" = CURRENT_TIMESTAMP
  WHERE "alunoId" = target_aluno_id
    AND "contractId" = target_contract_id;

  PERFORM set_config(marker_name, '1', true);
END;
$$;

CREATE FUNCTION public."isValidAdipometryCanonicalPopulation"(p_definition jsonb) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $_$
DECLARE
  v_population JSONB;
  v_maturation_rule JSONB;
  v_mode TEXT;
  v_item JSONB;
BEGIN
  v_population := p_definition -> 'population';
  IF JSONB_TYPEOF(v_population) IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(v_population -> 'sexCriteria') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(v_population -> 'sexCriteria') = 0 THEN
    RETURN FALSE;
  END IF;

  FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(v_population -> 'sexCriteria') LOOP
    IF JSONB_TYPEOF(v_item) IS DISTINCT FROM 'string'
       OR NULLIF(BTRIM(v_item #>> '{}'), '') IS NULL
       OR (v_item #>> '{}') IS DISTINCT FROM UPPER(BTRIM(v_item #>> '{}'))
       OR (v_item #>> '{}') NOT IN ('MALE', 'FEMALE', 'OTHER') THEN
      RETURN FALSE;
    END IF;
  END LOOP;

  v_maturation_rule := v_population -> 'maturationRule';
  IF JSONB_TYPEOF(v_maturation_rule) IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(v_maturation_rule -> 'mode') IS DISTINCT FROM 'string' THEN
    RETURN FALSE;
  END IF;

  v_mode := v_maturation_rule ->> 'mode';
  IF v_mode = 'NOT_REQUIRED' THEN
    RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(v_maturation_rule)) = 1;
  END IF;

  IF v_mode <> 'REQUIRED'
     OR (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(v_maturation_rule)) <> 2
     OR JSONB_TYPEOF(v_maturation_rule -> 'allowedValues') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(v_maturation_rule -> 'allowedValues') = 0 THEN
    RETURN FALSE;
  END IF;

  IF (
    SELECT COUNT(DISTINCT item #>> '{}')
    FROM JSONB_ARRAY_ELEMENTS(v_maturation_rule -> 'allowedValues') item
    WHERE JSONB_TYPEOF(item) = 'string'
      AND NULLIF(BTRIM(item #>> '{}'), '') IS NOT NULL
      AND (item #>> '{}') = UPPER(BTRIM(item #>> '{}'))
      AND (item #>> '{}') ~ '^[A-Z0-9][A-Z0-9 _-]*$'
  ) <> JSONB_ARRAY_LENGTH(v_maturation_rule -> 'allowedValues') THEN
    RETURN FALSE;
  END IF;

  -- Every approval vector must prove a profile that the production resolver can
  -- actually produce. A caller-only maturation value cannot satisfy the gate.
  FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'testVectors') LOOP
    IF JSONB_TYPEOF(v_item #> '{inputs,profileCriteria,maturation}') IS DISTINCT FROM 'string'
       OR NOT ((v_maturation_rule -> 'allowedValues') @>
          JSONB_BUILD_ARRAY(UPPER(BTRIM(v_item #>> '{inputs,profileCriteria,maturation}')))) THEN
      RETURN FALSE;
    END IF;
  END LOOP;

  RETURN TRUE;
EXCEPTION
  WHEN OTHERS THEN
    RETURN FALSE;
END;
$_$;

CREATE FUNCTION public."isValidAdipometryContractExpression"(p_expression jsonb, p_allowed_variables text[]) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
  v_op TEXT;
  v_item JSONB;
BEGIN
  IF JSONB_TYPEOF(p_expression) IS DISTINCT FROM 'object' THEN RETURN FALSE; END IF;
  v_op := p_expression ->> 'op';
  CASE v_op
    WHEN 'constant' THEN
      RETURN JSONB_TYPEOF(p_expression -> 'value') = 'number'
        AND (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2;
    WHEN 'variable' THEN
      RETURN JSONB_TYPEOF(p_expression -> 'name') = 'string'
        AND (p_expression ->> 'name') = ANY(p_allowed_variables)
        AND (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2;
    WHEN 'add', 'multiply' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2
         OR (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) <> 2 THEN RETURN FALSE; END IF;
      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        IF NOT "isValidAdipometryContractExpression"(v_item, p_allowed_variables) THEN RETURN FALSE; END IF;
      END LOOP;
      RETURN TRUE;
    WHEN 'subtract' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND "isValidAdipometryContractExpression"(p_expression -> 'left', p_allowed_variables)
        AND "isValidAdipometryContractExpression"(p_expression -> 'right', p_allowed_variables);
    WHEN 'divide' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND "isValidAdipometryContractExpression"(p_expression -> 'numerator', p_allowed_variables)
        AND "isValidAdipometryContractExpression"(p_expression -> 'denominator', p_allowed_variables);
    WHEN 'power' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND "isValidAdipometryContractExpression"(p_expression -> 'base', p_allowed_variables)
        AND "isValidAdipometryContractExpression"(p_expression -> 'exponent', p_allowed_variables);
    WHEN 'log10', 'negate' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2
        AND "isValidAdipometryContractExpression"(p_expression -> 'value', p_allowed_variables);
    WHEN 'ifEquals' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 5
        AND (p_expression ->> 'field') = 'profileCriteria.sex'
        AND JSONB_TYPEOF(p_expression -> 'expected') = 'string'
        AND (p_expression ->> 'expected') IN ('MALE', 'FEMALE')
        AND "isValidAdipometryContractExpression"(p_expression -> 'then', p_allowed_variables)
        AND "isValidAdipometryContractExpression"(p_expression -> 'else', p_allowed_variables);
    ELSE RETURN FALSE;
  END CASE;
EXCEPTION WHEN OTHERS THEN RETURN FALSE;
END;
$$;

CREATE FUNCTION public."isValidAdipometryContractProtocolDefinition"(p_definition jsonb) RETURNS boolean
    LANGUAGE plpgsql STABLE STRICT
    AS $$
DECLARE
  v_all_skinfolds CONSTANT JSONB := '["tricepsMm","subscapularMm","suprailiacMm","abdominalMm","thighMm"]'::JSONB;
  v_male_skinfolds CONSTANT JSONB := '["tricepsMm","suprailiacMm","abdominalMm"]'::JSONB;
  v_female_skinfolds CONSTANT JSONB := '["subscapularMm","suprailiacMm","thighMm"]'::JSONB;
  v_allowed_variables TEXT[] := ARRAY[
    'weightKg','tricepsMm','subscapularMm','suprailiacMm','abdominalMm','thighMm',
    'skinfoldTotalMm','ageAtAssessment'
  ];
  v_expected_outputs CONSTANT TEXT[] := ARRAY['bodyFatPercentage','fatMassKg','leanMassKg'];
  v_equation JSONB;
  v_vector JSONB;
  v_field TEXT;
  v_limit JSONB;
  v_actual JSONB;
  v_expected NUMERIC;
  v_tolerance NUMERIC;
  v_index INTEGER := 0;
  v_sex TEXT;
BEGIN
  IF JSONB_TYPEOF(p_definition) IS DISTINCT FROM 'object'
     OR (p_definition ->> 'schemaVersion')::INTEGER < 3
     OR NULLIF(BTRIM(p_definition ->> 'internalVersion'), '') IS NULL THEN RETURN FALSE; END IF;

  IF (p_definition #>> '{population,ageMinYears}')::INTEGER <> 18
     OR (p_definition #>> '{population,ageMaxYears}')::INTEGER <> 30
     OR NOT ((p_definition #> '{population,sexCriteria}') @> '["MALE","FEMALE"]'::JSONB)
     OR JSONB_ARRAY_LENGTH(p_definition #> '{population,sexCriteria}') <> 2
     OR p_definition #>> '{population,maturationRule,mode}' IS DISTINCT FROM 'NOT_REQUIRED' THEN RETURN FALSE; END IF;

  IF JSONB_ARRAY_LENGTH(p_definition -> 'requiredSkinfolds') <> 5
     OR NOT ((p_definition -> 'requiredSkinfolds') @> v_all_skinfolds)
     OR NOT (v_all_skinfolds @> (p_definition -> 'requiredSkinfolds'))
     OR NOT ((p_definition #> '{calculationSkinfoldsBySex,MALE}') @> v_male_skinfolds)
     OR NOT (v_male_skinfolds @> (p_definition #> '{calculationSkinfoldsBySex,MALE}'))
     OR NOT ((p_definition #> '{calculationSkinfoldsBySex,FEMALE}') @> v_female_skinfolds)
     OR NOT (v_female_skinfolds @> (p_definition #> '{calculationSkinfoldsBySex,FEMALE}')) THEN RETURN FALSE; END IF;

  IF p_definition #>> '{inputScales,weightKg}' IS DISTINCT FROM '2'
     OR p_definition #>> '{inputScales,tricepsMm}' IS DISTINCT FROM '1'
     OR p_definition #>> '{inputScales,subscapularMm}' IS DISTINCT FROM '1'
     OR p_definition #>> '{inputScales,suprailiacMm}' IS DISTINCT FROM '1'
     OR p_definition #>> '{inputScales,abdominalMm}' IS DISTINCT FROM '1'
     OR p_definition #>> '{inputScales,thighMm}' IS DISTINCT FROM '1'
     OR p_definition #>> '{rounding,mode}' IS DISTINCT FROM 'HALF_UP'
     OR p_definition #>> '{rounding,stage}' IS DISTINCT FROM 'FINAL_RESULTS_ONLY'
     OR p_definition #>> '{precision,resultScale}' IS DISTINCT FROM '2'
     OR p_definition #>> '{precision,internalScale}' IS DISTINCT FROM '8' THEN RETURN FALSE; END IF;

  FOREACH v_field IN ARRAY ARRAY['weightKg','tricepsMm','subscapularMm','suprailiacMm','abdominalMm','thighMm'] LOOP
    v_limit := p_definition #> ARRAY['limits','blocking',v_field];
    IF JSONB_TYPEOF(v_limit) IS DISTINCT FROM 'object'
       OR JSONB_TYPEOF(v_limit -> 'min') IS DISTINCT FROM 'number'
       OR JSONB_TYPEOF(v_limit -> 'max') IS DISTINCT FROM 'number'
       OR (v_limit ->> 'min')::NUMERIC <= 0
       OR (v_limit ->> 'max')::NUMERIC <= (v_limit ->> 'min')::NUMERIC THEN RETURN FALSE; END IF;
  END LOOP;

  IF JSONB_ARRAY_LENGTH(p_definition -> 'equations') <> 3 THEN RETURN FALSE; END IF;
  FOR v_equation IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'equations') LOOP
    v_index := v_index + 1;
    IF v_equation ->> 'output' IS DISTINCT FROM v_expected_outputs[v_index]
       OR NOT "isValidAdipometryContractExpression"(v_equation -> 'expression', v_allowed_variables) THEN RETURN FALSE; END IF;
    v_allowed_variables := ARRAY_APPEND(v_allowed_variables, v_equation ->> 'output');
  END LOOP;

  IF JSONB_TYPEOF(p_definition -> 'testVectors') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(p_definition -> 'testVectors') < 3 THEN RETURN FALSE; END IF;

  FOR v_vector IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'testVectors') LOOP
    v_sex := UPPER(BTRIM(v_vector #>> '{inputs,profileCriteria,sex}'));
    IF v_sex NOT IN ('MALE','FEMALE')
       OR (v_vector #>> '{inputs,ageAtAssessment}')::INTEGER NOT BETWEEN 18 AND 30 THEN RETURN FALSE; END IF;

    v_actual := "evaluateAdipometryContractProtocolVector"(p_definition, v_vector);

    FOREACH v_field IN ARRAY ARRAY['skinfoldTotalMm','bodyFatPercentage','fatMassKg','leanMassKg'] LOOP
      IF JSONB_TYPEOF(v_vector #> ARRAY['expectedResults',v_field]) IS DISTINCT FROM 'number'
         OR JSONB_TYPEOF(v_vector #> ARRAY['tolerance',v_field]) IS DISTINCT FROM 'number' THEN RETURN FALSE; END IF;

      v_expected := (v_vector #>> ARRAY['expectedResults',v_field])::NUMERIC;
      v_tolerance := (v_vector #>> ARRAY['tolerance',v_field])::NUMERIC;

      IF v_tolerance < 0 OR v_tolerance > 0.01 THEN RETURN FALSE; END IF;
      IF ABS(
        "roundAdipometryValue"(
          (v_actual ->> v_field)::NUMERIC,
          CASE WHEN v_field = 'skinfoldTotalMm' THEN 1 ELSE 2 END,
          'HALF_UP'
        ) - v_expected
      ) > v_tolerance THEN RETURN FALSE; END IF;
    END LOOP;
  END LOOP;

  RETURN TRUE;
EXCEPTION WHEN OTHERS THEN RETURN FALSE;
END;
$$;

CREATE FUNCTION public."isValidAdipometryExpression"(p_expression jsonb, p_allowed_variables text[]) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $_$
DECLARE
  v_op TEXT;
  v_item JSONB;
  v_field TEXT;
  v_expected TEXT;
BEGIN
  IF JSONB_TYPEOF(p_expression) IS DISTINCT FROM 'object' THEN
    RETURN FALSE;
  END IF;

  v_op := p_expression ->> 'op';

  CASE v_op
    WHEN 'constant' THEN
      RETURN JSONB_TYPEOF(p_expression -> 'value') IS NOT DISTINCT FROM 'number'
        AND (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2;

    WHEN 'variable' THEN
      RETURN JSONB_TYPEOF(p_expression -> 'name') IS NOT DISTINCT FROM 'string'
        AND (p_expression ->> 'name') = ANY(p_allowed_variables)
        AND (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2;

    WHEN 'add', 'multiply' THEN
      IF JSONB_TYPEOF(p_expression -> 'args') IS DISTINCT FROM 'array'
         OR JSONB_ARRAY_LENGTH(p_expression -> 'args') < 2
         OR (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) <> 2 THEN
        RETURN FALSE;
      END IF;

      FOR v_item IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_expression -> 'args') LOOP
        IF NOT COALESCE("isValidAdipometryExpression"(v_item, p_allowed_variables), FALSE) THEN
          RETURN FALSE;
        END IF;
      END LOOP;
      RETURN TRUE;

    WHEN 'subtract' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'left', p_allowed_variables), FALSE)
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'right', p_allowed_variables), FALSE);

    WHEN 'divide' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'numerator', p_allowed_variables), FALSE)
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'denominator', p_allowed_variables), FALSE);

    WHEN 'power' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 3
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'base', p_allowed_variables), FALSE)
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'exponent', p_allowed_variables), FALSE);

    WHEN 'negate' THEN
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 2
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'value', p_allowed_variables), FALSE);

    WHEN 'ifEquals' THEN
      v_field := p_expression ->> 'field';
      v_expected := p_expression ->> 'expected';
      RETURN (SELECT COUNT(*) FROM JSONB_OBJECT_KEYS(p_expression)) = 5
        AND v_field IN ('profileCriteria.sex', 'profileCriteria.maturation')
        AND JSONB_TYPEOF(p_expression -> 'expected') = 'string'
        AND NULLIF(BTRIM(v_expected), '') IS NOT NULL
        AND v_expected = UPPER(BTRIM(v_expected))
        AND (
          (v_field = 'profileCriteria.sex' AND v_expected IN ('MALE', 'FEMALE', 'OTHER'))
          OR
          (v_field = 'profileCriteria.maturation' AND v_expected ~ '^[A-Z0-9][A-Z0-9 _-]*$')
        )
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'then', p_allowed_variables), FALSE)
        AND COALESCE("isValidAdipometryExpression"(p_expression -> 'else', p_allowed_variables), FALSE);

    ELSE
      RETURN FALSE;
  END CASE;
EXCEPTION
  WHEN OTHERS THEN
    RETURN FALSE;
END;
$_$;

CREATE FUNCTION public."isValidAdipometryProtocolDefinition"(p_definition jsonb, p_approved_by_user_id text, p_approved_at timestamp without time zone) RETURNS boolean
    LANGUAGE plpgsql STABLE STRICT
    AS $_$
DECLARE
  v_required_skinfolds CONSTANT JSONB := '["tricepsMm","subscapularMm","suprailiacMm","abdominalMm","thighMm"]'::JSONB;
  v_expected_outputs CONSTANT TEXT[] := ARRAY['bodyFatPercentage', 'fatMassKg', 'leanMassKg'];
  v_available_variables TEXT[] := ARRAY[
    'weightKg', 'tricepsMm', 'subscapularMm', 'suprailiacMm',
    'abdominalMm', 'thighMm', 'skinfoldTotalMm', 'ageAtAssessment'
  ];
  v_field TEXT;
  v_vector JSONB;
  v_equation JSONB;
  v_warning JSONB;
  v_limit JSONB;
  v_actual JSONB;
  v_expected NUMERIC;
  v_tolerance NUMERIC;
  v_max_tolerance NUMERIC;
  v_age NUMERIC;
  v_measurement NUMERIC;
  v_equation_index INTEGER := 0;
  v_approved_at_text TEXT;
BEGIN
  IF JSONB_TYPEOF(p_definition) IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(p_definition -> 'schemaVersion') IS DISTINCT FROM 'number'
     OR (p_definition ->> 'schemaVersion')::INTEGER < 2 THEN
    RETURN FALSE;
  END IF;

  IF JSONB_TYPEOF(p_definition -> 'population') IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(p_definition #> '{population,ageMinYears}') IS DISTINCT FROM 'number'
     OR JSONB_TYPEOF(p_definition #> '{population,ageMaxYears}') IS DISTINCT FROM 'number'
     OR (p_definition #>> '{population,ageMinYears}')::NUMERIC < 0
     OR (p_definition #>> '{population,ageMaxYears}')::NUMERIC <=
        (p_definition #>> '{population,ageMinYears}')::NUMERIC
     OR JSONB_TYPEOF(p_definition #> '{population,sexCriteria}') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(p_definition #> '{population,sexCriteria}') = 0
     OR (
       SELECT COUNT(DISTINCT item #>> '{}')
       FROM JSONB_ARRAY_ELEMENTS(p_definition #> '{population,sexCriteria}') item
       WHERE JSONB_TYPEOF(item) = 'string' AND NULLIF(BTRIM(item #>> '{}'), '') IS NOT NULL
     ) <> JSONB_ARRAY_LENGTH(p_definition #> '{population,sexCriteria}')
     OR JSONB_TYPEOF(p_definition #> '{population,maturationCriteria}') IS DISTINCT FROM 'string'
     OR NULLIF(BTRIM(p_definition #>> '{population,maturationCriteria}'), '') IS NULL THEN
    RETURN FALSE;
  END IF;

  IF JSONB_TYPEOF(p_definition -> 'requiredSkinfolds') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(p_definition -> 'requiredSkinfolds') <> 5
     OR NOT ((p_definition -> 'requiredSkinfolds') @> v_required_skinfolds)
     OR NOT (v_required_skinfolds @> (p_definition -> 'requiredSkinfolds')) THEN
    RETURN FALSE;
  END IF;

  IF p_definition #>> '{inputUnits,weightKg}' IS DISTINCT FROM 'kg'
     OR p_definition #>> '{inputUnits,tricepsMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{inputUnits,subscapularMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{inputUnits,suprailiacMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{inputUnits,abdominalMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{inputUnits,thighMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{outputUnits,skinfoldTotalMm}' IS DISTINCT FROM 'mm'
     OR p_definition #>> '{outputUnits,bodyFatPercentage}' IS DISTINCT FROM 'percent'
     OR p_definition #>> '{outputUnits,fatMassKg}' IS DISTINCT FROM 'kg'
     OR p_definition #>> '{outputUnits,leanMassKg}' IS DISTINCT FROM 'kg' THEN
    RETURN FALSE;
  END IF;

  IF JSONB_TYPEOF(p_definition -> 'equations') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(p_definition -> 'equations') <> 3 THEN
    RETURN FALSE;
  END IF;

  FOR v_equation IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'equations') LOOP
    v_equation_index := v_equation_index + 1;
    IF NULLIF(BTRIM(v_equation ->> 'id'), '') IS NULL
       OR v_equation ->> 'output' IS DISTINCT FROM v_expected_outputs[v_equation_index]
       OR NOT COALESCE("isValidAdipometryExpression"(v_equation -> 'expression', v_available_variables), FALSE) THEN
      RETURN FALSE;
    END IF;
    v_available_variables := ARRAY_APPEND(v_available_variables, v_equation ->> 'output');
  END LOOP;

  IF (
    SELECT COUNT(DISTINCT equation ->> 'id')
    FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'equations') equation
  ) <> 3 THEN
    RETURN FALSE;
  END IF;

  IF JSONB_TYPEOF(p_definition #> '{limits,blocking}') IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(p_definition #> '{limits,warnings}') IS DISTINCT FROM 'array' THEN
    RETURN FALSE;
  END IF;

  FOREACH v_field IN ARRAY ARRAY[
    'weightKg', 'tricepsMm', 'subscapularMm', 'suprailiacMm', 'abdominalMm', 'thighMm'
  ] LOOP
    v_limit := p_definition #> ARRAY['limits', 'blocking', v_field];
    IF JSONB_TYPEOF(v_limit) IS DISTINCT FROM 'object'
       OR JSONB_TYPEOF(v_limit -> 'min') IS DISTINCT FROM 'number'
       OR JSONB_TYPEOF(v_limit -> 'max') IS DISTINCT FROM 'number'
       OR (v_limit ->> 'max')::NUMERIC <= (v_limit ->> 'min')::NUMERIC THEN
      RETURN FALSE;
    END IF;
  END LOOP;

  FOR v_warning IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition #> '{limits,warnings}') LOOP
    IF JSONB_TYPEOF(v_warning) IS DISTINCT FROM 'object'
       OR COALESCE(v_warning ->> 'field', '') NOT IN (
         'weightKg', 'tricepsMm', 'subscapularMm', 'suprailiacMm',
         'abdominalMm', 'thighMm', 'skinfoldTotalMm', 'bodyFatPercentage',
         'fatMassKg', 'leanMassKg'
       )
       OR NULLIF(BTRIM(v_warning ->> 'message'), '') IS NULL
       OR (v_warning ? 'min' AND JSONB_TYPEOF(v_warning -> 'min') IS DISTINCT FROM 'number')
       OR (v_warning ? 'max' AND JSONB_TYPEOF(v_warning -> 'max') IS DISTINCT FROM 'number')
       OR (
         v_warning ? 'min' AND v_warning ? 'max'
         AND (v_warning ->> 'max')::NUMERIC <= (v_warning ->> 'min')::NUMERIC
       ) THEN
      RETURN FALSE;
    END IF;
  END LOOP;

  IF JSONB_TYPEOF(p_definition -> 'precision') IS DISTINCT FROM 'object'
     OR JSONB_TYPEOF(p_definition #> '{precision,measurementScale}') IS DISTINCT FROM 'number'
     OR JSONB_TYPEOF(p_definition #> '{precision,resultScale}') IS DISTINCT FROM 'number'
     OR JSONB_TYPEOF(p_definition #> '{precision,internalScale}') IS DISTINCT FROM 'number'
     OR (p_definition #>> '{precision,measurementScale}')::INTEGER NOT BETWEEN 0 AND 2
     OR (p_definition #>> '{precision,resultScale}')::INTEGER NOT BETWEEN 0 AND 4
     OR (p_definition #>> '{precision,internalScale}')::INTEGER NOT BETWEEN 1 AND 8
     OR (p_definition #>> '{precision,internalScale}')::INTEGER <
        (p_definition #>> '{precision,resultScale}')::INTEGER THEN
    RETURN FALSE;
  END IF;

  v_max_tolerance := POWER(10::NUMERIC, -(p_definition #>> '{precision,resultScale}')::INTEGER);

  IF p_definition #>> '{rounding,mode}' NOT IN ('HALF_UP', 'HALF_EVEN')
     OR p_definition #>> '{rounding,stage}' IS DISTINCT FROM 'FINAL_RESULTS_ONLY'
     OR JSONB_TYPEOF(p_definition -> 'missingDataBehavior') IS DISTINCT FROM 'object'
     OR NULLIF(BTRIM(p_definition #>> '{missingDataBehavior,missingRequired}'), '') IS NULL
     OR NULLIF(BTRIM(p_definition #>> '{missingDataBehavior,incompatibleProfile}'), '') IS NULL THEN
    RETURN FALSE;
  END IF;

  IF JSONB_TYPEOF(p_definition -> 'testVectors') IS DISTINCT FROM 'array'
     OR JSONB_ARRAY_LENGTH(p_definition -> 'testVectors') < 2
     OR (
       SELECT COUNT(DISTINCT vector ->> 'id')
       FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'testVectors') vector
     ) <> JSONB_ARRAY_LENGTH(p_definition -> 'testVectors')
     OR (
       SELECT COUNT(DISTINCT vector -> 'inputs')
       FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'testVectors') vector
     ) <> JSONB_ARRAY_LENGTH(p_definition -> 'testVectors') THEN
    RETURN FALSE;
  END IF;

  FOR v_vector IN SELECT value FROM JSONB_ARRAY_ELEMENTS(p_definition -> 'testVectors') LOOP
    IF NULLIF(BTRIM(v_vector ->> 'id'), '') IS NULL
       OR JSONB_TYPEOF(v_vector #> '{inputs,ageAtAssessment}') IS DISTINCT FROM 'number'
       OR JSONB_TYPEOF(v_vector #> '{inputs,profileCriteria}') IS DISTINCT FROM 'object'
       OR JSONB_TYPEOF(v_vector #> '{inputs,profileCriteria,sex}') IS DISTINCT FROM 'string'
       OR JSONB_TYPEOF(v_vector #> '{inputs,measurements}') IS DISTINCT FROM 'object' THEN
      RETURN FALSE;
    END IF;

    v_age := (v_vector #>> '{inputs,ageAtAssessment}')::NUMERIC;
    IF v_age < (p_definition #>> '{population,ageMinYears}')::NUMERIC
       OR v_age > (p_definition #>> '{population,ageMaxYears}')::NUMERIC
       OR NOT ((p_definition #> '{population,sexCriteria}') @>
          JSONB_BUILD_ARRAY(v_vector #>> '{inputs,profileCriteria,sex}')) THEN
      RETURN FALSE;
    END IF;

    FOREACH v_field IN ARRAY ARRAY[
      'weightKg', 'tricepsMm', 'subscapularMm', 'suprailiacMm', 'abdominalMm', 'thighMm'
    ] LOOP
      IF JSONB_TYPEOF(v_vector #> ARRAY['inputs', 'measurements', v_field]) IS DISTINCT FROM 'number' THEN
        RETURN FALSE;
      END IF;
      v_measurement := (v_vector #>> ARRAY['inputs', 'measurements', v_field])::NUMERIC;
      v_limit := p_definition #> ARRAY['limits', 'blocking', v_field];
      IF v_measurement < (v_limit ->> 'min')::NUMERIC
         OR v_measurement > (v_limit ->> 'max')::NUMERIC THEN
        RETURN FALSE;
      END IF;
    END LOOP;

    v_actual := "evaluateAdipometryProtocolVector"(p_definition, v_vector);
    FOREACH v_field IN ARRAY ARRAY[
      'skinfoldTotalMm', 'bodyFatPercentage', 'fatMassKg', 'leanMassKg'
    ] LOOP
      IF JSONB_TYPEOF(v_actual -> v_field) IS DISTINCT FROM 'number'
         OR JSONB_TYPEOF(v_vector #> ARRAY['expectedResults', v_field]) IS DISTINCT FROM 'number'
         OR JSONB_TYPEOF(v_vector #> ARRAY['tolerance', v_field]) IS DISTINCT FROM 'number' THEN
        RETURN FALSE;
      END IF;
      v_expected := (v_vector #>> ARRAY['expectedResults', v_field])::NUMERIC;
      v_tolerance := (v_vector #>> ARRAY['tolerance', v_field])::NUMERIC;
      IF v_tolerance < 0
         OR v_tolerance > v_max_tolerance
         OR ABS((v_actual ->> v_field)::NUMERIC - v_expected) > v_tolerance THEN
        RETURN FALSE;
      END IF;
    END LOOP;

    IF (v_actual ->> 'bodyFatPercentage')::NUMERIC NOT BETWEEN 0 AND 100
       OR (v_actual ->> 'fatMassKg')::NUMERIC < 0
       OR (v_actual ->> 'leanMassKg')::NUMERIC < 0
       OR ABS(
         (v_actual ->> 'fatMassKg')::NUMERIC
         + (v_actual ->> 'leanMassKg')::NUMERIC
         - (v_vector #>> '{inputs,measurements,weightKg}')::NUMERIC
       ) > v_max_tolerance THEN
      RETURN FALSE;
    END IF;
  END LOOP;

  v_approved_at_text := p_definition #>> '{clinicalApproval,approvedAt}';
  IF p_definition #>> '{clinicalApproval,status}' IS DISTINCT FROM 'approved'
     OR p_definition #>> '{clinicalApproval,approverUserId}' IS DISTINCT FROM p_approved_by_user_id
     OR NULLIF(BTRIM(p_definition #>> '{clinicalApproval,approvalRecordId}'), '') IS NULL
     OR COALESCE(p_definition #>> '{clinicalApproval,artifactSha256}', '') !~ '^[0-9a-f]{64}$'
     OR JSONB_TYPEOF(p_definition #> '{clinicalApproval,approvedAt}') IS DISTINCT FROM 'string'
     OR COALESCE(v_approved_at_text, '') !~ '(Z|[+-][0-9]{2}:[0-9]{2})$'
     OR ((v_approved_at_text::TIMESTAMPTZ AT TIME ZONE 'UTC')::TIMESTAMP(3))
        IS DISTINCT FROM p_approved_at THEN
    RETURN FALSE;
  END IF;

  RETURN TRUE;
EXCEPTION
  WHEN OTHERS THEN
    RETURN FALSE;
END;
$_$;

CREATE FUNCTION public.issue394_exercise_revision_after_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO "ExerciseLibraryRevision"
   ("id", "exerciseId", "contractId", "version", "actorUserId", "action", "snapshot", "createdAt")
  VALUES (
    NEW."id" || ':' || NEW."version"::text,
    NEW."id", NEW."contractId", NEW."version", NEW."lastModifiedByUserId",
    COALESCE(NEW."lastCurationAction", CASE WHEN TG_OP = 'INSERT' THEN 'bootstrap' ELSE 'system_update' END),
    to_jsonb(NEW), CURRENT_TIMESTAMP
  );
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue394_exercise_revision_before_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW."version" <= OLD."version" THEN
      NEW."version" := OLD."version" + 1;
    ELSIF NEW."version" <> OLD."version" + 1 THEN
      RAISE EXCEPTION 'Exercise version must increase by one' USING ERRCODE = '23514';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue394_forbid_revision_rewrite() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    RAISE EXCEPTION 'Exercise catalog revisions are append-only' USING ERRCODE = '23514';
  END IF;
  -- Cascading deletion of an entire contract may remove the parent first.
  IF EXISTS (SELECT 1 FROM "ExerciseLibrary" WHERE "id" = OLD."exerciseId") THEN
    RAISE EXCEPTION 'Exercise catalog revisions are append-only' USING ERRCODE = '23514';
  END IF;
  RETURN OLD;
END;
$$;

CREATE FUNCTION public.issue394_reject_duplicate_exercise_name() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  canonical_name TEXT;
  root_row "ExerciseLibrary"%ROWTYPE;
  latest_row "ExerciseLibrary"%ROWTYPE;
  has_children BOOLEAN;
BEGIN
  canonical_name := issue394_exercise_canonical_name(NEW."name");
  IF canonical_name IS NULL OR canonical_name = '' THEN
    RAISE EXCEPTION 'Exercise canonical name cannot be empty' USING ERRCODE = '23514';
  END IF;
  IF TG_OP = 'UPDATE' THEN
    IF NEW."id" IS DISTINCT FROM OLD."id" OR NEW."contractId" IS DISTINCT FROM OLD."contractId"
       OR NEW."versionRootId" IS DISTINCT FROM OLD."versionRootId" THEN
      RAISE EXCEPTION 'Exercise identity is immutable' USING ERRCODE = '23514';
    END IF;
    SELECT EXISTS(SELECT 1 FROM "ExerciseLibrary" c WHERE c."versionRootId" = OLD."id") INTO has_children;
    IF NEW."lastCurationAction" = 'system_defaults_repair' AND
      (has_children OR OLD."versionRootId" IS NOT NULL OR OLD."supersededAt" IS NOT NULL) THEN
      RETURN NULL;
    END IF;
    IF OLD."supersededAt" IS NOT NULL THEN
      RAISE EXCEPTION 'Superseded exercise is immutable' USING ERRCODE = '23514';
    END IF;
    IF NEW."supersededAt" IS NOT NULL AND
      (OLD."curationStatus" <> 'approved' OR NEW."curationStatus" <> 'inactive' OR NEW."lastCurationAction" IS DISTINCT FROM 'supersede') THEN
      RAISE EXCEPTION 'Invalid publication retirement' USING ERRCODE = '23514';
    END IF;
    IF has_children OR OLD."versionRootId" IS NOT NULL THEN
      IF NEW."name" IS DISTINCT FROM OLD."name" OR
        (OLD."curationStatus" IN ('approved','inactive') AND
          (issue582_editorial_content(to_jsonb(NEW)) IS DISTINCT FROM issue582_editorial_content(to_jsonb(OLD))
           OR NEW."curationStatus" IN ('draft','in_review'))) THEN
        RAISE EXCEPTION 'Create a candidate instead of editing the publication' USING ERRCODE = '23514';
      END IF;
    END IF;
    IF canonical_name = issue394_exercise_canonical_name(OLD."name") THEN RETURN NEW; END IF;
  ELSE
    IF NEW."supersededAt" IS NOT NULL THEN
      RAISE EXCEPTION 'New exercise cannot be superseded' USING ERRCODE = '23514';
    END IF;
    IF NEW."versionRootId" IS NOT NULL THEN
      SELECT * INTO root_row FROM "ExerciseLibrary"
        WHERE "id" = NEW."versionRootId" AND "contractId" = NEW."contractId" AND "versionRootId" IS NULL FOR UPDATE;
      IF NOT FOUND OR root_row."name" IS DISTINCT FROM NEW."name" OR NEW."curationStatus" <> 'draft'
        OR NEW."systemDefault" OR NEW."legacyGrandfathered" OR NEW."reviewedByUserId" IS NOT NULL
        OR NEW."reviewedAt" IS NOT NULL OR NEW."createdByUserId" IS NULL
        OR NEW."lastCurationAction" IS DISTINCT FROM 'create_version' THEN
        RAISE EXCEPTION 'Invalid exercise version family' USING ERRCODE = '23514';
      END IF;
      SELECT * INTO latest_row FROM "ExerciseLibrary" e
        WHERE e."contractId" = NEW."contractId" AND (e."id" = root_row."id" OR e."versionRootId" = root_row."id")
        ORDER BY e."contentVersion" DESC, e."createdAt" DESC, e."id" DESC LIMIT 1;
      NEW."contentVersion" := latest_row."contentVersion" +
        CASE WHEN issue582_editorial_content(to_jsonb(NEW)) IS DISTINCT FROM issue582_editorial_content(to_jsonb(latest_row)) THEN 1 ELSE 0 END;
      RETURN NEW;
    END IF;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext(NEW."contractId"), hashtext(canonical_name));
  IF EXISTS (SELECT 1 FROM "ExerciseLibrary" e WHERE e."contractId" = NEW."contractId"
      AND e."id" <> NEW."id" AND issue394_exercise_canonical_name(e."name") = canonical_name) THEN
    RAISE EXCEPTION 'Exercise canonical name already exists in this contract'
      USING ERRCODE = '23505', CONSTRAINT = 'issue394_exercise_canonical_name_guard';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue398_assert_complete_repeat_group() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_parent TEXT;
  new_parent TEXT;
  old_self TEXT;
  new_self TEXT;
  group_id TEXT;
  total INTEGER;
  work_count INTEGER;
  recovery_count INTEGER;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    old_parent := OLD."parentStageId";
    old_self := OLD."id";
  END IF;
  IF TG_OP <> 'DELETE' THEN
    new_parent := NEW."parentStageId";
    new_self := NEW."id";
  END IF;

  FOR group_id IN
    SELECT DISTINCT value FROM (VALUES (old_parent), (new_parent), (old_self), (new_self)) ids(value)
    WHERE value IS NOT NULL
  LOOP
    IF EXISTS (
      SELECT 1 FROM "WorkoutCyclicStage" WHERE "id" = group_id AND "kind" = 'repeat'
    ) THEN
      SELECT count(*)::integer,
        count(*) FILTER (WHERE "kind" = 'work')::integer,
        count(*) FILTER (WHERE "kind" = 'recovery')::integer
      INTO total, work_count, recovery_count
      FROM "WorkoutCyclicStage" WHERE "parentStageId" = group_id;
      IF total NOT BETWEEN 2 AND 20 OR work_count < 1 OR recovery_count < 1 THEN
        RAISE EXCEPTION 'repeat group requires work and recovery stages' USING ERRCODE = '23514';
      END IF;
    END IF;
  END LOOP;
  RETURN NULL;
END;
$$;

CREATE FUNCTION public.issue398_guard_cyclic_stage() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  checked_day_id TEXT;
  old_day_id TEXT;
  new_day_id TEXT;
  parent_kind TEXT;
  parent_day_id TEXT;
  parent_parent_id TEXT;
BEGIN
  IF TG_OP <> 'INSERT' THEN old_day_id := OLD."workoutDayId"; END IF;
  IF TG_OP <> 'DELETE' THEN new_day_id := NEW."workoutDayId"; END IF;

  -- Share-lock both the operational day and its release owner. A concurrent
  -- release cannot pass through a stage write on a different connection.
  FOR checked_day_id IN
    SELECT DISTINCT value FROM (VALUES (old_day_id), (new_day_id)) ids(value)
    WHERE value IS NOT NULL
  LOOP
    PERFORM t."id" FROM "WorkoutDay" d
      JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
      WHERE d."id" = checked_day_id
      FOR SHARE OF d, t;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'cyclic stage day does not exist' USING ERRCODE = '23514';
    END IF;
    IF EXISTS (
      SELECT 1 FROM "WorkoutDay" d
      JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
      WHERE d."id" = checked_day_id AND (
        t."released"
        OR EXISTS (
          SELECT 1 FROM "ConsolidatedPrescriptionOperationalRelease" r
          WHERE r."workoutTemplateId" = t."id"
        )
        OR EXISTS (
          SELECT 1 FROM "WorkoutSessionExecution" execution
          JOIN "WorkoutDay" sibling ON sibling."id" = execution."workoutDayId"
          WHERE sibling."templateId" = t."id" AND execution."status" <> 'not_started'
        )
        OR EXISTS (
          SELECT 1 FROM "WorkoutExecution" history
          JOIN "WorkoutExercise" exercise ON exercise."id" = history."workoutExerciseId"
          JOIN "WorkoutDay" sibling ON sibling."id" = exercise."workoutDayId"
          WHERE sibling."templateId" = t."id"
        )
        OR EXISTS (
          SELECT 1 FROM "WorkoutDay" sibling
          WHERE sibling."templateId" = t."id"
            AND (sibling."status" <> 'planned' OR sibling."startedAt" IS NOT NULL
              OR sibling."finishedAt" IS NOT NULL)
        )
      )
    ) THEN
      RAISE EXCEPTION 'released or executed cyclic planning is immutable' USING ERRCODE = '23514';
    END IF;
  END LOOP;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  IF NEW."parentStageId" IS NOT NULL THEN
    SELECT "kind", "workoutDayId", "parentStageId"
      INTO parent_kind, parent_day_id, parent_parent_id
      FROM "WorkoutCyclicStage" WHERE "id" = NEW."parentStageId";
    IF parent_kind IS DISTINCT FROM 'repeat'
      OR parent_day_id IS DISTINCT FROM NEW."workoutDayId"
      OR parent_parent_id IS NOT NULL OR NEW."kind" = 'repeat' THEN
      RAISE EXCEPTION 'invalid cyclic stage parent' USING ERRCODE = '23514';
    END IF;
  END IF;
  IF TG_OP = 'UPDATE' AND EXISTS (
    SELECT 1 FROM "WorkoutCyclicStage" WHERE "parentStageId" = NEW."id"
  ) AND (NEW."kind" <> 'repeat' OR NEW."workoutDayId" IS DISTINCT FROM OLD."workoutDayId") THEN
    RAISE EXCEPTION 'repeat group with children cannot be reparented or converted' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_assert_block_positions_contiguous(p_exercise_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  total_count INTEGER;
  max_position INTEGER;
  min_position INTEGER;
BEGIN
  SELECT COUNT(*)::INTEGER, MAX("position"), MIN("position")
    INTO total_count, max_position, min_position
  FROM "WorkoutExerciseBlock"
  WHERE "workoutExerciseId" = p_exercise_id;
  IF total_count > 0 AND (min_position <> 1 OR max_position <> total_count) THEN
    RAISE EXCEPTION 'workout exercise block positions must be contiguous' USING ERRCODE = '23514';
  END IF;
END;
$$;

CREATE FUNCTION public.issue399_assert_set_positions_contiguous(p_block_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  total_count INTEGER;
  max_position INTEGER;
  min_position INTEGER;
BEGIN
  SELECT COUNT(*)::INTEGER, MAX("position"), MIN("position")
    INTO total_count, max_position, min_position
  FROM "WorkoutExercisePlannedSet"
  WHERE "blockId" = p_block_id;
  IF total_count > 0 AND (min_position <> 1 OR max_position <> total_count) THEN
    RAISE EXCEPTION 'planned set positions must be contiguous' USING ERRCODE = '23514';
  END IF;
END;
$$;

CREATE FUNCTION public.issue399_guard_block_positions() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP <> 'INSERT' THEN
    PERFORM "issue399_assert_block_positions_contiguous"(OLD."workoutExerciseId");
  END IF;
  IF TG_OP <> 'DELETE' THEN
    PERFORM "issue399_assert_block_positions_contiguous"(NEW."workoutExerciseId");
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_canonical_parent_identity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_TABLE_NAME = 'WorkoutTemplate'
    AND TG_OP = 'UPDATE'
    AND NEW."planId" <> OLD."planId" THEN
    RAISE EXCEPTION 'workout template parent is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_TABLE_NAME = 'WorkoutDay'
    AND TG_OP = 'UPDATE'
    AND NEW."templateId" <> OLD."templateId" THEN
    RAISE EXCEPTION 'workout day parent is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_TABLE_NAME = 'WorkoutExercise'
    AND TG_OP = 'UPDATE'
    AND NEW."workoutDayId" <> OLD."workoutDayId" THEN
    RAISE EXCEPTION 'workout exercise parent is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_TABLE_NAME = 'WorkoutExercise' AND TG_OP <> 'DELETE' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM "WorkoutDay" d
      JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
      JOIN "TrainingPlan" p ON p."id" = t."planId"
      JOIN "Aluno" a ON a."id" = p."alunoId"
      JOIN "ExerciseLibrary" library ON library."id" = NEW."exerciseId"
      WHERE d."id" = NEW."workoutDayId"
        AND library."contractId" = a."contractId"
    ) THEN
      RAISE EXCEPTION 'workout exercise crosses contract ownership' USING ERRCODE = '23514';
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_day_legacy_execution_lock() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked BOOLEAN := FALSE;
  new_locked BOOLEAN := FALSE;
  planning_changed BOOLEAN := FALSE;
  old_template_id TEXT;
  new_template_id TEXT;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    old_template_id := OLD."templateId";
    PERFORM "issue399_lock_template_days"(old_template_id);
    old_locked := "issue399_day_has_any_execution"(OLD."id");
  END IF;
  IF TG_OP <> 'DELETE' THEN
    new_template_id := NEW."templateId";
    IF new_template_id IS NOT NULL
      AND new_template_id IS DISTINCT FROM old_template_id THEN
      PERFORM "issue399_lock_template_days"(new_template_id);
    END IF;
    new_locked := "issue399_day_has_any_execution"(NEW."id");
  END IF;

  IF TG_OP = 'INSERT' OR TG_OP = 'DELETE' THEN
    IF old_locked OR new_locked THEN
      RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;

  planning_changed := (to_jsonb(NEW) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse')
    IS DISTINCT FROM
    (to_jsonb(OLD) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse');
  IF (old_locked OR new_locked) AND planning_changed THEN
    RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_day_parent_identity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW."templateId" IS DISTINCT FROM OLD."templateId" THEN
    RAISE EXCEPTION 'workout day parent is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_execution_item_immutability() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_status TEXT;
  new_status TEXT;
BEGIN
  SELECT e."status"::TEXT INTO old_status
  FROM "WorkoutSessionExecution" e
  WHERE e."id" = OLD."executionId"
  FOR UPDATE;

  IF TG_OP = 'DELETE' THEN
    IF old_status IS DISTINCT FROM 'not_started' THEN
      RAISE EXCEPTION 'started workout execution ledger is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  IF NEW."executionId" IS DISTINCT FROM OLD."executionId" THEN
    SELECT e."status"::TEXT INTO new_status
    FROM "WorkoutSessionExecution" e
    WHERE e."id" = NEW."executionId"
    FOR UPDATE;
  END IF;

  IF old_status IS DISTINCT FROM 'not_started'
    AND (NEW."executionId" IS DISTINCT FROM OLD."executionId"
      OR NEW."plannedUnitId" IS DISTINCT FROM OLD."plannedUnitId"
      OR NEW."plannedSetId" IS DISTINCT FROM OLD."plannedSetId"
      OR NEW."setNumber" IS DISTINCT FROM OLD."setNumber") THEN
    RAISE EXCEPTION 'started workout execution ledger identity is immutable' USING ERRCODE = '23514';
  END IF;
  IF NEW."executionId" IS DISTINCT FROM OLD."executionId" AND new_status IS DISTINCT FROM 'not_started' THEN
    RAISE EXCEPTION 'started workout execution ledger identity is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_exercise_graph_identity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW."workoutDayId" IS DISTINCT FROM OLD."workoutDayId" THEN
    RAISE EXCEPTION 'workout exercise parent is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_OP <> 'DELETE' AND NOT EXISTS (
    SELECT 1
    FROM "WorkoutDay" d
    JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
    JOIN "TrainingPlan" p ON p."id" = t."planId"
    JOIN "Aluno" a ON a."id" = p."alunoId"
    JOIN "ExerciseLibrary" library ON library."id" = NEW."exerciseId"
    WHERE d."id" = NEW."workoutDayId"
      AND library."contractId" = a."contractId"
  ) THEN
    RAISE EXCEPTION 'workout exercise crosses contract ownership' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_exercise_legacy_execution_lock() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked BOOLEAN := FALSE;
  new_locked BOOLEAN := FALSE;
  planning_changed BOOLEAN := FALSE;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    PERFORM "issue399_lock_day"(OLD."workoutDayId");
    old_locked := "issue399_day_has_any_execution"(OLD."workoutDayId")
      OR "issue399_exercise_has_any_execution"(OLD."id");
  END IF;
  IF TG_OP <> 'DELETE' THEN
    IF TG_OP = 'INSERT' THEN
      PERFORM "issue399_lock_day"(NEW."workoutDayId");
    ELSIF NEW."workoutDayId" IS DISTINCT FROM OLD."workoutDayId" THEN
      PERFORM "issue399_lock_day"(NEW."workoutDayId");
    END IF;
    new_locked := "issue399_day_has_any_execution"(NEW."workoutDayId")
      OR "issue399_exercise_has_any_execution"(NEW."id");
  END IF;

  IF TG_OP = 'INSERT' OR TG_OP = 'DELETE' THEN
    IF old_locked OR new_locked THEN
      RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;

  planning_changed := (to_jsonb(NEW) - 'updatedAt') IS DISTINCT FROM (to_jsonb(OLD) - 'updatedAt');
  IF (old_locked OR new_locked) AND planning_changed THEN
    RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_legacy_execution_row() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' OR TG_OP = 'UPDATE' THEN
    RAISE EXCEPTION 'legacy workout execution history is immutable' USING ERRCODE = '23514';
  END IF;

  PERFORM d."id"
  FROM "WorkoutDay" d
  JOIN "WorkoutExercise" e ON e."workoutDayId" = d."id"
  WHERE e."id" = NEW."workoutExerciseId"
  FOR UPDATE;

  IF NOT EXISTS (
    SELECT 1
    FROM "WorkoutExercise" e
    JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
    JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
    JOIN "TrainingPlan" p ON p."id" = t."planId"
    WHERE e."id" = NEW."workoutExerciseId"
      AND p."alunoId" = NEW."alunoId"
  ) THEN
    RAISE EXCEPTION 'legacy workout execution crosses ownership boundary' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_planned_structure() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE old_exercise_id TEXT;
DECLARE new_exercise_id TEXT;
BEGIN
  -- Enforce immutability at both endpoints of a reassignment.
  IF TG_TABLE_NAME = 'WorkoutExerciseBlock' THEN
    IF TG_OP <> 'INSERT' THEN old_exercise_id := OLD."workoutExerciseId"; END IF;
    IF TG_OP <> 'DELETE' THEN new_exercise_id := NEW."workoutExerciseId"; END IF;
  ELSE
    IF TG_OP <> 'INSERT' THEN
      SELECT b."workoutExerciseId" INTO old_exercise_id
      FROM "WorkoutExerciseBlock" b WHERE b."id" = OLD."blockId";
    END IF;
    IF TG_OP <> 'DELETE' THEN
      SELECT b."workoutExerciseId" INTO new_exercise_id
      FROM "WorkoutExerciseBlock" b WHERE b."id" = NEW."blockId";
    END IF;
  END IF;
  IF EXISTS (
    SELECT 1 FROM "WorkoutExercise" e
    JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
    JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
    LEFT JOIN "WorkoutSessionExecution" x ON x."workoutDayId" = d."id"
    WHERE e."id" IN (old_exercise_id, new_exercise_id) AND (
      t."released"
      OR (x."id" IS NOT NULL AND x."status" <> 'not_started')
      OR EXISTS (SELECT 1 FROM "WorkoutExecution" legacy WHERE legacy."workoutExerciseId" = e."id")
      OR EXISTS (SELECT 1 FROM "WorkoutSessionExecutionItem" item WHERE item."plannedUnitId" = e."id")
    )
  ) THEN
    RAISE EXCEPTION 'planned resistance structure is frozen' USING ERRCODE = '23514';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_planned_structure_integrity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_exercise_id TEXT;
  new_exercise_id TEXT;
  old_aluno_id TEXT;
  new_aluno_id TEXT;
  old_contract_id TEXT;
  new_contract_id TEXT;
  lock_row RECORD;
BEGIN
  IF TG_TABLE_NAME = 'WorkoutExerciseBlock' THEN
    IF TG_OP <> 'INSERT' THEN old_exercise_id := OLD."workoutExerciseId"; END IF;
    IF TG_OP <> 'DELETE' THEN new_exercise_id := NEW."workoutExerciseId"; END IF;
  ELSE
    IF TG_OP <> 'INSERT' THEN
      SELECT b."workoutExerciseId"
        INTO old_exercise_id
      FROM "WorkoutExerciseBlock" b
      WHERE b."id" = OLD."blockId";
    END IF;
    IF TG_OP <> 'DELETE' THEN
      SELECT b."workoutExerciseId"
        INTO new_exercise_id
      FROM "WorkoutExerciseBlock" b
      WHERE b."id" = NEW."blockId";
    END IF;
  END IF;

  -- The execution-start guards lock WorkoutDay in the same canonical order.
  -- Acquiring these locks before reading release/history state prevents a
  -- direct SQL writer from committing after a concurrent execution starts.
  FOR lock_row IN
    SELECT d."id"
    FROM "WorkoutDay" d
    WHERE EXISTS (
      SELECT 1
      FROM "WorkoutExercise" e
      WHERE e."workoutDayId" = d."id"
        AND (e."id" = old_exercise_id OR e."id" = new_exercise_id)
    )
    ORDER BY d."id"
    FOR UPDATE
  LOOP
    NULL;
  END LOOP;

  SELECT a."id", a."contractId"
    INTO old_aluno_id, old_contract_id
  FROM "WorkoutExercise" e
  JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
  JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
  JOIN "TrainingPlan" p ON p."id" = t."planId"
  JOIN "Aluno" a ON a."id" = p."alunoId"
  WHERE e."id" = old_exercise_id;

  SELECT a."id", a."contractId"
    INTO new_aluno_id, new_contract_id
  FROM "WorkoutExercise" e
  JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
  JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
  JOIN "TrainingPlan" p ON p."id" = t."planId"
  JOIN "Aluno" a ON a."id" = p."alunoId"
  WHERE e."id" = new_exercise_id;

  IF old_exercise_id IS NOT NULL
    AND new_exercise_id IS NOT NULL
    AND (
      old_aluno_id IS DISTINCT FROM new_aluno_id
      OR old_contract_id IS DISTINCT FROM new_contract_id
    ) THEN
    RAISE EXCEPTION 'planned resistance structure cannot cross student or contract graph'
      USING ERRCODE = '23514';
  END IF;

  -- An exercise must also agree with the contract of the plan that owns it.
  IF EXISTS (
    SELECT 1
    FROM "WorkoutExercise" e
    JOIN "ExerciseLibrary" l ON l."id" = e."exerciseId"
    JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
    JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
    JOIN "TrainingPlan" p ON p."id" = t."planId"
    JOIN "Aluno" a ON a."id" = p."alunoId"
    WHERE (e."id" = old_exercise_id OR e."id" = new_exercise_id)
      AND l."contractId" IS DISTINCT FROM a."contractId"
  ) THEN
    RAISE EXCEPTION 'planned exercise library does not belong to workout contract'
      USING ERRCODE = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM "WorkoutExercise" e
    JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
    JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
    LEFT JOIN "WorkoutSessionExecution" x ON x."workoutDayId" = d."id"
    WHERE (e."id" = old_exercise_id OR e."id" = new_exercise_id)
      AND (
        t."released"
        OR (x."id" IS NOT NULL AND x."status" <> 'not_started')
        OR EXISTS (
          SELECT 1 FROM "WorkoutExecution" legacy
          WHERE legacy."workoutExerciseId" = e."id"
        )
        OR EXISTS (
          SELECT 1 FROM "WorkoutSessionExecutionItem" item
          WHERE item."plannedUnitId" = e."id"
        )
      )
  ) THEN
    RAISE EXCEPTION 'planned resistance structure is frozen'
      USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_planning_after_execution_start() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked BOOLEAN := FALSE;
  new_locked BOOLEAN := FALSE;
  planning_changed BOOLEAN := FALSE;
  old_template_id TEXT;
  new_template_id TEXT;
  old_day_id TEXT;
  new_day_id TEXT;
BEGIN
  IF TG_TABLE_NAME = 'WorkoutTemplate' THEN
    old_template_id := CASE WHEN TG_OP <> 'INSERT' THEN OLD."id" ELSE NULL END;
    new_template_id := CASE WHEN TG_OP <> 'DELETE' THEN NEW."id" ELSE NULL END;
  ELSIF TG_TABLE_NAME = 'WorkoutDay' THEN
    old_template_id := CASE WHEN TG_OP <> 'INSERT' THEN OLD."templateId" ELSE NULL END;
    new_template_id := CASE WHEN TG_OP <> 'DELETE' THEN NEW."templateId" ELSE NULL END;
  ELSE
    old_day_id := CASE WHEN TG_OP <> 'INSERT' THEN OLD."workoutDayId" ELSE NULL END;
    new_day_id := CASE WHEN TG_OP <> 'DELETE' THEN NEW."workoutDayId" ELSE NULL END;
  END IF;

  IF old_template_id IS NOT NULL THEN
    PERFORM d."id" FROM "WorkoutDay" d WHERE d."templateId" = old_template_id ORDER BY d."id" FOR UPDATE;
  END IF;
  IF new_template_id IS NOT NULL AND new_template_id IS DISTINCT FROM old_template_id THEN
    PERFORM d."id" FROM "WorkoutDay" d WHERE d."templateId" = new_template_id ORDER BY d."id" FOR UPDATE;
  END IF;
  IF old_day_id IS NOT NULL THEN
    PERFORM d."id" FROM "WorkoutDay" d WHERE d."id" = old_day_id FOR UPDATE;
  END IF;
  IF new_day_id IS NOT NULL AND new_day_id IS DISTINCT FROM old_day_id THEN
    PERFORM d."id" FROM "WorkoutDay" d WHERE d."id" = new_day_id FOR UPDATE;
  END IF;

  IF old_template_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM "WorkoutSessionExecution" x
      JOIN "WorkoutDay" d ON d."id" = x."workoutDayId"
      WHERE d."templateId" = old_template_id AND x."status" <> 'not_started'
    ) INTO old_locked;
  END IF;
  IF new_template_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM "WorkoutSessionExecution" x
      JOIN "WorkoutDay" d ON d."id" = x."workoutDayId"
      WHERE d."templateId" = new_template_id AND x."status" <> 'not_started'
    ) INTO new_locked;
  END IF;
  IF old_day_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM "WorkoutSessionExecution"
      WHERE "workoutDayId" = old_day_id AND "status" <> 'not_started'
    ) INTO old_locked;
  END IF;
  IF new_day_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM "WorkoutSessionExecution"
      WHERE "workoutDayId" = new_day_id AND "status" <> 'not_started'
    ) INTO new_locked;
  END IF;

  IF TG_OP IN ('INSERT', 'DELETE') THEN
    IF old_locked OR new_locked THEN
      RAISE EXCEPTION 'workout planning is immutable after execution start' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;

  IF TG_TABLE_NAME = 'WorkoutTemplate' THEN
    planning_changed := (to_jsonb(NEW) - 'updatedAt') IS DISTINCT FROM (to_jsonb(OLD) - 'updatedAt');
  ELSIF TG_TABLE_NAME = 'WorkoutDay' THEN
    planning_changed := (to_jsonb(NEW) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse')
      IS DISTINCT FROM
      (to_jsonb(OLD) - 'updatedAt' - 'status' - 'startedAt' - 'finishedAt' - 'psrResponse' - 'pseResponse');
  ELSE
    planning_changed := (to_jsonb(NEW) - 'updatedAt') IS DISTINCT FROM (to_jsonb(OLD) - 'updatedAt');
  END IF;

  IF (old_locked OR new_locked) AND planning_changed THEN
    RAISE EXCEPTION 'workout planning is immutable after execution start' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_set_positions() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP <> 'INSERT' THEN
    PERFORM "issue399_assert_set_positions_contiguous"(OLD."blockId");
  END IF;
  IF TG_OP <> 'DELETE' THEN
    PERFORM "issue399_assert_set_positions_contiguous"(NEW."blockId");
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_template_legacy_execution_lock() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_locked BOOLEAN := FALSE;
  new_locked BOOLEAN := FALSE;
  planning_changed BOOLEAN := FALSE;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    PERFORM "issue399_lock_template_days"(OLD."id");
    old_locked := "issue399_template_has_any_execution"(OLD."id");
  END IF;
  IF TG_OP <> 'DELETE' THEN
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
      PERFORM "issue399_lock_template_days"(NEW."id");
    END IF;
    new_locked := "issue399_template_has_any_execution"(NEW."id");
  END IF;

  IF TG_OP = 'INSERT' OR TG_OP = 'DELETE' THEN
    IF old_locked OR new_locked THEN
      RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
    RETURN NEW;
  END IF;

  planning_changed := (to_jsonb(NEW) - 'updatedAt') IS DISTINCT FROM (to_jsonb(OLD) - 'updatedAt');
  IF (old_locked OR new_locked) AND planning_changed THEN
    RAISE EXCEPTION 'workout planning is immutable after execution history' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_template_parent_identity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW."planId" IS DISTINCT FROM OLD."planId" THEN
    RAISE EXCEPTION 'workout template parent is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_terminal_execution_child() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  execution_status TEXT;
  execution_id TEXT;
BEGIN
  execution_id := CASE WHEN TG_OP = 'DELETE' THEN OLD."executionId" ELSE NEW."executionId" END;
  SELECT e."status"::TEXT INTO execution_status
  FROM "WorkoutSessionExecution" e
  WHERE e."id" = execution_id
  FOR UPDATE;

  IF execution_status IN ('completed', 'partial', 'not_performed')
    AND NOT (
      TG_TABLE_NAME = 'WorkoutSessionExecutionOperation'
      AND TG_OP = 'UPDATE'
      AND (to_jsonb(OLD)->>'lifecycleEventId') IS NULL
      AND (to_jsonb(NEW)->>'lifecycleEventId') IS NOT NULL
      AND (to_jsonb(NEW) - 'updatedAt' - 'lifecycleEventId')
        IS NOT DISTINCT FROM
        (to_jsonb(OLD) - 'updatedAt' - 'lifecycleEventId')
    ) THEN
    RAISE EXCEPTION 'terminal workout execution history is immutable' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_guard_terminal_execution_row() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD."status" IN ('completed', 'partial', 'not_performed') THEN
      RAISE EXCEPTION 'terminal workout execution is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD."status" IN ('completed', 'partial', 'not_performed')
    AND (to_jsonb(NEW) - 'updatedAt') IS DISTINCT FROM (to_jsonb(OLD) - 'updatedAt') THEN
    RAISE EXCEPTION 'terminal workout execution is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_lock_day(p_day_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM d."id"
  FROM "WorkoutDay" d
  WHERE d."id" = p_day_id
  FOR UPDATE;
END;
$$;

CREATE FUNCTION public.issue399_lock_template_days(p_template_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM d."id"
  FROM "WorkoutDay" d
  WHERE d."templateId" = p_template_id
  ORDER BY d."id"
  FOR UPDATE;
END;
$$;

CREATE FUNCTION public.issue399_match_execution_set() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  execution_day_id TEXT;
  execution_aluno_id TEXT;
  execution_contract_id TEXT;
  planned_unit_day_id TEXT;
  planned_set_unit_id TEXT;
  planned_set_day_id TEXT;
  graph_aluno_id TEXT;
  graph_contract_id TEXT;
BEGIN
  SELECT x."workoutDayId", x."alunoId", x."contractId"
    INTO execution_day_id, execution_aluno_id, execution_contract_id
  FROM "WorkoutSessionExecution" x
  WHERE x."id" = NEW."executionId";

  IF execution_day_id IS NULL THEN
    RAISE EXCEPTION 'execution item references an unknown execution' USING ERRCODE = '23514';
  END IF;

  SELECT e."workoutDayId" INTO planned_unit_day_id
  FROM "WorkoutExercise" e
  WHERE e."id" = NEW."plannedUnitId";

  IF planned_unit_day_id IS NULL OR planned_unit_day_id <> execution_day_id THEN
    RAISE EXCEPTION 'planned unit does not belong to execution day' USING ERRCODE = '23514';
  END IF;

  SELECT a."id", a."contractId"
    INTO graph_aluno_id, graph_contract_id
  FROM "WorkoutDay" d
  JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
  JOIN "TrainingPlan" p ON p."id" = t."planId"
  JOIN "Aluno" a ON a."id" = p."alunoId"
  WHERE d."id" = execution_day_id;

  IF graph_aluno_id IS NULL
    OR graph_aluno_id <> execution_aluno_id
    OR graph_contract_id <> execution_contract_id THEN
    RAISE EXCEPTION 'execution graph ownership does not match planned day' USING ERRCODE = '23514';
  END IF;

  IF NEW."plannedSetId" IS NULL
    AND EXISTS (
      SELECT 1
      FROM "WorkoutExerciseBlock" b
      WHERE b."workoutExerciseId" = NEW."plannedUnitId"
    ) THEN
    RAISE EXCEPTION 'structured planned unit requires a planned set reference' USING ERRCODE = '23514';
  END IF;

  IF NEW."plannedSetId" IS NOT NULL THEN
    SELECT b."workoutExerciseId", e."workoutDayId"
      INTO planned_set_unit_id, planned_set_day_id
    FROM "WorkoutExercisePlannedSet" s
    JOIN "WorkoutExerciseBlock" b ON b."id" = s."blockId"
    JOIN "WorkoutExercise" e ON e."id" = b."workoutExerciseId"
    WHERE s."id" = NEW."plannedSetId";

    IF planned_set_unit_id IS NULL
      OR planned_set_unit_id <> NEW."plannedUnitId"
      OR planned_set_day_id <> execution_day_id THEN
      RAISE EXCEPTION 'planned set does not belong to execution unit and day' USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue399_validate_execution_graph() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  graph_template_id TEXT;
  graph_plan_id TEXT;
  graph_aluno_id TEXT;
  graph_contract_id TEXT;
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD."status" <> 'not_started'
      OR EXISTS (SELECT 1 FROM "WorkoutSessionExecutionItem" i WHERE i."executionId" = OLD."id")
      OR EXISTS (SELECT 1 FROM "WorkoutSessionExecutionOperation" o WHERE o."executionId" = OLD."id") THEN
      RAISE EXCEPTION 'started workout execution is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  -- A root execution is created only as the canonical not_started shell. The
  -- service then records the operation while the shell is non-terminal and
  -- performs the state transition in the same serializable transaction.
  IF TG_OP = 'INSERT' THEN
    IF NEW."status" <> 'not_started'
      OR NEW."version" <> 0
      OR NEW."startedAt" IS NOT NULL
      OR NEW."finishedAt" IS NOT NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NEW."interruptionReason" IS NOT NULL
      OR NEW."pausedDurationMs" <> 0 THEN
      RAISE EXCEPTION 'new workout execution must start as not_started' USING ERRCODE = '23514';
    END IF;
  ELSE
    IF NEW."version" <> OLD."version" + 1
      OR NEW."pausedDurationMs" < 0 THEN
      RAISE EXCEPTION 'workout execution version or pause duration is invalid' USING ERRCODE = '23514';
    END IF;
  END IF;

  -- Discriminant checks keep each visible state complete. They deliberately
  -- reject a status-only SQL update with missing lifecycle timestamps/reason.
  IF NEW."status" = 'not_started' THEN
    IF NEW."startedAt" IS NOT NULL
      OR NEW."finishedAt" IS NOT NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NEW."interruptionReason" IS NOT NULL THEN
      RAISE EXCEPTION 'not_started workout execution has lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."status" = 'in_progress' THEN
    IF NEW."startedAt" IS NULL
      OR NEW."finishedAt" IS NOT NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NEW."interruptionReason" IS NOT NULL THEN
      RAISE EXCEPTION 'in_progress workout execution has incomplete lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."status" = 'paused' THEN
    IF NEW."startedAt" IS NULL
      OR NEW."finishedAt" IS NOT NULL
      OR NEW."currentPauseStartedAt" IS NULL
      OR NEW."interruptionReason" IS NOT NULL THEN
      RAISE EXCEPTION 'paused workout execution has incomplete lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."status" = 'completed' THEN
    IF NEW."startedAt" IS NULL
      OR NEW."finishedAt" IS NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NEW."interruptionReason" IS NOT NULL THEN
      RAISE EXCEPTION 'completed workout execution has incomplete lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."status" = 'partial' THEN
    IF NEW."startedAt" IS NULL
      OR NEW."finishedAt" IS NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NULLIF(BTRIM(NEW."interruptionReason"), '') IS NULL THEN
      RAISE EXCEPTION 'partial workout execution has incomplete lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."status" = 'not_performed' THEN
    IF NEW."finishedAt" IS NULL
      OR NEW."currentPauseStartedAt" IS NOT NULL
      OR NULLIF(BTRIM(NEW."interruptionReason"), '') IS NULL THEN
      RAISE EXCEPTION 'not_performed workout execution has incomplete lifecycle fields' USING ERRCODE = '23514';
    END IF;
  ELSE
    RAISE EXCEPTION 'unknown workout execution status' USING ERRCODE = '23514';
  END IF;

  SELECT d."templateId", t."planId", p."alunoId", a."contractId"
    INTO graph_template_id, graph_plan_id, graph_aluno_id, graph_contract_id
  FROM "WorkoutDay" d
  JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
  JOIN "TrainingPlan" p ON p."id" = t."planId"
  JOIN "Aluno" a ON a."id" = p."alunoId"
  WHERE d."id" = NEW."workoutDayId"
  FOR UPDATE OF d;

  IF graph_template_id IS NULL
    OR NEW."alunoId" <> graph_aluno_id
    OR NEW."contractId" <> graph_contract_id
    OR NEW."originWorkoutTemplateId" <> graph_template_id
    OR NEW."originTrainingPlanId" <> graph_plan_id THEN
    RAISE EXCEPTION 'execution graph ownership or origin does not match planned day' USING ERRCODE = '23514';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM "ConsolidatedPrescriptionOperationalRelease" rel
    WHERE rel."id" = NEW."originReleaseId"
      AND rel."workoutTemplateId" = graph_template_id
      AND rel."trainingPlanId" = graph_plan_id
      AND rel."alunoId" = graph_aluno_id
      AND rel."contractId" = graph_contract_id
  ) THEN
    RAISE EXCEPTION 'execution release does not match planned graph' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'UPDATE' THEN
    IF OLD."workoutDayId" <> NEW."workoutDayId"
      OR OLD."alunoId" <> NEW."alunoId"
      OR OLD."contractId" <> NEW."contractId"
      OR OLD."originReleaseId" <> NEW."originReleaseId"
      OR OLD."originWorkoutTemplateId" <> NEW."originWorkoutTemplateId"
      OR OLD."originTrainingPlanId" <> NEW."originTrainingPlanId" THEN
      RAISE EXCEPTION 'execution identity and origin are immutable' USING ERRCODE = '23514';
    END IF;

    IF (OLD."status" = 'not_started' AND NEW."status" NOT IN ('not_started', 'in_progress', 'not_performed'))
      OR (OLD."status" = 'in_progress' AND NEW."status" NOT IN ('in_progress', 'paused', 'completed', 'partial'))
      OR (OLD."status" = 'paused' AND NEW."status" NOT IN ('paused', 'in_progress', 'partial'))
      OR (OLD."status" IN ('completed', 'partial', 'not_performed') AND NEW."status" <> OLD."status") THEN
      RAISE EXCEPTION 'invalid workout execution status transition' USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_capture_released_exercise_catalog() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF OLD."released" = FALSE AND NEW."released" = TRUE THEN
    INSERT INTO "WorkoutReleasedExerciseSnapshot" ("workoutExerciseId", "catalog")
    SELECT e."id", jsonb_build_object(
        'name', library."name", 'version', library."version",
        'videoUrl', library."videoUrl", 'category', library."category",
        'muscleGroup', library."muscleGroup", 'loadType', library."loadType",
        'movementType', library."movementType", 'countingType', library."countingType",
        'notes', library."notes", 'mediaOrigin', library."mediaOrigin",
        'mediaLicense', library."mediaLicense",
        'legacyGrandfathered', library."legacyGrandfathered",
        'capacity', library."capacity", 'movementPattern', library."movementPattern",
        'equipment', library."equipment", 'difficulty', library."difficulty",
        'restrictions', library."restrictions"
      )
      FROM "WorkoutExercise" e
      JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
      JOIN "ExerciseLibrary" library ON library."id" = e."exerciseId"
    WHERE d."templateId" = OLD."id"
    ON CONFLICT ("workoutExerciseId") DO NOTHING;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_guard_grouped_exercise_day() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."workoutDayId" IS DISTINCT FROM OLD."workoutDayId"
    AND EXISTS (SELECT 1 FROM "WorkoutResistanceGroupMember" WHERE "workoutExerciseId" = OLD."id") THEN
    RAISE EXCEPTION 'grouped exercise cannot change day' USING ERRCODE = '23514';
  END IF;
  IF NEW."exerciseId" IS DISTINCT FROM OLD."exerciseId"
    AND EXISTS (SELECT 1 FROM "WorkoutResistanceGroupMember" WHERE "workoutExerciseId" = OLD."id")
    AND EXISTS (SELECT 1 FROM "ExerciseLibrary" library WHERE library."id" = NEW."exerciseId"
      AND "issue400_is_cyclic_category"(library."category")) THEN
    RAISE EXCEPTION 'grouped exercise cannot become cyclic' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_guard_grouped_library_category() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF "issue400_is_cyclic_category"(NEW."category")
    AND EXISTS (
      SELECT 1 FROM "WorkoutExercise" e
      JOIN "WorkoutResistanceGroupMember" member ON member."workoutExerciseId" = e."id"
      WHERE e."exerciseId" = OLD."id"
    ) THEN
    RAISE EXCEPTION 'grouped library exercise cannot become cyclic' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_guard_released_exercise_catalog() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  locked BOOLEAN;
  exercise_key TEXT;
BEGIN
  exercise_key := CASE WHEN TG_OP = 'DELETE' THEN OLD."workoutExerciseId" ELSE NEW."workoutExerciseId" END;
  SELECT t."released" INTO locked
  FROM "WorkoutExercise" e
  JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
  JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
  WHERE e."id" = exercise_key FOR SHARE OF t;
  IF TG_OP = 'UPDATE' AND NEW."workoutExerciseId" IS DISTINCT FROM OLD."workoutExerciseId" THEN
    RAISE EXCEPTION 'release snapshot identity is immutable' USING ERRCODE = '23514';
  END IF;
  IF locked THEN
    RAISE EXCEPTION 'released exercise catalog snapshot is immutable' USING ERRCODE = '23514';
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_guard_resistance_group() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_day_id TEXT;
  new_day_id TEXT;
  exercise_day_id TEXT;
  checked_day_id TEXT;
BEGIN
  IF TG_TABLE_NAME = 'WorkoutResistanceGroup' THEN
    IF TG_OP <> 'INSERT' THEN old_day_id := OLD."workoutDayId"; END IF;
    IF TG_OP <> 'DELETE' THEN new_day_id := NEW."workoutDayId"; END IF;
    IF TG_OP = 'UPDATE' AND OLD."workoutDayId" IS DISTINCT FROM NEW."workoutDayId"
      AND EXISTS (SELECT 1 FROM "WorkoutResistanceGroupMember" WHERE "groupId" = OLD."id") THEN
      RAISE EXCEPTION 'cannot reparent a group containing members' USING ERRCODE = '23514';
    END IF;
  ELSE
    IF TG_OP <> 'INSERT' THEN
      SELECT "workoutDayId" INTO old_day_id FROM "WorkoutResistanceGroup" WHERE "id" = OLD."groupId";
    END IF;
    IF TG_OP <> 'DELETE' THEN
      SELECT "workoutDayId" INTO new_day_id FROM "WorkoutResistanceGroup" WHERE "id" = NEW."groupId";
      SELECT "workoutDayId" INTO exercise_day_id FROM "WorkoutExercise" WHERE "id" = NEW."workoutExerciseId";
      IF new_day_id IS NULL OR exercise_day_id IS DISTINCT FROM new_day_id THEN
        RAISE EXCEPTION 'group member must reference an exercise of the same day' USING ERRCODE = '23514';
      END IF;
      IF EXISTS (
        SELECT 1 FROM "WorkoutExercise" e
        JOIN "ExerciseLibrary" library ON library."id" = e."exerciseId"
        WHERE e."id" = NEW."workoutExerciseId"
          AND "issue400_is_cyclic_category"(library."category")
      ) THEN
        RAISE EXCEPTION 'cyclic exercise cannot join a resistance group' USING ERRCODE = '23514';
      END IF;
    END IF;
  END IF;

  FOR checked_day_id IN
    SELECT DISTINCT value FROM (VALUES (old_day_id), (new_day_id)) ids(value)
    WHERE value IS NOT NULL ORDER BY value
  LOOP
    PERFORM t."id" FROM "WorkoutDay" d
      JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
      WHERE d."id" = checked_day_id FOR SHARE OF d, t;
    IF NOT FOUND THEN
      -- Cascading a draft WorkoutDay/Template may delete the parent first.
      -- Parent-level released-history guards protect that deletion.
      IF TG_OP = 'DELETE' THEN CONTINUE; END IF;
      RAISE EXCEPTION 'group day not found' USING ERRCODE = '23514';
    END IF;
    IF EXISTS (
      SELECT 1 FROM "WorkoutDay" d JOIN "WorkoutTemplate" t ON t."id" = d."templateId"
      WHERE d."id" = checked_day_id AND (
        t."released"
        OR EXISTS (SELECT 1 FROM "ConsolidatedPrescriptionOperationalRelease" release
          WHERE release."workoutTemplateId" = t."id")
        OR EXISTS (SELECT 1 FROM "WorkoutSessionExecution" execution
          JOIN "WorkoutDay" sibling ON sibling."id" = execution."workoutDayId"
          WHERE sibling."templateId" = t."id" AND execution."status" <> 'not_started')
        OR EXISTS (SELECT 1 FROM "WorkoutExecution" history
          JOIN "WorkoutExercise" exercise ON exercise."id" = history."workoutExerciseId"
          JOIN "WorkoutDay" sibling ON sibling."id" = exercise."workoutDayId"
          WHERE sibling."templateId" = t."id")
        OR EXISTS (SELECT 1 FROM "WorkoutDay" sibling
          WHERE sibling."templateId" = t."id"
            AND (sibling."status" <> 'planned' OR sibling."startedAt" IS NOT NULL
              OR sibling."finishedAt" IS NOT NULL))
      )
    ) THEN
      RAISE EXCEPTION 'released or executed resistance grouping is immutable' USING ERRCODE = '23514';
    END IF;
  END LOOP;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue400_validate_group_graph() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  check_day_id TEXT;
  old_day_id TEXT;
  new_day_id TEXT;
  check_group RECORD;
  group_count INTEGER;
  last_position INTEGER;
  member_count INTEGER;
  last_member_position INTEGER;
  min_members INTEGER;
  max_members INTEGER;
BEGIN
  IF TG_TABLE_NAME = 'WorkoutResistanceGroup' THEN
    IF TG_OP <> 'INSERT' THEN old_day_id := OLD."workoutDayId"; END IF;
    IF TG_OP <> 'DELETE' THEN new_day_id := NEW."workoutDayId"; END IF;
  ELSE
    IF TG_OP <> 'INSERT' THEN
      SELECT "workoutDayId" INTO old_day_id FROM "WorkoutResistanceGroup" WHERE "id" = OLD."groupId";
    END IF;
    IF TG_OP <> 'DELETE' THEN
      SELECT "workoutDayId" INTO new_day_id FROM "WorkoutResistanceGroup" WHERE "id" = NEW."groupId";
    END IF;
  END IF;

  FOR check_day_id IN
    SELECT DISTINCT value FROM (VALUES (old_day_id), (new_day_id)) ids(value) WHERE value IS NOT NULL
  LOOP
    IF NOT EXISTS (SELECT 1 FROM "WorkoutDay" WHERE "id" = check_day_id) THEN CONTINUE; END IF;
    SELECT count(*)::int, coalesce(max("position"), 0)::int
      INTO group_count, last_position
      FROM "WorkoutResistanceGroup" WHERE "workoutDayId" = check_day_id;
    IF group_count <> last_position THEN
      RAISE EXCEPTION 'non-contiguous group positions' USING ERRCODE = '23514';
    END IF;
    FOR check_group IN SELECT "id", "kind" FROM "WorkoutResistanceGroup"
      WHERE "workoutDayId" = check_day_id
    LOOP
      SELECT count(*)::int, coalesce(max("position"), 0)::int
        INTO member_count, last_member_position FROM "WorkoutResistanceGroupMember"
        WHERE "groupId" = check_group."id";
      min_members := CASE check_group."kind"
        WHEN 'superserie' THEN 2 WHEN 'bi_set' THEN 2 WHEN 'tri_set' THEN 3
        WHEN 'circuito' THEN 2 ELSE 1 END;
      max_members := CASE check_group."kind"
        WHEN 'superserie' THEN 4 WHEN 'bi_set' THEN 2 WHEN 'tri_set' THEN 3 ELSE 20 END;
      IF member_count NOT BETWEEN min_members AND max_members OR member_count <> last_member_position THEN
        RAISE EXCEPTION 'invalid group cardinality or member order' USING ERRCODE = '23514';
      END IF;
    END LOOP;
  END LOOP;
  RETURN NULL;
END;
$$;

CREATE FUNCTION public.issue401_guard_frozen_plan() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."plannedSnapshot" IS DISTINCT FROM OLD."plannedSnapshot" THEN
    RAISE EXCEPTION 'captured execution plan is immutable' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue401_guard_negative_structured_measurements() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  entry JSONB;
BEGIN
  IF jsonb_typeof(NEW."sessionValues" -> 'cyclicStages') = 'array' THEN
    FOR entry IN SELECT value FROM jsonb_array_elements(NEW."sessionValues" -> 'cyclicStages') AS stage(value)
    LOOP
      IF entry ->> 'outcome' = 'not_performed'
         AND jsonb_strip_nulls(entry) ?| ARRAY[
           'durationSec', 'distanceMeters', 'paceMinPerKm', 'speedKmh',
           'heartRateBpm', 'heartRateZone', 'pse'
         ] THEN
        RAISE EXCEPTION 'non-performed cyclic stage cannot contain execution measurements'
          USING ERRCODE = '23514';
      END IF;
    END LOOP;
  END IF;

  IF jsonb_typeof(NEW."sessionValues" -> 'resistanceGroups') = 'array' THEN
    FOR entry IN SELECT value FROM jsonb_array_elements(NEW."sessionValues" -> 'resistanceGroups') AS grp(value)
    LOOP
      IF entry ->> 'outcome' = 'not_performed'
         AND jsonb_strip_nulls(entry) ?| ARRAY[
           'roundsCompleted', 'restBetweenExercisesSec', 'restBetweenRoundsSec'
         ] THEN
        RAISE EXCEPTION 'non-performed resistance group cannot contain execution measurements'
          USING ERRCODE = '23514';
      END IF;
    END LOOP;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue404_guard_executed_replacement() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."substitutionId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "WorkoutSubstitution" s
    JOIN "WorkoutSessionExecution" e ON e."id" = NEW."executionId"
    WHERE s."id" = NEW."substitutionId"
      AND s."kind" = 'exercise'
      AND s."workoutDayId" = e."workoutDayId"
      AND s."originalUnitId" = NEW."plannedUnitId"
      AND s."contractId" = e."contractId"
      AND s."alunoId" = e."alunoId"
  ) THEN
    RAISE EXCEPTION 'Execution substitution must match the original day, exercise, student and contract'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_check_execution_set_ordinal() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  expected_ordinal BIGINT;
BEGIN
  IF NEW."plannedSetId" IS NULL THEN RETURN NEW; END IF;
  SELECT ordered.ordinal INTO expected_ordinal
  FROM (
    SELECT s."id", b."workoutExerciseId",
      row_number() OVER (
        PARTITION BY b."workoutExerciseId"
        ORDER BY b."position", s."position", s."id"
      ) AS ordinal
    FROM "WorkoutExercisePlannedSet" s
    JOIN "WorkoutExerciseBlock" b ON b."id" = s."blockId"
    WHERE b."workoutExerciseId" = NEW."plannedUnitId"
  ) ordered
  WHERE ordered."id" = NEW."plannedSetId";
  IF expected_ordinal IS NULL OR expected_ordinal <> NEW."setNumber" THEN
    RAISE EXCEPTION 'planned set ordinal does not match its canonical workout order'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_guard_completed_operation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM "WorkoutSessionExecutionItem" item
    WHERE item."completedByOperationId" = OLD."id"
      AND item."completedAt" IS NOT NULL
  ) THEN
    IF TG_OP = 'DELETE' THEN
      RAISE EXCEPTION 'completed guided operation is immutable' USING ERRCODE = '23514';
    END IF;
    IF NOT (
      OLD."lifecycleEventId" IS NULL
      AND NEW."lifecycleEventId" IS NOT NULL
      AND (to_jsonb(NEW) - 'lifecycleEventId')
        IS NOT DISTINCT FROM (to_jsonb(OLD) - 'lifecycleEventId')
    ) THEN
      RAISE EXCEPTION 'completed guided operation is immutable' USING ERRCODE = '23514';
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_guard_completed_set() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD."completedAt" IS NOT NULL THEN
      RAISE EXCEPTION 'completed guided set is immutable' USING ERRCODE = '23514';
    END IF;
    RETURN OLD;
  END IF;

  IF TG_OP = 'UPDATE' AND OLD."completedAt" IS NOT NULL THEN
    RAISE EXCEPTION 'completed guided set is immutable' USING ERRCODE = '23514';
  END IF;

  IF (NEW."completedAt" IS NULL) <> (NEW."completedByOperationId" IS NULL) THEN
    RAISE EXCEPTION 'guided completion marker requires its operation' USING ERRCODE = '23514';
  END IF;
  IF NEW."completedAt" IS NOT NULL THEN
    IF NEW."plannedSetId" IS NULL OR NOT EXISTS (
      SELECT 1 FROM "WorkoutSessionExecution" execution
      JOIN "WorkoutSessionExecutionOperation" operation
        ON operation."executionId" = execution."id"
      WHERE execution."id" = NEW."executionId"
        AND execution."status" = 'in_progress'
        AND operation."id" = NEW."completedByOperationId"
        AND operation."action" = 'complete_resistance_set'
    ) THEN
      RAISE EXCEPTION 'completed guided set requires its active canonical operation' USING ERRCODE = '23514';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_guard_linked_lifecycle_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM "WorkoutSessionExecutionOperation" operation
    JOIN "WorkoutSessionExecutionItem" item
      ON item."completedByOperationId" = operation."id"
      AND item."completedAt" IS NOT NULL
    WHERE operation."lifecycleEventId" = OLD."id"
  ) THEN
    IF TG_OP = 'DELETE' THEN
      RAISE EXCEPTION 'completed guided lifecycle event is immutable' USING ERRCODE = '23514';
    END IF;
    IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN
      RAISE EXCEPTION 'completed guided lifecycle event is immutable' USING ERRCODE = '23514';
    END IF;
  END IF;
  IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_require_completion_ledger() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."completedAt" IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecution" execution
    JOIN "WorkoutSessionExecutionOperation" operation
      ON operation."id" = NEW."completedByOperationId"
      AND operation."executionId" = execution."id"
    JOIN "StudentLifecycleEvent" event
      ON event."id" = operation."lifecycleEventId"
      AND event."alunoId" = execution."alunoId"
      AND event."contractId" = execution."contractId"
      AND event."eventType" = 'STATUS_CHANGED'
      AND event."metadata"->>'domain' = 'workout_session_execution'
      AND event."metadata"->>'action' = 'complete_resistance_set'
      AND event."metadata"->>'workoutDayId' = execution."workoutDayId"
      AND event."metadata"->>'executionId' = execution."id"
      AND event."metadata"->>'operationId' = operation."id"
      AND event."metadata"->>'eventKey' =
        'workout-session-execution:' || execution."id" || ':' || operation."id"
      AND event."metadata"->>'previousVersion' = operation."expectedVersion"::TEXT
      AND event."metadata"->>'version' = operation."resultingVersion"::TEXT
      AND event."metadata"->>'previousStatus' = 'in_progress'
      AND event."metadata"->>'status' = 'in_progress'
    WHERE execution."id" = NEW."executionId"
      AND execution."status" = 'in_progress'
      AND operation."action" = 'complete_resistance_set'
      AND operation."resultingVersion" = execution."version"
      AND operation."expectedVersion" + 1 = operation."resultingVersion"
  ) THEN
    RAISE EXCEPTION 'guided completion requires its own verified lifecycle event'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue487_validate_prelinked_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."completedAt" IS NULL THEN RETURN NEW; END IF;
  IF EXISTS (
    SELECT 1 FROM "WorkoutSessionExecutionOperation" operation
    WHERE operation."id" = NEW."completedByOperationId"
      AND operation."lifecycleEventId" IS NOT NULL
  ) AND NOT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecution" execution
    JOIN "WorkoutSessionExecutionOperation" operation
      ON operation."executionId" = execution."id"
      AND operation."id" = NEW."completedByOperationId"
    JOIN "StudentLifecycleEvent" event
      ON event."id" = operation."lifecycleEventId"
      AND event."alunoId" = execution."alunoId"
      AND event."contractId" = execution."contractId"
      AND event."eventType" = 'STATUS_CHANGED'
      AND event."metadata"->>'domain' = 'workout_session_execution'
      AND event."metadata"->>'action' = 'complete_resistance_set'
      AND event."metadata"->>'workoutDayId' = execution."workoutDayId"
      AND event."metadata"->>'executionId' = execution."id"
      AND event."metadata"->>'operationId' = operation."id"
      AND event."metadata"->>'eventKey' =
        'workout-session-execution:' || execution."id" || ':' || operation."id"
      AND event."metadata"->>'previousVersion' = operation."expectedVersion"::TEXT
      AND event."metadata"->>'version' = operation."resultingVersion"::TEXT
      AND event."metadata"->>'previousStatus' = 'in_progress'
      AND event."metadata"->>'status' = 'in_progress'
    WHERE execution."id" = NEW."executionId"
      AND operation."action" = 'complete_resistance_set'
      AND operation."expectedVersion" + 1 = operation."resultingVersion"
  ) THEN
    RAISE EXCEPTION 'guided completion requires its own verified lifecycle event'
      USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue488_guard_rest_identity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND (
    NEW."executionId" IS DISTINCT FROM OLD."executionId"
    OR NEW."afterPlannedSetId" IS DISTINCT FROM OLD."afterPlannedSetId"
    OR NEW."plannedSeconds" IS DISTINCT FROM OLD."plannedSeconds"
    OR NEW."startedAt" IS DISTINCT FROM OLD."startedAt"
    OR OLD."status" <> 'active'
  ) THEN
    RAISE EXCEPTION 'rest history and planned identity are immutable' USING ERRCODE = '23514';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecution" execution
    JOIN "WorkoutSessionExecutionItem" item
      ON item."executionId" = execution."id"
      AND item."plannedSetId" = NEW."afterPlannedSetId"
      AND item."completedAt" IS NOT NULL
    JOIN "WorkoutExercisePlannedSet" planned ON planned."id" = item."plannedSetId"
    JOIN "WorkoutExerciseBlock" block ON block."id" = planned."blockId"
    JOIN "WorkoutExercise" exercise ON exercise."id" = block."workoutExerciseId"
    WHERE execution."id" = NEW."executionId"
      AND exercise."workoutDayId" = execution."workoutDayId"
  ) THEN
    RAISE EXCEPTION 'rest requires a completed planned set in this execution' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue570_content_version_on_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF issue582_editorial_content(to_jsonb(NEW)) IS DISTINCT FROM issue582_editorial_content(to_jsonb(OLD)) THEN
    NEW."contentVersion" := OLD."contentVersion" + 1;
  ELSE
    NEW."contentVersion" := OLD."contentVersion";
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue582_check_version_provenance() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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

CREATE FUNCTION public.issue582_protect_version_provenance() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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

CREATE FUNCTION public.issue582_requires_version_source() RETURNS boolean
    LANGUAGE plpgsql
    AS $$
BEGIN RETURN FALSE; END;
$$;

CREATE FUNCTION public.issue_270_json_has_positive_content(value jsonb) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE
    AS $$
BEGIN
  IF value IS NULL OR value = 'null'::jsonb THEN
    RETURN false;
  END IF;

  CASE jsonb_typeof(value)
    WHEN 'array' THEN RETURN jsonb_array_length(value) > 0;
    WHEN 'object' THEN RETURN jsonb_object_length(value) > 0;
    WHEN 'string' THEN RETURN length(btrim(value #>> '{}')) > 0;
    WHEN 'boolean' THEN RETURN (value #>> '{}')::boolean;
    WHEN 'number' THEN RETURN true;
    ELSE RETURN false;
  END CASE;
END;
$$;

CREATE FUNCTION public.issue_270_refresh_invite_projection() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_aluno_id TEXT;
  latest_status "PreRegistrationInviteStatus";
  latest_expires_at TIMESTAMP(3);
  latest_activity TIMESTAMP(3);
BEGIN
  IF TG_OP = 'DELETE' THEN
    target_aluno_id := OLD."alunoId";
  ELSE
    target_aluno_id := NEW."alunoId";
  END IF;

  SELECT
    invite.status,
    invite."expiresAt",
    GREATEST(
      invite."createdAt",
      COALESCE(invite."lastAccessAt", invite."createdAt"),
      COALESCE(invite."completedAt", invite."createdAt"),
      COALESCE(invite."revokedAt", invite."createdAt"),
      COALESCE(invite."supersededAt", invite."createdAt")
    )
  INTO latest_status, latest_expires_at, latest_activity
  FROM "PreRegistrationInvite" AS invite
  WHERE invite."alunoId" = target_aluno_id
    AND invite.purpose = 'PRE_REGISTRATION'
  ORDER BY invite."createdAt" DESC, invite.id DESC
  LIMIT 1;

  UPDATE "Aluno"
  SET
    "currentPreRegistrationInviteStatus" = latest_status,
    "currentPreRegistrationInviteExpiresAt" = latest_expires_at,
    "lastActivityAt" = GREATEST("lastActivityAt", COALESCE(latest_activity, "lastActivityAt"))
  WHERE id = target_aluno_id;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue_270_refresh_parq_from_follow_up() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  old_aluno_id TEXT;
  new_aluno_id TEXT;
BEGIN
  IF TG_OP IN ('UPDATE', 'DELETE') AND OLD."parqSubmissionId" IS NOT NULL THEN
    SELECT submission."alunoId" INTO old_aluno_id
    FROM "StudentParqSubmission" AS submission
    WHERE submission.id = OLD."parqSubmissionId";
  END IF;

  IF TG_OP IN ('INSERT', 'UPDATE') AND NEW."parqSubmissionId" IS NOT NULL THEN
    SELECT submission."alunoId" INTO new_aluno_id
    FROM "StudentParqSubmission" AS submission
    WHERE submission.id = NEW."parqSubmissionId";
  END IF;

  IF old_aluno_id IS NOT NULL THEN
    PERFORM issue_270_refresh_parq_projection(old_aluno_id);
  END IF;
  IF new_aluno_id IS NOT NULL AND new_aluno_id IS DISTINCT FROM old_aluno_id THEN
    PERFORM issue_270_refresh_parq_projection(new_aluno_id);
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue_270_refresh_parq_from_submission() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_aluno_id TEXT;
BEGIN
  IF TG_OP = 'DELETE' THEN
    target_aluno_id := OLD."alunoId";
  ELSE
    target_aluno_id := NEW."alunoId";
  END IF;
  PERFORM issue_270_refresh_parq_projection(target_aluno_id);
  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue_270_refresh_parq_projection(target_aluno_id text) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  requires_review BOOLEAN;
  activity_at TIMESTAMP(3);
BEGIN
  SELECT
    issue_270_json_has_positive_content(submission."positiveItems")
      OR EXISTS (
        SELECT 1
        FROM "ProntuarioAnamnesisFollowUp" AS follow_up
        WHERE follow_up."parqSubmissionId" = submission.id
          AND follow_up.status = 'active'
      ),
    GREATEST(submission."submittedAt", submission."updatedAt")
  INTO requires_review, activity_at
  FROM "StudentParqSubmission" AS submission
  WHERE submission."alunoId" = target_aluno_id
  ORDER BY submission."submittedAt" DESC, submission.id DESC
  LIMIT 1;

  UPDATE "Aluno"
  SET
    "parqRequiresProfessionalReview" = COALESCE(requires_review, false),
    "lastActivityAt" = GREATEST("lastActivityAt", COALESCE(activity_at, "lastActivityAt"))
  WHERE id = target_aluno_id;
END;
$$;

CREATE FUNCTION public.issue_270_touch_aluno_on_direct_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."lastActivityAt" IS NOT DISTINCT FROM OLD."lastActivityAt" THEN
    NEW."lastActivityAt" := CURRENT_TIMESTAMP;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue_270_touch_lifecycle_activity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE "Aluno"
  SET "lastActivityAt" = GREATEST("lastActivityAt", NEW."createdAt")
  WHERE id = NEW."alunoId";
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.issue_270_touch_onboarding_activity() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE "Aluno"
  SET "lastActivityAt" = GREATEST(
    "lastActivityAt",
    COALESCE(NEW."lastSavedAt", NEW."updatedAt", NEW."createdAt", CURRENT_TIMESTAMP)
  )
  WHERE id = NEW."alunoId";
  RETURN NEW;
END;
$$;

CREATE FUNCTION public."linkAdipometryCorrection"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_updated INTEGER;
BEGIN
  IF NEW."revisionNumber" <= 1
     OR NEW.status <> 'COMPLETED'
     OR NEW."revisionStatus" <> 'FINALIZED'
     OR (
       TG_OP = 'UPDATE'
       AND OLD.status = 'COMPLETED'
       AND OLD."revisionStatus" = 'FINALIZED'
     ) THEN
    RETURN NEW;
  END IF;

  UPDATE "AdipometryAssessment"
  SET
    "correctedByAssessmentId" = NEW.id,
    "revisionStatus" = 'SUPERSEDED',
    "updatedAt" = GREATEST("updatedAt", NEW."completedAt", CURRENT_TIMESTAMP)
  WHERE id = NEW."previousRevisionId"
    AND "contractId" = NEW."contractId"
    AND "alunoId" = NEW."alunoId"
    AND status = 'COMPLETED'
    AND "revisionStatus" = 'FINALIZED'
    AND "correctedByAssessmentId" IS NULL;

  GET DIAGNOSTICS v_updated = ROW_COUNT;
  IF v_updated <> 1 THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_LINK_CONFLICT' USING ERRCODE = '40001';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."preserveAdipometryProtocolSexDecisionProvenance"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."protocolSex" IS NOT DISTINCT FROM OLD."protocolSex"
     AND NEW."protocolSexSource" IS NOT DISTINCT FROM OLD."protocolSexSource"
     AND NULLIF(BTRIM(NEW."protocolSexOverrideReason"), '')
         IS NOT DISTINCT FROM NULLIF(BTRIM(OLD."protocolSexOverrideReason"), '')
  THEN
    NEW."profileSexSnapshot" := OLD."profileSexSnapshot";
    NEW."protocolSexOverrideReason" := OLD."protocolSexOverrideReason";
    NEW."protocolSexConfirmedByUserId" := OLD."protocolSexConfirmedByUserId";
    NEW."protocolSexConfirmedAt" := OLD."protocolSexConfirmedAt";
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."preventCompletedAdipometryDeletion"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF OLD."revisionStatus" <> 'DRAFT' OR OLD."revisionNumber" > 1 THEN
    RAISE EXCEPTION 'Historical adipometry revisions cannot be physically deleted'
      USING ERRCODE = '55000';
  END IF;
  RETURN OLD;
END;
$$;

CREATE FUNCTION public.prevent_consolidated_operational_release_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'consolidated operational release is immutable' USING ERRCODE = '23514';
END;
$$;

CREATE FUNCTION public.prevent_workout_day_capacity_operational_block_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'structured operational capacity block is immutable' USING ERRCODE = '23514';
END;
$$;

CREATE FUNCTION public.prnt_history_append_only() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'PRNT clinical history is immutable' USING ERRCODE = '23514';
END;
$$;

CREATE FUNCTION public.propagate_aluno_interest_service_to_student_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."serviceId" IS DISTINCT FROM OLD."serviceId" THEN
    UPDATE "StudentContract" AS student_contract
    SET "serviceId" = NEW."serviceId",
        "updatedAt" = CURRENT_TIMESTAMP
    FROM "GeneratedContract" AS generated_contract
    WHERE student_contract."alunoId" = NEW."id"
      AND generated_contract."id" = student_contract."contractId"
      AND generated_contract."serviceId" IS NULL
      AND student_contract."serviceId" IS DISTINCT FROM NEW."serviceId";
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.propagate_generated_contract_service_to_student_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."serviceId" IS DISTINCT FROM OLD."serviceId" THEN
    UPDATE "StudentContract" AS student_contract
    SET "serviceId" = COALESCE(NEW."serviceId", aluno."serviceId"),
        "updatedAt" = CURRENT_TIMESTAMP
    FROM "Aluno" AS aluno
    WHERE student_contract."contractId" = NEW."id"
      AND aluno."id" = student_contract."alunoId"
      AND student_contract."serviceId"
          IS DISTINCT FROM COALESCE(NEW."serviceId", aluno."serviceId");
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."protectAdipometryAuditEvent"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'Adipometry audit events are append-only'
    USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION public."protectApprovedAdipometryProtocol"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
      DECLARE
        v_has_approval BOOLEAN;
      BEGIN
        SELECT EXISTS (
          SELECT 1
          FROM "AdipometryProtocolApproval" approval
          WHERE approval."protocolId" = OLD.id
            AND approval."protocolCode" = OLD.code
            AND approval."protocolVersion" = OLD.version
        ) INTO v_has_approval;

        IF TG_OP = 'DELETE' AND (OLD.status IN ('APPROVED', 'DISABLED') OR v_has_approval) THEN
          RAISE EXCEPTION 'Approved, referenced or disabled adipometry protocols cannot be deleted'
            USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' AND v_has_approval THEN
          IF (TO_JSONB(NEW) - ARRAY['status', 'updatedAt']) IS DISTINCT FROM
             (TO_JSONB(OLD) - ARRAY['status', 'updatedAt']) THEN
            RAISE EXCEPTION 'Referenced adipometry protocol identity is immutable; create a new version'
              USING ERRCODE = '55000';
          END IF;
          IF NEW.status NOT IN (OLD.status, 'DISABLED') THEN
            RAISE EXCEPTION 'Referenced adipometry protocol can only preserve status or become disabled'
              USING ERRCODE = '55000';
          END IF;
          RETURN NEW;
        END IF;

        IF TG_OP = 'UPDATE' AND OLD.status = 'APPROVED' THEN
          IF NEW.status = 'DISABLED'
             AND (TO_JSONB(NEW) - ARRAY['status', 'updatedAt']) =
                 (TO_JSONB(OLD) - ARRAY['status', 'updatedAt']) THEN
            RETURN NEW;
          END IF;

          RAISE EXCEPTION 'Approved adipometry protocol definitions are immutable; only disabling is allowed'
            USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'UPDATE' AND OLD.status = 'DISABLED' THEN
          RAISE EXCEPTION 'Disabled adipometry protocols are immutable and cannot be reactivated'
            USING ERRCODE = '55000';
        END IF;

        IF TG_OP = 'DELETE' THEN
          RETURN OLD;
        END IF;
        RETURN NEW;
      END;
      $$;

CREATE FUNCTION public."protectCompletedAdipometryAssessment"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_clinical_before JSONB;
  v_clinical_after JSONB;
BEGIN
  IF OLD.status <> 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  v_clinical_before := TO_JSONB(OLD) - ARRAY[
    'revisionStatus', 'correctedByAssessmentId', 'updatedAt',
    'voidedAt', 'voidedByUserId', 'voidReason'
  ];
  v_clinical_after := TO_JSONB(NEW) - ARRAY[
    'revisionStatus', 'correctedByAssessmentId', 'updatedAt',
    'voidedAt', 'voidedByUserId', 'voidReason'
  ];

  IF v_clinical_after IS DISTINCT FROM v_clinical_before THEN
    RAISE EXCEPTION 'Completed adipometry assessments are immutable; create an audited correction instead'
      USING ERRCODE = '55000';
  END IF;

  IF OLD."revisionStatus" = 'FINALIZED'
     AND NEW."revisionStatus" = 'SUPERSEDED'
     AND OLD."correctedByAssessmentId" IS NULL
     AND NEW."correctedByAssessmentId" IS NOT NULL THEN
    RETURN NEW;
  END IF;

  IF OLD."revisionStatus" = 'FINALIZED'
     AND NEW."revisionStatus" = 'VOIDED'
     AND OLD."correctedByAssessmentId" IS NULL
     AND NEW."correctedByAssessmentId" IS NULL
     AND NEW."voidedAt" IS NOT NULL
     AND NEW."voidedByUserId" IS NOT NULL
     AND NULLIF(BTRIM(NEW."voidReason"), '') IS NOT NULL THEN
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'Completed adipometry assessments are immutable; create an audited correction instead'
    USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION public.protect_generated_contract_terminal_status() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  lifecycle_changed BOOLEAN;
  rejected BOOLEAN;
BEGIN
  IF OLD."partyType" <> 'COLLABORATOR'::"ContractPartyType" THEN
    RETURN NEW;
  END IF;

  lifecycle_changed :=
    NEW."status" IS DISTINCT FROM OLD."status"
    OR NEW."cancelledAt" IS DISTINCT FROM OLD."cancelledAt"
    OR NEW."publicTokenHash" IS DISTINCT FROM OLD."publicTokenHash"
    OR NEW."publicTokenExpiresAt" IS DISTINCT FROM OLD."publicTokenExpiresAt";

  IF NOT lifecycle_changed THEN
    RETURN NEW;
  END IF;

  IF OLD."status"::text IN ('SIGNED', 'CANCELLED', 'EXPIRED') THEN
    RAISE EXCEPTION 'Terminal collaborator contract lifecycle cannot be changed from status %', OLD."status";
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM "ContractAuditLog" log
    WHERE log."contractId" = OLD."id"
      AND log."action" = 'UPDATED'::"ContractAuditAction"
      AND log."details" ->> 'kind' = 'STUDENT_REJECTION'
  ) INTO rejected;

  IF rejected THEN
    RAISE EXCEPTION 'Rejected collaborator contract lifecycle cannot be changed';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."recordAdipometryAuditEvent"() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'pg_catalog', 'public'
    AS $$
DECLARE
  v_actor_user_id TEXT;
  v_action TEXT;
  v_reason TEXT;
BEGIN
  v_actor_user_id := "requireAdipometryActorUserId"(NEW."contractId", NEW."professorId");

  IF TG_OP = 'INSERT' THEN
    IF NEW."revisionNumber" > 1 AND NEW.status = 'DRAFT' THEN
      v_action := 'CORRECTION_DRAFT_CREATED';
      v_reason := NEW."correctionReason";
    ELSIF NEW."revisionNumber" > 1 AND NEW.status = 'COMPLETED' THEN
      v_action := 'CORRECTION_FINALIZED';
      v_reason := NEW."correctionReason";
    ELSIF NEW.status = 'COMPLETED' THEN
      v_action := 'COMPLETED';
    ELSE
      v_action := 'DRAFT_CREATED';
    END IF;
  ELSIF OLD."revisionStatus" = 'DRAFT' AND NEW."revisionStatus" = 'CANCELLED' THEN
    v_action := 'CORRECTION_CANCELLED';
    v_reason := NEW."correctionCancellationReason";
  ELSIF OLD.status = 'DRAFT' AND NEW.status = 'COMPLETED' AND NEW."revisionNumber" > 1 THEN
    v_action := 'CORRECTION_FINALIZED';
    v_reason := NEW."correctionReason";
  ELSIF OLD.status = 'DRAFT' AND NEW.status = 'COMPLETED' THEN
    v_action := 'COMPLETED';
  ELSIF OLD."revisionStatus" = 'FINALIZED' AND NEW."revisionStatus" = 'SUPERSEDED' THEN
    v_action := 'REVISION_SUPERSEDED';
    SELECT correction."correctionReason" INTO v_reason
    FROM "AdipometryAssessment" correction
    WHERE correction.id = NEW."correctedByAssessmentId";
  ELSIF OLD."revisionStatus" = 'FINALIZED' AND NEW."revisionStatus" = 'VOIDED' THEN
    v_action := 'VOIDED';
    v_reason := NEW."voidReason";
  ELSIF OLD."protocolChangeConfirmedAt" IS NULL
        AND NEW."protocolChangeConfirmedAt" IS NOT NULL THEN
    v_action := 'PROTOCOL_CHANGE_CONFIRMED';
  ELSIF OLD.status = 'DRAFT' AND NEW.status = 'DRAFT' AND NEW."revisionNumber" > 1 THEN
    v_action := 'CORRECTION_DRAFT_UPDATED';
    v_reason := NEW."correctionReason";
  ELSIF OLD.status = 'DRAFT' AND NEW.status = 'DRAFT' THEN
    v_action := 'DRAFT_UPDATED';
  ELSE
    RETURN NEW;
  END IF;

  INSERT INTO "AdipometryAuditEvent" (
    id, "contractId", "assessmentId", "actorUserId", action, reason,
    "beforeSnapshot", "afterSnapshot", "createdAt"
  ) VALUES (
    MD5(RANDOM()::TEXT || CLOCK_TIMESTAMP()::TEXT || NEW.id || v_action),
    NEW."contractId", NEW.id, v_actor_user_id, v_action, v_reason,
    CASE WHEN TG_OP = 'UPDATE' THEN TO_JSONB(OLD) ELSE NULL END,
    TO_JSONB(NEW), CURRENT_TIMESTAMP
  );

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.reject_legacy_aluno_intake_write() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION 'AlunoIntakeForm is read-only after issue #272 cutover'
    USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION public.repair_student_contract_service_authority_data() RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
  UPDATE "StudentContract" AS student_contract
  SET "serviceId" = COALESCE(generated_contract."serviceId", aluno."serviceId"),
      "updatedAt" = CURRENT_TIMESTAMP
  FROM "GeneratedContract" AS generated_contract,
       "Aluno" AS aluno
  WHERE student_contract."contractId" = generated_contract."id"
    AND student_contract."alunoId" = aluno."id"
    AND student_contract."serviceId"
        IS DISTINCT FROM COALESCE(generated_contract."serviceId", aluno."serviceId");
END;
$$;

CREATE FUNCTION public."requireAdipometryActorUserId"(p_contract_id text, p_fallback_professor_id text DEFAULT NULL::text) RETURNS text
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  v_actor_user_id TEXT := NULLIF(CURRENT_SETTING('app.adipometry_actor_user_id', TRUE), '');
BEGIN
  -- Database owners can execute migration and verification SQL. Application
  -- roles must always provide the authenticated actor through transaction-local
  -- context or the explicit actor overload of createAdipometryDraft.
  IF v_actor_user_id IS NULL AND CURRENT_USER = 'postgres' AND p_fallback_professor_id IS NOT NULL THEN
    SELECT professor."userId" INTO v_actor_user_id
    FROM "Professor" professor
    WHERE professor."id" = p_fallback_professor_id
      AND professor."contractId" = p_contract_id;
  END IF;

  IF v_actor_user_id IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_ACTOR_REQUIRED' USING ERRCODE = '42501';
  END IF;

  IF NOT (
    EXISTS (
      SELECT 1
      FROM "Professor" professor
      JOIN "User" actor ON actor."id" = professor."userId"
      WHERE professor."userId" = v_actor_user_id
        AND professor."contractId" = p_contract_id
        AND actor."isActive" = TRUE
    )
    OR EXISTS (
      SELECT 1
      FROM "ProfessionalActorMembership" membership
      JOIN "User" actor
        ON actor."id" = membership."userId"
      JOIN "CollaboratorFunctionOption" collaborator_function
        ON collaborator_function."id" = membership."collaboratorFunctionId"
       AND collaborator_function."contractId" = membership."contractId"
      WHERE membership."userId" = v_actor_user_id
        AND membership."contractId" = p_contract_id
        AND membership."isActive" = TRUE
        AND actor."isActive" = TRUE
        AND actor."type"::TEXT = 'professor'
        AND collaborator_function."isActive" = TRUE
    )
  ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_ACTOR_CROSS_TENANT_OR_INACTIVE' USING ERRCODE = '42501';
  END IF;

  RETURN v_actor_user_id;
END;
$$;

CREATE FUNCTION public."resolveAdipometryCanonicalProfile"(p_contract_id text, p_aluno_id text, p_assessment_date timestamp without time zone) RETURNS jsonb
    LANGUAGE plpgsql STRICT
    AS $_$
DECLARE
  v_user_id TEXT;
  v_aluno_birth_date TIMESTAMP(3);
  v_aluno_updated_at TIMESTAMP(3);
  v_student_profile_id TEXT;
  v_student_identification JSONB;
  v_student_profile_updated_at TIMESTAMP(3);
  v_legacy_profile_id TEXT;
  v_legacy_birth_date TIMESTAMP(3);
  v_legacy_gender TEXT;
  v_legacy_profile_updated_at TIMESTAMP(3);
  v_birth_date DATE;
  v_birth_date_text TEXT;
  v_birth_date_source JSONB;
  v_sex_raw TEXT;
  v_sex TEXT;
  v_sex_source JSONB;
  v_maturation TEXT;
  v_maturation_source JSONB := NULL;
  v_age INTEGER;
BEGIN
  SELECT aluno."userId", aluno."birthDate", aluno."updatedAt"
    INTO v_user_id, v_aluno_birth_date, v_aluno_updated_at
  FROM "Aluno" aluno
  WHERE aluno."id" = p_aluno_id
    AND aluno."contractId" = p_contract_id
  FOR SHARE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'ADIPOMETRY_STUDENT_NOT_FOUND_IN_CONTRACT' USING ERRCODE = '23503';
  END IF;

  SELECT profile."id", profile."identificationData", profile."updatedAt"
    INTO v_student_profile_id, v_student_identification, v_student_profile_updated_at
  FROM "StudentProfile" profile
  WHERE profile."alunoId" = p_aluno_id
    AND profile."contractId" = p_contract_id
  FOR SHARE;

  IF v_user_id IS NOT NULL THEN
    SELECT profile."id", profile."birthDate", profile."gender"::TEXT, profile."updatedAt"
      INTO v_legacy_profile_id, v_legacy_birth_date, v_legacy_gender, v_legacy_profile_updated_at
    FROM "Profile" profile
    WHERE profile."userId" = v_user_id
    FOR SHARE;
  END IF;

  IF v_student_identification IS NOT NULL
     AND JSONB_TYPEOF(v_student_identification) IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_STUDENT_PROFILE_IDENTIFICATION_INVALID' USING ERRCODE = '22023';
  END IF;

  IF v_student_identification ? 'birthDate'
     AND JSONB_TYPEOF(v_student_identification -> 'birthDate') NOT IN ('string', 'null') THEN
    RAISE EXCEPTION 'ADIPOMETRY_BIRTH_DATE_INVALID' USING ERRCODE = '22007';
  END IF;

  v_birth_date_text := NULLIF(BTRIM(v_student_identification ->> 'birthDate'), '');
  IF v_birth_date_text IS NOT NULL THEN
    BEGIN
      IF v_birth_date_text !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}($|T)' THEN
        RAISE EXCEPTION 'ADIPOMETRY_BIRTH_DATE_INVALID' USING ERRCODE = '22007';
      END IF;
      v_birth_date := LEFT(v_birth_date_text, 10)::DATE;
    EXCEPTION WHEN OTHERS THEN
      RAISE EXCEPTION 'ADIPOMETRY_BIRTH_DATE_INVALID' USING ERRCODE = '22007';
    END;
    v_birth_date_source := JSONB_BUILD_OBJECT(
      'kind', 'STUDENT_PROFILE',
      'recordId', v_student_profile_id,
      'updatedAt', v_student_profile_updated_at
    );
  ELSIF v_aluno_birth_date IS NOT NULL THEN
    v_birth_date := v_aluno_birth_date::DATE;
    v_birth_date_source := JSONB_BUILD_OBJECT(
      'kind', 'ALUNO_PROJECTION',
      'recordId', p_aluno_id,
      'updatedAt', v_aluno_updated_at
    );
  ELSIF v_legacy_birth_date IS NOT NULL THEN
    v_birth_date := v_legacy_birth_date::DATE;
    v_birth_date_source := JSONB_BUILD_OBJECT(
      'kind', 'LEGACY_PROFILE',
      'recordId', v_legacy_profile_id,
      'updatedAt', v_legacy_profile_updated_at
    );
  ELSE
    RAISE EXCEPTION 'ADIPOMETRY_BIRTH_DATE_REQUIRED' USING ERRCODE = '23514';
  END IF;

  IF p_assessment_date::DATE < v_birth_date THEN
    RAISE EXCEPTION 'ADIPOMETRY_BIRTH_DATE_AFTER_ASSESSMENT' USING ERRCODE = '23514';
  END IF;

  v_age := DATE_PART('year', AGE(p_assessment_date::DATE, v_birth_date))::INTEGER;

  IF v_student_identification ? 'gender'
     AND JSONB_TYPEOF(v_student_identification -> 'gender') NOT IN ('string', 'null') THEN
    RAISE EXCEPTION 'ADIPOMETRY_SEX_INVALID' USING ERRCODE = '22023';
  END IF;

  v_sex_raw := NULLIF(BTRIM(v_student_identification ->> 'gender'), '');
  IF v_sex_raw IS NOT NULL THEN
    v_sex_source := JSONB_BUILD_OBJECT(
      'kind', 'STUDENT_PROFILE',
      'recordId', v_student_profile_id,
      'updatedAt', v_student_profile_updated_at
    );
  ELSIF NULLIF(BTRIM(v_legacy_gender), '') IS NOT NULL THEN
    v_sex_raw := v_legacy_gender;
    v_sex_source := JSONB_BUILD_OBJECT(
      'kind', 'LEGACY_PROFILE',
      'recordId', v_legacy_profile_id,
      'updatedAt', v_legacy_profile_updated_at
    );
  ELSE
    RAISE EXCEPTION 'ADIPOMETRY_SEX_REQUIRED' USING ERRCODE = '23514';
  END IF;

  v_sex := UPPER(v_sex_raw);

  IF v_student_identification ? 'maturation'
     AND JSONB_TYPEOF(v_student_identification -> 'maturation') NOT IN ('string', 'null') THEN
    RAISE EXCEPTION 'ADIPOMETRY_MATURATION_INVALID' USING ERRCODE = '22023';
  END IF;

  v_maturation := NULLIF(BTRIM(v_student_identification ->> 'maturation'), '');
  IF v_maturation IS NOT NULL THEN
    v_maturation_source := JSONB_BUILD_OBJECT(
      'kind', 'STUDENT_PROFILE',
      'recordId', v_student_profile_id,
      'updatedAt', v_student_profile_updated_at
    );
  END IF;

  RETURN JSONB_BUILD_OBJECT(
    'ageAtAssessment', v_age,
    'profileCriteria', JSONB_BUILD_OBJECT(
      'sex', v_sex,
      'maturation', v_maturation,
      'birthDate', TO_CHAR(v_birth_date, 'YYYY-MM-DD'),
      'sources', JSONB_BUILD_OBJECT(
        'birthDate', v_birth_date_source,
        'sex', v_sex_source,
        'maturation', v_maturation_source
      )
    )
  );
END;
$_$;

CREATE FUNCTION public.resolve_student_financial_current_service_name(target_aluno_id text) RETURNS text
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
  resolved_service_name TEXT;
BEGIN
  SELECT COALESCE(service."name", '')
    INTO resolved_service_name
  FROM "StudentContract" AS student_contract
  JOIN "Aluno" AS aluno
    ON aluno."id" = student_contract."alunoId"
  LEFT JOIN "ServiceOption" AS service
    ON service."id" = student_contract."serviceId"
  WHERE student_contract."alunoId" = target_aluno_id
    AND student_contract."status" = 'active'
  ORDER BY
    CASE
      WHEN aluno."currentStudentContractId" = student_contract."id" THEN 0
      ELSE 1
    END,
    student_contract."updatedAt" DESC,
    student_contract."createdAt" DESC
  LIMIT 1;

  IF FOUND THEN
    RETURN COALESCE(resolved_service_name, '');
  END IF;

  SELECT COALESCE(service."name", '')
    INTO resolved_service_name
  FROM "StudentContract" AS student_contract
  LEFT JOIN "ServiceOption" AS service
    ON service."id" = student_contract."serviceId"
  WHERE student_contract."alunoId" = target_aluno_id
    AND student_contract."status" IN ('draft', 'pending_signature')
  ORDER BY
    student_contract."updatedAt" DESC,
    student_contract."createdAt" DESC
  LIMIT 1;

  RETURN COALESCE(resolved_service_name, '');
END;
$$;

CREATE FUNCTION public."roundAdipometryValue"(p_value numeric, p_scale integer, p_mode text) RETURNS numeric
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
  v_factor NUMERIC;
  v_absolute NUMERIC;
  v_lower NUMERIC;
  v_fraction NUMERIC;
  v_rounded NUMERIC;
BEGIN
  IF p_scale < 0 OR p_scale > 8 THEN
    RAISE EXCEPTION 'ADIPOMETRY_ROUNDING_SCALE_INVALID' USING ERRCODE = '22023';
  END IF;
  IF p_mode = 'HALF_UP' THEN RETURN ROUND(p_value, p_scale); END IF;
  IF p_mode <> 'HALF_EVEN' THEN
    RAISE EXCEPTION 'ADIPOMETRY_ROUNDING_MODE_INVALID' USING ERRCODE = '22023';
  END IF;
  v_factor := POWER(10::NUMERIC, p_scale);
  v_absolute := ABS(p_value) * v_factor;
  v_lower := FLOOR(v_absolute);
  v_fraction := v_absolute - v_lower;
  IF v_fraction < 0.5 THEN v_rounded := v_lower;
  ELSIF v_fraction > 0.5 THEN v_rounded := v_lower + 1;
  ELSIF MOD(v_lower, 2) = 0 THEN v_rounded := v_lower;
  ELSE v_rounded := v_lower + 1; END IF;
  RETURN SIGN(p_value) * v_rounded / v_factor;
END;
$$;

CREATE FUNCTION public."seedAdipometryClinicalPermissionsForCollaboratorFunction"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  INSERT INTO "AccessPermission" (
    id,
    "collaboratorFunctionId",
    "screenKey",
    "blockKey",
    "canView",
    "createdAt",
    "updatedAt"
  ) VALUES
    (
      'adpt_' || MD5(NEW.id || ':settings.contract.adipometryProtocolApproval'),
      NEW.id,
      'settings.contract',
      'settings.contract.adipometryProtocolApproval',
      FALSE,
      CURRENT_TIMESTAMP,
      CURRENT_TIMESTAMP
    ),
    (
      'adpt_' || MD5(NEW.id || ':settings.contract.actions.manageClinicalTechnicalResponsibility'),
      NEW.id,
      'settings.contract',
      'settings.contract.actions.manageClinicalTechnicalResponsibility',
      NEW.code = 'administrative',
      CURRENT_TIMESTAMP,
      CURRENT_TIMESTAMP
    )
  ON CONFLICT ("collaboratorFunctionId", "screenKey", "blockKey") DO NOTHING;

  IF NEW.code = 'administrative' THEN
    INSERT INTO "AccessPermission" (
      id,
      "collaboratorFunctionId",
      "screenKey",
      "blockKey",
      "canView",
      "createdAt",
      "updatedAt"
    ) VALUES (
      CONCAT('ap_', MD5(CONCAT(NEW.id, ':settings.contract:'))),
      NEW.id,
      'settings.contract',
      '',
      TRUE,
      CURRENT_TIMESTAMP,
      CURRENT_TIMESTAMP
    )
    ON CONFLICT ("collaboratorFunctionId", "screenKey", "blockKey")
    DO UPDATE SET
      "canView" = TRUE,
      "updatedAt" = CURRENT_TIMESTAMP;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.serialize_service_catalog_display_order_updates() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM pg_advisory_xact_lock(
    hashtextextended('service-catalog-display-order:' || TG_TABLE_NAME, 0)
  );
  RETURN NULL;
END;
$$;

CREATE FUNCTION public."startAdipometryCorrection"(p_id text, p_current_assessment_id text, p_category text, p_reason text, p_actor_user_id text, p_started_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS TABLE("assessmentId" text, "rootAssessmentId" text, "revisionNumber" integer, code text)
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_current "AdipometryAssessment"%ROWTYPE;
  v_result "AdipometryAssessment"%ROWTYPE;
BEGIN
  IF p_category NOT IN (
    'DATA_ENTRY_ERROR',
    'MEASUREMENT_TRANSCRIPTION_ERROR',
    'EVALUATION_DATE_ERROR',
    'PROTOCOL_SEX_ERROR',
    'PROTOCOL_SELECTION_ERROR',
    'OTHER'
  ) OR NULLIF(BTRIM(p_reason), '') IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_METADATA_REQUIRED' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_current
  FROM "AdipometryAssessment"
  WHERE id = p_current_assessment_id
  FOR UPDATE;

  IF NOT FOUND
     OR v_current."revisionStatus" <> 'FINALIZED'
     OR v_current."correctedByAssessmentId" IS NOT NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_INVALID_CORRECTION_TARGET' USING ERRCODE = '23514';
  END IF;

  PERFORM SET_CONFIG('app.adipometry_actor_user_id', p_actor_user_id, TRUE);
  PERFORM "requireAdipometryActorUserId"(v_current."contractId", v_current."professorId");

  IF EXISTS (
    SELECT 1 FROM "AdipometryAssessment" correction
    WHERE correction."rootAssessmentId" = v_current."rootAssessmentId"
      AND correction."revisionStatus" = 'DRAFT'
      AND correction."revisionNumber" > 1
  ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_ALREADY_OPEN' USING ERRCODE = '23505';
  END IF;

  INSERT INTO "AdipometryAssessment" (
    id, "contractId", "alunoId", "professorId", "sequenceNumber", code,
    "assessmentDate", status, "weightKg", "tricepsMm", "subscapularMm",
    "suprailiacMm", "abdominalMm", "thighMm", "protocolId",
    "protocolCode", "protocolVersion", "anthropometryAssessmentId", notes,
    "protocolSex", "profileSexSnapshot", "protocolSexSource",
    "protocolSexConfirmedByUserId", "protocolSexConfirmedAt",
    "protocolSexOverrideReason", "skinfoldCapacityWarningConfirmedByUserId",
    "skinfoldCapacityWarningConfirmedAt", "correctsAssessmentId",
    "correctionReason", "correctionAuthorUserId", "correctionCategory",
    "correctionStartedAt", "beforeSnapshot", "createdAt", "updatedAt"
  ) VALUES (
    p_id, v_current."contractId", v_current."alunoId", v_current."professorId",
    v_current."sequenceNumber", v_current.code, v_current."assessmentDate", 'DRAFT',
    v_current."weightKg", v_current."tricepsMm", v_current."subscapularMm",
    v_current."suprailiacMm", v_current."abdominalMm", v_current."thighMm",
    v_current."protocolId", v_current."protocolCode", v_current."protocolVersion",
    v_current."anthropometryAssessmentId", v_current.notes, v_current."protocolSex",
    v_current."profileSexSnapshot", v_current."protocolSexSource",
    v_current."protocolSexConfirmedByUserId", v_current."protocolSexConfirmedAt",
    v_current."protocolSexOverrideReason",
    v_current."skinfoldCapacityWarningConfirmedByUserId",
    v_current."skinfoldCapacityWarningConfirmedAt", v_current.id,
    p_reason, p_actor_user_id, p_category, p_started_at,
    TO_JSONB(v_current), p_started_at, p_started_at
  ) RETURNING * INTO v_result;

  RETURN QUERY
  SELECT v_result.id, v_result."rootAssessmentId", v_result."revisionNumber", v_result.code;
END;
$$;

CREATE FUNCTION public.student_lifecycle_legacy_aluno_defaults() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."contractId" IS NULL AND NEW."professorId" IS NOT NULL THEN
    SELECT p."contractId" INTO NEW."contractId"
    FROM "Professor" p
    WHERE p."id" = NEW."professorId";
  END IF;

  IF NEW."status" = 'LEAD'
     AND NEW."userId" IS NOT NULL
     AND NEW."professorId" IS NOT NULL
     AND NEW."age" IS NOT NULL THEN
    NEW."status" := 'ACTIVE_STUDENT';
    NEW."activatedAt" := COALESCE(NEW."activatedAt", NEW."createdAt", CURRENT_TIMESTAMP);
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.touch_service_catalog_component_targets() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF TG_OP <> 'INSERT' THEN
    IF OLD."targetOptionId" IS NOT NULL THEN
      UPDATE "ServiceCommercialOption"
         SET "updatedAt" = clock_timestamp()
       WHERE "id" = OLD."targetOptionId"
         AND "contractId" = OLD."contractId";

      UPDATE "ServiceOption" service
         SET "updatedAt" = clock_timestamp()
        FROM "ServiceCommercialOption" option
       WHERE option."id" = OLD."targetOptionId"
         AND option."contractId" = OLD."contractId"
         AND service."id" = option."serviceId"
         AND service."contractId" = OLD."contractId";
    END IF;

    IF OLD."targetServiceId" IS NOT NULL THEN
      UPDATE "ServiceOption"
         SET "updatedAt" = clock_timestamp()
       WHERE "id" = OLD."targetServiceId"
         AND "contractId" = OLD."contractId";
    END IF;
  END IF;

  IF TG_OP <> 'DELETE' THEN
    IF NEW."targetOptionId" IS NOT NULL THEN
      UPDATE "ServiceCommercialOption"
         SET "updatedAt" = clock_timestamp()
       WHERE "id" = NEW."targetOptionId"
         AND "contractId" = NEW."contractId";

      UPDATE "ServiceOption" service
         SET "updatedAt" = clock_timestamp()
        FROM "ServiceCommercialOption" option
       WHERE option."id" = NEW."targetOptionId"
         AND option."contractId" = NEW."contractId"
         AND service."id" = option."serviceId"
         AND service."contractId" = NEW."contractId";
    END IF;

    IF NEW."targetServiceId" IS NOT NULL THEN
      UPDATE "ServiceOption"
         SET "updatedAt" = clock_timestamp()
       WHERE "id" = NEW."targetServiceId"
         AND "contractId" = NEW."contractId";
    END IF;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE FUNCTION public."validateAdipometryAssessmentState"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_previous "AdipometryAssessment"%ROWTYPE;
  v_actor_user_id TEXT;
  v_before JSONB;
  v_after JSONB;
  v_protocol_changed BOOLEAN;
  v_is_editable_correction BOOLEAN;
  v_is_completion_transition BOOLEAN;
BEGIN
  v_actor_user_id := "requireAdipometryActorUserId"(NEW."contractId", NEW."professorId");
  v_is_editable_correction := NEW."revisionNumber" > 1 AND (
    TG_OP = 'INSERT'
    OR (TG_OP = 'UPDATE' AND OLD.status = 'DRAFT')
  );
  v_is_completion_transition := NEW.status = 'COMPLETED' AND (
    TG_OP = 'INSERT'
    OR (TG_OP = 'UPDATE' AND OLD.status = 'DRAFT')
  );

  -- Aprovação contratual validada pelos guards independentes.
  

  IF NEW."rootAssessmentId" = NEW.id AND NEW."revisionNumber" <> 1 THEN
    RAISE EXCEPTION 'ADIPOMETRY_REVISION_ROOT_INVALID' USING ERRCODE = '23514';
  END IF;

  IF v_is_editable_correction THEN
    SELECT * INTO v_previous
    FROM "AdipometryAssessment"
    WHERE id = NEW."previousRevisionId"
    FOR UPDATE;

    IF NOT FOUND
       OR v_previous."contractId" <> NEW."contractId"
       OR v_previous."alunoId" <> NEW."alunoId"
       OR v_previous."rootAssessmentId" <> NEW."rootAssessmentId"
       OR v_previous."revisionStatus" <> 'FINALIZED'
       OR v_previous."correctedByAssessmentId" IS NOT NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_INVALID_CORRECTION_TARGET' USING ERRCODE = '23514';
    END IF;

    IF NEW."correctionAuthorUserId" IS DISTINCT FROM v_actor_user_id THEN
      RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_ACTOR_MISMATCH' USING ERRCODE = '42501';
    END IF;

    IF NULLIF(BTRIM(NEW."correctionReason"), '') IS NULL
       OR NEW."correctionCategory" IS NULL
       OR NEW."correctionStartedAt" IS NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_METADATA_REQUIRED' USING ERRCODE = '23514';
    END IF;

    IF NEW."beforeSnapshot" IS NULL THEN
      NEW."beforeSnapshot" := TO_JSONB(v_previous);
    END IF;

    v_protocol_changed :=
      NEW."protocolId" IS DISTINCT FROM v_previous."protocolId"
      OR NEW."protocolCode" IS DISTINCT FROM v_previous."protocolCode"
      OR NEW."protocolVersion" IS DISTINCT FROM v_previous."protocolVersion";

    IF v_is_completion_transition THEN
      IF v_protocol_changed AND (
        NEW."correctionCategory" <> 'PROTOCOL_SELECTION_ERROR'
        OR NEW."protocolChangeConfirmedByUserId" IS DISTINCT FROM v_actor_user_id
        OR NEW."protocolChangeConfirmedAt" IS NULL
      ) THEN
        RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_CHANGE_REQUIRES_EXPLICIT_CONFIRMATION'
          USING ERRCODE = '23514';
      END IF;

      IF NOT v_protocol_changed AND NEW."protocolChangeConfirmedByUserId" IS NOT NULL THEN
        RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_CHANGE_CONFIRMATION_WITHOUT_CHANGE'
          USING ERRCODE = '23514';
      END IF;

      NEW."revisionStatus" := 'FINALIZED';
      v_before := NEW."beforeSnapshot";
      v_after := TO_JSONB(NEW) - ARRAY['beforeSnapshot', 'afterSnapshot', 'changedFields'];
      NEW."afterSnapshot" := v_after;
      NEW."changedFields" := "adipometryChangedFields"(v_before, v_after);
      IF JSONB_ARRAY_LENGTH(NEW."changedFields") = 0 THEN
        RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_NO_CHANGES' USING ERRCODE = '23514';
      END IF;
    ELSIF NEW."revisionStatus" NOT IN ('DRAFT', 'CANCELLED') THEN
      RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_STATE_INVALID' USING ERRCODE = '23514';
    END IF;
  ELSIF NEW."revisionNumber" = 1 AND v_is_completion_transition THEN
    NEW."revisionStatus" := 'FINALIZED';
  ELSIF TG_OP = 'INSERT' AND NEW."revisionNumber" = 1 AND NEW.status = 'DRAFT' THEN
    NEW."revisionStatus" := 'DRAFT';
  END IF;

  IF TG_OP = 'INSERT' AND NEW."correctedByAssessmentId" IS NOT NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_LINK_IS_MANAGED' USING ERRCODE = '23514';
  END IF;

  IF TG_OP = 'UPDATE' AND OLD."revisionStatus" IN ('CANCELLED', 'SUPERSEDED', 'VOIDED') THEN
    RAISE EXCEPTION 'ADIPOMETRY_TERMINAL_REVISION_IMMUTABLE' USING ERRCODE = '55000';
  END IF;

  IF TG_OP = 'UPDATE'
     AND OLD."correctedByAssessmentId" IS DISTINCT FROM NEW."correctedByAssessmentId"
     AND NOT (
       OLD."revisionStatus" = 'FINALIZED'
       AND NEW."revisionStatus" = 'SUPERSEDED'
       AND OLD."correctedByAssessmentId" IS NULL
       AND NEW."correctedByAssessmentId" IS NOT NULL
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_CORRECTION_LINK_IS_MANAGED' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."validateAdipometryAuditEvent"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_table_owner TEXT;
BEGIN
  SELECT PG_GET_USERBYID(class.relowner)
    INTO v_table_owner
  FROM pg_class class
  WHERE class.oid = 'public."AdipometryAuditEvent"'::REGCLASS;

  IF CURRENT_USER IS DISTINCT FROM v_table_owner THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_INSERT_FORBIDDEN' USING ERRCODE = '42501';
  END IF;

  IF NOT (
    EXISTS (
      SELECT 1
      FROM "Professor" professor
      JOIN "User" actor ON actor."id" = professor."userId"
      WHERE professor."userId" = NEW."actorUserId"
        AND professor."contractId" = NEW."contractId"
        AND actor."isActive" = TRUE
    )
    OR EXISTS (
      SELECT 1
      FROM "ProfessionalActorMembership" membership
      JOIN "User" actor
        ON actor."id" = membership."userId"
      JOIN "CollaboratorFunctionOption" collaborator_function
        ON collaborator_function."id" = membership."collaboratorFunctionId"
       AND collaborator_function."contractId" = membership."contractId"
      WHERE membership."userId" = NEW."actorUserId"
        AND membership."contractId" = NEW."contractId"
        AND membership."isActive" = TRUE
        AND actor."isActive" = TRUE
        AND actor."type"::TEXT = 'professor'
        AND collaborator_function."isActive" = TRUE
    )
  ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_ACTOR_CROSS_TENANT_OR_INACTIVE'
      USING ERRCODE = '23514';
  END IF;

  IF NEW."action" = 'DRAFT_CREATED' AND NOT (
       NEW."beforeSnapshot" IS NULL
       AND NEW."afterSnapshot" ->> 'status' = 'DRAFT'
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_EVENT_INVALID' USING ERRCODE = '23514';
  ELSIF NEW."action" = 'DRAFT_UPDATED' AND NOT (
       NEW."beforeSnapshot" ->> 'status' = 'DRAFT'
       AND NEW."afterSnapshot" ->> 'status' = 'DRAFT'
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_EVENT_INVALID' USING ERRCODE = '23514';
  ELSIF NEW."action" = 'COMPLETED' AND NOT (
       NEW."afterSnapshot" ->> 'status' = 'COMPLETED'
       AND (NEW."beforeSnapshot" IS NULL OR NEW."beforeSnapshot" ->> 'status' = 'DRAFT')
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_EVENT_INVALID' USING ERRCODE = '23514';
  ELSIF NEW."action" = 'CORRECTION_CREATED' AND NOT (
       NEW."afterSnapshot" ->> 'status' = 'COMPLETED'
       AND NULLIF(BTRIM(NEW."afterSnapshot" ->> 'correctsAssessmentId'), '') IS NOT NULL
       AND NULLIF(BTRIM(NEW."reason"), '') IS NOT NULL
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_EVENT_INVALID' USING ERRCODE = '23514';
  ELSIF NEW."action" = 'CORRECTION_LINKED' AND NOT (
       NEW."beforeSnapshot" ->> 'status' = 'COMPLETED'
       AND NEW."afterSnapshot" ->> 'status' = 'COMPLETED'
       AND NEW."beforeSnapshot" -> 'correctedByAssessmentId' = 'null'::JSONB
       AND JSONB_TYPEOF(NEW."afterSnapshot" -> 'correctedByAssessmentId') = 'string'
       AND NULLIF(BTRIM(NEW."reason"), '') IS NOT NULL
     ) THEN
    RAISE EXCEPTION 'ADIPOMETRY_AUDIT_EVENT_INVALID' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."validateAdipometryCanonicalProtocolProfile"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_definition JSONB;
  v_profile JSONB;
  v_rule JSONB;
  v_mode TEXT;
  v_sex TEXT;
  v_maturation TEXT;
BEGIN
  IF NEW."status" <> 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  IF TG_OP = 'UPDATE' AND OLD."status" = 'COMPLETED' THEN
    RETURN NEW;
  END IF;

  SELECT approval."protocolDefinitionSnapshot"
    INTO v_definition
  FROM "AdipometryProtocolApproval" approval
  JOIN "AdipometryProtocol" protocol
    ON protocol."id" = approval."protocolId"
   AND protocol."code" = approval."protocolCode"
   AND protocol."version" = approval."protocolVersion"
  WHERE approval."contractId" = NEW."contractId"
    AND approval."protocolId" = NEW."protocolId"
    AND approval."protocolCode" = NEW."protocolCode"
    AND approval."protocolVersion" = NEW."protocolVersion"
    AND protocol."status" <> 'DISABLED';

  IF NOT FOUND
     OR NOT COALESCE("isValidAdipometryCanonicalPopulation"(v_definition), FALSE) THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROTOCOL_CANONICAL_PROFILE_INVALID' USING ERRCODE = '23514';
  END IF;

  IF JSONB_TYPEOF(NEW."calculationSnapshot" -> 'profileCriteria') IS DISTINCT FROM 'object' THEN
    RAISE EXCEPTION 'ADIPOMETRY_PROFILE_REQUIRED' USING ERRCODE = '23514';
  END IF;

  v_profile := NEW."calculationSnapshot" -> 'profileCriteria';
  v_sex := UPPER(BTRIM(COALESCE(v_profile ->> 'sex', '')));
  v_maturation := NULLIF(UPPER(BTRIM(COALESCE(v_profile ->> 'maturation', ''))), '');

  IF v_sex NOT IN ('MALE', 'FEMALE', 'OTHER') THEN
    RAISE EXCEPTION 'ADIPOMETRY_SEX_INVALID' USING ERRCODE = '23514';
  END IF;

  IF NOT ((v_definition #> '{population,sexCriteria}') @> JSONB_BUILD_ARRAY(v_sex)) THEN
    RAISE EXCEPTION 'ADIPOMETRY_SEX_NOT_APPLICABLE' USING ERRCODE = '23514';
  END IF;

  v_rule := v_definition #> '{population,maturationRule}';
  v_mode := v_rule ->> 'mode';

  IF v_mode = 'REQUIRED' THEN
    IF v_maturation IS NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_MATURATION_REQUIRED' USING ERRCODE = '23514';
    END IF;
    IF NOT ((v_rule -> 'allowedValues') @> JSONB_BUILD_ARRAY(v_maturation)) THEN
      RAISE EXCEPTION 'ADIPOMETRY_MATURATION_NOT_APPLICABLE' USING ERRCODE = '23514';
    END IF;
  ELSIF v_mode = 'NOT_REQUIRED' THEN
    IF v_maturation IS NOT NULL THEN
      RAISE EXCEPTION 'ADIPOMETRY_MATURATION_NOT_APPLICABLE' USING ERRCODE = '23514';
    END IF;
  ELSE
    RAISE EXCEPTION 'ADIPOMETRY_MATURATION_RULE_INVALID' USING ERRCODE = '23514';
  END IF;

  NEW."calculationSnapshot" := JSONB_SET(
    NEW."calculationSnapshot",
    '{profileCriteria,sex}',
    TO_JSONB(v_sex),
    TRUE
  );
  NEW."calculationSnapshot" := JSONB_SET(
    NEW."calculationSnapshot",
    '{profileCriteria,maturation}',
    CASE WHEN v_maturation IS NULL THEN 'null'::JSONB ELSE TO_JSONB(v_maturation) END,
    TRUE
  );

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."validateAdipometryResponsibleProfessor"() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  PERFORM "assertAdipometryResponsibleProfessorAvailable"(
    NEW."contractId",
    NEW."professorId"
  );
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_aluno_canonical_link() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  target_contract_id TEXT;
  target_canonical_id TEXT;
BEGIN
  IF NEW."canonicalAlunoId" IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT "contractId", "canonicalAlunoId"
  INTO target_contract_id, target_canonical_id
  FROM "Aluno"
  WHERE "id" = NEW."canonicalAlunoId";

  IF NOT FOUND OR target_contract_id <> NEW."contractId" THEN
    RAISE EXCEPTION 'canonical aluno must belong to the same contract'
      USING ERRCODE = '23503';
  END IF;

  IF target_canonical_id IS NOT NULL THEN
    RAISE EXCEPTION 'canonical aluno cannot itself be a resolved duplicate'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_collaborator_contract_document_party() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."origin" = 'ELECTRONIC' AND NOT EXISTS (
    SELECT 1 FROM "GeneratedContract" c
    WHERE c."id" = NEW."contractId"
      AND c."partyType" = 'COLLABORATOR'
      AND c."collaboratorId" = NEW."collaboratorId"
  ) THEN
    RAISE EXCEPTION 'Collaborator link and generated document party must match';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_consolidated_capacity_block_scope() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  assembly_contract TEXT;
  assembly_aluno TEXT;
  capacity_contract TEXT;
  capacity_aluno TEXT;
  resolved_capacity TEXT;
  resolved_version INTEGER;
  resolved_status TEXT;
BEGIN
  SELECT v."contractId", v."alunoId"
    INTO assembly_contract, assembly_aluno
  FROM "ConsolidatedPrescriptionVersion" v
  WHERE v."id" = NEW."assemblyVersionId";

  SELECT cv."contractId", cv."alunoId", cv."capacity", cv."version", cv."status"
    INTO capacity_contract, capacity_aluno, resolved_capacity, resolved_version, resolved_status
  FROM "CapacityPrescriptionVersion" cv
  WHERE cv."id" = NEW."capacityPrescriptionVersionId";

  IF assembly_contract IS NULL OR capacity_contract IS NULL
     OR NEW."contractId" <> assembly_contract OR NEW."alunoId" <> assembly_aluno
     OR capacity_contract <> assembly_contract OR capacity_aluno <> assembly_aluno THEN
    RAISE EXCEPTION 'capacity version outside consolidated assembly scope' USING ERRCODE = '23514';
  END IF;

  IF NEW."capacity" <> resolved_capacity
     OR NEW."capacityVersion" <> resolved_version
     OR NEW."capacityStatus" <> resolved_status THEN
    RAISE EXCEPTION 'capacity snapshot does not match canonical version' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_consolidated_data_ref_scope() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  assembly_contract TEXT;
BEGIN
  SELECT v."contractId" INTO assembly_contract
  FROM "ConsolidatedPrescriptionVersion" v
  WHERE v."id" = NEW."assemblyVersionId";

  IF assembly_contract IS NULL THEN
    RAISE EXCEPTION 'data reference outside consolidated version' USING ERRCODE = '23514';
  END IF;

  IF NEW."responsibleProfessorId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."responsibleProfessorId" AND p."contractId" = assembly_contract
  ) THEN
    RAISE EXCEPTION 'data reference professor outside contract' USING ERRCODE = '23514';
  END IF;

  IF NEW."role" = 'capacity_source' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM "ConsolidatedPrescriptionCapacityBlock" block
      JOIN "CapacityPrescriptionSource" source
        ON source."versionId" = block."capacityPrescriptionVersionId"
      WHERE block."assemblyVersionId" = NEW."assemblyVersionId"
        AND source."sourceType" = NEW."sourceType"
        AND source."sourceId" = NEW."sourceId"
        AND source."label" IS NOT DISTINCT FROM NEW."label"
        AND source."assessedAt" IS NOT DISTINCT FROM NEW."assessedAt"
        AND source."origin" IS NOT DISTINCT FROM NEW."origin"
        AND source."sourceVersion" IS NOT DISTINCT FROM NEW."sourceVersion"
        AND source."responsibleProfessorId" IS NOT DISTINCT FROM NEW."responsibleProfessorId"
    ) THEN
      RAISE EXCEPTION 'capacity_source must match a selected canonical capacity source'
        USING ERRCODE = '23514';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM "ConsolidatedPrescriptionDataRef" existing
      WHERE existing."assemblyVersionId" = NEW."assemblyVersionId"
        AND existing."role" = 'capacity_source'
        AND existing."sourceType" = NEW."sourceType"
        AND existing."sourceId" = NEW."sourceId"
        AND existing."sourceVersion" IS NOT DISTINCT FROM NEW."sourceVersion"
    ) THEN
      RAISE EXCEPTION 'capacity_source references are backend-owned and cannot be duplicated'
        USING ERRCODE = '23514';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_consolidated_operational_release_scope() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  source_row RECORD;
  released_row RECORD;
  plan_aluno TEXT;
  template_plan TEXT;
BEGIN
  SELECT "assemblyId", "contractId", "alunoId", "version", "status"
    INTO source_row
  FROM "ConsolidatedPrescriptionVersion"
  WHERE "id" = NEW."sourceAssemblyVersionId";

  SELECT "assemblyId", "contractId", "alunoId", "version", "status", "previousVersionId"
    INTO released_row
  FROM "ConsolidatedPrescriptionVersion"
  WHERE "id" = NEW."releasedAssemblyVersionId";

  IF source_row."assemblyId" IS NULL OR released_row."assemblyId" IS NULL
     OR source_row."assemblyId" <> NEW."assemblyId"
     OR released_row."assemblyId" <> NEW."assemblyId"
     OR source_row."contractId" <> NEW."contractId"
     OR released_row."contractId" <> NEW."contractId"
     OR source_row."alunoId" <> NEW."alunoId"
     OR released_row."alunoId" <> NEW."alunoId"
     OR source_row."version" <> NEW."sourceAssemblyVersion"
     OR released_row."version" <> NEW."releasedAssemblyVersion"
     OR source_row."status" <> 'approved'
     OR released_row."status" <> 'released'
     OR released_row."previousVersionId" <> NEW."sourceAssemblyVersionId" THEN
    RAISE EXCEPTION 'invalid consolidated operational release version chain' USING ERRCODE = '23514';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM "ConsolidatedPrescription" cp
    WHERE cp."id" = NEW."assemblyId"
      AND cp."contractId" = NEW."contractId"
      AND cp."alunoId" = NEW."alunoId"
  ) THEN
    RAISE EXCEPTION 'operational release outside consolidated assembly scope' USING ERRCODE = '23514';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM "Aluno" a
    WHERE a."id" = NEW."alunoId" AND a."contractId" = NEW."contractId"
  ) OR NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."releasedByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'operational release actor or aluno outside contract' USING ERRCODE = '23514';
  END IF;

  SELECT tp."alunoId" INTO plan_aluno
  FROM "TrainingPlan" tp
  JOIN "Aluno" a ON a."id" = tp."alunoId"
  JOIN "Professor" p ON p."id" = tp."professorId"
  WHERE tp."id" = NEW."trainingPlanId"
    AND a."contractId" = NEW."contractId"
    AND p."contractId" = NEW."contractId";
  IF plan_aluno IS NULL OR plan_aluno <> NEW."alunoId" THEN
    RAISE EXCEPTION 'operational release plan outside aluno scope' USING ERRCODE = '23514';
  END IF;

  SELECT wt."planId" INTO template_plan
  FROM "WorkoutTemplate" wt
  WHERE wt."id" = NEW."workoutTemplateId";
  IF template_plan IS NULL OR template_plan <> NEW."trainingPlanId" THEN
    RAISE EXCEPTION 'operational release template outside plan scope' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_consolidated_prescription_scope() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM "Aluno" a
    WHERE a."id" = NEW."alunoId" AND a."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'consolidated prescription aluno outside contract' USING ERRCODE = '23514';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."createdByProfessorId" AND p."contractId" = NEW."contractId"
  ) OR NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."updatedByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'consolidated prescription professor outside contract' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_consolidated_prescription_version_scope() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  parent_contract TEXT;
  parent_aluno TEXT;
BEGIN
  SELECT cp."contractId", cp."alunoId"
    INTO parent_contract, parent_aluno
  FROM "ConsolidatedPrescription" cp
  WHERE cp."id" = NEW."assemblyId";

  IF parent_contract IS NULL OR parent_contract <> NEW."contractId" OR parent_aluno <> NEW."alunoId" THEN
    RAISE EXCEPTION 'consolidated prescription version outside assembly scope' USING ERRCODE = '23514';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."responsibleProfessorId" AND p."contractId" = NEW."contractId"
  ) OR NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."createdByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'consolidated prescription version professor outside contract' USING ERRCODE = '23514';
  END IF;

  IF NEW."reviewedByProfessorId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "Professor" p WHERE p."id" = NEW."reviewedByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'review professor outside contract' USING ERRCODE = '23514';
  END IF;

  IF NEW."approvedByProfessorId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "Professor" p WHERE p."id" = NEW."approvedByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'approval professor outside contract' USING ERRCODE = '23514';
  END IF;

  IF NEW."blockedByProfessorId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "Professor" p WHERE p."id" = NEW."blockedByProfessorId" AND p."contractId" = NEW."contractId"
  ) THEN
    RAISE EXCEPTION 'blocking professor outside contract' USING ERRCODE = '23514';
  END IF;

  IF NEW."previousVersionId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "ConsolidatedPrescriptionVersion" pv
    WHERE pv."id" = NEW."previousVersionId" AND pv."assemblyId" = NEW."assemblyId"
  ) THEN
    RAISE EXCEPTION 'previous consolidated version outside assembly' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_generated_contract_party() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM "ContractTemplate" t
    WHERE t."id" = NEW."templateId"
      AND t."contractId" = NEW."companyContractId"
  ) THEN
    RAISE EXCEPTION 'Template and generated contract must belong to the same tenant';
  END IF;

  IF NEW."professorId" IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM "Professor" p
    WHERE p."id" = NEW."professorId"
      AND p."contractId" = NEW."companyContractId"
  ) THEN
    RAISE EXCEPTION 'Responsible professor and generated contract must belong to the same tenant';
  END IF;

  IF NEW."partyType" = 'STUDENT' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM "Aluno" a
      JOIN "Professor" p ON p."id" = a."professorId"
      WHERE a."id" = NEW."alunoId"
        AND p."contractId" = NEW."companyContractId"
    ) THEN
      RAISE EXCEPTION 'Student and generated contract must belong to the same tenant';
    END IF;
  ELSE
    IF NOT EXISTS (
      SELECT 1 FROM "Professor" p
      WHERE p."id" = NEW."collaboratorId"
        AND p."contractId" = NEW."companyContractId"
    ) THEN
      RAISE EXCEPTION 'Collaborator and generated contract must belong to the same tenant';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_professor_current_collaborator_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW."currentCollaboratorContractId" IS NULL THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM "CollaboratorContract" cc
    WHERE cc."id" = NEW."currentCollaboratorContractId"
      AND cc."collaboratorId" = NEW."id"
      AND cc."status" = 'active'::"CollaboratorContractStatus"
  ) THEN
    RAISE EXCEPTION 'Current collaborator contract must be active and belong to the same collaborator';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_student_contract_document_party() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM "GeneratedContract" c
    WHERE c."id" = NEW."contractId"
      AND c."partyType" = 'STUDENT'
      AND c."alunoId" = NEW."alunoId"
  ) THEN
    RAISE EXCEPTION 'Student link and generated document party must match';
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_student_parq_tenant() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE expected_contract TEXT;
DECLARE submission_aluno TEXT;
DECLARE submission_contract TEXT;
BEGIN
  SELECT "contractId" INTO expected_contract FROM "Aluno" WHERE "id" = NEW."alunoId";
  IF expected_contract IS NULL OR expected_contract <> NEW."contractId" THEN
    RAISE EXCEPTION 'PARQ_TENANT_MISMATCH';
  END IF;
  IF TG_TABLE_NAME = 'StudentParqProfessionalReview' THEN
    SELECT "alunoId", "contractId" INTO submission_aluno, submission_contract
    FROM "StudentParqSubmission" WHERE "id" = NEW."submissionId";
    IF submission_aluno IS NULL OR submission_aluno <> NEW."alunoId" OR submission_contract <> NEW."contractId" THEN
      RAISE EXCEPTION 'PARQ_SUBMISSION_SCOPE_MISMATCH';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

CREATE FUNCTION public.validate_workout_day_capacity_operational_block() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  source_row RECORD;
  target_contract TEXT;
  target_professor_contract TEXT;
  target_aluno TEXT;
BEGIN
  SELECT cpv."contractId", cpv."alunoId", cpv."capacity"::text AS "capacity", cpv."parameters"::jsonb AS "parameters"
    INTO source_row
  FROM "CapacityPrescriptionVersion" cpv
  WHERE cpv."id" = NEW."capacityPrescriptionVersionId";

  IF source_row."contractId" IS NULL
     OR source_row."capacity" <> NEW."capacity"
     OR source_row."parameters" ->> 'type' <> NEW."capacity"
     OR (source_row."parameters" -> NEW."capacity") IS DISTINCT FROM NEW."parameters" THEN
    RAISE EXCEPTION 'invalid structured operational capacity snapshot' USING ERRCODE = '23514';
  END IF;

  SELECT a."contractId", p."contractId", tp."alunoId"
    INTO target_contract, target_professor_contract, target_aluno
  FROM "WorkoutDay" wd
  JOIN "WorkoutTemplate" wt ON wt."id" = wd."templateId"
  JOIN "TrainingPlan" tp ON tp."id" = wt."planId"
  JOIN "Aluno" a ON a."id" = tp."alunoId"
  JOIN "Professor" p ON p."id" = tp."professorId"
  WHERE wd."id" = NEW."workoutDayId";

  IF target_contract IS NULL
     OR target_contract <> source_row."contractId"
     OR target_professor_contract <> source_row."contractId"
     OR target_aluno <> source_row."alunoId" THEN
    RAISE EXCEPTION 'structured operational capacity block outside aluno or contract scope' USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$$;

CREATE FUNCTION public."voidAdipometryAssessment"(p_assessment_id text, p_reason text, p_actor_user_id text, p_voided_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
  v_revision "AdipometryAssessment"%ROWTYPE;
BEGIN
  IF NULLIF(BTRIM(p_reason), '') IS NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_VOID_REASON_REQUIRED' USING ERRCODE = '23514';
  END IF;

  SELECT * INTO v_revision
  FROM "AdipometryAssessment"
  WHERE id = p_assessment_id
  FOR UPDATE;

  IF NOT FOUND
     OR v_revision."revisionStatus" <> 'FINALIZED'
     OR v_revision."correctedByAssessmentId" IS NOT NULL THEN
    RAISE EXCEPTION 'ADIPOMETRY_ASSESSMENT_NOT_VOIDABLE' USING ERRCODE = '23514';
  END IF;

  PERFORM SET_CONFIG('app.adipometry_actor_user_id', p_actor_user_id, TRUE);
  PERFORM "requireAdipometryActorUserId"(v_revision."contractId", v_revision."professorId");

  UPDATE "AdipometryAssessment"
  SET "revisionStatus" = 'VOIDED',
      "voidedAt" = p_voided_at,
      "voidedByUserId" = p_actor_user_id,
      "voidReason" = p_reason,
      "updatedAt" = p_voided_at
  WHERE id = p_assessment_id;
END;
$$;

CREATE FUNCTION public.with_financial_current_service(existing_responses jsonb, service_name text) RETURNS jsonb
    LANGUAGE plpgsql IMMUTABLE
    AS $$
DECLARE
  normalized_responses JSONB;
  normalized_financial JSONB;
BEGIN
  normalized_responses := CASE
    WHEN jsonb_typeof(COALESCE(existing_responses, '{}'::jsonb)) = 'object'
      THEN COALESCE(existing_responses, '{}'::jsonb)
    ELSE '{}'::jsonb
  END;
  normalized_financial := CASE
    WHEN jsonb_typeof(normalized_responses -> 'financial') = 'object'
      THEN normalized_responses -> 'financial'
    ELSE '{}'::jsonb
  END;

  RETURN jsonb_set(
    normalized_responses,
    '{financial}',
    jsonb_set(normalized_financial, '{currentService}', to_jsonb(service_name), true),
    true
  );
END;
$$;

CREATE FUNCTION public."adipometryChangedFields"(p_before jsonb, p_after jsonb) RETURNS jsonb
    LANGUAGE sql IMMUTABLE STRICT
    AS $$
  SELECT COALESCE(JSONB_AGG(field ORDER BY field), '[]'::JSONB)
  FROM (
    SELECT key AS field
    FROM JSONB_OBJECT_KEYS(
      COALESCE(p_before, '{}'::JSONB) || COALESCE(p_after, '{}'::JSONB)
    ) key
    WHERE key = ANY(ARRAY[
      'assessmentDate', 'weightKg', 'tricepsMm', 'subscapularMm',
      'suprailiacMm', 'abdominalMm', 'thighMm', 'protocolId',
      'protocolCode', 'protocolVersion', 'protocolSex', 'profileSexSnapshot',
      'protocolSexSource', 'protocolSexOverrideReason',
      'anthropometryAssessmentId', 'notes', 'skinfoldTotalMm',
      'bodyFatPercentage', 'fatMassKg', 'leanMassKg'
    ])
      AND COALESCE(p_before -> key, 'null'::JSONB)
          IS DISTINCT FROM COALESCE(p_after -> key, 'null'::JSONB)
  ) changed;
$$;

CREATE FUNCTION public."buildAdipometrySpecificationHash"(p_code text, p_version integer, p_reference text, p_definition_snapshot jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT ENCODE(
    SHA256(
      CONVERT_TO(
        "canonicalizeAdipometrySpecificationJson"(
          JSONB_BUILD_OBJECT(
            'code', p_code,
            'version', p_version,
            'reference', p_reference,
            'definitionSnapshot', p_definition_snapshot
          )
        ),
        'UTF8'
      )
    ),
    'hex'
  );
$$;

CREATE FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date date, p_actor_user_id text, p_created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP) RETURNS TABLE("assessmentId" text, "sequenceNumber" integer, code text)
    LANGUAGE sql
    AS $$
  SELECT * FROM "createAdipometryDraft"(
    p_id,
    p_contract_id,
    p_aluno_id,
    p_professor_id,
    p_assessment_date::TIMESTAMP(3),
    p_actor_user_id,
    p_created_at::TIMESTAMP(3)
  );
$$;

CREATE FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date timestamp with time zone, p_actor_user_id text, p_created_at timestamp with time zone) RETURNS TABLE("assessmentId" text, "sequenceNumber" integer, code text)
    LANGUAGE sql
    AS $$
  SELECT *
  FROM "createAdipometryDraft"(
    p_id,
    p_contract_id,
    p_aluno_id,
    p_professor_id,
    (p_assessment_date AT TIME ZONE 'UTC')::TIMESTAMP(3),
    p_actor_user_id,
    (p_created_at AT TIME ZONE 'UTC')::TIMESTAMP(3)
  );
$$;

CREATE FUNCTION public."hasExplicitAdipometryClinicalPermission"(p_contract_id text, p_professor_id text, p_block_key text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "Professor" professor
    JOIN "AccessPermission" permission
      ON permission."collaboratorFunctionId" = professor."collaboratorFunctionId"
    WHERE professor.id = p_professor_id
      AND professor."contractId" = p_contract_id
      AND permission."screenKey" = 'settings.contract'
      AND permission."blockKey" = p_block_key
      AND permission."canView" = TRUE
  );
$$;

CREATE FUNCTION public."isAdipometryProtocolSexConfirmerInContract"(p_user_id text, p_contract_id text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
      SELECT EXISTS (
        SELECT 1
        FROM "Professor" professor
        WHERE professor."userId" = p_user_id
          AND professor."contractId" = p_contract_id
      ) OR EXISTS (
        SELECT 1
        FROM "ProfessionalActorMembership" membership
        WHERE membership."userId" = p_user_id
          AND membership."contractId" = p_contract_id
      );
    $$;

CREATE FUNCTION public."isEligibleAdipometryResponsibilityActor"(p_contract_id text, p_user_id text, p_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "Professor" professor
    JOIN "User" app_user ON app_user.id = professor."userId"
    WHERE professor."contractId" = p_contract_id
      AND professor."userId" = p_user_id
      AND app_user."isActive" = TRUE
      AND (professor."dismissalDate" IS NULL OR professor."dismissalDate" > p_at)
      AND LOWER(COALESCE(professor."currentStatus", 'active')) NOT IN (
        'inactive', 'inativo', 'dismissed', 'desligado', 'terminated', 'encerrado'
      )
      AND EXISTS (
        SELECT 1
        FROM "AccessPermission" permission
        WHERE permission."collaboratorFunctionId" = professor."collaboratorFunctionId"
          AND permission."screenKey" = 'settings.contract'
          AND permission."blockKey" =
            'settings.contract.actions.manageClinicalTechnicalResponsibility'
          AND permission."canView" = TRUE
      )
  );
$$;

CREATE FUNCTION public.issue394_exercise_canonical_name(name text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT lower(btrim(regexp_replace(name, '[[:space:]]+', ' ', 'g')));
$$;

CREATE FUNCTION public.issue399_day_has_any_execution(day_id text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecution" x
    WHERE x."workoutDayId" = day_id
      AND x."status" <> 'not_started'
  ) OR EXISTS (
    SELECT 1
    FROM "WorkoutExecution" x
    JOIN "WorkoutExercise" e ON e."id" = x."workoutExerciseId"
    WHERE e."workoutDayId" = day_id
  );
$$;

CREATE FUNCTION public.issue399_exercise_has_any_execution(exercise_id text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecutionItem" x
    WHERE x."plannedUnitId" = exercise_id
  ) OR EXISTS (
    SELECT 1
    FROM "WorkoutExecution" x
    WHERE x."workoutExerciseId" = exercise_id
  );
$$;

CREATE FUNCTION public.issue399_template_has_any_execution(template_id text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "WorkoutSessionExecution" x
    JOIN "WorkoutDay" d ON d."id" = x."workoutDayId"
    WHERE d."templateId" = template_id
      AND x."status" <> 'not_started'
  ) OR EXISTS (
    SELECT 1
    FROM "WorkoutExecution" x
    JOIN "WorkoutExercise" e ON e."id" = x."workoutExerciseId"
    JOIN "WorkoutDay" d ON d."id" = e."workoutDayId"
    WHERE d."templateId" = template_id
  );
$$;

CREATE FUNCTION public.issue400_is_cyclic_category(category text) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT lower(regexp_replace(
    normalize(btrim(coalesce(category, ''), U&'\0009\000A\000B\000C\000D\0020\00A0\1680\2000\2001\2002\2003\2004\2005\2006\2007\2008\2009\200A\2028\2029\202F\205F\3000\FEFF'), NFD),
    '[' || chr(768) || '-' || chr(879) || ']', '', 'g'
  )) = 'ciclico';
$$;

CREATE FUNCTION public.issue582_editorial_content(row_data jsonb) RETURNS jsonb
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT COALESCE(jsonb_object_agg(key,value), '{}'::jsonb)
  FROM jsonb_each(row_data - ARRAY['id','contractId','createdAt','updatedAt','version','contentVersion',
    'systemDefault','curationStatus','createdByUserId','reviewedByUserId','reviewedAt','lastModifiedByUserId',
    'lastCurationAction','legacyGrandfathered','versionRootId','supersededAt'])
  WHERE value <> 'null'::jsonb AND value <> '""'::jsonb;
$$;

CREATE FUNCTION public.issue582_lock_version_candidate(candidate_id text) RETURNS void
    LANGUAGE sql
    AS $$
  SELECT pg_advisory_xact_lock(hashtext('issue582-exercise-source-proof'), hashtext(candidate_id))
$$;

CREATE FUNCTION public.issue582_no_unproven_pending_successors() RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT NOT EXISTS (
    SELECT 1 FROM "ExerciseLibrary" candidate
    WHERE candidate."versionRootId" IS NOT NULL AND candidate."curationStatus" IN ('draft', 'in_review')
      AND NOT EXISTS (
        SELECT 1 FROM "ExerciseLibraryVersionProvenance" proof WHERE proof."candidateId" = candidate."id"
      )
  )
$$;

CREATE FUNCTION public."startAdipometryCorrection"(p_id text, p_current_assessment_id text, p_category text, p_reason text, p_actor_user_id text, p_started_at timestamp with time zone) RETURNS TABLE("assessmentId" text, "rootAssessmentId" text, "revisionNumber" integer, code text)
    LANGUAGE sql
    AS $$
  SELECT *
  FROM "startAdipometryCorrection"(
    p_id,
    p_current_assessment_id,
    p_category,
    p_reason,
    p_actor_user_id,
    (p_started_at AT TIME ZONE 'UTC')::TIMESTAMP(3)
  );
$$;

CREATE FUNCTION public."isEligibleAdipometryClinicalResponsible"(p_contract_id text, p_professor_id text, p_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
    FROM "Professor" professor
    JOIN "User" app_user ON app_user.id = professor."userId"
    JOIN "Profile" profile ON profile."userId" = app_user.id
    WHERE professor.id = p_professor_id
      AND professor."contractId" = p_contract_id
      AND app_user."isActive" = TRUE
      AND NULLIF(BTRIM(profile.name), '') IS NOT NULL
      AND NULLIF(BTRIM(profile.cref), '') IS NOT NULL
      AND (professor."dismissalDate" IS NULL OR professor."dismissalDate" > p_at)
      AND LOWER(COALESCE(professor."currentStatus", 'active')) NOT IN (
        'inactive', 'inativo', 'dismissed', 'desligado', 'terminated', 'encerrado'
      )
      AND "hasExplicitAdipometryClinicalPermission"(
        p_contract_id,
        p_professor_id,
        'settings.contract.adipometryProtocolApproval'
      )
  );
$$;

CREATE FUNCTION public."isEligibleAdipometryClinicalDesignation"(p_contract_id text, p_professor_id text, p_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
      SELECT "isEligibleAdipometryClinicalResponsible"(
        p_contract_id,
        p_professor_id,
        p_at
      );
    $$;

CREATE VIEW public."AdipometryCurrentAssessment" AS
 SELECT id,
    "contractId",
    "alunoId",
    "professorId",
    "sequenceNumber",
    code,
    "assessmentDate",
    status,
    "weightKg",
    "tricepsMm",
    "subscapularMm",
    "suprailiacMm",
    "abdominalMm",
    "thighMm",
    "skinfoldTotalMm",
    "bodyFatPercentage",
    "fatMassKg",
    "leanMassKg",
    "protocolId",
    "protocolCode",
    "protocolVersion",
    "calculationSnapshot",
    "anthropometryAssessmentId",
    notes,
    "completedAt",
    "correctsAssessmentId",
    "correctedByAssessmentId",
    "correctionReason",
    "correctionAuthorUserId",
    "createdAt",
    "updatedAt",
    "protocolSex",
    "profileSexSnapshot",
    "protocolSexSource",
    "protocolSexConfirmedByUserId",
    "protocolSexConfirmedAt",
    "protocolSexOverrideReason",
    "skinfoldCapacityWarningConfirmedByUserId",
    "skinfoldCapacityWarningConfirmedAt",
    "revisionStatus",
    "rootAssessmentId",
    "revisionNumber",
    "previousRevisionId",
    "correctionCategory",
    "correctionStartedAt",
    "correctionCancelledAt",
    "correctionCancelledByUserId",
    "correctionCancellationReason",
    "protocolChangeConfirmedByUserId",
    "protocolChangeConfirmedAt",
    "voidedAt",
    "voidedByUserId",
    "voidReason",
    "beforeSnapshot",
    "afterSnapshot",
    "changedFields"
   FROM public."AdipometryAssessment" assessment
  WHERE (("revisionStatus" = 'FINALIZED'::text) AND ("correctedByAssessmentId" IS NULL));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_body_fat_range_check" CHECK ((("bodyFatPercentage" IS NULL) OR (("bodyFatPercentage" >= (0)::numeric) AND ("bodyFatPercentage" <= (100)::numeric))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_capacity_warning_confirmation_check" CHECK (((("skinfoldCapacityWarningConfirmedByUserId" IS NULL) AND ("skinfoldCapacityWarningConfirmedAt" IS NULL)) OR (("skinfoldCapacityWarningConfirmedByUserId" IS NOT NULL) AND ("skinfoldCapacityWarningConfirmedAt" IS NOT NULL))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_code_matches_sequence_check" CHECK ((code = public."formatAdipometryCode"("sequenceNumber")));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_completion_check" CHECK ((((status = 'DRAFT'::text) AND ("completedAt" IS NULL) AND ("skinfoldTotalMm" IS NULL) AND ("bodyFatPercentage" IS NULL) AND ("fatMassKg" IS NULL) AND ("leanMassKg" IS NULL) AND ("calculationSnapshot" IS NULL)) OR ((status = 'COMPLETED'::text) AND ("completedAt" IS NOT NULL) AND ("protocolId" IS NOT NULL) AND ("protocolCode" IS NOT NULL) AND ("protocolVersion" IS NOT NULL) AND ("weightKg" IS NOT NULL) AND ("protocolSex" = ANY (ARRAY['male'::text, 'female'::text])) AND ("profileSexSnapshot" IS NOT NULL) AND ("protocolSexSource" IS NOT NULL) AND ("protocolSexConfirmedByUserId" IS NOT NULL) AND ("protocolSexConfirmedAt" IS NOT NULL) AND ((("protocolSex" = 'male'::text) AND ("tricepsMm" IS NOT NULL) AND ("suprailiacMm" IS NOT NULL) AND ("abdominalMm" IS NOT NULL) AND (abs(("skinfoldTotalMm" - (("tricepsMm" + "suprailiacMm") + "abdominalMm"))) <= 0.0001)) OR (("protocolSex" = 'female'::text) AND ("subscapularMm" IS NOT NULL) AND ("suprailiacMm" IS NOT NULL) AND ("thighMm" IS NOT NULL) AND (abs(("skinfoldTotalMm" - (("subscapularMm" + "suprailiacMm") + "thighMm"))) <= 0.0001))) AND ("skinfoldTotalMm" IS NOT NULL) AND ("bodyFatPercentage" IS NOT NULL) AND ("fatMassKg" IS NOT NULL) AND ("leanMassKg" IS NOT NULL) AND (abs((("fatMassKg" + "leanMassKg") - "weightKg")) <= 0.02) AND ("calculationSnapshot" IS NOT NULL) AND (jsonb_typeof("calculationSnapshot") = 'object'::text))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_correction_cancellation_check" CHECK (((("revisionStatus" <> 'CANCELLED'::text) AND ("correctionCancelledAt" IS NULL) AND ("correctionCancelledByUserId" IS NULL) AND ("correctionCancellationReason" IS NULL)) OR (("revisionStatus" = 'CANCELLED'::text) AND ("revisionNumber" > 1) AND ("correctionCancelledAt" IS NOT NULL) AND ("correctionCancelledByUserId" IS NOT NULL) AND (NULLIF(btrim("correctionCancellationReason"), ''::text) IS NOT NULL))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_correction_category_check" CHECK ((("correctionCategory" IS NULL) OR ("correctionCategory" = ANY (ARRAY['DATA_ENTRY_ERROR'::text, 'MEASUREMENT_TRANSCRIPTION_ERROR'::text, 'EVALUATION_DATE_ERROR'::text, 'PROTOCOL_SEX_ERROR'::text, 'PROTOCOL_SELECTION_ERROR'::text, 'OTHER'::text]))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_correction_check" CHECK (((("revisionNumber" = 1) AND ("correctionReason" IS NULL) AND ("correctionAuthorUserId" IS NULL) AND ("correctionCategory" IS NULL) AND ("correctionStartedAt" IS NULL) AND ("beforeSnapshot" IS NULL) AND ("afterSnapshot" IS NULL) AND ("changedFields" IS NULL)) OR (("revisionNumber" > 1) AND (NULLIF(btrim("correctionReason"), ''::text) IS NOT NULL) AND ("correctionAuthorUserId" IS NOT NULL) AND ("correctionCategory" IS NOT NULL) AND ("correctionStartedAt" IS NOT NULL) AND (jsonb_typeof("beforeSnapshot") = 'object'::text) AND (("revisionStatus" = ANY (ARRAY['DRAFT'::text, 'CANCELLED'::text])) OR (("revisionStatus" = ANY (ARRAY['FINALIZED'::text, 'SUPERSEDED'::text, 'VOIDED'::text])) AND (jsonb_typeof("afterSnapshot") = 'object'::text) AND (jsonb_typeof("changedFields") = 'array'::text))))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_current_revision_check" CHECK (((("revisionStatus" = 'SUPERSEDED'::text) AND ("correctedByAssessmentId" IS NOT NULL)) OR (("revisionStatus" <> 'SUPERSEDED'::text) AND ("correctedByAssessmentId" IS NULL))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_profile_sex_snapshot_check" CHECK ((("profileSexSnapshot" IS NULL) OR ("profileSexSnapshot" = ANY (ARRAY['male'::text, 'female'::text, 'other'::text]))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_protocol_change_confirmation_check" CHECK (((("protocolChangeConfirmedByUserId" IS NULL) AND ("protocolChangeConfirmedAt" IS NULL)) OR (("protocolChangeConfirmedByUserId" IS NOT NULL) AND ("protocolChangeConfirmedAt" IS NOT NULL) AND ("correctionCategory" = 'PROTOCOL_SELECTION_ERROR'::text) AND ("revisionNumber" > 1))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_protocol_fields_check" CHECK (((("protocolId" IS NULL) AND ("protocolCode" IS NULL) AND ("protocolVersion" IS NULL)) OR (("protocolId" IS NOT NULL) AND (NULLIF(btrim("protocolCode"), ''::text) IS NOT NULL) AND ("protocolVersion" IS NOT NULL))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_protocol_sex_check" CHECK ((("protocolSex" IS NULL) OR ("protocolSex" = ANY (ARRAY['male'::text, 'female'::text]))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_protocol_sex_confirmation_check" CHECK (((("protocolSex" IS NULL) AND ("protocolSexSource" IS NULL) AND ("protocolSexConfirmedByUserId" IS NULL) AND ("protocolSexConfirmedAt" IS NULL) AND ("protocolSexOverrideReason" IS NULL)) OR (("protocolSex" IS NOT NULL) AND ("protocolSexSource" IS NOT NULL) AND ("protocolSexConfirmedByUserId" IS NOT NULL) AND ("protocolSexConfirmedAt" IS NOT NULL) AND (("protocolSexSource" <> 'professional_override'::text) OR (NULLIF(btrim("protocolSexOverrideReason"), ''::text) IS NOT NULL)))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_protocol_sex_source_check" CHECK ((("protocolSexSource" IS NULL) OR ("protocolSexSource" = ANY (ARRAY['profile'::text, 'professional_confirmation'::text, 'professional_override'::text]))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_revision_identity_check" CHECK (((("revisionNumber" = 1) AND ("rootAssessmentId" = id) AND ("previousRevisionId" IS NULL) AND ("correctsAssessmentId" IS NULL)) OR (("revisionNumber" > 1) AND ("rootAssessmentId" <> id) AND ("previousRevisionId" IS NOT NULL) AND ("correctsAssessmentId" = "previousRevisionId"))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_revision_number_check" CHECK (("revisionNumber" > 0));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_revision_operational_status_check" CHECK (((("revisionStatus" = ANY (ARRAY['DRAFT'::text, 'CANCELLED'::text])) AND (status = 'DRAFT'::text)) OR (("revisionStatus" = ANY (ARRAY['FINALIZED'::text, 'SUPERSEDED'::text, 'VOIDED'::text])) AND (status = 'COMPLETED'::text))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_revision_status_check" CHECK (("revisionStatus" = ANY (ARRAY['DRAFT'::text, 'FINALIZED'::text, 'SUPERSEDED'::text, 'CANCELLED'::text, 'VOIDED'::text])));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_sequence_check" CHECK (("sequenceNumber" > 0));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_skinfolds_positive_check" CHECK (((("tricepsMm" IS NULL) OR ("tricepsMm" > (0)::numeric)) AND (("subscapularMm" IS NULL) OR ("subscapularMm" > (0)::numeric)) AND (("suprailiacMm" IS NULL) OR ("suprailiacMm" > (0)::numeric)) AND (("abdominalMm" IS NULL) OR ("abdominalMm" > (0)::numeric)) AND (("thighMm" IS NULL) OR ("thighMm" > (0)::numeric))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_status_check" CHECK ((status = ANY (ARRAY['DRAFT'::text, 'COMPLETED'::text])));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_void_check" CHECK (((("revisionStatus" <> 'VOIDED'::text) AND ("voidedAt" IS NULL) AND ("voidedByUserId" IS NULL) AND ("voidReason" IS NULL)) OR (("revisionStatus" = 'VOIDED'::text) AND ("voidedAt" IS NOT NULL) AND ("voidedByUserId" IS NOT NULL) AND (NULLIF(btrim("voidReason"), ''::text) IS NOT NULL) AND ("correctedByAssessmentId" IS NULL))));

ALTER TABLE ONLY public."AdipometryAssessment" ADD CONSTRAINT "AdipometryAssessment_weight_positive_check" CHECK ((("weightKg" IS NULL) OR ("weightKg" > (0)::numeric)));

ALTER TABLE ONLY public."AdipometryAuditEvent" ADD CONSTRAINT "AdipometryAuditEvent_action_check" CHECK ((action = ANY (ARRAY['DRAFT_CREATED'::text, 'DRAFT_UPDATED'::text, 'COMPLETED'::text, 'CORRECTION_CREATED'::text, 'CORRECTION_LINKED'::text, 'CORRECTION_DRAFT_CREATED'::text, 'CORRECTION_DRAFT_UPDATED'::text, 'CORRECTION_FINALIZED'::text, 'CORRECTION_CANCELLED'::text, 'REVISION_SUPERSEDED'::text, 'PROTOCOL_CHANGE_CONFIRMED'::text, 'VOIDED'::text])));

ALTER TABLE ONLY public."AdipometryAuditEvent" ADD CONSTRAINT "AdipometryAuditEvent_reason_check" CHECK (((action <> ALL (ARRAY['CORRECTION_CREATED'::text, 'CORRECTION_LINKED'::text, 'CORRECTION_DRAFT_CREATED'::text, 'CORRECTION_FINALIZED'::text, 'CORRECTION_CANCELLED'::text, 'REVISION_SUPERSEDED'::text, 'VOIDED'::text])) OR (NULLIF(btrim(reason), ''::text) IS NOT NULL)));

ALTER TABLE ONLY public."AdipometryClinicalResponsibility" ADD CONSTRAINT "AdipometryClinicalResponsibility_domain_check" CHECK ((domain = 'ADIPOMETRY_CLINICAL_RESPONSIBLE'::text));

ALTER TABLE ONLY public."AdipometryClinicalResponsibility" ADD CONSTRAINT "AdipometryClinicalResponsibility_period_check" CHECK (((("effectiveTo" IS NULL) AND ("endedByUserId" IS NULL) AND ("endedAt" IS NULL) AND ("endReason" IS NULL)) OR (("effectiveTo" IS NOT NULL) AND ("endedByUserId" IS NOT NULL) AND ("endedAt" IS NOT NULL) AND (NULLIF(btrim("endReason"), ''::text) IS NOT NULL) AND ("effectiveTo" = "endedAt") AND ("effectiveTo" >= "effectiveFrom"))));

ALTER TABLE ONLY public."AdipometryProtocol" ADD CONSTRAINT "AdipometryProtocol_approval_check" CHECK (((status <> 'APPROVED'::text) OR (("approvedAt" IS NOT NULL) AND ("approvedByUserId" IS NOT NULL) AND (NULLIF(btrim(reference), ''::text) IS NOT NULL) AND public."isValidAdipometryProtocolDefinition"("definitionSnapshot", "approvedByUserId", "approvedAt") AND public."isValidAdipometryCanonicalPopulation"("definitionSnapshot"))));

ALTER TABLE ONLY public."AdipometryProtocol" ADD CONSTRAINT "AdipometryProtocol_identity_check" CHECK (((NULLIF(btrim(code), ''::text) IS NOT NULL) AND (version > 0) AND (NULLIF(btrim(name), ''::text) IS NOT NULL)));

ALTER TABLE ONLY public."AdipometryProtocol" ADD CONSTRAINT "AdipometryProtocol_status_check" CHECK ((status = ANY (ARRAY['DRAFT'::text, 'APPROVED'::text, 'DISABLED'::text])));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_cref_check" CHECK ((NULLIF(btrim("approvedByCrefSnapshot"), ''::text) IS NOT NULL));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_hash_check" CHECK (("approvedSpecificationHash" ~ '^[a-f0-9]{64}$'::text));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_name_check" CHECK ((NULLIF(btrim("approvedByNameSnapshot"), ''::text) IS NOT NULL));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_reference_snapshot_check" CHECK ((NULLIF(btrim("protocolReferenceSnapshot"), ''::text) IS NOT NULL));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_revocation_check" CHECK (((("revokedAt" IS NULL) AND ("revokedByProfessorId" IS NULL) AND ("revokedByUserId" IS NULL) AND ("revocationReason" IS NULL)) OR (("revokedAt" IS NOT NULL) AND ("revokedByProfessorId" IS NOT NULL) AND ("revokedByUserId" IS NOT NULL) AND (length(btrim("revocationReason")) >= 10) AND ("revokedAt" >= "approvedAt"))));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_statement_check" CHECK ((length(btrim("approvalStatement")) >= 30));

ALTER TABLE ONLY public."AdipometryProtocolApproval" ADD CONSTRAINT "AdipometryProtocolApproval_version_check" CHECK (("protocolVersion" > 0));

ALTER TABLE ONLY public."AdipometrySequence" ADD CONSTRAINT "AdipometrySequence_lastValue_check" CHECK (("lastValue" >= 0));

ALTER TABLE ONLY public."Aluno" ADD CONSTRAINT "Aluno_canonicalAlunoId_not_self_check" CHECK ((("canonicalAlunoId" IS NULL) OR ("canonicalAlunoId" <> id)));

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection" ADD CONSTRAINT "AnthropometryAssessmentCorrection_reason_check" CHECK ((length(btrim(reason)) > 0));

ALTER TABLE ONLY public."AnthropometryAssessmentLifecycle" ADD CONSTRAINT "AnthropometryAssessmentLifecycle_status_check" CHECK ((status = ANY (ARRAY['DRAFT'::text, 'COMPLETED'::text])));

ALTER TABLE ONLY public."AnthropometrySegmentCompletionRequirement" ADD CONSTRAINT "AnthropometrySegmentCompletionRequirement_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."CapacityPlanningCycle" ADD CONSTRAINT "CapacityPlanningCycle_level_check" CHECK ((level = ANY (ARRAY['macro'::text, 'meso'::text, 'micro'::text])));

ALTER TABLE ONLY public."CapacityPlanningCycle" ADD CONSTRAINT "CapacityPlanningCycle_status_check" CHECK ((status = ANY (ARRAY['planned'::text, 'active'::text, 'adjusting'::text, 'suspended'::text, 'finished'::text])));

ALTER TABLE ONLY public."CapacityPlanningCycle" ADD CONSTRAINT "CapacityPlanningCycle_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."CapacityPrescription" ADD CONSTRAINT "CapacityPrescription_capacity_check" CHECK ((capacity = ANY (ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text])));

ALTER TABLE ONLY public."CapacityPrescription" ADD CONSTRAINT "CapacityPrescription_currentVersion_check" CHECK (("currentVersion" >= 0));

ALTER TABLE ONLY public."CapacityPrescription" ADD CONSTRAINT "CapacityPrescription_no_direct_workout_check" CHECK (("publishesTodayWorkout" = false));

ALTER TABLE ONLY public."CapacityPrescription" ADD CONSTRAINT "CapacityPrescription_status_check" CHECK ((status = ANY (ARRAY['planned'::text, 'active'::text, 'adjusting'::text, 'suspended'::text, 'finished'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionAlertRecord" ADD CONSTRAINT "CapacityPrescriptionAlertRecord_severity_check" CHECK ((severity = ANY (ARRAY['info'::text, 'warning'::text, 'critical'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionParameterSet" ADD CONSTRAINT "CapacityPrescriptionParameterSet_capacity_check" CHECK ((capacity = ANY (ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionParameterSet" ADD CONSTRAINT "CapacityPrescriptionParameterSet_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."CapacityPrescriptionSource" ADD CONSTRAINT "CapacityPrescriptionSource_type_check" CHECK (("sourceType" = ANY (ARRAY['prontuario_goal'::text, 'prontuario_alert'::text, 'physical_assessment'::text, 'anthropometry'::text, 'adipometry'::text, 'bioimpedance'::text, 'ultrasound'::text, 'ventilometry'::text, 'flexibility_assessment'::text, 'student_preference'::text, 'professor_note'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionVersion" ADD CONSTRAINT "CapacityPrescriptionVersion_capacity_check" CHECK ((capacity = ANY (ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionVersion" ADD CONSTRAINT "CapacityPrescriptionVersion_no_direct_workout_check" CHECK (("publishesTodayWorkout" = false));

ALTER TABLE ONLY public."CapacityPrescriptionVersion" ADD CONSTRAINT "CapacityPrescriptionVersion_status_check" CHECK ((status = ANY (ARRAY['planned'::text, 'active'::text, 'adjusting'::text, 'suspended'::text, 'finished'::text])));

ALTER TABLE ONLY public."CapacityPrescriptionVersion" ADD CONSTRAINT "CapacityPrescriptionVersion_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."CapacityTechnicalCatalogItem" ADD CONSTRAINT "CapacityTechnicalCatalogItem_category_check" CHECK ((category = ANY (ARRAY['environment'::text, 'muscle_group'::text, 'acronym'::text, 'cyclic_stimulus'::text, 'method'::text, 'exercise'::text, 'microcycle_load'::text, 'articulation'::text, 'training_split'::text, 'repetition_zone'::text])));

ALTER TABLE ONLY public."CapacityTechnicalCatalogItem" ADD CONSTRAINT "CapacityTechnicalCatalogItem_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."CollaboratorContract" ADD CONSTRAINT "CollaboratorContract_origin_shape_check" CHECK ((((origin = 'ELECTRONIC'::public."ContractLinkOrigin") AND ("contractId" IS NOT NULL) AND ("legacyDocumentUrl" IS NULL) AND ("legacySourceKey" IS NULL)) OR ((origin = 'LEGACY_PDF'::public."ContractLinkOrigin") AND ("contractId" IS NULL) AND ("legacyDocumentUrl" IS NOT NULL) AND ("legacySourceKey" IS NOT NULL) AND (status = 'legacy'::public."CollaboratorContractStatus")) OR ((origin = 'LEGACY_DECLARATION'::public."ContractLinkOrigin") AND ("contractId" IS NULL) AND ("legacyDocumentUrl" IS NULL) AND ("legacySourceKey" IS NOT NULL) AND (status = 'legacy'::public."CollaboratorContractStatus"))));

ALTER TABLE ONLY public."ConsolidatedPrescription" ADD CONSTRAINT "ConsolidatedPrescription_currentVersion_check" CHECK (("currentVersion" >= 1));

ALTER TABLE ONLY public."ConsolidatedPrescription" ADD CONSTRAINT "ConsolidatedPrescription_status_check" CHECK (("currentStatus" = ANY (ARRAY['draft'::text, 'ready_for_review'::text, 'approved'::text, 'released'::text, 'blocked'::text, 'archived'::text])));

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock" ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_capacity_check" CHECK ((capacity = ANY (ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text])));

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock" ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_position_check" CHECK (("position" >= 0));

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock" ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_status_check" CHECK (("capacityStatus" = ANY (ARRAY['planned'::text, 'active'::text, 'adjusting'::text, 'suspended'::text, 'finished'::text])));

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock" ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_version_check" CHECK (("capacityVersion" >= 1));

ALTER TABLE ONLY public."ConsolidatedPrescriptionDataRef" ADD CONSTRAINT "ConsolidatedPrescriptionDataRef_role_check" CHECK ((role = ANY (ARRAY['capacity_source'::text, 'assessment'::text, 'routine'::text, 'manual_observation'::text, 'exercise_substitution'::text])));

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease" ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_releasedVersion_chec" CHECK (("releasedAssemblyVersion" > "sourceAssemblyVersion"));

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease" ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_sourceVersion_check" CHECK (("sourceAssemblyVersion" >= 1));

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion" ADD CONSTRAINT "ConsolidatedPrescriptionVersion_status_check" CHECK ((status = ANY (ARRAY['draft'::text, 'ready_for_review'::text, 'approved'::text, 'released'::text, 'blocked'::text, 'archived'::text])));

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion" ADD CONSTRAINT "ConsolidatedPrescriptionVersion_version_check" CHECK ((version >= 1));

ALTER TABLE ONLY public."ExerciseLibrary" ADD CONSTRAINT "ExerciseLibrary_contentVersion_positive" CHECK (("contentVersion" > 0));

ALTER TABLE ONLY public."ExerciseLibrary" ADD CONSTRAINT "ExerciseLibrary_superseded_inactive" CHECK ((("supersededAt" IS NULL) OR ("curationStatus" = 'inactive'::public."ExerciseCurationStatus")));

ALTER TABLE ONLY public."ExerciseLibrary" ADD CONSTRAINT "ExerciseLibrary_version_check" CHECK ((version > 0));

ALTER TABLE ONLY public."ExerciseLibraryVersionProvenance" ADD CONSTRAINT "ExerciseLibraryVersionProvenance_revision" CHECK ((("candidateId" <> "sourceId") AND ("sourceExpectedVersion" > 0)));

ALTER TABLE ONLY public."GeneratedContract" ADD CONSTRAINT "GeneratedContract_exactly_one_party_check" CHECK (((("partyType" = 'STUDENT'::public."ContractPartyType") AND ("alunoId" IS NOT NULL) AND ("collaboratorId" IS NULL)) OR (("partyType" = 'COLLABORATOR'::public."ContractPartyType") AND ("alunoId" IS NULL) AND ("collaboratorId" IS NOT NULL))));

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization" ADD CONSTRAINT "PreRegistrationGuardianAuthorization_independent_validation_che" CHECK (((status <> 'ACTIVE'::text) OR ((relationship IS NOT NULL) AND (btrim(relationship) <> ''::text) AND ("validatedAt" IS NOT NULL) AND ("validatedByUserId" IS NOT NULL) AND ("validatedByUserId" <> "guardianUserId"))));

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization" ADD CONSTRAINT "PreRegistrationGuardianAuthorization_purpose_check" CHECK ((purpose = 'PRE_REGISTRATION'::text));

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization" ADD CONSTRAINT "PreRegistrationGuardianAuthorization_status_check" CHECK ((status = ANY (ARRAY['PENDING'::text, 'ACTIVE'::text, 'REVOKED'::text])));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_availableMinutes_check" CHECK ((("availableMinutes" IS NULL) OR ("availableMinutes" >= 0)));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_fatigue_check" CHECK (((fatigue IS NULL) OR ((fatigue >= 0) AND (fatigue <= 10))));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_motivation_check" CHECK (((motivation IS NULL) OR ((motivation >= 0) AND (motivation <= 10))));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_painLevel_check" CHECK ((("painLevel" IS NULL) OR ("painLevel" >= 0)));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_psr_check" CHECK (((psr IS NULL) OR ((psr >= 0) AND (psr <= 10))));

ALTER TABLE ONLY public."PreWorkoutCheckIn" ADD CONSTRAINT "PreWorkoutCheckIn_sleepQuality_check" CHECK ((("sleepQuality" IS NULL) OR (("sleepQuality" >= 0) AND ("sleepQuality" <= 10))));

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification" ADD CONSTRAINT "ProntuarioGoalCapacityClassification_capacities_check" CHECK ((capacities <@ ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text]));

ALTER TABLE ONLY public."ServiceCommercialOption" ADD CONSTRAINT "ServiceCommercialOption_displayOrder_check" CHECK (("displayOrder" >= 0));

ALTER TABLE ONLY public."ServiceCommercialOption" ADD CONSTRAINT "ServiceCommercialOption_priceType_check" CHECK (("priceType" = ANY (ARRAY['fixed'::text, 'free'::text, 'on_request'::text])));

ALTER TABLE ONLY public."ServiceCommercialOption" ADD CONSTRAINT "ServiceCommercialOption_price_check" CHECK (((("priceType" = 'fixed'::text) AND ("priceAmount" IS NOT NULL) AND ("priceAmount" > (0)::numeric)) OR (("priceType" = ANY (ARRAY['free'::text, 'on_request'::text])) AND ("priceAmount" IS NULL))));

ALTER TABLE ONLY public."ServiceCommercialOption" ADD CONSTRAINT "ServiceCommercialOption_quantity_check" CHECK (((quantity IS NULL) OR (quantity > (0)::numeric)));

ALTER TABLE ONLY public."ServiceCommercialOption" ADD CONSTRAINT "ServiceCommercialOption_validity_check" CHECK ((("validUntil" IS NULL) OR ("validFrom" IS NULL) OR ("validUntil" >= "validFrom")));

ALTER TABLE ONLY public."ServiceOption" ADD CONSTRAINT "ServiceOption_category_check" CHECK ((category = ANY (ARRAY['assessment'::text, 'individual_service'::text, 'combined_plan'::text])));

ALTER TABLE ONLY public."ServiceOption" ADD CONSTRAINT "ServiceOption_displayOrder_check" CHECK (("displayOrder" >= 0));

ALTER TABLE ONLY public."ServicePlanComponent" ADD CONSTRAINT "ServicePlanComponent_displayOrder_check" CHECK (("displayOrder" >= 0));

ALTER TABLE ONLY public."ServicePlanComponent" ADD CONSTRAINT "ServicePlanComponent_quantity_check" CHECK (((quantity IS NULL) OR (quantity > (0)::numeric)));

ALTER TABLE ONLY public."ServicePlanComponent" ADD CONSTRAINT "ServicePlanComponent_self_check" CHECK ((("targetServiceId" IS NULL) OR ("targetServiceId" <> "planServiceId")));

ALTER TABLE ONLY public."ServicePlanComponent" ADD CONSTRAINT "ServicePlanComponent_target_check" CHECK (((("targetServiceId" IS NOT NULL) AND ("targetOptionId" IS NULL)) OR (("targetServiceId" IS NULL) AND ("targetOptionId" IS NOT NULL))));

ALTER TABLE ONLY public."ServicePresentationItem" ADD CONSTRAINT "ServicePresentationItem_displayOrder_check" CHECK (("displayOrder" >= 0));

ALTER TABLE ONLY public."ServicePresentationItem" ADD CONSTRAINT "ServicePresentationItem_text_check" CHECK ((length(TRIM(BOTH FROM text)) > 0));

ALTER TABLE ONLY public."StudentHealthIntake" ADD CONSTRAINT "StudentHealthIntake_currentStep_check" CHECK (("currentStep" = ANY (ARRAY['CONSENT'::text, 'HEALTH_HISTORY'::text, 'MEDICATIONS'::text, 'INJURIES'::text, 'ACTIVITY'::text, 'REVIEW'::text])));

ALTER TABLE ONLY public."StudentHealthIntake" ADD CONSTRAINT "StudentHealthIntake_respondentRole_check" CHECK ((("respondentRole" IS NULL) OR ("respondentRole" = ANY (ARRAY['STUDENT'::text, 'GUARDIAN'::text, 'PROFESSIONAL'::text, 'SYSTEM'::text]))));

ALTER TABLE ONLY public."StudentOnboardingProcess" ADD CONSTRAINT "StudentOnboardingProcess_claimRole_check" CHECK (("claimRole" = ANY (ARRAY['STUDENT'::text, 'GUARDIAN'::text])));

ALTER TABLE ONLY public."StudentOnboardingProcess" ADD CONSTRAINT "StudentOnboardingProcess_currentStep_check" CHECK (("currentStep" = ANY (ARRAY['IDENTIFICATION'::text, 'CONTACT'::text, 'ADDRESS'::text, 'GUARDIAN'::text, 'PRIVACY'::text])));

ALTER TABLE ONLY public."StudentOnboardingProcess" ADD CONSTRAINT "StudentOnboardingProcess_parqConsentState_check" CHECK (((("parqConsentNoticeVersion" IS NULL) AND ("parqConsentAcceptedAt" IS NULL) AND ("parqConsentAcceptedByUserId" IS NULL) AND ("parqConsentRevokedAt" IS NULL) AND ("parqConsentRevokedByUserId" IS NULL)) OR (("parqConsentNoticeVersion" IS NOT NULL) AND ("parqConsentAcceptedAt" IS NOT NULL) AND ("parqConsentAcceptedByUserId" IS NOT NULL) AND ((("parqConsentRevokedAt" IS NULL) AND ("parqConsentRevokedByUserId" IS NULL)) OR (("parqConsentRevokedAt" IS NOT NULL) AND ("parqConsentRevokedByUserId" IS NOT NULL))))));

ALTER TABLE ONLY public."StudentOnboardingProcess" ADD CONSTRAINT "StudentOnboardingProcess_parqConsentVersion_check" CHECK (("parqConsentVersion" >= 1));

ALTER TABLE ONLY public."StudentParqDraft" ADD CONSTRAINT "StudentParqDraft_catalog_check" CHECK (("catalogVersion" = 'parq-2026-01'::text));

ALTER TABLE ONLY public."StudentParqDraft" ADD CONSTRAINT "StudentParqDraft_version_check" CHECK ((version >= 1));

ALTER TABLE ONLY public."StudentParqLegacyRecord" ADD CONSTRAINT "StudentParqLegacyRecord_status_check" CHECK (("migrationStatus" = ANY (ARRAY['IMPORTABLE'::text, 'IMPORTED'::text, 'DUPLICATE_EQUIVALENT'::text, 'DIVERGENT'::text, 'INCOMPATIBLE'::text])));

ALTER TABLE ONLY public."StudentParqProfessionalReview" ADD CONSTRAINT "StudentParqProfessionalReview_positiveCount_check" CHECK (("positiveCount" > 0));

ALTER TABLE ONLY public."StudentParqProfessionalReview" ADD CONSTRAINT "StudentParqProfessionalReview_review_state_check" CHECK ((((status = 'PENDING'::text) AND ("reviewedAt" IS NULL) AND ("reviewedByProfessorId" IS NULL)) OR ((status = 'REVIEWED'::text) AND ("reviewedAt" IS NOT NULL) AND ("reviewedByProfessorId" IS NOT NULL))));

ALTER TABLE ONLY public."StudentParqProfessionalReview" ADD CONSTRAINT "StudentParqProfessionalReview_status_check" CHECK ((status = ANY (ARRAY['PENDING'::text, 'REVIEWED'::text])));

ALTER TABLE ONLY public."StudentParqSubmission" ADD CONSTRAINT "StudentParqSubmission_positiveCount_check" CHECK (("positiveCount" >= 0));

ALTER TABLE ONLY public."WorkoutCyclicStage" ADD CONSTRAINT "WorkoutCyclicStage_shape_check" CHECK (((("position" >= 1) AND ("position" <= 40)) AND (kind = ANY (ARRAY['warmup'::text, 'work'::text, 'recovery'::text, 'cooldown'::text, 'repeat'::text])) AND ((notes IS NULL) OR (char_length(notes) <= 500)) AND (((kind = 'repeat'::text) AND ("repeatCount" IS NOT NULL) AND (("repeatCount" >= 2) AND ("repeatCount" <= 100)) AND ("durationUnit" IS NULL) AND ("durationValue" IS NULL) AND ("targetKind" IS NULL) AND ("targetValue" IS NULL) AND ("targetMin" IS NULL) AND ("targetMax" IS NULL) AND ("inclinePercent" IS NULL) AND ("cadenceSpm" IS NULL)) OR ((kind <> 'repeat'::text) AND ("repeatCount" IS NULL) AND ("durationUnit" IS NOT NULL) AND ("durationUnit" = ANY (ARRAY['seconds'::text, 'meters'::text])) AND ("durationValue" IS NOT NULL) AND ("durationValue" > (0)::double precision) AND ("durationValue" <= (
CASE
    WHEN ("durationUnit" = 'seconds'::text) THEN 86400
    ELSE 1000000
END)::double precision) AND (("inclinePercent" IS NULL) OR (("inclinePercent" >= ('-30'::integer)::double precision) AND ("inclinePercent" <= (30)::double precision))) AND (("cadenceSpm" IS NULL) OR (("cadenceSpm" >= 1) AND ("cadenceSpm" <= 300))) AND ((("targetKind" IS NULL) AND ("targetValue" IS NULL) AND ("targetMin" IS NULL) AND ("targetMax" IS NULL)) OR (("targetKind" IS NOT NULL) AND ("targetKind" = ANY (ARRAY['pace_min_per_km'::text, 'speed_kmh'::text, 'heart_rate_bpm'::text, 'zone'::text, 'pse'::text])) AND (("targetValue" IS NOT NULL) OR ("targetMin" IS NOT NULL) OR ("targetMax" IS NOT NULL)) AND (("targetValue" IS NULL) OR (("targetMin" IS NULL) AND ("targetMax" IS NULL))) AND (("targetMin" IS NULL) OR ("targetMax" IS NULL) OR ("targetMin" <= "targetMax")) AND (("targetValue" IS NULL) OR (("targetValue" >= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 0.01
    WHEN 'speed_kmh'::text THEN 0.01
    WHEN 'heart_rate_bpm'::text THEN (30)::numeric
    WHEN 'zone'::text THEN (1)::numeric
    ELSE (0)::numeric
END)::double precision) AND ("targetValue" <= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 60
    WHEN 'speed_kmh'::text THEN 100
    WHEN 'heart_rate_bpm'::text THEN 250
    WHEN 'zone'::text THEN 5
    ELSE 10
END)::double precision))) AND (("targetMin" IS NULL) OR (("targetMin" >= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 0.01
    WHEN 'speed_kmh'::text THEN 0.01
    WHEN 'heart_rate_bpm'::text THEN (30)::numeric
    WHEN 'zone'::text THEN (1)::numeric
    ELSE (0)::numeric
END)::double precision) AND ("targetMin" <= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 60
    WHEN 'speed_kmh'::text THEN 100
    WHEN 'heart_rate_bpm'::text THEN 250
    WHEN 'zone'::text THEN 5
    ELSE 10
END)::double precision))) AND (("targetMax" IS NULL) OR (("targetMax" >= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 0.01
    WHEN 'speed_kmh'::text THEN 0.01
    WHEN 'heart_rate_bpm'::text THEN (30)::numeric
    WHEN 'zone'::text THEN (1)::numeric
    ELSE (0)::numeric
END)::double precision) AND ("targetMax" <= (
CASE "targetKind"
    WHEN 'pace_min_per_km'::text THEN 60
    WHEN 'speed_kmh'::text THEN 100
    WHEN 'heart_rate_bpm'::text THEN 250
    WHEN 'zone'::text THEN 5
    ELSE 10
END)::double precision))) AND (("targetKind" <> ALL (ARRAY['zone'::text, 'heart_rate_bpm'::text])) OR ((("targetValue" IS NULL) OR ("targetValue" = floor("targetValue"))) AND (("targetMin" IS NULL) OR ("targetMin" = floor("targetMin"))) AND (("targetMax" IS NULL) OR ("targetMax" = floor("targetMax")))))))))));

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock" ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_capacity_check" CHECK ((capacity = ANY (ARRAY['flexibility'::text, 'balance'::text])));

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock" ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_contractVersion_check" CHECK (("contractVersion" = 1));

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock" ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_parameters_check" CHECK ((jsonb_typeof(parameters) = 'object'::text));

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock" ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_capacity_check" CHECK ((capacity = 'cyclic'::text));

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock" ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_contractVersion_check" CHECK (("contractVersion" = 1));

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock" ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_parameters_check" CHECK ((jsonb_typeof(parameters) = 'object'::text));

ALTER TABLE ONLY public."WorkoutExerciseBlock" ADD CONSTRAINT "WorkoutExerciseBlock_kind_check" CHECK ((kind = ANY (ARRAY['aquecimento'::text, 'principal'::text, 'tecnica'::text, 'complementar'::text, 'finalizacao'::text])));

ALTER TABLE ONLY public."WorkoutExerciseBlock" ADD CONSTRAINT "WorkoutExerciseBlock_position_check" CHECK ((("position" > 0) AND ("position" <= 12)));

ALTER TABLE ONLY public."WorkoutExercisePlannedSet" ADD CONSTRAINT "WorkoutExercisePlannedSet_effort_check" CHECK ((((rir IS NULL) OR ((rir >= (0)::double precision) AND (rir <= (10)::double precision))) AND ((rpe IS NULL) OR ((rpe >= (0)::double precision) AND (rpe <= (10)::double precision)))));

ALTER TABLE ONLY public."WorkoutExercisePlannedSet" ADD CONSTRAINT "WorkoutExercisePlannedSet_load_check" CHECK (((("loadKg" IS NULL) OR (("loadKg" >= (0)::double precision) AND ("loadKg" <= (99999)::double precision))) AND (("loadPercent" IS NULL) OR (("loadPercent" >= (0)::double precision) AND ("loadPercent" <= (999)::double precision)))));

ALTER TABLE ONLY public."WorkoutExercisePlannedSet" ADD CONSTRAINT "WorkoutExercisePlannedSet_position_check" CHECK ((("position" > 0) AND ("position" <= 30)));

ALTER TABLE ONLY public."WorkoutExercisePlannedSet" ADD CONSTRAINT "WorkoutExercisePlannedSet_reps_check" CHECK (((("repsMin" IS NULL) OR ("repsMin" >= 0)) AND (("repsMax" IS NULL) OR ("repsMax" >= 0)) AND (("repsMin" IS NULL) OR ("repsMax" IS NULL) OR ("repsMin" <= "repsMax"))));

ALTER TABLE ONLY public."WorkoutExercisePlannedSet" ADD CONSTRAINT "WorkoutExercisePlannedSet_rest_check" CHECK ((("restSec" IS NULL) OR (("restSec" >= 0) AND ("restSec" <= 86400))));

ALTER TABLE ONLY public."WorkoutReleasedExerciseSnapshot" ADD CONSTRAINT "WorkoutReleasedExerciseSnapshot_name_check" CHECK ((jsonb_typeof((catalog -> 'name'::text)) = 'string'::text));

ALTER TABLE ONLY public."WorkoutResistanceGroup" ADD CONSTRAINT "WorkoutResistanceGroup_shape_check" CHECK (((("position" >= 1) AND ("position" <= 30)) AND (kind = ANY (ARRAY['superserie'::text, 'bi_set'::text, 'tri_set'::text, 'circuito'::text, 'bloco_tecnico'::text, 'mobilidade'::text, 'finalizacao'::text])) AND ((rounds IS NULL) OR ((rounds >= 1) AND (rounds <= 100))) AND (("restBetweenExercisesSec" IS NULL) OR (("restBetweenExercisesSec" >= 0) AND ("restBetweenExercisesSec" <= 86400))) AND (("restBetweenRoundsSec" IS NULL) OR (("restBetweenRoundsSec" >= 0) AND ("restBetweenRoundsSec" <= 86400))) AND ((notes IS NULL) OR (char_length(notes) <= 500))));

ALTER TABLE ONLY public."WorkoutResistanceGroupMember" ADD CONSTRAINT "WorkoutResistanceGroupMember_position_check" CHECK ((("position" >= 1) AND ("position" <= 20)));

ALTER TABLE ONLY public."WorkoutSessionExecution" ADD CONSTRAINT "Issue401_snapshot_session_check" CHECK ((("plannedSnapshot" IS NULL) OR ((jsonb_typeof("plannedSnapshot") = 'object'::text) AND COALESCE((("plannedSnapshot" ->> 'id'::text) = "workoutDayId"), false) AND COALESCE((jsonb_typeof(("plannedSnapshot" -> 'cyclicStages'::text)) = 'array'::text), false) AND COALESCE((jsonb_typeof(("plannedSnapshot" -> 'exercises'::text)) = 'array'::text), false) AND COALESCE((jsonb_typeof(("plannedSnapshot" -> 'resistanceGroups'::text)) = 'array'::text), false))));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_outcome_check" CHECK ((outcome = ANY (ARRAY['full'::text, 'partial'::text, 'substituted'::text, 'not_performed'::text])));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_rest_check" CHECK ((("restSec" IS NULL) OR (("restSec" >= 0) AND ("restSec" <= 86400))));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_rir_check" CHECK (((rir IS NULL) OR ((rir >= (0)::double precision) AND (rir <= (30)::double precision))));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_rpe_check" CHECK (((rpe IS NULL) OR ((rpe >= (0)::double precision) AND (rpe <= (10)::double precision))));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_substitution_check" CHECK (((outcome <> 'substituted'::text) OR (NULLIF(btrim("substitutionNote"), ''::text) IS NOT NULL)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "Issue401_item_tempo_check" CHECK (((tempo IS NULL) OR (char_length(tempo) <= 80)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_distanceKm_check" CHECK ((("distanceKm" IS NULL) OR ("distanceKm" >= (0)::double precision)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_durationSec_check" CHECK ((("durationSec" IS NULL) OR ("durationSec" >= 0)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_heartRateBpm_check" CHECK ((("heartRateBpm" IS NULL) OR (("heartRateBpm" >= 0) AND ("heartRateBpm" <= 260))));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_loadKg_check" CHECK ((("loadKg" IS NULL) OR ("loadKg" >= (0)::double precision)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_repetitions_check" CHECK (((repetitions IS NULL) OR (repetitions >= 0)));

ALTER TABLE ONLY public."WorkoutSessionExecutionItem" ADD CONSTRAINT "WorkoutSessionExecutionItem_setNumber_check" CHECK (("setNumber" >= 0));

ALTER TABLE ONLY public."WorkoutSessionResistanceRest" ADD CONSTRAINT "WorkoutSessionResistanceRest_values_check" CHECK ((("plannedSeconds" > 0) AND ("extensionSeconds" >= 0) AND ("pausedDurationMs" >= 0) AND ("targetEndsAt" >= "startedAt") AND (((status = 'active'::public."WorkoutResistanceRestStatus") AND ("endedAt" IS NULL) AND ("elapsedMs" IS NULL)) OR ((status <> 'active'::public."WorkoutResistanceRestStatus") AND ("endedAt" IS NOT NULL) AND ("elapsedMs" >= 0)))));

ALTER TABLE ONLY public."WorkoutSubstitution" ADD CONSTRAINT "WorkoutSubstitution_actor_required" CHECK ((length(btrim("actorUserId")) > 0));

ALTER TABLE ONLY public."WorkoutSubstitution" ADD CONSTRAINT "WorkoutSubstitution_distinct_units" CHECK (("originalUnitId" <> "replacementUnitId"));

ALTER TABLE ONLY public."WorkoutSubstitution" ADD CONSTRAINT "WorkoutSubstitution_reason_required" CHECK ((length(btrim(reason)) > 0));

ALTER TABLE ONLY public."WorkoutSubstitution" ADD CONSTRAINT "WorkoutSubstitution_review_coherent" CHECK ((((status = 'pending_review'::public."WorkoutSubstitutionStatus") AND ("reviewedByUserId" IS NULL) AND ("reviewedAt" IS NULL)) OR ((status = ANY (ARRAY['approved'::public."WorkoutSubstitutionStatus", 'rejected'::public."WorkoutSubstitutionStatus"])) AND ("reviewedByUserId" IS NOT NULL) AND ("reviewedAt" IS NOT NULL))));

ALTER TABLE public."ExerciseLibrary"
    ADD CONSTRAINT "ExerciseLibrary_approved_curated_guard" CHECK ((("curationStatus" <> 'approved'::public."ExerciseCurationStatus") OR ("legacyGrandfathered" = true) OR (("systemDefault" = true) AND (COALESCE(btrim(name), ''::text) <> ''::text) AND ("lastCurationAction" = ANY (ARRAY['system_defaults_install'::text, 'system_defaults_approval'::text, 'system_defaults_repair'::text]))) OR ((COALESCE(btrim(name), ''::text) <> ''::text) AND (COALESCE(btrim(category), ''::text) <> ''::text) AND COALESCE((capacity = ANY (ARRAY['resisted'::text, 'flexibility'::text, 'cyclic'::text, 'balance'::text])), false) AND (COALESCE(cardinality(instructions), 0) > 0) AND ("reviewedByUserId" IS NOT NULL) AND ("reviewedAt" IS NOT NULL) AND (NOT ("lastCurationAction" IS DISTINCT FROM 'approve'::text)) AND ((COALESCE(btrim("videoUrl", '	
                  　﻿'::text), ''::text) = ''::text) OR ((COALESCE(btrim("mediaOrigin", '	
                  　﻿'::text), ''::text) <> ''::text) AND ((("mediaOrigin" COLLATE "C") = 'Própria'::text) OR (COALESCE(btrim("mediaLicense", '	
                  　﻿'::text), ''::text) <> ''::text))))))) NOT VALID;

ALTER TABLE public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "Issue401_item_negative_measurement_check" CHECK (((outcome IS DISTINCT FROM 'not_performed'::text) OR ((rir IS NULL) AND (rpe IS NULL) AND (tempo IS NULL) AND ("restSec" IS NULL) AND ("loadKg" IS NULL) AND (repetitions IS NULL) AND ("durationSec" IS NULL) AND ("distanceKm" IS NULL) AND (pace IS NULL) AND ("heartRateBpm" IS NULL) AND ("heartRateZone" IS NULL)))) NOT VALID;

ALTER TABLE public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_substituted_link_required" CHECK ((((NOT (outcome IS DISTINCT FROM 'substituted'::text)) AND ("substitutionId" IS NOT NULL)) OR ((outcome IS DISTINCT FROM 'substituted'::text) AND ("substitutionId" IS NULL)))) NOT VALID;

ALTER TABLE ONLY public."AccessPermission"
    ADD CONSTRAINT "AccessPermission_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_id_contractId_alunoId_key" UNIQUE (id, "contractId", "alunoId");

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_id_contractId_key" UNIQUE (id, "contractId");

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometryAuditEvent"
    ADD CONSTRAINT "AdipometryAuditEvent_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometryClinicalResponsibility"
    ADD CONSTRAINT "AdipometryClinicalResponsibility_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometryProtocol"
    ADD CONSTRAINT "AdipometryProtocol_id_code_version_key" UNIQUE (id, code, version);

ALTER TABLE ONLY public."AdipometryProtocol"
    ADD CONSTRAINT "AdipometryProtocol_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AdipometrySequence"
    ADD CONSTRAINT "AdipometrySequence_pkey" PRIMARY KEY ("contractId", "alunoId");

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AlunoAssessmentPlanItem"
    ADD CONSTRAINT "AlunoAssessmentPlanItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AlunoIntakeForm"
    ADD CONSTRAINT "AlunoIntakeForm_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AlunoProfileReviewSettings"
    ADD CONSTRAINT "AlunoProfileReviewSettings_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_id_contractId_key" UNIQUE (id, "contractId");

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AnthropometryAssessmentLifecycle"
    ADD CONSTRAINT "AnthropometryAssessmentLifecycle_pkey" PRIMARY KEY ("assessmentId");

ALTER TABLE ONLY public."AnthropometryAssessmentValue"
    ADD CONSTRAINT "AnthropometryAssessmentValue_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_id_contractId_alunoId_key" UNIQUE (id, "contractId", "alunoId");

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_id_contractId_key" UNIQUE (id, "contractId");

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AnthropometryObservation"
    ADD CONSTRAINT "AnthropometryObservation_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AnthropometrySegmentCompletionRequirement"
    ADD CONSTRAINT "AnthropometrySegmentCompletionRequirement_pkey" PRIMARY KEY ("segmentId");

ALTER TABLE ONLY public."AnthropometrySegment"
    ADD CONSTRAINT "AnthropometrySegment_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AssessmentAuditLog"
    ADD CONSTRAINT "AssessmentAuditLog_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AssessmentType"
    ADD CONSTRAINT "AssessmentType_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Assessment"
    ADD CONSTRAINT "Assessment_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Athlete_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Bank"
    ADD CONSTRAINT "Bank_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPlanningCycle"
    ADD CONSTRAINT "CapacityPlanningCycle_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescriptionAlertRecord"
    ADD CONSTRAINT "CapacityPrescriptionAlertRecord_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescriptionGoalLink"
    ADD CONSTRAINT "CapacityPrescriptionGoalLink_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescriptionParameterSet"
    ADD CONSTRAINT "CapacityPrescriptionParameterSet_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescriptionSource"
    ADD CONSTRAINT "CapacityPrescriptionSource_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescriptionVersion"
    ADD CONSTRAINT "CapacityPrescriptionVersion_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityPrescription"
    ADD CONSTRAINT "CapacityPrescription_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CapacityTechnicalCatalogItem"
    ADD CONSTRAINT "CapacityTechnicalCatalogItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CollaboratorContract"
    ADD CONSTRAINT "CollaboratorContract_contractId_key" UNIQUE ("contractId");

ALTER TABLE ONLY public."CollaboratorContract"
    ADD CONSTRAINT "CollaboratorContract_legacySourceKey_key" UNIQUE ("legacySourceKey");

ALTER TABLE ONLY public."CollaboratorContract"
    ADD CONSTRAINT "CollaboratorContract_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CollaboratorFunctionOption"
    ADD CONSTRAINT "CollaboratorFunctionOption_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock"
    ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ConsolidatedPrescriptionDataRef"
    ADD CONSTRAINT "ConsolidatedPrescriptionDataRef_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ConsolidatedPrescription"
    ADD CONSTRAINT "ConsolidatedPrescription_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ContractAuditLog"
    ADD CONSTRAINT "ContractAuditLog_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ContractDataCloneLog"
    ADD CONSTRAINT "ContractDataCloneLog_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ContractSignature"
    ADD CONSTRAINT "ContractSignature_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ContractTemplateClause"
    ADD CONSTRAINT "ContractTemplateClause_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ContractTemplate"
    ADD CONSTRAINT "ContractTemplate_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Contract"
    ADD CONSTRAINT "Contract_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."CyclicStimulus"
    ADD CONSTRAINT "CyclicStimulus_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProfessorAvailability"
    ADD CONSTRAINT "EducatorAvailability_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Educator_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ExerciseLibraryRevision"
    ADD CONSTRAINT "ExerciseLibraryRevision_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ExerciseLibraryVersionProvenance"
    ADD CONSTRAINT "ExerciseLibraryVersionProvenance_pkey" PRIMARY KEY ("candidateId");

ALTER TABLE ONLY public."ExerciseLibrary"
    ADD CONSTRAINT "ExerciseLibrary_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."FixedScheduleSlot"
    ADD CONSTRAINT "FixedScheduleSlot_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."HourlyRateLevel"
    ADD CONSTRAINT "HourlyRateLevel_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Integration"
    ADD CONSTRAINT "Integration_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Macrocycle"
    ADD CONSTRAINT "Macrocycle_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Macronutrients"
    ADD CONSTRAINT "Macronutrients_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Mesocycle"
    ADD CONSTRAINT "Mesocycle_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Microcycle"
    ADD CONSTRAINT "Microcycle_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."NotificationPreferences"
    ADD CONSTRAINT "NotificationPreferences_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Notification"
    ADD CONSTRAINT "Notification_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."NutritionPlan"
    ADD CONSTRAINT "NutritionPlan_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."NutritionWeekly"
    ADD CONSTRAINT "NutritionWeekly_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Payment"
    ADD CONSTRAINT "Payment_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PeriodizationMatrix"
    ADD CONSTRAINT "PeriodizationMatrix_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PeriodizationTemplate"
    ADD CONSTRAINT "PeriodizationTemplate_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PostWorkoutFeedbackOperation"
    ADD CONSTRAINT "PostWorkoutFeedbackOperation_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PostWorkoutFeedbackRevision"
    ADD CONSTRAINT "PostWorkoutFeedbackRevision_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PreRegistrationInviteEvent"
    ADD CONSTRAINT "PreRegistrationInviteEvent_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PreRegistrationInvite"
    ADD CONSTRAINT "PreRegistrationInvite_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PreWorkoutCheckInOperation"
    ADD CONSTRAINT "PreWorkoutCheckInOperation_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."PreWorkoutCheckIn"
    ADD CONSTRAINT "PreWorkoutCheckIn_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProfessionalActorMembership"
    ADD CONSTRAINT "ProfessionalActorMembership_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProfessionalActorMembership"
    ADD CONSTRAINT "ProfessionalActorMembership_userId_key" UNIQUE ("userId");

ALTER TABLE ONLY public."ProfessorManualItem"
    ADD CONSTRAINT "ProfessorManualItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Professor_id_contractId_key" UNIQUE (id, "contractId");

ALTER TABLE ONLY public."ProfileReviewPolicy"
    ADD CONSTRAINT "ProfileReviewPolicy_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Profile"
    ADD CONSTRAINT "Profile_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProgressMetric"
    ADD CONSTRAINT "ProgressMetric_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioActivityHistory"
    ADD CONSTRAINT "ProntuarioActivityHistory_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioAnamnesisFollowUp"
    ADD CONSTRAINT "ProntuarioAnamnesisFollowUp_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioDiscomfortEntry"
    ADD CONSTRAINT "ProntuarioDiscomfortEntry_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioDiscomfortSnapshot"
    ADD CONSTRAINT "ProntuarioDiscomfortSnapshot_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification"
    ADD CONSTRAINT "ProntuarioGoalCapacityClassification_pkey" PRIMARY KEY ("goalId");

ALTER TABLE ONLY public."ProntuarioGoal"
    ADD CONSTRAINT "ProntuarioGoal_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioHistoryEvent"
    ADD CONSTRAINT "ProntuarioHistoryEvent_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioMedicationProcedure"
    ADD CONSTRAINT "ProntuarioMedicationProcedure_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioPainCase"
    ADD CONSTRAINT "ProntuarioPainCase_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioPainFollowUp"
    ADD CONSTRAINT "ProntuarioPainFollowUp_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ProntuarioRecord"
    ADD CONSTRAINT "ProntuarioRecord_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ResistedStimulus"
    ADD CONSTRAINT "ResistedStimulus_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ServiceCommercialOption"
    ADD CONSTRAINT "ServiceCommercialOption_contractId_code_key" UNIQUE ("contractId", code);

ALTER TABLE ONLY public."ServiceCommercialOption"
    ADD CONSTRAINT "ServiceCommercialOption_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ServiceOption"
    ADD CONSTRAINT "ServiceOption_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ServicePlanComponent"
    ADD CONSTRAINT "ServicePlanComponent_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."ServicePresentationItem"
    ADD CONSTRAINT "ServicePresentationItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentAssessmentMeasurement"
    ADD CONSTRAINT "StudentAssessmentMeasurement_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentAssessmentRecord"
    ADD CONSTRAINT "StudentAssessmentRecord_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentContract"
    ADD CONSTRAINT "StudentContract_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."AlunoExerciseProgress"
    ADD CONSTRAINT "StudentExerciseProgress_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentExternalAccount"
    ADD CONSTRAINT "StudentExternalAccount_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentExternalActivity"
    ADD CONSTRAINT "StudentExternalActivity_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentFinancialProfile"
    ADD CONSTRAINT "StudentFinancialProfile_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentHealthIntakeRevision"
    ADD CONSTRAINT "StudentHealthIntakeRevision_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentHealthIntake"
    ADD CONSTRAINT "StudentHealthIntake_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentLifecycleEvent"
    ADD CONSTRAINT "StudentLifecycleEvent_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_parqSubmissionId_key" UNIQUE ("parqSubmissionId");

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentParqDraft"
    ADD CONSTRAINT "StudentParqDraft_alunoId_key" UNIQUE ("alunoId");

ALTER TABLE ONLY public."StudentParqDraft"
    ADD CONSTRAINT "StudentParqDraft_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentParqLegacyRecord"
    ADD CONSTRAINT "StudentParqLegacyRecord_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentParqLegacyRecord"
    ADD CONSTRAINT "StudentParqLegacyRecord_source_key" UNIQUE ("sourceType", "sourceId");

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_submissionId_key" UNIQUE ("submissionId");

ALTER TABLE ONLY public."StudentParqSubmission"
    ADD CONSTRAINT "StudentParqSubmission_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentProfileAuditLog"
    ADD CONSTRAINT "StudentProfileAuditLog_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentProfileReview"
    ADD CONSTRAINT "StudentProfileReview_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."StudentProfile"
    ADD CONSTRAINT "StudentProfile_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."SubjectiveScaleItem"
    ADD CONSTRAINT "SubjectiveScaleItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."Subscription"
    ADD CONSTRAINT "Subscription_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."TrainingExecution"
    ADD CONSTRAINT "TrainingExecution_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."TrainingLibrary"
    ADD CONSTRAINT "TrainingLibrary_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."TrainingParameter"
    ADD CONSTRAINT "TrainingParameter_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."TrainingPlan"
    ADD CONSTRAINT "TrainingPlan_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."TrainingSpace"
    ADD CONSTRAINT "TrainingSpace_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."User"
    ADD CONSTRAINT "User_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutCyclicStage"
    ADD CONSTRAINT "WorkoutCyclicStage_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutDay"
    ADD CONSTRAINT "WorkoutDay_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutExecution"
    ADD CONSTRAINT "WorkoutExecution_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutExerciseBlock"
    ADD CONSTRAINT "WorkoutExerciseBlock_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutExercisePlannedSet"
    ADD CONSTRAINT "WorkoutExercisePlannedSet_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutExercise"
    ADD CONSTRAINT "WorkoutExercise_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutReleasedExerciseSnapshot"
    ADD CONSTRAINT "WorkoutReleasedExerciseSnapshot_pkey" PRIMARY KEY ("workoutExerciseId");

ALTER TABLE ONLY public."WorkoutResistanceGroupMember"
    ADD CONSTRAINT "WorkoutResistanceGroupMember_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutResistanceGroup"
    ADD CONSTRAINT "WorkoutResistanceGroup_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSessionExecutionOperation"
    ADD CONSTRAINT "WorkoutSessionExecutionOperation_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSessionExecution"
    ADD CONSTRAINT "WorkoutSessionExecution_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSessionPauseInterval"
    ADD CONSTRAINT "WorkoutSessionPauseInterval_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSessionResistanceRest"
    ADD CONSTRAINT "WorkoutSessionResistanceRest_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutSubstitution"
    ADD CONSTRAINT "WorkoutSubstitution_pkey" PRIMARY KEY (id);

ALTER TABLE ONLY public."WorkoutTemplate"
    ADD CONSTRAINT "WorkoutTemplate_pkey" PRIMARY KEY (id);

CREATE INDEX "AccessPermission_collaboratorFunctionId_idx" ON public."AccessPermission" USING btree ("collaboratorFunctionId");

CREATE UNIQUE INDEX "AccessPermission_collaboratorFunctionId_screenKey_blockKey_key" ON public."AccessPermission" USING btree ("collaboratorFunctionId", "screenKey", "blockKey");

CREATE INDEX "AccessPermission_screenKey_idx" ON public."AccessPermission" USING btree ("screenKey");

CREATE INDEX "AdipometryAssessment_contractId_alunoId_assessmentDate_idx" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", "assessmentDate" DESC);

CREATE INDEX "AdipometryAssessment_contractId_alunoId_code_idx" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", code);

CREATE UNIQUE INDEX "AdipometryAssessment_contractId_alunoId_code_key" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", code) WHERE ("revisionNumber" = 1);

CREATE INDEX "AdipometryAssessment_contractId_alunoId_sequenceNumber_idx" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", "sequenceNumber");

CREATE UNIQUE INDEX "AdipometryAssessment_contractId_alunoId_sequenceNumber_key" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", "sequenceNumber") WHERE ("revisionNumber" = 1);

CREATE INDEX "AdipometryAssessment_contractId_status_idx" ON public."AdipometryAssessment" USING btree ("contractId", status);

CREATE UNIQUE INDEX "AdipometryAssessment_correctedByAssessmentId_key" ON public."AdipometryAssessment" USING btree ("correctedByAssessmentId") WHERE ("correctedByAssessmentId" IS NOT NULL);

CREATE UNIQUE INDEX "AdipometryAssessment_one_finalized_successor_key" ON public."AdipometryAssessment" USING btree ("previousRevisionId") WHERE ("revisionStatus" = 'FINALIZED'::text);

CREATE UNIQUE INDEX "AdipometryAssessment_one_open_correction_key" ON public."AdipometryAssessment" USING btree ("rootAssessmentId") WHERE (("revisionStatus" = 'DRAFT'::text) AND ("revisionNumber" > 1));

CREATE INDEX "AdipometryAssessment_professorId_idx" ON public."AdipometryAssessment" USING btree ("professorId");

CREATE INDEX "AdipometryAssessment_protocolCode_protocolVersion_idx" ON public."AdipometryAssessment" USING btree ("protocolCode", "protocolVersion");

CREATE INDEX "AdipometryAssessment_revision_history_idx" ON public."AdipometryAssessment" USING btree ("contractId", "alunoId", "rootAssessmentId", "revisionNumber" DESC);

CREATE INDEX "AdipometryAssessment_revision_status_idx" ON public."AdipometryAssessment" USING btree ("contractId", "revisionStatus", "assessmentDate" DESC);

CREATE UNIQUE INDEX "AdipometryAssessment_root_revision_key" ON public."AdipometryAssessment" USING btree ("rootAssessmentId", "revisionNumber");

CREATE INDEX "AdipometryAuditEvent_actorUserId_idx" ON public."AdipometryAuditEvent" USING btree ("actorUserId");

CREATE INDEX "AdipometryAuditEvent_contractId_assessmentId_createdAt_idx" ON public."AdipometryAuditEvent" USING btree ("contractId", "assessmentId", "createdAt" DESC);

CREATE UNIQUE INDEX "AdipometryClinicalResponsibility_active_key" ON public."AdipometryClinicalResponsibility" USING btree ("contractId", domain) WHERE ("effectiveTo" IS NULL);

CREATE INDEX "AdipometryClinicalResponsibility_contract_history_idx" ON public."AdipometryClinicalResponsibility" USING btree ("contractId", domain, "effectiveFrom" DESC);

CREATE UNIQUE INDEX "AdipometryClinicalResponsibility_id_contractId_key" ON public."AdipometryClinicalResponsibility" USING btree (id, "contractId");

CREATE INDEX "AdipometryClinicalResponsibility_professor_idx" ON public."AdipometryClinicalResponsibility" USING btree ("professorId", "effectiveFrom" DESC);

CREATE INDEX "AdipometryProtocolApproval_contract_approvedAt_idx" ON public."AdipometryProtocolApproval" USING btree ("contractId", "approvedAt" DESC);

CREATE UNIQUE INDEX "AdipometryProtocolApproval_contract_protocol_key" ON public."AdipometryProtocolApproval" USING btree ("contractId", "protocolId", "protocolCode", "protocolVersion") WHERE ("revokedAt" IS NULL);

CREATE INDEX "AdipometryProtocolApproval_contract_revokedAt_idx" ON public."AdipometryProtocolApproval" USING btree ("contractId", "revokedAt" DESC) WHERE ("revokedAt" IS NOT NULL);

CREATE INDEX "AdipometryProtocolApproval_responsibility_idx" ON public."AdipometryProtocolApproval" USING btree ("responsibilityId");

CREATE UNIQUE INDEX "AdipometryProtocol_code_version_key" ON public."AdipometryProtocol" USING btree (code, version);

CREATE INDEX "AdipometryProtocol_status_idx" ON public."AdipometryProtocol" USING btree (status);

CREATE UNIQUE INDEX "AdptAssess_corrected_by_contract_aluno_key" ON public."AdipometryAssessment" USING btree ("correctedByAssessmentId", "contractId", "alunoId");

CREATE INDEX "AdptAssess_corrects_contract_aluno_idx" ON public."AdipometryAssessment" USING btree ("correctsAssessmentId", "contractId", "alunoId");

CREATE INDEX "AgendaBooking_athleteId_bookingDate_idx" ON public."AgendaBooking" USING btree ("alunoId", "bookingDate");

CREATE INDEX "AgendaBooking_contractId_bookingDate_idx" ON public."AgendaBooking" USING btree ("contractId", "bookingDate");

CREATE INDEX "AgendaBooking_educatorId_bookingDate_idx" ON public."AgendaBooking" USING btree ("professorId", "bookingDate");

CREATE INDEX "AgendaBooking_fixedSlotId_idx" ON public."AgendaBooking" USING btree ("fixedSlotId");

CREATE INDEX "AgendaBooking_spaceId_bookingDate_idx" ON public."AgendaBooking" USING btree ("spaceId", "bookingDate");

CREATE UNIQUE INDEX "AlunoAssessmentPlanItem_alunoId_assessmentTypeId_key" ON public."AlunoAssessmentPlanItem" USING btree ("alunoId", "assessmentTypeId");

CREATE INDEX "AlunoAssessmentPlanItem_alunoId_isActive_idx" ON public."AlunoAssessmentPlanItem" USING btree ("alunoId", "isActive");

CREATE INDEX "AlunoAssessmentPlanItem_nextDueDate_idx" ON public."AlunoAssessmentPlanItem" USING btree ("nextDueDate");

CREATE UNIQUE INDEX "AlunoIntakeForm_alunoId_key" ON public."AlunoIntakeForm" USING btree ("alunoId");

CREATE INDEX "AlunoIntakeForm_assessmentDate_idx" ON public."AlunoIntakeForm" USING btree ("assessmentDate");

CREATE UNIQUE INDEX "AlunoProfileReviewSettings_alunoId_key" ON public."AlunoProfileReviewSettings" USING btree ("alunoId");

CREATE INDEX "AlunoProfileReviewSettings_isReviewRequired_idx" ON public."AlunoProfileReviewSettings" USING btree ("isReviewRequired");

CREATE INDEX "AlunoProfileReviewSettings_nextReviewAt_idx" ON public."AlunoProfileReviewSettings" USING btree ("nextReviewAt");

CREATE INDEX "Aluno_contractId_canonicalAlunoId_idx" ON public."Aluno" USING btree ("contractId", "canonicalAlunoId");

CREATE INDEX "Aluno_contractId_currentPreRegistrationInviteStatus_idx" ON public."Aluno" USING btree ("contractId", "currentPreRegistrationInviteStatus");

CREATE INDEX "Aluno_contractId_lastActivityAt_idx" ON public."Aluno" USING btree ("contractId", "lastActivityAt");

CREATE INDEX "Aluno_contractId_leadAdditionalEmailNormalized_idx" ON public."Aluno" USING btree ("contractId", "leadAdditionalEmailNormalized");

CREATE INDEX "Aluno_contractId_leadAdditionalPhoneNormalized_idx" ON public."Aluno" USING btree ("contractId", "leadAdditionalPhoneNormalized");

CREATE UNIQUE INDEX "Aluno_contractId_leadCpfNormalized_key" ON public."Aluno" USING btree ("contractId", "leadCpfNormalized");

CREATE INDEX "Aluno_contractId_leadEmailNormalized_idx" ON public."Aluno" USING btree ("contractId", "leadEmailNormalized");

CREATE INDEX "Aluno_contractId_leadPhoneNormalized_idx" ON public."Aluno" USING btree ("contractId", "leadPhoneNormalized");

CREATE INDEX "Aluno_contractId_parqRequiresProfessionalReview_idx" ON public."Aluno" USING btree ("contractId", "parqRequiresProfessionalReview");

CREATE INDEX "Aluno_contractId_status_idx" ON public."Aluno" USING btree ("contractId", status);

CREATE UNIQUE INDEX "Aluno_contractId_userId_key" ON public."Aluno" USING btree ("contractId", "userId");

CREATE INDEX "Aluno_createdByProfessorId_idx" ON public."Aluno" USING btree ("createdByProfessorId");

CREATE INDEX "Aluno_currentStudentContractId_idx" ON public."Aluno" USING btree ("currentStudentContractId");

CREATE INDEX "Aluno_discardedByProfessorId_idx" ON public."Aluno" USING btree ("discardedByProfessorId");

CREATE INDEX "Aluno_pre_registration_list_idx" ON public."Aluno" USING btree ("contractId", "lastActivityAt" DESC, id DESC) WHERE (status <> 'ACTIVE_STUDENT'::public."StudentLifecycleStatus");

CREATE INDEX "Aluno_serviceId_idx" ON public."Aluno" USING btree ("serviceId");

CREATE INDEX "AnthropometryAssessmentCorrection_assessment_created_idx" ON public."AnthropometryAssessmentCorrection" USING btree ("assessmentId", "createdAt");

CREATE INDEX "AnthropometryAssessmentCorrection_contract_aluno_created_idx" ON public."AnthropometryAssessmentCorrection" USING btree ("contractId", "alunoId", "createdAt");

CREATE INDEX "AnthropometryAssessmentLifecycle_contract_aluno_status_idx" ON public."AnthropometryAssessmentLifecycle" USING btree ("contractId", "alunoId", status);

CREATE UNIQUE INDEX "AnthropometryAssessmentValue_assessmentId_segmentId_key" ON public."AnthropometryAssessmentValue" USING btree ("assessmentId", "segmentId");

CREATE INDEX "AnthropometryAssessmentValue_segmentId_idx" ON public."AnthropometryAssessmentValue" USING btree ("segmentId");

CREATE INDEX "AnthropometryAssessment_contractId_alunoId_assessmentDate_idx" ON public."AnthropometryAssessment" USING btree ("contractId", "alunoId", "assessmentDate");

CREATE UNIQUE INDEX "AnthropometryAssessment_contractId_alunoId_code_key" ON public."AnthropometryAssessment" USING btree ("contractId", "alunoId", code);

CREATE INDEX "AnthropometryAssessment_professorId_idx" ON public."AnthropometryAssessment" USING btree ("professorId");

CREATE INDEX "AnthropometryObservation_assessmentId_idx" ON public."AnthropometryObservation" USING btree ("assessmentId");

CREATE INDEX "AnthropometryObservation_segmentId_idx" ON public."AnthropometryObservation" USING btree ("segmentId");

CREATE INDEX "AnthropometrySegmentCompletionRequirement_contract_required_idx" ON public."AnthropometrySegmentCompletionRequirement" USING btree ("contractId", "isRequired");

CREATE INDEX "AnthropometrySegment_contractId_active_order_idx" ON public."AnthropometrySegment" USING btree ("contractId", active, "order");

CREATE UNIQUE INDEX "AnthropometrySegment_contractId_name_key" ON public."AnthropometrySegment" USING btree ("contractId", name);

CREATE INDEX "AnthropometrySegment_contractId_type_idx" ON public."AnthropometrySegment" USING btree ("contractId", type);

CREATE INDEX "AssessmentAuditLog_assessmentId_idx" ON public."AssessmentAuditLog" USING btree ("assessmentId");

CREATE INDEX "AssessmentAuditLog_educatorId_idx" ON public."AssessmentAuditLog" USING btree ("professorId");

CREATE UNIQUE INDEX "AssessmentType_contractId_code_key" ON public."AssessmentType" USING btree ("contractId", code);

CREATE INDEX "AssessmentType_contractId_idx" ON public."AssessmentType" USING btree ("contractId");

CREATE INDEX "Assessment_assessmentDate_idx" ON public."Assessment" USING btree ("assessmentDate");

CREATE INDEX "Assessment_athleteId_idx" ON public."Assessment" USING btree ("alunoId");

CREATE INDEX "Assessment_professorId_idx" ON public."Assessment" USING btree ("professorId");

CREATE INDEX "Assessment_typeId_idx" ON public."Assessment" USING btree ("typeId");

CREATE INDEX "Athlete_educatorId_idx" ON public."Aluno" USING btree ("professorId");

CREATE UNIQUE INDEX "Bank_code_key" ON public."Bank" USING btree (code);

CREATE INDEX "Bank_description_idx" ON public."Bank" USING btree (description);

CREATE UNIQUE INDEX "Bank_ispb_key" ON public."Bank" USING btree (ispb);

CREATE UNIQUE INDEX "CapacityPlanningCycle_contract_aluno_level_code_version_key" ON public."CapacityPlanningCycle" USING btree ("contractId", "alunoId", level, code, version);

CREATE INDEX "CapacityPlanningCycle_contract_aluno_level_status_idx" ON public."CapacityPlanningCycle" USING btree ("contractId", "alunoId", level, status);

CREATE INDEX "CapacityPlanningCycle_parentId_idx" ON public."CapacityPlanningCycle" USING btree ("parentId");

CREATE INDEX "CapacityPrescriptionAlertRecord_versionId_idx" ON public."CapacityPrescriptionAlertRecord" USING btree ("versionId");

CREATE INDEX "CapacityPrescriptionGoalLink_goalId_idx" ON public."CapacityPrescriptionGoalLink" USING btree ("goalId");

CREATE UNIQUE INDEX "CapacityPrescriptionGoalLink_versionId_goalId_key" ON public."CapacityPrescriptionGoalLink" USING btree ("versionId", "goalId");

CREATE UNIQUE INDEX "CapacityPrescriptionParameterSet_contract_capacity_code_version" ON public."CapacityPrescriptionParameterSet" USING btree ("contractId", capacity, code, version);

CREATE INDEX "CapacityPrescriptionParameterSet_contract_capacity_current_idx" ON public."CapacityPrescriptionParameterSet" USING btree ("contractId", capacity, "isCurrent");

CREATE INDEX "CapacityPrescriptionParameterSet_createdByProfessorId_idx" ON public."CapacityPrescriptionParameterSet" USING btree ("createdByProfessorId");

CREATE UNIQUE INDEX "CapacityPrescriptionParameterSet_current_key" ON public."CapacityPrescriptionParameterSet" USING btree ("contractId", capacity, code) WHERE ("isCurrent" = true);

CREATE INDEX "CapacityPrescriptionSource_sourceType_sourceId_idx" ON public."CapacityPrescriptionSource" USING btree ("sourceType", "sourceId");

CREATE INDEX "CapacityPrescriptionSource_versionId_idx" ON public."CapacityPrescriptionSource" USING btree ("versionId");

CREATE INDEX "CapacityPrescriptionVersion_contractId_alunoId_createdAt_idx" ON public."CapacityPrescriptionVersion" USING btree ("contractId", "alunoId", "createdAt");

CREATE UNIQUE INDEX "CapacityPrescriptionVersion_prescriptionId_version_key" ON public."CapacityPrescriptionVersion" USING btree ("prescriptionId", version);

CREATE INDEX "CapacityPrescriptionVersion_responsibleProfessorId_idx" ON public."CapacityPrescriptionVersion" USING btree ("responsibleProfessorId");

CREATE UNIQUE INDEX "CapacityPrescription_contractId_alunoId_capacity_key" ON public."CapacityPrescription" USING btree ("contractId", "alunoId", capacity);

CREATE INDEX "CapacityPrescription_contractId_alunoId_status_idx" ON public."CapacityPrescription" USING btree ("contractId", "alunoId", status);

CREATE INDEX "CapacityPrescription_createdByProfessorId_idx" ON public."CapacityPrescription" USING btree ("createdByProfessorId");

CREATE INDEX "CapacityPrescription_updatedByProfessorId_idx" ON public."CapacityPrescription" USING btree ("updatedByProfessorId");

CREATE UNIQUE INDEX "CapacityTechnicalCatalogItem_contract_category_code_version_key" ON public."CapacityTechnicalCatalogItem" USING btree ("contractId", category, code, version);

CREATE INDEX "CapacityTechnicalCatalogItem_contract_category_current_idx" ON public."CapacityTechnicalCatalogItem" USING btree ("contractId", category, "isCurrent");

CREATE UNIQUE INDEX "CapacityTechnicalCatalogItem_current_key" ON public."CapacityTechnicalCatalogItem" USING btree ("contractId", category, code) WHERE ("isCurrent" = true);

CREATE INDEX "CollaboratorContract_collaboratorId_idx" ON public."CollaboratorContract" USING btree ("collaboratorId");

CREATE INDEX "CollaboratorContract_endDate_idx" ON public."CollaboratorContract" USING btree ("endDate");

CREATE UNIQUE INDEX "CollaboratorContract_one_active_per_collaborator_key" ON public."CollaboratorContract" USING btree ("collaboratorId") WHERE (status = 'active'::public."CollaboratorContractStatus");

CREATE INDEX "CollaboratorContract_startDate_idx" ON public."CollaboratorContract" USING btree ("startDate");

CREATE INDEX "CollaboratorContract_status_idx" ON public."CollaboratorContract" USING btree (status);

CREATE UNIQUE INDEX "CollaboratorFunctionOption_contractId_code_key" ON public."CollaboratorFunctionOption" USING btree ("contractId", code);

CREATE INDEX "CollaboratorFunctionOption_contractId_idx" ON public."CollaboratorFunctionOption" USING btree ("contractId");

CREATE UNIQUE INDEX "CollaboratorFunctionOption_id_contractId_key" ON public."CollaboratorFunctionOption" USING btree (id, "contractId");

CREATE INDEX "ConsolidatedPrescriptionCapacityBlock_capacityVersion_idx" ON public."ConsolidatedPrescriptionCapacityBlock" USING btree ("capacityPrescriptionVersionId");

CREATE INDEX "ConsolidatedPrescriptionCapacityBlock_contract_aluno_idx" ON public."ConsolidatedPrescriptionCapacityBlock" USING btree ("contractId", "alunoId");

CREATE UNIQUE INDEX "ConsolidatedPrescriptionCapacityBlock_version_capacity_key" ON public."ConsolidatedPrescriptionCapacityBlock" USING btree ("assemblyVersionId", capacity);

CREATE INDEX "ConsolidatedPrescriptionDataRef_source_idx" ON public."ConsolidatedPrescriptionDataRef" USING btree ("sourceType", "sourceId");

CREATE INDEX "ConsolidatedPrescriptionDataRef_version_idx" ON public."ConsolidatedPrescriptionDataRef" USING btree ("assemblyVersionId");

CREATE INDEX "ConsolidatedPrescriptionOperationalRelease_contract_aluno_idx" ON public."ConsolidatedPrescriptionOperationalRelease" USING btree ("contractId", "alunoId", "releasedAt" DESC);

CREATE INDEX "ConsolidatedPrescriptionOperationalRelease_plan_idx" ON public."ConsolidatedPrescriptionOperationalRelease" USING btree ("trainingPlanId");

CREATE UNIQUE INDEX "ConsolidatedPrescriptionOperationalRelease_sourceVersion_key" ON public."ConsolidatedPrescriptionOperationalRelease" USING btree ("sourceAssemblyVersionId");

CREATE UNIQUE INDEX "ConsolidatedPrescriptionOperationalRelease_template_key" ON public."ConsolidatedPrescriptionOperationalRelease" USING btree ("workoutTemplateId");

CREATE UNIQUE INDEX "ConsolidatedPrescriptionVersion_assembly_version_key" ON public."ConsolidatedPrescriptionVersion" USING btree ("assemblyId", version);

CREATE INDEX "ConsolidatedPrescriptionVersion_contract_aluno_createdAt_idx" ON public."ConsolidatedPrescriptionVersion" USING btree ("contractId", "alunoId", "createdAt");

CREATE INDEX "ConsolidatedPrescriptionVersion_contract_aluno_status_idx" ON public."ConsolidatedPrescriptionVersion" USING btree ("contractId", "alunoId", status);

CREATE INDEX "ConsolidatedPrescriptionVersion_previousVersion_idx" ON public."ConsolidatedPrescriptionVersion" USING btree ("previousVersionId");

CREATE INDEX "ConsolidatedPrescriptionVersion_responsibleProfessor_idx" ON public."ConsolidatedPrescriptionVersion" USING btree ("responsibleProfessorId");

CREATE UNIQUE INDEX "ConsolidatedPrescription_contract_aluno_key" ON public."ConsolidatedPrescription" USING btree ("contractId", "alunoId");

CREATE INDEX "ConsolidatedPrescription_contract_aluno_status_idx" ON public."ConsolidatedPrescription" USING btree ("contractId", "alunoId", "currentStatus");

CREATE INDEX "ConsolidatedPrescription_updatedAt_idx" ON public."ConsolidatedPrescription" USING btree ("updatedAt");

CREATE INDEX "ContractAuditLog_actorUserId_idx" ON public."ContractAuditLog" USING btree ("actorUserId");

CREATE INDEX "ContractAuditLog_contractId_createdAt_idx" ON public."ContractAuditLog" USING btree ("contractId", "createdAt");

CREATE INDEX "ContractDataCloneLog_educatorId_idx" ON public."ContractDataCloneLog" USING btree ("professorId");

CREATE INDEX "ContractDataCloneLog_sourceContractId_idx" ON public."ContractDataCloneLog" USING btree ("sourceContractId");

CREATE INDEX "ContractDataCloneLog_targetContractId_idx" ON public."ContractDataCloneLog" USING btree ("targetContractId");

CREATE INDEX "ContractSignature_contractId_idx" ON public."ContractSignature" USING btree ("contractId");

CREATE INDEX "ContractSignature_signerCpf_idx" ON public."ContractSignature" USING btree ("signerCpf");

CREATE INDEX "ContractTemplateClause_templateId_idx" ON public."ContractTemplateClause" USING btree ("templateId");

CREATE UNIQUE INDEX "ContractTemplateClause_templateId_order_key" ON public."ContractTemplateClause" USING btree ("templateId", "order");

CREATE INDEX "ContractTemplate_contractId_applicability_status_idx" ON public."ContractTemplate" USING btree ("contractId", applicability, status);

CREATE INDEX "ContractTemplate_contractId_status_idx" ON public."ContractTemplate" USING btree ("contractId", status);

CREATE INDEX "ContractTemplate_serviceId_idx" ON public."ContractTemplate" USING btree ("serviceId");

CREATE UNIQUE INDEX "Contract_document_key" ON public."Contract" USING btree (document);

CREATE INDEX "Contract_type_idx" ON public."Contract" USING btree (type);

CREATE INDEX "CyclicStimulus_matrixId_idx" ON public."CyclicStimulus" USING btree ("matrixId");

CREATE UNIQUE INDEX "CyclicStimulus_matrixId_mesocycleNumber_weekNumber_key" ON public."CyclicStimulus" USING btree ("matrixId", "mesocycleNumber", "weekNumber");

CREATE INDEX "EducatorAvailability_educatorId_dayOfWeek_idx" ON public."ProfessorAvailability" USING btree ("professorId", "dayOfWeek");

CREATE UNIQUE INDEX "EducatorAvailability_educatorId_dayOfWeek_startTime_endTime_key" ON public."ProfessorAvailability" USING btree ("professorId", "dayOfWeek", "startTime", "endTime");

CREATE INDEX "Educator_contractId_idx" ON public."Professor" USING btree ("contractId");

CREATE UNIQUE INDEX "Educator_userId_key" ON public."Professor" USING btree ("userId");

CREATE INDEX "ExerciseLibraryRevision_contractId_exerciseId_version_idx" ON public."ExerciseLibraryRevision" USING btree ("contractId", "exerciseId", version);

CREATE UNIQUE INDEX "ExerciseLibraryRevision_exerciseId_version_key" ON public."ExerciseLibraryRevision" USING btree ("exerciseId", version);

CREATE INDEX "ExerciseLibraryVersionProvenance_sourceId_idx" ON public."ExerciseLibraryVersionProvenance" USING btree ("sourceId");

CREATE INDEX "ExerciseLibrary_contractId_category_idx" ON public."ExerciseLibrary" USING btree ("contractId", category);

CREATE INDEX "ExerciseLibrary_contractId_curationStatus_idx" ON public."ExerciseLibrary" USING btree ("contractId", "curationStatus");

CREATE INDEX "ExerciseLibrary_contractId_idx" ON public."ExerciseLibrary" USING btree ("contractId");

CREATE INDEX "ExerciseLibrary_contractId_name_idx" ON public."ExerciseLibrary" USING btree ("contractId", name);

CREATE INDEX "ExerciseLibrary_contractId_versionRootId_idx" ON public."ExerciseLibrary" USING btree ("contractId", "versionRootId");

CREATE INDEX "ExerciseLibrary_contract_canonical_name_idx" ON public."ExerciseLibrary" USING btree ("contractId", public.issue394_exercise_canonical_name(name));

CREATE INDEX "ExerciseLibrary_versionRootId_idx" ON public."ExerciseLibrary" USING btree ("versionRootId");

CREATE INDEX "FixedScheduleSlot_athleteId_isActive_idx" ON public."FixedScheduleSlot" USING btree ("alunoId", "isActive");

CREATE INDEX "FixedScheduleSlot_educatorId_dayOfWeek_isActive_idx" ON public."FixedScheduleSlot" USING btree ("professorId", "dayOfWeek", "isActive");

CREATE INDEX "FixedScheduleSlot_spaceId_dayOfWeek_isActive_idx" ON public."FixedScheduleSlot" USING btree ("spaceId", "dayOfWeek", "isActive");

CREATE INDEX "GeneratedContract_alunoId_idx" ON public."GeneratedContract" USING btree ("alunoId");

CREATE INDEX "GeneratedContract_collaboratorId_idx" ON public."GeneratedContract" USING btree ("collaboratorId");

CREATE INDEX "GeneratedContract_companyContractId_status_idx" ON public."GeneratedContract" USING btree ("companyContractId", status);

CREATE INDEX "GeneratedContract_partyType_idx" ON public."GeneratedContract" USING btree ("partyType");

CREATE INDEX "GeneratedContract_professorId_idx" ON public."GeneratedContract" USING btree ("professorId");

CREATE UNIQUE INDEX "GeneratedContract_publicTokenHash_key" ON public."GeneratedContract" USING btree ("publicTokenHash");

CREATE INDEX "GeneratedContract_serviceId_idx" ON public."GeneratedContract" USING btree ("serviceId");

CREATE INDEX "GeneratedContract_templateId_idx" ON public."GeneratedContract" USING btree ("templateId");

CREATE UNIQUE INDEX "HourlyRateLevel_contractId_code_key" ON public."HourlyRateLevel" USING btree ("contractId", code);

CREATE INDEX "HourlyRateLevel_contractId_order_idx" ON public."HourlyRateLevel" USING btree ("contractId", "order");

CREATE INDEX "Integration_athleteId_idx" ON public."Integration" USING btree ("alunoId");

CREATE UNIQUE INDEX "Integration_athleteId_type_key" ON public."Integration" USING btree ("alunoId", type);

CREATE INDEX "Macrocycle_planId_idx" ON public."Macrocycle" USING btree ("planId");

CREATE UNIQUE INDEX "Macronutrients_athleteId_key" ON public."Macronutrients" USING btree ("alunoId");

CREATE INDEX "Mesocycle_macrocycleId_idx" ON public."Mesocycle" USING btree ("macrocycleId");

CREATE INDEX "Microcycle_mesocycleId_idx" ON public."Microcycle" USING btree ("mesocycleId");

CREATE UNIQUE INDEX "NotificationPreferences_userId_key" ON public."NotificationPreferences" USING btree ("userId");

CREATE INDEX "Notification_userId_idx" ON public."Notification" USING btree ("userId");

CREATE INDEX "NutritionPlan_athleteId_idx" ON public."NutritionPlan" USING btree ("alunoId");

CREATE INDEX "NutritionWeekly_matrixId_idx" ON public."NutritionWeekly" USING btree ("matrixId");

CREATE UNIQUE INDEX "NutritionWeekly_matrixId_mesocycleNumber_weekNumber_key" ON public."NutritionWeekly" USING btree ("matrixId", "mesocycleNumber", "weekNumber");

CREATE INDEX "Payment_educatorId_idx" ON public."Payment" USING btree ("professorId");

CREATE UNIQUE INDEX "Payment_stripeId_key" ON public."Payment" USING btree ("stripeId");

CREATE UNIQUE INDEX "PeriodizationMatrix_planId_key" ON public."PeriodizationMatrix" USING btree ("planId");

CREATE INDEX "PeriodizationTemplate_category_idx" ON public."PeriodizationTemplate" USING btree (category);

CREATE INDEX "PeriodizationTemplate_educatorId_idx" ON public."PeriodizationTemplate" USING btree ("professorId");

CREATE INDEX "PostWorkoutFeedbackOperation_createdAt_idx" ON public."PostWorkoutFeedbackOperation" USING btree ("createdAt");

CREATE INDEX "PostWorkoutFeedbackOperation_resultingRevisionId_idx" ON public."PostWorkoutFeedbackOperation" USING btree ("resultingRevisionId");

CREATE UNIQUE INDEX "PostWorkoutFeedbackOperation_workoutDayId_scopeKey_operationKey" ON public."PostWorkoutFeedbackOperation" USING btree ("workoutDayId", "scopeKey", "operationKey");

CREATE INDEX "PostWorkoutFeedbackRevision_alunoId_contractId_createdAt_idx" ON public."PostWorkoutFeedbackRevision" USING btree ("alunoId", "contractId", "createdAt");

CREATE INDEX "PostWorkoutFeedbackRevision_executionId_idx" ON public."PostWorkoutFeedbackRevision" USING btree ("executionId");

CREATE INDEX "PostWorkoutFeedbackRevision_workoutDayId_scopeKey_createdAt_idx" ON public."PostWorkoutFeedbackRevision" USING btree ("workoutDayId", "scopeKey", "createdAt");

CREATE UNIQUE INDEX "PostWorkoutFeedbackRevision_workoutDayId_scopeKey_revisionNumbe" ON public."PostWorkoutFeedbackRevision" USING btree ("workoutDayId", "scopeKey", "revisionNumber");

CREATE INDEX "PreRegistrationGuardianAuthorization_aluno_contract_idx" ON public."PreRegistrationGuardianAuthorization" USING btree ("alunoId", "contractId", status);

CREATE UNIQUE INDEX "PreRegistrationGuardianAuthorization_aluno_guardian_purpose_key" ON public."PreRegistrationGuardianAuthorization" USING btree ("alunoId", "guardianUserId", purpose);

CREATE INDEX "PreRegistrationGuardianAuthorization_guardian_contract_idx" ON public."PreRegistrationGuardianAuthorization" USING btree ("guardianUserId", "contractId", status);

CREATE UNIQUE INDEX "PreRegistrationGuardianAuthorization_one_active_per_student" ON public."PreRegistrationGuardianAuthorization" USING btree ("alunoId", purpose) WHERE (status = 'ACTIVE'::text);

CREATE INDEX "PreRegistrationInviteEvent_inviteId_createdAt_idx" ON public."PreRegistrationInviteEvent" USING btree ("inviteId", "createdAt");

CREATE UNIQUE INDEX "PreRegistrationInvite_active_person_purpose_key" ON public."PreRegistrationInvite" USING btree ("alunoId", purpose) WHERE (status = 'ACTIVE'::public."PreRegistrationInviteStatus");

CREATE INDEX "PreRegistrationInvite_alunoId_purpose_status_idx" ON public."PreRegistrationInvite" USING btree ("alunoId", purpose, status);

CREATE INDEX "PreRegistrationInvite_contractId_status_idx" ON public."PreRegistrationInvite" USING btree ("contractId", status);

CREATE INDEX "PreRegistrationInvite_expiresAt_idx" ON public."PreRegistrationInvite" USING btree ("expiresAt");

CREATE UNIQUE INDEX "PreRegistrationInvite_replacesInviteId_key" ON public."PreRegistrationInvite" USING btree ("replacesInviteId");

CREATE UNIQUE INDEX "PreRegistrationInvite_tokenHash_key" ON public."PreRegistrationInvite" USING btree ("tokenHash");

CREATE UNIQUE INDEX "PreWorkoutCheckInOperation_checkInId_operationKey_key" ON public."PreWorkoutCheckInOperation" USING btree ("checkInId", "operationKey");

CREATE INDEX "PreWorkoutCheckInOperation_createdAt_idx" ON public."PreWorkoutCheckInOperation" USING btree ("createdAt");

CREATE INDEX "PreWorkoutCheckIn_alunoId_createdAt_idx" ON public."PreWorkoutCheckIn" USING btree ("alunoId", "createdAt");

CREATE INDEX "PreWorkoutCheckIn_contractId_createdAt_idx" ON public."PreWorkoutCheckIn" USING btree ("contractId", "createdAt");

CREATE UNIQUE INDEX "PreWorkoutCheckIn_workoutDayId_key" ON public."PreWorkoutCheckIn" USING btree ("workoutDayId");

CREATE INDEX "ProfessionalActorMembership_contractId_isActive_idx" ON public."ProfessionalActorMembership" USING btree ("contractId", "isActive");

CREATE INDEX "ProfessionalActorMembership_function_idx" ON public."ProfessionalActorMembership" USING btree ("collaboratorFunctionId");

CREATE UNIQUE INDEX "ProfessorManualItem_contractId_code_key" ON public."ProfessorManualItem" USING btree ("contractId", code);

CREATE INDEX "ProfessorManualItem_contractId_context_isActive_idx" ON public."ProfessorManualItem" USING btree ("contractId", context, "isActive");

CREATE INDEX "ProfessorManualItem_contractId_productArea_isActive_idx" ON public."ProfessorManualItem" USING btree ("contractId", "productArea", "isActive");

CREATE INDEX "Professor_collaboratorFunctionId_idx" ON public."Professor" USING btree ("collaboratorFunctionId");

CREATE INDEX "Professor_currentCollaboratorContractId_idx" ON public."Professor" USING btree ("currentCollaboratorContractId");

CREATE UNIQUE INDEX "Professor_currentCollaboratorContractId_key" ON public."Professor" USING btree ("currentCollaboratorContractId") WHERE ("currentCollaboratorContractId" IS NOT NULL);

CREATE INDEX "Professor_responsibleManagerId_idx" ON public."Professor" USING btree ("responsibleManagerId");

CREATE INDEX "ProfileReviewPolicy_contractId_isActive_idx" ON public."ProfileReviewPolicy" USING btree ("contractId", "isActive");

CREATE INDEX "Profile_bankCode_idx" ON public."Profile" USING btree ("bankCode");

CREATE INDEX "Profile_cpf_idx" ON public."Profile" USING btree (cpf);

CREATE INDEX "Profile_legalFinancialProvidedByProfessorId_idx" ON public."Profile" USING btree ("legalFinancialProvidedByProfessorId");

CREATE INDEX "Profile_legalFinancialValidatedByProfessorId_idx" ON public."Profile" USING btree ("legalFinancialValidatedByProfessorId");

CREATE UNIQUE INDEX "Profile_userId_key" ON public."Profile" USING btree ("userId");

CREATE INDEX "ProgressMetric_athleteId_idx" ON public."ProgressMetric" USING btree ("alunoId");

CREATE INDEX "ProntuarioActivityHistory_activityType_idx" ON public."ProntuarioActivityHistory" USING btree ("activityType");

CREATE INDEX "ProntuarioActivityHistory_recordId_idx" ON public."ProntuarioActivityHistory" USING btree ("recordId");

CREATE INDEX "ProntuarioAnamnesisFollowUp_itemKey_idx" ON public."ProntuarioAnamnesisFollowUp" USING btree ("itemKey");

CREATE INDEX "ProntuarioAnamnesisFollowUp_parqSubmissionId_idx" ON public."ProntuarioAnamnesisFollowUp" USING btree ("parqSubmissionId");

CREATE INDEX "ProntuarioAnamnesisFollowUp_recordId_status_idx" ON public."ProntuarioAnamnesisFollowUp" USING btree ("recordId", status);

CREATE INDEX "ProntuarioDiscomfortEntry_regionId_idx" ON public."ProntuarioDiscomfortEntry" USING btree ("regionId");

CREATE INDEX "ProntuarioDiscomfortEntry_snapshotId_idx" ON public."ProntuarioDiscomfortEntry" USING btree ("snapshotId");

CREATE INDEX "ProntuarioDiscomfortSnapshot_contractId_alunoId_snapshotAt_idx" ON public."ProntuarioDiscomfortSnapshot" USING btree ("contractId", "alunoId", "snapshotAt");

CREATE INDEX "ProntuarioDiscomfortSnapshot_professorId_idx" ON public."ProntuarioDiscomfortSnapshot" USING btree ("professorId");

CREATE INDEX "ProntuarioDiscomfortSnapshot_recordId_snapshotAt_idx" ON public."ProntuarioDiscomfortSnapshot" USING btree ("recordId", "snapshotAt");

CREATE INDEX "ProntuarioGoalCapacityClassification_contract_aluno_idx" ON public."ProntuarioGoalCapacityClassification" USING btree ("contractId", "alunoId");

CREATE INDEX "ProntuarioGoal_recordId_status_idx" ON public."ProntuarioGoal" USING btree ("recordId", status);

CREATE INDEX "ProntuarioGoal_targetDate_idx" ON public."ProntuarioGoal" USING btree ("targetDate");

CREATE INDEX "ProntuarioHistoryEvent_contractId_alunoId_recordId_createdAt_id" ON public."ProntuarioHistoryEvent" USING btree ("contractId", "alunoId", "recordId", "createdAt");

CREATE UNIQUE INDEX "ProntuarioHistoryEvent_entityType_entityId_version_key" ON public."ProntuarioHistoryEvent" USING btree ("entityType", "entityId", version);

CREATE INDEX "ProntuarioHistoryEvent_recordId_entityType_entityId_version_idx" ON public."ProntuarioHistoryEvent" USING btree ("recordId", "entityType", "entityId", version);

CREATE INDEX "ProntuarioMedicationProcedure_recordId_type_idx" ON public."ProntuarioMedicationProcedure" USING btree ("recordId", type);

CREATE INDEX "ProntuarioPainCase_recordId_status_idx" ON public."ProntuarioPainCase" USING btree ("recordId", status);

CREATE INDEX "ProntuarioPainFollowUp_painCaseId_followUpAt_idx" ON public."ProntuarioPainFollowUp" USING btree ("painCaseId", "followUpAt");

CREATE UNIQUE INDEX "ProntuarioRecord_contractId_alunoId_code_key" ON public."ProntuarioRecord" USING btree ("contractId", "alunoId", code);

CREATE INDEX "ProntuarioRecord_contractId_alunoId_recordDate_idx" ON public."ProntuarioRecord" USING btree ("contractId", "alunoId", "recordDate");

CREATE INDEX "ProntuarioRecord_professorId_idx" ON public."ProntuarioRecord" USING btree ("professorId");

CREATE INDEX "ProntuarioRecord_status_idx" ON public."ProntuarioRecord" USING btree (status);

CREATE INDEX "ResistedStimulus_matrixId_idx" ON public."ResistedStimulus" USING btree ("matrixId");

CREATE UNIQUE INDEX "ResistedStimulus_matrixId_mesocycleNumber_weekNumber_key" ON public."ResistedStimulus" USING btree ("matrixId", "mesocycleNumber", "weekNumber");

CREATE INDEX "ServiceCommercialOption_contractId_serviceId_isActive_displayOr" ON public."ServiceCommercialOption" USING btree ("contractId", "serviceId", "isActive", "displayOrder");

CREATE INDEX "ServiceCommercialOption_contractId_validity_idx" ON public."ServiceCommercialOption" USING btree ("contractId", "validFrom", "validUntil");

CREATE INDEX "ServiceOption_contractId_category_isActive_displayOrder_idx" ON public."ServiceOption" USING btree ("contractId", category, "isActive", "displayOrder");

CREATE UNIQUE INDEX "ServiceOption_contractId_code_key" ON public."ServiceOption" USING btree ("contractId", code);

CREATE INDEX "ServiceOption_contractId_idx" ON public."ServiceOption" USING btree ("contractId");

CREATE INDEX "ServiceOption_parentServiceId_idx" ON public."ServiceOption" USING btree ("parentServiceId");

CREATE INDEX "ServicePlanComponent_contractId_planServiceId_isActive_displayO" ON public."ServicePlanComponent" USING btree ("contractId", "planServiceId", "isActive", "displayOrder");

CREATE INDEX "ServicePlanComponent_contractId_targetOptionId_idx" ON public."ServicePlanComponent" USING btree ("contractId", "targetOptionId");

CREATE INDEX "ServicePlanComponent_contractId_targetServiceId_idx" ON public."ServicePlanComponent" USING btree ("contractId", "targetServiceId");

CREATE INDEX "ServicePresentationItem_contractId_serviceId_isActive_displayOr" ON public."ServicePresentationItem" USING btree ("contractId", "serviceId", "isActive", "displayOrder");

CREATE INDEX "StudentAssessmentMeasurement_assessmentRecordId_metricKey_idx" ON public."StudentAssessmentMeasurement" USING btree ("assessmentRecordId", "metricKey");

CREATE INDEX "StudentAssessmentMeasurement_assessmentRecordId_sortOrder_idx" ON public."StudentAssessmentMeasurement" USING btree ("assessmentRecordId", "sortOrder");

CREATE INDEX "StudentAssessmentRecord_alunoId_performedAt_idx" ON public."StudentAssessmentRecord" USING btree ("alunoId", "performedAt");

CREATE INDEX "StudentAssessmentRecord_contractId_performedAt_idx" ON public."StudentAssessmentRecord" USING btree ("contractId", "performedAt");

CREATE INDEX "StudentAssessmentRecord_sourceType_idx" ON public."StudentAssessmentRecord" USING btree ("sourceType");

CREATE INDEX "StudentAssessmentRecord_status_idx" ON public."StudentAssessmentRecord" USING btree (status);

CREATE INDEX "StudentContract_alunoId_idx" ON public."StudentContract" USING btree ("alunoId");

CREATE INDEX "StudentContract_contractId_idx" ON public."StudentContract" USING btree ("contractId");

CREATE UNIQUE INDEX "StudentContract_contractId_key" ON public."StudentContract" USING btree ("contractId");

CREATE INDEX "StudentContract_endDate_idx" ON public."StudentContract" USING btree ("endDate");

CREATE UNIQUE INDEX "StudentContract_one_active_per_aluno_key" ON public."StudentContract" USING btree ("alunoId") WHERE (status = 'active'::public."StudentContractStatus");

CREATE UNIQUE INDEX "StudentContract_single_active_per_aluno_idx" ON public."StudentContract" USING btree ("alunoId") WHERE (status = 'active'::public."StudentContractStatus");

CREATE INDEX "StudentContract_startDate_idx" ON public."StudentContract" USING btree ("startDate");

CREATE INDEX "StudentContract_status_idx" ON public."StudentContract" USING btree (status);

CREATE UNIQUE INDEX "StudentExerciseProgress_athleteId_exerciseId_key" ON public."AlunoExerciseProgress" USING btree ("alunoId", "exerciseId");

CREATE INDEX "StudentExerciseProgress_athleteId_idx" ON public."AlunoExerciseProgress" USING btree ("alunoId");

CREATE INDEX "StudentExerciseProgress_exerciseId_idx" ON public."AlunoExerciseProgress" USING btree ("exerciseId");

CREATE UNIQUE INDEX "StudentExternalAccount_alunoId_provider_key" ON public."StudentExternalAccount" USING btree ("alunoId", provider);

CREATE INDEX "StudentExternalAccount_connectionStatus_idx" ON public."StudentExternalAccount" USING btree ("connectionStatus");

CREATE INDEX "StudentExternalAccount_contractId_provider_idx" ON public."StudentExternalAccount" USING btree ("contractId", provider);

CREATE INDEX "StudentExternalAccount_recordedByUserId_idx" ON public."StudentExternalAccount" USING btree ("recordedByUserId");

CREATE INDEX "StudentExternalAccount_sourceType_idx" ON public."StudentExternalAccount" USING btree ("sourceType");

CREATE INDEX "StudentExternalActivity_alunoId_startedAt_idx" ON public."StudentExternalActivity" USING btree ("alunoId", "startedAt");

CREATE INDEX "StudentExternalActivity_contractId_provider_startedAt_idx" ON public."StudentExternalActivity" USING btree ("contractId", provider, "startedAt");

CREATE UNIQUE INDEX "StudentExternalActivity_externalAccountId_externalActivityId_ke" ON public."StudentExternalActivity" USING btree ("externalAccountId", "externalActivityId");

CREATE INDEX "StudentExternalActivity_provider_externalActivityId_idx" ON public."StudentExternalActivity" USING btree (provider, "externalActivityId");

CREATE INDEX "StudentExternalActivity_recordedByUserId_idx" ON public."StudentExternalActivity" USING btree ("recordedByUserId");

CREATE INDEX "StudentExternalActivity_sourceType_idx" ON public."StudentExternalActivity" USING btree ("sourceType");

CREATE UNIQUE INDEX "StudentFinancialProfile_alunoId_key" ON public."StudentFinancialProfile" USING btree ("alunoId");

CREATE INDEX "StudentFinancialProfile_contractId_idx" ON public."StudentFinancialProfile" USING btree ("contractId");

CREATE INDEX "StudentFinancialProfile_sourceType_idx" ON public."StudentFinancialProfile" USING btree ("sourceType");

CREATE INDEX "StudentHealthIntakeRevision_contractId_alunoId_createdAt_idx" ON public."StudentHealthIntakeRevision" USING btree ("contractId", "alunoId", "createdAt");

CREATE INDEX "StudentHealthIntakeRevision_intakeId_createdAt_idx" ON public."StudentHealthIntakeRevision" USING btree ("intakeId", "createdAt");

CREATE UNIQUE INDEX "StudentHealthIntakeRevision_intakeId_revision_key" ON public."StudentHealthIntakeRevision" USING btree ("intakeId", revision);

CREATE UNIQUE INDEX "StudentHealthIntake_alunoId_key" ON public."StudentHealthIntake" USING btree ("alunoId");

CREATE INDEX "StudentHealthIntake_assessmentDate_idx" ON public."StudentHealthIntake" USING btree ("assessmentDate");

CREATE INDEX "StudentHealthIntake_contractId_idx" ON public."StudentHealthIntake" USING btree ("contractId");

CREATE UNIQUE INDEX "StudentHealthIntake_legacyIntakeId_key" ON public."StudentHealthIntake" USING btree ("legacyIntakeId") WHERE ("legacyIntakeId" IS NOT NULL);

CREATE INDEX "StudentHealthIntake_migrationReviewRequired_idx" ON public."StudentHealthIntake" USING btree ("migrationReviewRequired");

CREATE INDEX "StudentHealthIntake_sourceType_idx" ON public."StudentHealthIntake" USING btree ("sourceType");

CREATE INDEX "StudentHealthIntake_status_idx" ON public."StudentHealthIntake" USING btree (status);

CREATE INDEX "StudentLifecycleEvent_alunoId_createdAt_idx" ON public."StudentLifecycleEvent" USING btree ("alunoId", "createdAt");

CREATE INDEX "StudentLifecycleEvent_contractId_createdAt_idx" ON public."StudentLifecycleEvent" USING btree ("contractId", "createdAt");

CREATE UNIQUE INDEX "StudentOnboardingProcess_alunoId_key" ON public."StudentOnboardingProcess" USING btree ("alunoId");

CREATE INDEX "StudentOnboardingProcess_claimedByUserId_idx" ON public."StudentOnboardingProcess" USING btree ("claimedByUserId");

CREATE INDEX "StudentOnboardingProcess_contractId_idx" ON public."StudentOnboardingProcess" USING btree ("contractId");

CREATE UNIQUE INDEX "StudentOnboardingProcess_healthIntakeId_key" ON public."StudentOnboardingProcess" USING btree ("healthIntakeId") WHERE ("healthIntakeId" IS NOT NULL);

CREATE INDEX "StudentParqDraft_contract_lastSavedAt_idx" ON public."StudentParqDraft" USING btree ("contractId", "lastSavedAt");

CREATE INDEX "StudentParqLegacyRecord_aluno_status_idx" ON public."StudentParqLegacyRecord" USING btree ("alunoId", "migrationStatus");

CREATE INDEX "StudentParqLegacyRecord_contract_status_idx" ON public."StudentParqLegacyRecord" USING btree ("contractId", "migrationStatus");

CREATE INDEX "StudentParqLegacyRecord_fingerprint_idx" ON public."StudentParqLegacyRecord" USING btree (fingerprint);

CREATE INDEX "StudentParqProfessionalReview_aluno_created_idx" ON public."StudentParqProfessionalReview" USING btree ("alunoId", "createdAt");

CREATE INDEX "StudentParqProfessionalReview_contract_status_idx" ON public."StudentParqProfessionalReview" USING btree ("contractId", status, "createdAt");

CREATE INDEX "StudentParqSubmission_alunoId_submittedAt_idx" ON public."StudentParqSubmission" USING btree ("alunoId", "submittedAt");

CREATE UNIQUE INDEX "StudentParqSubmission_aluno_idempotency_key" ON public."StudentParqSubmission" USING btree ("alunoId", "idempotencyKey") WHERE ("idempotencyKey" IS NOT NULL);

CREATE INDEX "StudentParqSubmission_catalogVersion_idx" ON public."StudentParqSubmission" USING btree ("catalogVersion");

CREATE INDEX "StudentParqSubmission_contractId_submittedAt_idx" ON public."StudentParqSubmission" USING btree ("contractId", "submittedAt");

CREATE UNIQUE INDEX "StudentParqSubmission_legacy_origin_key" ON public."StudentParqSubmission" USING btree ("legacySourceType", "legacySourceId") WHERE (("legacySourceType" IS NOT NULL) AND ("legacySourceId" IS NOT NULL));

CREATE INDEX "StudentProfileAuditLog_alunoId_idx" ON public."StudentProfileAuditLog" USING btree ("alunoId");

CREATE INDEX "StudentProfileAuditLog_createdAt_idx" ON public."StudentProfileAuditLog" USING btree ("createdAt");

CREATE INDEX "StudentProfileReview_alunoId_status_idx" ON public."StudentProfileReview" USING btree ("alunoId", status);

CREATE INDEX "StudentProfileReview_approvedByUserId_idx" ON public."StudentProfileReview" USING btree ("approvedByUserId");

CREATE INDEX "StudentProfileReview_dueAt_idx" ON public."StudentProfileReview" USING btree ("dueAt");

CREATE INDEX "StudentProfileReview_nextReviewAt_idx" ON public."StudentProfileReview" USING btree ("nextReviewAt");

CREATE INDEX "StudentProfileReview_rejectedByUserId_idx" ON public."StudentProfileReview" USING btree ("rejectedByUserId");

CREATE INDEX "StudentProfileReview_requestedAt_idx" ON public."StudentProfileReview" USING btree ("requestedAt");

CREATE INDEX "StudentProfileReview_requestedByUserId_idx" ON public."StudentProfileReview" USING btree ("requestedByUserId");

CREATE UNIQUE INDEX "StudentProfile_alunoId_key" ON public."StudentProfile" USING btree ("alunoId");

CREATE INDEX "StudentProfile_contractId_idx" ON public."StudentProfile" USING btree ("contractId");

CREATE INDEX "StudentProfile_recordedByUserId_idx" ON public."StudentProfile" USING btree ("recordedByUserId");

CREATE INDEX "StudentProfile_sourceType_idx" ON public."StudentProfile" USING btree ("sourceType");

CREATE INDEX "SubjectiveScaleItem_contractId_type_idx" ON public."SubjectiveScaleItem" USING btree ("contractId", type);

CREATE UNIQUE INDEX "SubjectiveScaleItem_contractId_type_value_key" ON public."SubjectiveScaleItem" USING btree ("contractId", type, value);

CREATE UNIQUE INDEX "Subscription_educatorId_key" ON public."Subscription" USING btree ("professorId");

CREATE UNIQUE INDEX "Subscription_stripeSubId_key" ON public."Subscription" USING btree ("stripeSubId");

CREATE INDEX "TrainingExecution_athleteId_idx" ON public."TrainingExecution" USING btree ("alunoId");

CREATE INDEX "TrainingExecution_microcycleId_idx" ON public."TrainingExecution" USING btree ("microcycleId");

CREATE INDEX "TrainingLibrary_educatorId_idx" ON public."TrainingLibrary" USING btree ("professorId");

CREATE UNIQUE INDEX "TrainingParameter_contractId_category_code_key" ON public."TrainingParameter" USING btree ("contractId", category, code);

CREATE INDEX "TrainingParameter_contractId_category_idx" ON public."TrainingParameter" USING btree ("contractId", category);

CREATE INDEX "TrainingPlan_athleteId_idx" ON public."TrainingPlan" USING btree ("alunoId");

CREATE INDEX "TrainingPlan_educatorId_idx" ON public."TrainingPlan" USING btree ("professorId");

CREATE INDEX "TrainingSpace_contractId_idx" ON public."TrainingSpace" USING btree ("contractId");

CREATE UNIQUE INDEX "TrainingSpace_contractId_name_key" ON public."TrainingSpace" USING btree ("contractId", name);

CREATE INDEX "User_email_idx" ON public."User" USING btree (email);

CREATE UNIQUE INDEX "User_email_key" ON public."User" USING btree (email);

CREATE UNIQUE INDEX "WorkoutCyclicStage_parentStageId_position_key" ON public."WorkoutCyclicStage" USING btree ("parentStageId", "position");

CREATE UNIQUE INDEX "WorkoutCyclicStage_top_level_position_key" ON public."WorkoutCyclicStage" USING btree ("workoutDayId", "position") WHERE ("parentStageId" IS NULL);

CREATE INDEX "WorkoutCyclicStage_workoutDayId_parentStageId_position_idx" ON public."WorkoutCyclicStage" USING btree ("workoutDayId", "parentStageId", "position");

CREATE INDEX "WorkoutDayCapacityOperationalBlock_capacity_version_idx" ON public."WorkoutDayCapacityOperationalBlock" USING btree ("capacityPrescriptionVersionId");

CREATE UNIQUE INDEX "WorkoutDayCapacityOperationalBlock_day_capacity_key" ON public."WorkoutDayCapacityOperationalBlock" USING btree ("workoutDayId", capacity);

CREATE INDEX "WorkoutDayCyclicOperationalBlock_capacity_version_idx" ON public."WorkoutDayCyclicOperationalBlock" USING btree ("capacityPrescriptionVersionId");

CREATE UNIQUE INDEX "WorkoutDayCyclicOperationalBlock_day_key" ON public."WorkoutDayCyclicOperationalBlock" USING btree ("workoutDayId");

CREATE UNIQUE INDEX "WorkoutDay_templateId_dayOfWeek_key" ON public."WorkoutDay" USING btree ("templateId", "dayOfWeek");

CREATE INDEX "WorkoutDay_templateId_idx" ON public."WorkoutDay" USING btree ("templateId");

CREATE INDEX "WorkoutDay_workoutDate_idx" ON public."WorkoutDay" USING btree ("workoutDate");

CREATE INDEX "WorkoutExecution_athleteId_idx" ON public."WorkoutExecution" USING btree ("alunoId");

CREATE INDEX "WorkoutExecution_executionDate_idx" ON public."WorkoutExecution" USING btree ("executionDate");

CREATE INDEX "WorkoutExecution_workoutExerciseId_idx" ON public."WorkoutExecution" USING btree ("workoutExerciseId");

CREATE UNIQUE INDEX "WorkoutExerciseBlock_workoutExerciseId_position_key" ON public."WorkoutExerciseBlock" USING btree ("workoutExerciseId", "position");

CREATE UNIQUE INDEX "WorkoutExercisePlannedSet_blockId_position_key" ON public."WorkoutExercisePlannedSet" USING btree ("blockId", "position");

CREATE INDEX "WorkoutExercise_workoutDayId_idx" ON public."WorkoutExercise" USING btree ("workoutDayId");

CREATE INDEX "WorkoutExercise_workoutDayId_section_exerciseOrder_idx" ON public."WorkoutExercise" USING btree ("workoutDayId", section, "exerciseOrder");

CREATE UNIQUE INDEX "WorkoutResistanceGroupMember_exercise_key" ON public."WorkoutResistanceGroupMember" USING btree ("workoutExerciseId");

CREATE INDEX "WorkoutResistanceGroupMember_group_idx" ON public."WorkoutResistanceGroupMember" USING btree ("groupId");

CREATE UNIQUE INDEX "WorkoutResistanceGroupMember_group_position_key" ON public."WorkoutResistanceGroupMember" USING btree ("groupId", "position");

CREATE UNIQUE INDEX "WorkoutResistanceGroup_day_position_key" ON public."WorkoutResistanceGroup" USING btree ("workoutDayId", "position");

CREATE UNIQUE INDEX "WorkoutSessionExecutionItem_completedByOperationId_key" ON public."WorkoutSessionExecutionItem" USING btree ("completedByOperationId");

CREATE UNIQUE INDEX "WorkoutSessionExecutionItem_executionId_plannedUnitId_setNumber" ON public."WorkoutSessionExecutionItem" USING btree ("executionId", "plannedUnitId", "setNumber");

CREATE INDEX "WorkoutSessionExecutionItem_plannedSetId_idx" ON public."WorkoutSessionExecutionItem" USING btree ("plannedSetId");

CREATE UNIQUE INDEX "WorkoutSessionExecutionItem_plannedSet_unique" ON public."WorkoutSessionExecutionItem" USING btree ("executionId", "plannedSetId") WHERE (("plannedSetId" IS NOT NULL) AND ("completedAt" IS NOT NULL));

CREATE INDEX "WorkoutSessionExecutionItem_plannedUnitId_idx" ON public."WorkoutSessionExecutionItem" USING btree ("plannedUnitId");

CREATE INDEX "WorkoutSessionExecutionItem_substitutionId_idx" ON public."WorkoutSessionExecutionItem" USING btree ("substitutionId");

CREATE INDEX "WorkoutSessionExecutionOperation_createdAt_idx" ON public."WorkoutSessionExecutionOperation" USING btree ("createdAt");

CREATE UNIQUE INDEX "WorkoutSessionExecutionOperation_executionId_operationKey_key" ON public."WorkoutSessionExecutionOperation" USING btree ("executionId", "operationKey");

CREATE INDEX "WorkoutSessionExecution_alunoId_contractId_status_idx" ON public."WorkoutSessionExecution" USING btree ("alunoId", "contractId", status);

CREATE INDEX "WorkoutSessionExecution_originReleaseId_idx" ON public."WorkoutSessionExecution" USING btree ("originReleaseId");

CREATE INDEX "WorkoutSessionExecution_updatedAt_idx" ON public."WorkoutSessionExecution" USING btree ("updatedAt");

CREATE UNIQUE INDEX "WorkoutSessionExecution_workoutDayId_key" ON public."WorkoutSessionExecution" USING btree ("workoutDayId");

CREATE INDEX "WorkoutSessionPauseInterval_executionId_startedAt_idx" ON public."WorkoutSessionPauseInterval" USING btree ("executionId", "startedAt");

CREATE UNIQUE INDEX "WorkoutSessionResistanceRest_executionId_afterPlannedSetId_key" ON public."WorkoutSessionResistanceRest" USING btree ("executionId", "afterPlannedSetId");

CREATE INDEX "WorkoutSessionResistanceRest_executionId_status_idx" ON public."WorkoutSessionResistanceRest" USING btree ("executionId", status);

CREATE UNIQUE INDEX "WorkoutSessionResistanceRest_one_active_per_execution" ON public."WorkoutSessionResistanceRest" USING btree ("executionId") WHERE (status = 'active'::public."WorkoutResistanceRestStatus");

CREATE INDEX "WorkoutSubstitution_contract_aluno_day_created_idx" ON public."WorkoutSubstitution" USING btree ("contractId", "alunoId", "workoutDayId", "createdAt");

CREATE INDEX "WorkoutSubstitution_day_kind_origin_status_idx" ON public."WorkoutSubstitution" USING btree ("workoutDayId", kind, "originalUnitId", status);

CREATE UNIQUE INDEX "WorkoutSubstitution_day_operation_key" ON public."WorkoutSubstitution" USING btree ("workoutDayId", "operationKey");

CREATE INDEX "WorkoutTemplate_planId_idx" ON public."WorkoutTemplate" USING btree ("planId");

CREATE INDEX "WorkoutTemplate_planId_mesocycleNumber_weekNumber_idx" ON public."WorkoutTemplate" USING btree ("planId", "mesocycleNumber", "weekNumber");

CREATE UNIQUE INDEX "WorkoutTemplate_planId_mesocycleNumber_weekNumber_key" ON public."WorkoutTemplate" USING btree ("planId", "mesocycleNumber", "weekNumber");

CREATE UNIQUE INDEX issue582_one_candidate ON public."ExerciseLibrary" USING btree ("contractId", COALESCE("versionRootId", id)) WHERE ("curationStatus" = ANY (ARRAY['draft'::public."ExerciseCurationStatus", 'in_review'::public."ExerciseCurationStatus"]));

CREATE UNIQUE INDEX issue582_one_publication ON public."ExerciseLibrary" USING btree ("contractId", COALESCE("versionRootId", id)) WHERE (("curationStatus" = 'approved'::public."ExerciseCurationStatus") AND ("legacyGrandfathered" = false));

ALTER TABLE ONLY public."AccessPermission"
    ADD CONSTRAINT "AccessPermission_collaboratorFunctionId_fkey" FOREIGN KEY ("collaboratorFunctionId") REFERENCES public."CollaboratorFunctionOption"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_alunoId_contractId_fkey" FOREIGN KEY ("alunoId", "contractId") REFERENCES public."Aluno"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_anthropometry_contract_aluno_fkey" FOREIGN KEY ("anthropometryAssessmentId", "contractId", "alunoId") REFERENCES public."AnthropometryAssessment"(id, "contractId", "alunoId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_capacityWarningConfirmedByUserId_fkey" FOREIGN KEY ("skinfoldCapacityWarningConfirmedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_corrected_by_contract_aluno_fkey" FOREIGN KEY ("correctedByAssessmentId", "contractId", "alunoId") REFERENCES public."AdipometryAssessment"(id, "contractId", "alunoId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_correctionAuthorUserId_fkey" FOREIGN KEY ("correctionAuthorUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_correctionCancelledByUserId_fkey" FOREIGN KEY ("correctionCancelledByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_corrects_contract_aluno_fkey" FOREIGN KEY ("correctsAssessmentId", "contractId", "alunoId") REFERENCES public."AdipometryAssessment"(id, "contractId", "alunoId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_previous_contract_aluno_fkey" FOREIGN KEY ("previousRevisionId", "contractId", "alunoId") REFERENCES public."AdipometryAssessment"(id, "contractId", "alunoId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_professorId_contractId_fkey" FOREIGN KEY ("professorId", "contractId") REFERENCES public."Professor"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_protocolChangeConfirmedByUserId_fkey" FOREIGN KEY ("protocolChangeConfirmedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_protocolSexConfirmedByUserId_fkey" FOREIGN KEY ("protocolSexConfirmedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_protocol_identity_fkey" FOREIGN KEY ("protocolId", "protocolCode", "protocolVersion") REFERENCES public."AdipometryProtocol"(id, code, version) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_root_contract_aluno_fkey" FOREIGN KEY ("rootAssessmentId", "contractId", "alunoId") REFERENCES public."AdipometryAssessment"(id, "contractId", "alunoId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAssessment"
    ADD CONSTRAINT "AdipometryAssessment_voidedByUserId_fkey" FOREIGN KEY ("voidedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAuditEvent"
    ADD CONSTRAINT "AdipometryAuditEvent_actorUserId_fkey" FOREIGN KEY ("actorUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAuditEvent"
    ADD CONSTRAINT "AdipometryAuditEvent_assessmentId_contractId_fkey" FOREIGN KEY ("assessmentId", "contractId") REFERENCES public."AdipometryAssessment"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryAuditEvent"
    ADD CONSTRAINT "AdipometryAuditEvent_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryClinicalResponsibility"
    ADD CONSTRAINT "AdipometryClinicalResponsibility_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryClinicalResponsibility"
    ADD CONSTRAINT "AdipometryClinicalResponsibility_designatedByUserId_fkey" FOREIGN KEY ("designatedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryClinicalResponsibility"
    ADD CONSTRAINT "AdipometryClinicalResponsibility_endedByUserId_fkey" FOREIGN KEY ("endedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryClinicalResponsibility"
    ADD CONSTRAINT "AdipometryClinicalResponsibility_professor_contract_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_professor_contract_fkey" FOREIGN KEY ("approvedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_protocol_identity_fkey" FOREIGN KEY ("protocolId") REFERENCES public."AdipometryProtocol"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_responsibility_contract_fkey" FOREIGN KEY ("responsibilityId", "contractId") REFERENCES public."AdipometryClinicalResponsibility"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_revokedByProfessor_contract_fkey" FOREIGN KEY ("revokedByProfessorId", "contractId") REFERENCES public."Professor"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_revokedByUserId_fkey" FOREIGN KEY ("revokedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocolApproval"
    ADD CONSTRAINT "AdipometryProtocolApproval_user_fkey" FOREIGN KEY ("approvedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometryProtocol"
    ADD CONSTRAINT "AdipometryProtocol_approvedByUserId_fkey" FOREIGN KEY ("approvedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."AdipometrySequence"
    ADD CONSTRAINT "AdipometrySequence_alunoId_contractId_fkey" FOREIGN KEY ("alunoId", "contractId") REFERENCES public."Aluno"(id, "contractId") ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AdipometrySequence"
    ADD CONSTRAINT "AdipometrySequence_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_fixedSlotId_fkey" FOREIGN KEY ("fixedSlotId") REFERENCES public."FixedScheduleSlot"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AgendaBooking"
    ADD CONSTRAINT "AgendaBooking_spaceId_fkey" FOREIGN KEY ("spaceId") REFERENCES public."TrainingSpace"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AlunoAssessmentPlanItem"
    ADD CONSTRAINT "AlunoAssessmentPlanItem_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AlunoAssessmentPlanItem"
    ADD CONSTRAINT "AlunoAssessmentPlanItem_assessmentTypeId_fkey" FOREIGN KEY ("assessmentTypeId") REFERENCES public."AssessmentType"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AlunoIntakeForm"
    ADD CONSTRAINT "AlunoIntakeForm_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AlunoProfileReviewSettings"
    ADD CONSTRAINT "AlunoProfileReviewSettings_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_canonicalAlunoId_fkey" FOREIGN KEY ("canonicalAlunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_createdByProfessorId_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_currentStudentContractId_fkey" FOREIGN KEY ("currentStudentContractId") REFERENCES public."StudentContract"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_discardedByProfessorId_fkey" FOREIGN KEY ("discardedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Aluno_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_actor_professor_fkey" FOREIGN KEY ("actorProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_actor_user_fkey" FOREIGN KEY ("actorUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_aluno_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_assessment_fkey" FOREIGN KEY ("assessmentId") REFERENCES public."AnthropometryAssessment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentCorrection"
    ADD CONSTRAINT "AnthropometryAssessmentCorrection_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentLifecycle"
    ADD CONSTRAINT "AnthropometryAssessmentLifecycle_aluno_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentLifecycle"
    ADD CONSTRAINT "AnthropometryAssessmentLifecycle_assessment_fkey" FOREIGN KEY ("assessmentId") REFERENCES public."AnthropometryAssessment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentLifecycle"
    ADD CONSTRAINT "AnthropometryAssessmentLifecycle_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentValue"
    ADD CONSTRAINT "AnthropometryAssessmentValue_assessmentId_fkey" FOREIGN KEY ("assessmentId") REFERENCES public."AnthropometryAssessment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessmentValue"
    ADD CONSTRAINT "AnthropometryAssessmentValue_segmentId_fkey" FOREIGN KEY ("segmentId") REFERENCES public."AnthropometrySegment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryAssessment"
    ADD CONSTRAINT "AnthropometryAssessment_professorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AnthropometryObservation"
    ADD CONSTRAINT "AnthropometryObservation_assessmentId_fkey" FOREIGN KEY ("assessmentId") REFERENCES public."AnthropometryAssessment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometryObservation"
    ADD CONSTRAINT "AnthropometryObservation_segmentId_fkey" FOREIGN KEY ("segmentId") REFERENCES public."AnthropometrySegment"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AnthropometrySegmentCompletionRequirement"
    ADD CONSTRAINT "AnthropometrySegmentCompletionRequirement_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometrySegmentCompletionRequirement"
    ADD CONSTRAINT "AnthropometrySegmentCompletionRequirement_segment_fkey" FOREIGN KEY ("segmentId") REFERENCES public."AnthropometrySegment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AnthropometrySegment"
    ADD CONSTRAINT "AnthropometrySegment_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AssessmentAuditLog"
    ADD CONSTRAINT "AssessmentAuditLog_assessmentId_fkey" FOREIGN KEY ("assessmentId") REFERENCES public."Assessment"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AssessmentAuditLog"
    ADD CONSTRAINT "AssessmentAuditLog_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AssessmentType"
    ADD CONSTRAINT "AssessmentType_afterTypeId_fkey" FOREIGN KEY ("afterTypeId") REFERENCES public."AssessmentType"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AssessmentType"
    ADD CONSTRAINT "AssessmentType_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Assessment"
    ADD CONSTRAINT "Assessment_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Assessment"
    ADD CONSTRAINT "Assessment_professorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Assessment"
    ADD CONSTRAINT "Assessment_typeId_fkey" FOREIGN KEY ("typeId") REFERENCES public."AssessmentType"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Athlete_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Aluno"
    ADD CONSTRAINT "Athlete_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPlanningCycle"
    ADD CONSTRAINT "CapacityPlanningCycle_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPlanningCycle"
    ADD CONSTRAINT "CapacityPlanningCycle_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPlanningCycle"
    ADD CONSTRAINT "CapacityPlanningCycle_parentId_fkey" FOREIGN KEY ("parentId") REFERENCES public."CapacityPlanningCycle"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."CapacityPlanningCycle"
    ADD CONSTRAINT "CapacityPlanningCycle_responsibleProfessorId_fkey" FOREIGN KEY ("responsibleProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityPrescriptionAlertRecord"
    ADD CONSTRAINT "CapacityPrescriptionAlertRecord_versionId_fkey" FOREIGN KEY ("versionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionGoalLink"
    ADD CONSTRAINT "CapacityPrescriptionGoalLink_goalId_fkey" FOREIGN KEY ("goalId") REFERENCES public."ProntuarioGoal"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityPrescriptionGoalLink"
    ADD CONSTRAINT "CapacityPrescriptionGoalLink_versionId_fkey" FOREIGN KEY ("versionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionParameterSet"
    ADD CONSTRAINT "CapacityPrescriptionParameterSet_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionParameterSet"
    ADD CONSTRAINT "CapacityPrescriptionParameterSet_createdByProfessorId_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityPrescriptionSource"
    ADD CONSTRAINT "CapacityPrescriptionSource_versionId_fkey" FOREIGN KEY ("versionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionVersion"
    ADD CONSTRAINT "CapacityPrescriptionVersion_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionVersion"
    ADD CONSTRAINT "CapacityPrescriptionVersion_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionVersion"
    ADD CONSTRAINT "CapacityPrescriptionVersion_prescriptionId_fkey" FOREIGN KEY ("prescriptionId") REFERENCES public."CapacityPrescription"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescriptionVersion"
    ADD CONSTRAINT "CapacityPrescriptionVersion_responsibleProfessorId_fkey" FOREIGN KEY ("responsibleProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityPrescription"
    ADD CONSTRAINT "CapacityPrescription_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescription"
    ADD CONSTRAINT "CapacityPrescription_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityPrescription"
    ADD CONSTRAINT "CapacityPrescription_createdByProfessorId_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityPrescription"
    ADD CONSTRAINT "CapacityPrescription_updatedByProfessorId_fkey" FOREIGN KEY ("updatedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CapacityTechnicalCatalogItem"
    ADD CONSTRAINT "CapacityTechnicalCatalogItem_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CapacityTechnicalCatalogItem"
    ADD CONSTRAINT "CapacityTechnicalCatalogItem_createdByProfessorId_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CollaboratorContract"
    ADD CONSTRAINT "CollaboratorContract_collaboratorId_fkey" FOREIGN KEY ("collaboratorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."CollaboratorContract"
    ADD CONSTRAINT "CollaboratorContract_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."GeneratedContract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."CollaboratorFunctionOption"
    ADD CONSTRAINT "CollaboratorFunctionOption_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock"
    ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_assemblyVersion_fkey" FOREIGN KEY ("assemblyVersionId") REFERENCES public."ConsolidatedPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionCapacityBlock"
    ADD CONSTRAINT "ConsolidatedPrescriptionCapacityBlock_capacityVersion_fkey" FOREIGN KEY ("capacityPrescriptionVersionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionDataRef"
    ADD CONSTRAINT "ConsolidatedPrescriptionDataRef_assemblyVersion_fkey" FOREIGN KEY ("assemblyVersionId") REFERENCES public."ConsolidatedPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionDataRef"
    ADD CONSTRAINT "ConsolidatedPrescriptionDataRef_responsibleProfessor_fkey" FOREIGN KEY ("responsibleProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_aluno_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_assembly_fkey" FOREIGN KEY ("assemblyId") REFERENCES public."ConsolidatedPrescription"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_plan_fkey" FOREIGN KEY ("trainingPlanId") REFERENCES public."TrainingPlan"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_professor_fkey" FOREIGN KEY ("releasedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_releasedVersion_fkey" FOREIGN KEY ("releasedAssemblyVersionId") REFERENCES public."ConsolidatedPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_sourceVersion_fkey" FOREIGN KEY ("sourceAssemblyVersionId") REFERENCES public."ConsolidatedPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionOperationalRelease"
    ADD CONSTRAINT "ConsolidatedPrescriptionOperationalRelease_template_fkey" FOREIGN KEY ("workoutTemplateId") REFERENCES public."WorkoutTemplate"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_aluno_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_approvedByProfessor_fkey" FOREIGN KEY ("approvedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_assembly_fkey" FOREIGN KEY ("assemblyId") REFERENCES public."ConsolidatedPrescription"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_blockedByProfessor_fkey" FOREIGN KEY ("blockedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_createdByProfessor_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_previous_fkey" FOREIGN KEY ("previousVersionId") REFERENCES public."ConsolidatedPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_responsibleProfessor_fkey" FOREIGN KEY ("responsibleProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescriptionVersion"
    ADD CONSTRAINT "ConsolidatedPrescriptionVersion_reviewedByProfessor_fkey" FOREIGN KEY ("reviewedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescription"
    ADD CONSTRAINT "ConsolidatedPrescription_aluno_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescription"
    ADD CONSTRAINT "ConsolidatedPrescription_contract_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ConsolidatedPrescription"
    ADD CONSTRAINT "ConsolidatedPrescription_createdByProfessor_fkey" FOREIGN KEY ("createdByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ConsolidatedPrescription"
    ADD CONSTRAINT "ConsolidatedPrescription_updatedByProfessor_fkey" FOREIGN KEY ("updatedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ContractAuditLog"
    ADD CONSTRAINT "ContractAuditLog_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."GeneratedContract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractDataCloneLog"
    ADD CONSTRAINT "ContractDataCloneLog_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ContractDataCloneLog"
    ADD CONSTRAINT "ContractDataCloneLog_sourceContractId_fkey" FOREIGN KEY ("sourceContractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractDataCloneLog"
    ADD CONSTRAINT "ContractDataCloneLog_targetContractId_fkey" FOREIGN KEY ("targetContractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractSignature"
    ADD CONSTRAINT "ContractSignature_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."GeneratedContract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractTemplateClause"
    ADD CONSTRAINT "ContractTemplateClause_templateId_fkey" FOREIGN KEY ("templateId") REFERENCES public."ContractTemplate"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractTemplate"
    ADD CONSTRAINT "ContractTemplate_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ContractTemplate"
    ADD CONSTRAINT "ContractTemplate_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."CyclicStimulus"
    ADD CONSTRAINT "CyclicStimulus_matrixId_fkey" FOREIGN KEY ("matrixId") REFERENCES public."PeriodizationMatrix"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProfessorAvailability"
    ADD CONSTRAINT "EducatorAvailability_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Educator_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Educator_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ExerciseLibraryRevision"
    ADD CONSTRAINT "ExerciseLibraryRevision_exerciseId_fkey" FOREIGN KEY ("exerciseId") REFERENCES public."ExerciseLibrary"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ExerciseLibraryVersionProvenance"
    ADD CONSTRAINT "ExerciseLibraryVersionProvenance_candidateId_fkey" FOREIGN KEY ("candidateId") REFERENCES public."ExerciseLibrary"(id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE ONLY public."ExerciseLibraryVersionProvenance"
    ADD CONSTRAINT "ExerciseLibraryVersionProvenance_sourceId_fkey" FOREIGN KEY ("sourceId") REFERENCES public."ExerciseLibrary"(id) DEFERRABLE INITIALLY DEFERRED;

ALTER TABLE ONLY public."ExerciseLibrary"
    ADD CONSTRAINT "ExerciseLibrary_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ExerciseLibrary"
    ADD CONSTRAINT "ExerciseLibrary_versionRootId_fkey" FOREIGN KEY ("versionRootId") REFERENCES public."ExerciseLibrary"(id);

ALTER TABLE ONLY public."FixedScheduleSlot"
    ADD CONSTRAINT "FixedScheduleSlot_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."FixedScheduleSlot"
    ADD CONSTRAINT "FixedScheduleSlot_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."FixedScheduleSlot"
    ADD CONSTRAINT "FixedScheduleSlot_spaceId_fkey" FOREIGN KEY ("spaceId") REFERENCES public."TrainingSpace"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_collaboratorId_fkey" FOREIGN KEY ("collaboratorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_companyContractId_fkey" FOREIGN KEY ("companyContractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_professorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."GeneratedContract"
    ADD CONSTRAINT "GeneratedContract_templateId_fkey" FOREIGN KEY ("templateId") REFERENCES public."ContractTemplate"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."HourlyRateLevel"
    ADD CONSTRAINT "HourlyRateLevel_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Integration"
    ADD CONSTRAINT "Integration_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Macrocycle"
    ADD CONSTRAINT "Macrocycle_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."TrainingPlan"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Macronutrients"
    ADD CONSTRAINT "Macronutrients_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Mesocycle"
    ADD CONSTRAINT "Mesocycle_macrocycleId_fkey" FOREIGN KEY ("macrocycleId") REFERENCES public."Macrocycle"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Microcycle"
    ADD CONSTRAINT "Microcycle_mesocycleId_fkey" FOREIGN KEY ("mesocycleId") REFERENCES public."Mesocycle"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."NotificationPreferences"
    ADD CONSTRAINT "NotificationPreferences_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Notification"
    ADD CONSTRAINT "Notification_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."NutritionPlan"
    ADD CONSTRAINT "NutritionPlan_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."NutritionWeekly"
    ADD CONSTRAINT "NutritionWeekly_matrixId_fkey" FOREIGN KEY ("matrixId") REFERENCES public."PeriodizationMatrix"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PeriodizationMatrix"
    ADD CONSTRAINT "PeriodizationMatrix_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."TrainingPlan"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PostWorkoutFeedbackOperation"
    ADD CONSTRAINT "PostWorkoutFeedbackOperation_resultingRevisionId_fkey" FOREIGN KEY ("resultingRevisionId") REFERENCES public."PostWorkoutFeedbackRevision"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PostWorkoutFeedbackRevision"
    ADD CONSTRAINT "PostWorkoutFeedbackRevision_executionId_fkey" FOREIGN KEY ("executionId") REFERENCES public."WorkoutSessionExecution"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."PostWorkoutFeedbackRevision"
    ADD CONSTRAINT "PostWorkoutFeedbackRevision_previousRevisionId_fkey" FOREIGN KEY ("previousRevisionId") REFERENCES public."PostWorkoutFeedbackRevision"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."PostWorkoutFeedbackRevision"
    ADD CONSTRAINT "PostWorkoutFeedbackRevision_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_guardianUserId_fkey" FOREIGN KEY ("guardianUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_revokedByUserId_fkey" FOREIGN KEY ("revokedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."PreRegistrationGuardianAuthorization"
    ADD CONSTRAINT "PreRegistrationGuardianAuthorization_validatedByUserId_fkey" FOREIGN KEY ("validatedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."PreRegistrationInviteEvent"
    ADD CONSTRAINT "PreRegistrationInviteEvent_inviteId_fkey" FOREIGN KEY ("inviteId") REFERENCES public."PreRegistrationInvite"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationInvite"
    ADD CONSTRAINT "PreRegistrationInvite_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationInvite"
    ADD CONSTRAINT "PreRegistrationInvite_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreRegistrationInvite"
    ADD CONSTRAINT "PreRegistrationInvite_replacesInviteId_fkey" FOREIGN KEY ("replacesInviteId") REFERENCES public."PreRegistrationInvite"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."PreWorkoutCheckInOperation"
    ADD CONSTRAINT "PreWorkoutCheckInOperation_checkInId_fkey" FOREIGN KEY ("checkInId") REFERENCES public."PreWorkoutCheckIn"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreWorkoutCheckIn"
    ADD CONSTRAINT "PreWorkoutCheckIn_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreWorkoutCheckIn"
    ADD CONSTRAINT "PreWorkoutCheckIn_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."PreWorkoutCheckIn"
    ADD CONSTRAINT "PreWorkoutCheckIn_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProfessionalActorMembership"
    ADD CONSTRAINT "ProfessionalActorMembership_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProfessionalActorMembership"
    ADD CONSTRAINT "ProfessionalActorMembership_function_contract_fkey" FOREIGN KEY ("collaboratorFunctionId", "contractId") REFERENCES public."CollaboratorFunctionOption"(id, "contractId") ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ProfessionalActorMembership"
    ADD CONSTRAINT "ProfessionalActorMembership_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProfessorManualItem"
    ADD CONSTRAINT "ProfessorManualItem_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Professor_collaboratorFunctionId_fkey" FOREIGN KEY ("collaboratorFunctionId") REFERENCES public."CollaboratorFunctionOption"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Professor_currentCollaboratorContractId_fkey" FOREIGN KEY ("currentCollaboratorContractId") REFERENCES public."CollaboratorContract"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Professor"
    ADD CONSTRAINT "Professor_responsibleManagerId_fkey" FOREIGN KEY ("responsibleManagerId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ProfileReviewPolicy"
    ADD CONSTRAINT "ProfileReviewPolicy_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Profile"
    ADD CONSTRAINT "Profile_legalFinancialProvidedByProfessorId_fkey" FOREIGN KEY ("legalFinancialProvidedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Profile"
    ADD CONSTRAINT "Profile_legalFinancialValidatedByProfessorId_fkey" FOREIGN KEY ("legalFinancialValidatedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."Profile"
    ADD CONSTRAINT "Profile_userId_fkey" FOREIGN KEY ("userId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProgressMetric"
    ADD CONSTRAINT "ProgressMetric_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioActivityHistory"
    ADD CONSTRAINT "ProntuarioActivityHistory_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioAnamnesisFollowUp"
    ADD CONSTRAINT "ProntuarioAnamnesisFollowUp_parqSubmissionId_fkey" FOREIGN KEY ("parqSubmissionId") REFERENCES public."StudentParqSubmission"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ProntuarioAnamnesisFollowUp"
    ADD CONSTRAINT "ProntuarioAnamnesisFollowUp_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioDiscomfortEntry"
    ADD CONSTRAINT "ProntuarioDiscomfortEntry_snapshotId_fkey" FOREIGN KEY ("snapshotId") REFERENCES public."ProntuarioDiscomfortSnapshot"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioDiscomfortSnapshot"
    ADD CONSTRAINT "ProntuarioDiscomfortSnapshot_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioDiscomfortSnapshot"
    ADD CONSTRAINT "ProntuarioDiscomfortSnapshot_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioDiscomfortSnapshot"
    ADD CONSTRAINT "ProntuarioDiscomfortSnapshot_professorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ProntuarioDiscomfortSnapshot"
    ADD CONSTRAINT "ProntuarioDiscomfortSnapshot_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification"
    ADD CONSTRAINT "ProntuarioGoalCapacityClassification_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification"
    ADD CONSTRAINT "ProntuarioGoalCapacityClassification_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification"
    ADD CONSTRAINT "ProntuarioGoalCapacityClassification_goalId_fkey" FOREIGN KEY ("goalId") REFERENCES public."ProntuarioGoal"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioGoalCapacityClassification"
    ADD CONSTRAINT "ProntuarioGoalCapacityClassification_updatedByProfessorId_fkey" FOREIGN KEY ("updatedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ProntuarioGoal"
    ADD CONSTRAINT "ProntuarioGoal_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioHistoryEvent"
    ADD CONSTRAINT "ProntuarioHistoryEvent_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ProntuarioMedicationProcedure"
    ADD CONSTRAINT "ProntuarioMedicationProcedure_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioPainCase"
    ADD CONSTRAINT "ProntuarioPainCase_recordId_fkey" FOREIGN KEY ("recordId") REFERENCES public."ProntuarioRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioPainFollowUp"
    ADD CONSTRAINT "ProntuarioPainFollowUp_painCaseId_fkey" FOREIGN KEY ("painCaseId") REFERENCES public."ProntuarioPainCase"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioRecord"
    ADD CONSTRAINT "ProntuarioRecord_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioRecord"
    ADD CONSTRAINT "ProntuarioRecord_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ProntuarioRecord"
    ADD CONSTRAINT "ProntuarioRecord_professorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ResistedStimulus"
    ADD CONSTRAINT "ResistedStimulus_matrixId_fkey" FOREIGN KEY ("matrixId") REFERENCES public."PeriodizationMatrix"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServiceCommercialOption"
    ADD CONSTRAINT "ServiceCommercialOption_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServiceCommercialOption"
    ADD CONSTRAINT "ServiceCommercialOption_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServiceOption"
    ADD CONSTRAINT "ServiceOption_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServiceOption"
    ADD CONSTRAINT "ServiceOption_parentServiceId_fkey" FOREIGN KEY ("parentServiceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."ServicePlanComponent"
    ADD CONSTRAINT "ServicePlanComponent_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServicePlanComponent"
    ADD CONSTRAINT "ServicePlanComponent_planServiceId_fkey" FOREIGN KEY ("planServiceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServicePlanComponent"
    ADD CONSTRAINT "ServicePlanComponent_targetOptionId_fkey" FOREIGN KEY ("targetOptionId") REFERENCES public."ServiceCommercialOption"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ServicePlanComponent"
    ADD CONSTRAINT "ServicePlanComponent_targetServiceId_fkey" FOREIGN KEY ("targetServiceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."ServicePresentationItem"
    ADD CONSTRAINT "ServicePresentationItem_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."ServicePresentationItem"
    ADD CONSTRAINT "ServicePresentationItem_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentAssessmentMeasurement"
    ADD CONSTRAINT "StudentAssessmentMeasurement_assessmentRecordId_fkey" FOREIGN KEY ("assessmentRecordId") REFERENCES public."StudentAssessmentRecord"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentAssessmentRecord"
    ADD CONSTRAINT "StudentAssessmentRecord_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentAssessmentRecord"
    ADD CONSTRAINT "StudentAssessmentRecord_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentContract"
    ADD CONSTRAINT "StudentContract_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentContract"
    ADD CONSTRAINT "StudentContract_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."GeneratedContract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentContract"
    ADD CONSTRAINT "StudentContract_serviceId_fkey" FOREIGN KEY ("serviceId") REFERENCES public."ServiceOption"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."AlunoExerciseProgress"
    ADD CONSTRAINT "StudentExerciseProgress_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."AlunoExerciseProgress"
    ADD CONSTRAINT "StudentExerciseProgress_exerciseId_fkey" FOREIGN KEY ("exerciseId") REFERENCES public."ExerciseLibrary"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentExternalAccount"
    ADD CONSTRAINT "StudentExternalAccount_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentExternalAccount"
    ADD CONSTRAINT "StudentExternalAccount_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentExternalActivity"
    ADD CONSTRAINT "StudentExternalActivity_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentExternalActivity"
    ADD CONSTRAINT "StudentExternalActivity_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentExternalActivity"
    ADD CONSTRAINT "StudentExternalActivity_externalAccountId_fkey" FOREIGN KEY ("externalAccountId") REFERENCES public."StudentExternalAccount"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentFinancialProfile"
    ADD CONSTRAINT "StudentFinancialProfile_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentFinancialProfile"
    ADD CONSTRAINT "StudentFinancialProfile_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentHealthIntakeRevision"
    ADD CONSTRAINT "StudentHealthIntakeRevision_intakeId_fkey" FOREIGN KEY ("intakeId") REFERENCES public."StudentHealthIntake"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."StudentHealthIntake"
    ADD CONSTRAINT "StudentHealthIntake_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentHealthIntake"
    ADD CONSTRAINT "StudentHealthIntake_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentLifecycleEvent"
    ADD CONSTRAINT "StudentLifecycleEvent_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentLifecycleEvent"
    ADD CONSTRAINT "StudentLifecycleEvent_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_healthIntakeId_fkey" FOREIGN KEY ("healthIntakeId") REFERENCES public."StudentHealthIntake"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_parqConsentAcceptedBy_fkey" FOREIGN KEY ("parqConsentAcceptedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_parqConsentRevokedBy_fkey" FOREIGN KEY ("parqConsentRevokedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."StudentOnboardingProcess"
    ADD CONSTRAINT "StudentOnboardingProcess_parqSubmissionId_fkey" FOREIGN KEY ("parqSubmissionId") REFERENCES public."StudentParqSubmission"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentParqDraft"
    ADD CONSTRAINT "StudentParqDraft_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqDraft"
    ADD CONSTRAINT "StudentParqDraft_consentUser_fkey" FOREIGN KEY ("consentAcceptedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."StudentParqDraft"
    ADD CONSTRAINT "StudentParqDraft_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqLegacyRecord"
    ADD CONSTRAINT "StudentParqLegacyRecord_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqLegacyRecord"
    ADD CONSTRAINT "StudentParqLegacyRecord_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqLegacyRecord"
    ADD CONSTRAINT "StudentParqLegacyRecord_mappedSubmissionId_fkey" FOREIGN KEY ("mappedSubmissionId") REFERENCES public."StudentParqSubmission"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_professorId_fkey" FOREIGN KEY ("reviewedByProfessorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentParqProfessionalReview"
    ADD CONSTRAINT "StudentParqProfessionalReview_submissionId_fkey" FOREIGN KEY ("submissionId") REFERENCES public."StudentParqSubmission"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqSubmission"
    ADD CONSTRAINT "StudentParqSubmission_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentParqSubmission"
    ADD CONSTRAINT "StudentParqSubmission_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentProfileAuditLog"
    ADD CONSTRAINT "StudentProfileAuditLog_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentProfileReview"
    ADD CONSTRAINT "StudentProfileReview_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentProfileReview"
    ADD CONSTRAINT "StudentProfileReview_approvedByUserId_fkey" FOREIGN KEY ("approvedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentProfileReview"
    ADD CONSTRAINT "StudentProfileReview_rejectedByUserId_fkey" FOREIGN KEY ("rejectedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentProfileReview"
    ADD CONSTRAINT "StudentProfileReview_requestedByUserId_fkey" FOREIGN KEY ("requestedByUserId") REFERENCES public."User"(id) ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE ONLY public."StudentProfile"
    ADD CONSTRAINT "StudentProfile_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."StudentProfile"
    ADD CONSTRAINT "StudentProfile_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."SubjectiveScaleItem"
    ADD CONSTRAINT "SubjectiveScaleItem_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."Subscription"
    ADD CONSTRAINT "Subscription_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingExecution"
    ADD CONSTRAINT "TrainingExecution_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingExecution"
    ADD CONSTRAINT "TrainingExecution_microcycleId_fkey" FOREIGN KEY ("microcycleId") REFERENCES public."Microcycle"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingLibrary"
    ADD CONSTRAINT "TrainingLibrary_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingParameter"
    ADD CONSTRAINT "TrainingParameter_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingPlan"
    ADD CONSTRAINT "TrainingPlan_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingPlan"
    ADD CONSTRAINT "TrainingPlan_educatorId_fkey" FOREIGN KEY ("professorId") REFERENCES public."Professor"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."TrainingSpace"
    ADD CONSTRAINT "TrainingSpace_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutCyclicStage"
    ADD CONSTRAINT "WorkoutCyclicStage_parentStageId_fkey" FOREIGN KEY ("parentStageId") REFERENCES public."WorkoutCyclicStage"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutCyclicStage"
    ADD CONSTRAINT "WorkoutCyclicStage_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_capacityVersion_fkey" FOREIGN KEY ("capacityPrescriptionVersionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutDayCapacityOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCapacityOperationalBlock_day_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_capacityVersion_fkey" FOREIGN KEY ("capacityPrescriptionVersionId") REFERENCES public."CapacityPrescriptionVersion"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutDayCyclicOperationalBlock"
    ADD CONSTRAINT "WorkoutDayCyclicOperationalBlock_day_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutDay"
    ADD CONSTRAINT "WorkoutDay_templateId_fkey" FOREIGN KEY ("templateId") REFERENCES public."WorkoutTemplate"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExecution"
    ADD CONSTRAINT "WorkoutExecution_athleteId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExecution"
    ADD CONSTRAINT "WorkoutExecution_workoutExerciseId_fkey" FOREIGN KEY ("workoutExerciseId") REFERENCES public."WorkoutExercise"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExerciseBlock"
    ADD CONSTRAINT "WorkoutExerciseBlock_workoutExerciseId_fkey" FOREIGN KEY ("workoutExerciseId") REFERENCES public."WorkoutExercise"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExercisePlannedSet"
    ADD CONSTRAINT "WorkoutExercisePlannedSet_blockId_fkey" FOREIGN KEY ("blockId") REFERENCES public."WorkoutExerciseBlock"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExercise"
    ADD CONSTRAINT "WorkoutExercise_exerciseId_fkey" FOREIGN KEY ("exerciseId") REFERENCES public."ExerciseLibrary"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutExercise"
    ADD CONSTRAINT "WorkoutExercise_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutReleasedExerciseSnapshot"
    ADD CONSTRAINT "WorkoutReleasedExerciseSnapshot_workoutExerciseId_fkey" FOREIGN KEY ("workoutExerciseId") REFERENCES public."WorkoutExercise"(id) ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutResistanceGroupMember"
    ADD CONSTRAINT "WorkoutResistanceGroupMember_groupId_fkey" FOREIGN KEY ("groupId") REFERENCES public."WorkoutResistanceGroup"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutResistanceGroupMember"
    ADD CONSTRAINT "WorkoutResistanceGroupMember_workoutExerciseId_fkey" FOREIGN KEY ("workoutExerciseId") REFERENCES public."WorkoutExercise"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutResistanceGroup"
    ADD CONSTRAINT "WorkoutResistanceGroup_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_completedByOperationId_fkey" FOREIGN KEY ("completedByOperationId") REFERENCES public."WorkoutSessionExecutionOperation"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_executionId_fkey" FOREIGN KEY ("executionId") REFERENCES public."WorkoutSessionExecution"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_plannedSetId_fkey" FOREIGN KEY ("plannedSetId") REFERENCES public."WorkoutExercisePlannedSet"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_plannedUnitId_fkey" FOREIGN KEY ("plannedUnitId") REFERENCES public."WorkoutExercise"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionExecutionItem"
    ADD CONSTRAINT "WorkoutSessionExecutionItem_substitutionId_fkey" FOREIGN KEY ("substitutionId") REFERENCES public."WorkoutSubstitution"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionExecutionOperation"
    ADD CONSTRAINT "WorkoutSessionExecutionOperation_executionId_fkey" FOREIGN KEY ("executionId") REFERENCES public."WorkoutSessionExecution"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSessionExecutionOperation"
    ADD CONSTRAINT "WorkoutSessionExecutionOperation_lifecycleEventId_fkey" FOREIGN KEY ("lifecycleEventId") REFERENCES public."StudentLifecycleEvent"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionExecution"
    ADD CONSTRAINT "WorkoutSessionExecution_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSessionPauseInterval"
    ADD CONSTRAINT "WorkoutSessionPauseInterval_executionId_fkey" FOREIGN KEY ("executionId") REFERENCES public."WorkoutSessionExecution"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSessionResistanceRest"
    ADD CONSTRAINT "WorkoutSessionResistanceRest_afterPlannedSetId_fkey" FOREIGN KEY ("afterPlannedSetId") REFERENCES public."WorkoutExercisePlannedSet"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSessionResistanceRest"
    ADD CONSTRAINT "WorkoutSessionResistanceRest_executionId_fkey" FOREIGN KEY ("executionId") REFERENCES public."WorkoutSessionExecution"(id) ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE ONLY public."WorkoutSubstitution"
    ADD CONSTRAINT "WorkoutSubstitution_alunoId_fkey" FOREIGN KEY ("alunoId") REFERENCES public."Aluno"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSubstitution"
    ADD CONSTRAINT "WorkoutSubstitution_contractId_fkey" FOREIGN KEY ("contractId") REFERENCES public."Contract"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutSubstitution"
    ADD CONSTRAINT "WorkoutSubstitution_workoutDayId_fkey" FOREIGN KEY ("workoutDayId") REFERENCES public."WorkoutDay"(id) ON UPDATE CASCADE ON DELETE RESTRICT;

ALTER TABLE ONLY public."WorkoutTemplate"
    ADD CONSTRAINT "WorkoutTemplate_planId_fkey" FOREIGN KEY ("planId") REFERENCES public."TrainingPlan"(id) ON UPDATE CASCADE ON DELETE CASCADE;

CREATE TRIGGER "AdipometryAssessmentInvalidateCapacityWarningConfirmation" BEFORE UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."invalidateAdipometryCapacityWarningConfirmation"();

CREATE TRIGGER "AdipometryAssessmentValidateResponsibleProfessor" BEFORE INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."validateAdipometryResponsibleProfessor"();

CREATE TRIGGER "AdipometryAssessment_00_active_approval_hash_guard" BEFORE INSERT OR UPDATE OF status, "contractId", "protocolId", "protocolCode", "protocolVersion" ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryApprovalHashAtCompletion"();

CREATE TRIGGER "AdipometryAssessment_00_allocate_identity" BEFORE INSERT ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."allocateAdipometryAssessmentIdentity"();

CREATE TRIGGER "AdipometryAssessment_00_canonical_demographics" BEFORE INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."canonicalizeAdipometryDemographics"();

CREATE TRIGGER "AdipometryAssessment_00z_validate_canonical_profile" BEFORE INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."validateAdipometryCanonicalProtocolProfile"();

CREATE TRIGGER "AdipometryAssessment_01_canonicalize_completion" BEFORE INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."canonicalizeAdipometryCompletion"();

CREATE TRIGGER "AdipometryAssessment_active_approval_insert_guard" BEFORE INSERT ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryActiveContractApproval"();

CREATE TRIGGER "AdipometryAssessment_active_approval_update_guard" BEFORE UPDATE OF status, "contractId", "protocolId", "protocolCode", "protocolVersion" ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryActiveContractApproval"();

CREATE TRIGGER "AdipometryAssessment_audit_after_insert" AFTER INSERT ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."recordAdipometryAuditEvent"();

CREATE TRIGGER "AdipometryAssessment_audit_after_update" AFTER UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."recordAdipometryAuditEvent"();

CREATE TRIGGER "AdipometryAssessment_completed_immutable" BEFORE UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."protectCompletedAdipometryAssessment"();

CREATE TRIGGER "AdipometryAssessment_completed_no_delete" BEFORE DELETE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."preventCompletedAdipometryDeletion"();

CREATE TRIGGER "AdipometryAssessment_correction_link_after_write" AFTER INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."linkAdipometryCorrection"();

CREATE TRIGGER "AdipometryAssessment_preserve_protocol_sex_provenance" BEFORE UPDATE OF "protocolSex", "profileSexSnapshot", "protocolSexSource", "protocolSexConfirmedByUserId", "protocolSexConfirmedAt", "protocolSexOverrideReason" ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."preserveAdipometryProtocolSexDecisionProvenance"();

CREATE TRIGGER "AdipometryAssessment_state_guard" BEFORE INSERT OR UPDATE ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."validateAdipometryAssessmentState"();

CREATE TRIGGER "AdipometryAuditEvent_actor_guard" BEFORE INSERT OR UPDATE ON public."AdipometryAuditEvent" FOR EACH ROW EXECUTE FUNCTION public."validateAdipometryAuditEvent"();

CREATE TRIGGER "AdipometryAuditEvent_append_only" BEFORE DELETE OR UPDATE ON public."AdipometryAuditEvent" FOR EACH ROW EXECUTE FUNCTION public."protectAdipometryAuditEvent"();

CREATE TRIGGER "AdipometryClinicalResponsibility_00_temporal_authority" BEFORE INSERT OR UPDATE ON public."AdipometryClinicalResponsibility" FOR EACH ROW EXECUTE FUNCTION public."enforceAdipometryResponsibilityTemporalAuthority"();

CREATE TRIGGER "AdipometryClinicalResponsibility_guard" BEFORE INSERT OR DELETE OR UPDATE ON public."AdipometryClinicalResponsibility" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryClinicalResponsibility"();

CREATE TRIGGER "AdipometryProtocolApproval_00_reference_snapshot_guard" BEFORE INSERT OR UPDATE ON public."AdipometryProtocolApproval" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryProtocolApprovalReferenceSnapshot"();

CREATE TRIGGER "AdipometryProtocolApproval_01_specification_hash_guard" BEFORE INSERT OR UPDATE ON public."AdipometryProtocolApproval" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryProtocolApprovalHash"();

CREATE TRIGGER "AdipometryProtocolApproval_02_temporal_actor_guard" BEFORE INSERT OR UPDATE ON public."AdipometryProtocolApproval" FOR EACH ROW EXECUTE FUNCTION public."enforceAdipometryApprovalTemporalAuthority"();

CREATE TRIGGER "AdipometryProtocolApproval_guard" BEFORE INSERT OR DELETE OR UPDATE ON public."AdipometryProtocolApproval" FOR EACH ROW EXECUTE FUNCTION public."guardAdipometryProtocolApproval"();

CREATE TRIGGER "AdipometryProtocol_00_contract_approval_freeze" BEFORE DELETE OR UPDATE ON public."AdipometryProtocol" FOR EACH ROW EXECUTE FUNCTION public."freezeAdipometryProtocolAfterContractApproval"();

CREATE TRIGGER "AdipometryProtocol_approved_immutable" BEFORE DELETE OR UPDATE ON public."AdipometryProtocol" FOR EACH ROW EXECUTE FUNCTION public."protectApprovedAdipometryProtocol"();

CREATE TRIGGER "AlunoIntakeForm_read_only_after_issue_272" BEFORE INSERT OR UPDATE ON public."AlunoIntakeForm" FOR EACH ROW EXECUTE FUNCTION public.reject_legacy_aluno_intake_write();

CREATE TRIGGER "Aluno_block_duplicate_consolidation_with_owned_health_data" BEFORE UPDATE OF status, "discardReason", "canonicalAlunoId" ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.block_duplicate_consolidation_with_owned_health_data();

CREATE TRIGGER "Aluno_enforce_canonical_duplicate_link" BEFORE INSERT OR UPDATE OF "canonicalAlunoId", "contractId" ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.enforce_aluno_canonical_duplicate_link();

CREATE TRIGGER "Aluno_invalidate_pre_registration_review" AFTER UPDATE OF "leadName", "leadCpfNormalized", "leadPhoneNormalized", "leadAdditionalPhoneNormalized", "leadEmailNormalized", "leadAdditionalEmailNormalized", "birthDate", "leadOrigin", "professorId" ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.invalidate_pre_registration_review_on_identity_change();

CREATE TRIGGER "Aluno_propagate_interest_service_to_student_contract" AFTER UPDATE OF "serviceId" ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.propagate_aluno_interest_service_to_student_contract();

CREATE TRIGGER "Aluno_validate_canonical_link" BEFORE INSERT OR UPDATE OF "canonicalAlunoId", "contractId" ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.validate_aluno_canonical_link();

CREATE TRIGGER "CollaboratorContract_validate_document_party" BEFORE INSERT OR UPDATE OF "collaboratorId", "contractId", origin ON public."CollaboratorContract" FOR EACH ROW EXECUTE FUNCTION public.validate_collaborator_contract_document_party();

CREATE TRIGGER "CollaboratorFunctionOption_seed_adipometry_clinical_permissions" AFTER INSERT ON public."CollaboratorFunctionOption" FOR EACH ROW EXECUTE FUNCTION public."seedAdipometryClinicalPermissionsForCollaboratorFunction"();

CREATE TRIGGER "ConsolidatedPrescriptionCapacityBlock_scope_guard" BEFORE INSERT OR UPDATE ON public."ConsolidatedPrescriptionCapacityBlock" FOR EACH ROW EXECUTE FUNCTION public.validate_consolidated_capacity_block_scope();

CREATE TRIGGER "ConsolidatedPrescriptionDataRef_scope_guard" BEFORE INSERT OR UPDATE ON public."ConsolidatedPrescriptionDataRef" FOR EACH ROW EXECUTE FUNCTION public.validate_consolidated_data_ref_scope();

CREATE TRIGGER "ConsolidatedPrescriptionOperationalRelease_immutable_guard" BEFORE DELETE OR UPDATE ON public."ConsolidatedPrescriptionOperationalRelease" FOR EACH ROW EXECUTE FUNCTION public.prevent_consolidated_operational_release_mutation();

CREATE TRIGGER "ConsolidatedPrescriptionOperationalRelease_scope_guard" BEFORE INSERT OR UPDATE ON public."ConsolidatedPrescriptionOperationalRelease" FOR EACH ROW EXECUTE FUNCTION public.validate_consolidated_operational_release_scope();

CREATE TRIGGER "ConsolidatedPrescriptionVersion_scope_guard" BEFORE INSERT OR UPDATE ON public."ConsolidatedPrescriptionVersion" FOR EACH ROW EXECUTE FUNCTION public.validate_consolidated_prescription_version_scope();

CREATE TRIGGER "ConsolidatedPrescription_scope_guard" BEFORE INSERT OR UPDATE ON public."ConsolidatedPrescription" FOR EACH ROW EXECUTE FUNCTION public.validate_consolidated_prescription_scope();

CREATE TRIGGER "GeneratedContract_propagate_service_to_student_contract" AFTER UPDATE OF "serviceId" ON public."GeneratedContract" FOR EACH ROW EXECUTE FUNCTION public.propagate_generated_contract_service_to_student_contract();

CREATE TRIGGER "GeneratedContract_protect_terminal_status" BEFORE UPDATE OF status, "cancelledAt", "publicTokenHash", "publicTokenExpiresAt" ON public."GeneratedContract" FOR EACH ROW EXECUTE FUNCTION public.protect_generated_contract_terminal_status();

CREATE TRIGGER "GeneratedContract_validate_party" BEFORE INSERT OR UPDATE OF "companyContractId", "templateId", "partyType", "alunoId", "collaboratorId", "professorId" ON public."GeneratedContract" FOR EACH ROW EXECUTE FUNCTION public.validate_generated_contract_party();

CREATE TRIGGER "GuardianAuthorization_bump_pre_registration_version" AFTER UPDATE OF status, "guardianUserId", "contractId" ON public."PreRegistrationGuardianAuthorization" FOR EACH ROW EXECUTE FUNCTION public.bump_pre_registration_version_on_guardian_authorization_change();

CREATE CONSTRAINT TRIGGER "Professor_validate_current_collaborator_contract" AFTER INSERT OR UPDATE OF "currentCollaboratorContractId" ON public."Professor" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.validate_professor_current_collaborator_contract();

CREATE TRIGGER "StudentContract_cancel_unsigned_document_insert" AFTER INSERT ON public."StudentContract" FOR EACH ROW EXECUTE FUNCTION public.cancel_unsigned_generated_contract_from_student_contract();

CREATE TRIGGER "StudentContract_cancel_unsigned_document_update" AFTER UPDATE OF status, "canceledAt" ON public."StudentContract" FOR EACH ROW WHEN ((new.status = 'canceled'::public."StudentContractStatus")) EXECUTE FUNCTION public.cancel_unsigned_generated_contract_from_student_contract();

CREATE TRIGGER "StudentContract_enforce_contract_service_insert" BEFORE INSERT ON public."StudentContract" FOR EACH ROW EXECUTE FUNCTION public.enforce_student_contract_service_authority();

CREATE TRIGGER "StudentContract_enforce_contract_service_update" BEFORE UPDATE OF "contractId", "alunoId", "serviceId" ON public."StudentContract" FOR EACH ROW EXECUTE FUNCTION public.enforce_student_contract_service_authority();

CREATE TRIGGER "StudentContract_validate_document_party" BEFORE INSERT OR UPDATE OF "alunoId", "contractId" ON public."StudentContract" FOR EACH ROW EXECUTE FUNCTION public.validate_student_contract_document_party();

CREATE TRIGGER "StudentOnboardingProcess_minor_claim_guard" BEFORE UPDATE OF "claimedByUserId", "claimRole" ON public."StudentOnboardingProcess" FOR EACH ROW EXECUTE FUNCTION public.enforce_minor_student_claim_authorization();

CREATE TRIGGER "StudentParqDraft_tenant_guard" BEFORE INSERT OR UPDATE OF "alunoId", "contractId" ON public."StudentParqDraft" FOR EACH ROW EXECUTE FUNCTION public.validate_student_parq_tenant();

CREATE TRIGGER "StudentParqLegacyRecord_tenant_guard" BEFORE INSERT OR UPDATE OF "alunoId", "contractId" ON public."StudentParqLegacyRecord" FOR EACH ROW EXECUTE FUNCTION public.validate_student_parq_tenant();

CREATE TRIGGER "StudentParqProfessionalReview_tenant_guard" BEFORE INSERT OR UPDATE OF "submissionId", "alunoId", "contractId" ON public."StudentParqProfessionalReview" FOR EACH ROW EXECUTE FUNCTION public.validate_student_parq_tenant();

CREATE TRIGGER "StudentParqSubmission_tenant_guard" BEFORE INSERT OR UPDATE OF "alunoId", "contractId" ON public."StudentParqSubmission" FOR EACH ROW EXECUTE FUNCTION public.validate_student_parq_tenant();

CREATE TRIGGER "StudentProfile_bump_pre_registration_version" AFTER UPDATE OF "identificationData" ON public."StudentProfile" FOR EACH ROW EXECUTE FUNCTION public.bump_pre_registration_version_on_identity_change();

CREATE TRIGGER "WorkoutDayCapacityOperationalBlock_consolidated_release_insert_" BEFORE INSERT ON public."WorkoutDayCapacityOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.guard_consolidated_released_workout_capacity_block_insert();

CREATE TRIGGER "WorkoutDayCapacityOperationalBlock_immutable_guard" BEFORE DELETE OR UPDATE ON public."WorkoutDayCapacityOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.prevent_workout_day_capacity_operational_block_mutation();

CREATE TRIGGER "WorkoutDayCapacityOperationalBlock_scope_guard" BEFORE INSERT OR UPDATE ON public."WorkoutDayCapacityOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.validate_workout_day_capacity_operational_block();

CREATE TRIGGER "WorkoutDayCyclicOperationalBlock_immutable_guard" BEFORE DELETE OR UPDATE ON public."WorkoutDayCyclicOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.prevent_workout_day_capacity_operational_block_mutation();

CREATE TRIGGER "WorkoutDayCyclicOperationalBlock_release_insert_guard" BEFORE INSERT ON public."WorkoutDayCyclicOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.guard_consolidated_released_workout_capacity_block_insert();

CREATE TRIGGER "WorkoutDayCyclicOperationalBlock_scope_guard" BEFORE INSERT OR UPDATE ON public."WorkoutDayCyclicOperationalBlock" FOR EACH ROW EXECUTE FUNCTION public.validate_workout_day_capacity_operational_block();

CREATE TRIGGER "WorkoutDay_consolidated_release_immutable_guard" BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutDay" FOR EACH ROW EXECUTE FUNCTION public.guard_consolidated_released_workout_day();

CREATE TRIGGER "WorkoutExercise_consolidated_release_immutable_guard" BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutExercise" FOR EACH ROW EXECUTE FUNCTION public.guard_consolidated_released_workout_exercise();

CREATE TRIGGER "WorkoutTemplate_consolidated_release_immutable_guard" BEFORE DELETE OR UPDATE ON public."WorkoutTemplate" FOR EACH ROW EXECUTE FUNCTION public.guard_consolidated_released_workout_template();

CREATE TRIGGER anthropometry_assessment_immutable_update BEFORE UPDATE ON public."AnthropometryAssessment" FOR EACH ROW EXECUTE FUNCTION public.guard_anthropometry_assessment_update();

CREATE TRIGGER anthropometry_observation_immutable_mutation BEFORE INSERT OR DELETE OR UPDATE ON public."AnthropometryObservation" FOR EACH ROW EXECUTE FUNCTION public.guard_anthropometry_assessment_child_mutation();

CREATE TRIGGER anthropometry_value_immutable_mutation BEFORE INSERT OR DELETE OR UPDATE ON public."AnthropometryAssessmentValue" FOR EACH ROW EXECUTE FUNCTION public.guard_anthropometry_assessment_child_mutation();

CREATE TRIGGER capacity_catalog_item_assign_version BEFORE INSERT ON public."CapacityTechnicalCatalogItem" FOR EACH ROW EXECUTE FUNCTION public.assign_capacity_catalog_item_version();

CREATE TRIGGER capacity_planning_cycle_assign_version BEFORE INSERT ON public."CapacityPlanningCycle" FOR EACH ROW EXECUTE FUNCTION public.assign_capacity_planning_cycle_version();

CREATE TRIGGER guard_active_service_plan_component_target_trigger BEFORE INSERT OR UPDATE OF "targetServiceId", "targetOptionId", "isActive", "contractId" ON public."ServicePlanComponent" FOR EACH ROW EXECUTE FUNCTION public.guard_active_service_plan_component_target();

CREATE TRIGGER health_intake_capture_revision AFTER INSERT OR UPDATE ON public."StudentHealthIntake" FOR EACH ROW EXECUTE FUNCTION public.capture_health_intake_revision();

CREATE TRIGGER health_intake_history_immutable BEFORE DELETE OR UPDATE ON public."StudentHealthIntakeRevision" FOR EACH ROW EXECUTE FUNCTION public.prnt_history_append_only();

CREATE TRIGGER issue394_exercise_after_write AFTER INSERT OR UPDATE ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue394_exercise_revision_after_write();

CREATE TRIGGER issue394_exercise_before_write BEFORE INSERT OR UPDATE ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue394_exercise_revision_before_write();

CREATE TRIGGER issue394_exercise_canonical_name_guard BEFORE INSERT OR UPDATE ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue394_reject_duplicate_exercise_name();

CREATE TRIGGER issue394_revision_append_only BEFORE DELETE OR UPDATE ON public."ExerciseLibraryRevision" FOR EACH ROW EXECUTE FUNCTION public.issue394_forbid_revision_rewrite();

CREATE CONSTRAINT TRIGGER issue398_complete_repeat_group_guard AFTER INSERT OR DELETE OR UPDATE ON public."WorkoutCyclicStage" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.issue398_assert_complete_repeat_group();

CREATE TRIGGER issue398_cyclic_stage_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutCyclicStage" FOR EACH ROW EXECUTE FUNCTION public.issue398_guard_cyclic_stage();

CREATE CONSTRAINT TRIGGER issue399_block_positions_contiguous AFTER INSERT OR DELETE OR UPDATE ON public."WorkoutExerciseBlock" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_block_positions();

CREATE TRIGGER issue399_day_parent_identity BEFORE UPDATE OF "templateId" ON public."WorkoutDay" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_day_parent_identity();

CREATE TRIGGER issue399_execution_graph_integrity BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutSessionExecution" FOR EACH ROW EXECUTE FUNCTION public.issue399_validate_execution_graph();

CREATE TRIGGER issue399_execution_item_immutability BEFORE DELETE OR UPDATE ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_execution_item_immutability();

CREATE TRIGGER issue399_execution_start_day_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutDay" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_day_legacy_execution_lock();

CREATE TRIGGER issue399_execution_start_exercise_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutExercise" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_exercise_legacy_execution_lock();

CREATE TRIGGER issue399_execution_start_template_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutTemplate" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_template_legacy_execution_lock();

CREATE TRIGGER issue399_exercise_graph_identity BEFORE INSERT OR UPDATE OF "workoutDayId", "exerciseId" ON public."WorkoutExercise" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_exercise_graph_identity();

CREATE TRIGGER issue399_freeze_blocks BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutExerciseBlock" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_planned_structure_integrity();

CREATE TRIGGER issue399_freeze_sets BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutExercisePlannedSet" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_planned_structure_integrity();

CREATE TRIGGER issue399_legacy_execution_row_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutExecution" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_legacy_execution_row();

CREATE TRIGGER issue399_match_execution_set_trigger BEFORE INSERT OR UPDATE OF "executionId", "plannedSetId", "plannedUnitId" ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue399_match_execution_set();

CREATE CONSTRAINT TRIGGER issue399_set_positions_contiguous AFTER INSERT OR DELETE OR UPDATE ON public."WorkoutExercisePlannedSet" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_set_positions();

CREATE TRIGGER issue399_template_parent_identity BEFORE UPDATE OF "planId" ON public."WorkoutTemplate" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_template_parent_identity();

CREATE TRIGGER issue399_terminal_execution_item_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_terminal_execution_child();

CREATE TRIGGER issue399_terminal_execution_operation_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutSessionExecutionOperation" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_terminal_execution_child();

CREATE TRIGGER issue399_terminal_execution_pause_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutSessionPauseInterval" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_terminal_execution_child();

CREATE TRIGGER issue399_terminal_execution_row_guard BEFORE DELETE OR UPDATE ON public."WorkoutSessionExecution" FOR EACH ROW EXECUTE FUNCTION public.issue399_guard_terminal_execution_row();

CREATE TRIGGER issue400_capture_released_exercise_catalog BEFORE UPDATE OF released ON public."WorkoutTemplate" FOR EACH ROW EXECUTE FUNCTION public.issue400_capture_released_exercise_catalog();

CREATE TRIGGER issue400_group_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutResistanceGroup" FOR EACH ROW EXECUTE FUNCTION public.issue400_guard_resistance_group();

CREATE TRIGGER issue400_group_member_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutResistanceGroupMember" FOR EACH ROW EXECUTE FUNCTION public.issue400_guard_resistance_group();

CREATE CONSTRAINT TRIGGER issue400_group_shape_at_commit AFTER INSERT OR DELETE OR UPDATE ON public."WorkoutResistanceGroup" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.issue400_validate_group_graph();

CREATE TRIGGER issue400_grouped_exercise_day_guard BEFORE UPDATE OF "workoutDayId", "exerciseId" ON public."WorkoutExercise" FOR EACH ROW EXECUTE FUNCTION public.issue400_guard_grouped_exercise_day();

CREATE TRIGGER issue400_grouped_library_category_guard BEFORE UPDATE OF category ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue400_guard_grouped_library_category();

CREATE CONSTRAINT TRIGGER issue400_member_shape_at_commit AFTER INSERT OR DELETE OR UPDATE ON public."WorkoutResistanceGroupMember" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.issue400_validate_group_graph();

CREATE TRIGGER issue400_released_exercise_catalog_guard BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutReleasedExerciseSnapshot" FOR EACH ROW EXECUTE FUNCTION public.issue400_guard_released_exercise_catalog();

CREATE TRIGGER issue401_frozen_plan_guard BEFORE UPDATE OF "plannedSnapshot" ON public."WorkoutSessionExecution" FOR EACH ROW EXECUTE FUNCTION public.issue401_guard_frozen_plan();

CREATE TRIGGER issue401_negative_structured_measurement_guard BEFORE INSERT OR UPDATE OF "sessionValues" ON public."WorkoutSessionExecution" FOR EACH ROW EXECUTE FUNCTION public.issue401_guard_negative_structured_measurements();

CREATE TRIGGER issue404_execution_replacement_identity BEFORE INSERT OR UPDATE OF "executionId", "plannedUnitId", outcome, "substitutionId" ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue404_guard_executed_replacement();

CREATE TRIGGER issue487_check_execution_set_ordinal_trigger BEFORE INSERT OR UPDATE OF "executionId", "plannedUnitId", "plannedSetId", "setNumber" ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue487_check_execution_set_ordinal();

CREATE TRIGGER issue487_guard_completed_operation_trigger BEFORE DELETE OR UPDATE ON public."WorkoutSessionExecutionOperation" FOR EACH ROW EXECUTE FUNCTION public.issue487_guard_completed_operation();

CREATE TRIGGER issue487_guard_completed_set_trigger BEFORE INSERT OR DELETE OR UPDATE ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue487_guard_completed_set();

CREATE TRIGGER issue487_guard_linked_lifecycle_event_trigger BEFORE DELETE OR UPDATE ON public."StudentLifecycleEvent" FOR EACH ROW EXECUTE FUNCTION public.issue487_guard_linked_lifecycle_event();

CREATE CONSTRAINT TRIGGER issue487_require_completion_ledger_trigger AFTER INSERT OR UPDATE ON public."WorkoutSessionExecutionItem" DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN ((new."completedAt" IS NOT NULL)) EXECUTE FUNCTION public.issue487_require_completion_ledger();

CREATE TRIGGER issue487_validate_prelinked_event_trigger BEFORE INSERT OR UPDATE ON public."WorkoutSessionExecutionItem" FOR EACH ROW EXECUTE FUNCTION public.issue487_validate_prelinked_event();

CREATE TRIGGER issue488_guard_rest_identity_trigger BEFORE INSERT OR UPDATE ON public."WorkoutSessionResistanceRest" FOR EACH ROW EXECUTE FUNCTION public.issue488_guard_rest_identity();

CREATE TRIGGER issue570_exercise_content_version BEFORE UPDATE ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue570_content_version_on_update();

CREATE TRIGGER issue582_exercise_version_source_guard BEFORE INSERT OR UPDATE OF "curationStatus" ON public."ExerciseLibrary" FOR EACH ROW EXECUTE FUNCTION public.issue582_check_version_provenance();

CREATE TRIGGER issue582_protect_version_provenance BEFORE INSERT OR DELETE OR UPDATE ON public."ExerciseLibraryVersionProvenance" FOR EACH ROW EXECUTE FUNCTION public.issue582_protect_version_provenance();

CREATE TRIGGER issue_270_aluno_direct_activity BEFORE UPDATE ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.issue_270_touch_aluno_on_direct_update();

CREATE TRIGGER issue_270_invite_projection AFTER INSERT OR DELETE OR UPDATE ON public."PreRegistrationInvite" FOR EACH ROW EXECUTE FUNCTION public.issue_270_refresh_invite_projection();

CREATE TRIGGER issue_270_lifecycle_activity AFTER INSERT ON public."StudentLifecycleEvent" FOR EACH ROW EXECUTE FUNCTION public.issue_270_touch_lifecycle_activity();

CREATE TRIGGER issue_270_onboarding_activity AFTER INSERT OR UPDATE ON public."StudentOnboardingProcess" FOR EACH ROW EXECUTE FUNCTION public.issue_270_touch_onboarding_activity();

CREATE TRIGGER issue_270_parq_follow_up_projection AFTER INSERT OR DELETE OR UPDATE ON public."ProntuarioAnamnesisFollowUp" FOR EACH ROW EXECUTE FUNCTION public.issue_270_refresh_parq_from_follow_up();

CREATE TRIGGER issue_270_parq_submission_projection AFTER INSERT OR DELETE OR UPDATE ON public."StudentParqSubmission" FOR EACH ROW EXECUTE FUNCTION public.issue_270_refresh_parq_from_submission();

CREATE TRIGGER prnt_history_immutable BEFORE DELETE OR UPDATE ON public."ProntuarioHistoryEvent" FOR EACH ROW EXECUTE FUNCTION public.prnt_history_append_only();

CREATE TRIGGER serialize_service_commercial_option_reorder BEFORE UPDATE OF "displayOrder" ON public."ServiceCommercialOption" FOR EACH STATEMENT EXECUTE FUNCTION public.serialize_service_catalog_display_order_updates();

CREATE TRIGGER serialize_service_plan_component_reorder BEFORE UPDATE OF "displayOrder" ON public."ServicePlanComponent" FOR EACH STATEMENT EXECUTE FUNCTION public.serialize_service_catalog_display_order_updates();

CREATE TRIGGER serialize_service_presentation_item_reorder BEFORE UPDATE OF "displayOrder" ON public."ServicePresentationItem" FOR EACH STATEMENT EXECUTE FUNCTION public.serialize_service_catalog_display_order_updates();

CREATE TRIGGER student_lifecycle_legacy_aluno_defaults_trigger BEFORE INSERT ON public."Aluno" FOR EACH ROW EXECUTE FUNCTION public.student_lifecycle_legacy_aluno_defaults();

CREATE TRIGGER touch_service_catalog_component_targets_trigger AFTER INSERT OR DELETE OR UPDATE ON public."ServicePlanComponent" FOR EACH ROW EXECUTE FUNCTION public.touch_service_catalog_component_targets();

CREATE TRIGGER workout_substitution_no_delete BEFORE DELETE ON public."WorkoutSubstitution" FOR EACH ROW EXECUTE FUNCTION public.guard_workout_substitution_history();

CREATE TRIGGER workout_substitution_review_only BEFORE UPDATE ON public."WorkoutSubstitution" FOR EACH ROW EXECUTE FUNCTION public.guard_workout_substitution_history();

CREATE TRIGGER "zzzz_AdipometryAssessment_active_approval_snapshot" BEFORE INSERT OR UPDATE OF status, "contractId", "protocolId", "protocolCode", "protocolVersion" ON public."AdipometryAssessment" FOR EACH ROW EXECUTE FUNCTION public."bindActiveAdipometryApprovalSnapshot"();

REVOKE ALL ON FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date date, p_created_at timestamp with time zone) FROM PUBLIC;

REVOKE ALL ON FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date date, p_created_at timestamp with time zone) FROM CURRENT_USER;

REVOKE ALL ON FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date timestamp without time zone, p_created_at timestamp without time zone) FROM PUBLIC;

REVOKE ALL ON FUNCTION public."createAdipometryDraft"(p_id text, p_contract_id text, p_aluno_id text, p_professor_id text, p_assessment_date timestamp without time zone, p_created_at timestamp without time zone) FROM CURRENT_USER;

INSERT INTO public."AdipometryProtocol" (id, code, version, name, status, "definitionSnapshot", reference, "createdAt", "updatedAt") VALUES ('adpt_protocol_guedes_1991_adult_young_v1', 'GUEDES_1991_ADULT_YOUNG', 1, 'Guedes e Guedes — adultos jovens', 'DRAFT', '{"calculationSkinfoldsBySex":{"FEMALE":["subscapularMm","suprailiacMm","thighMm"],"MALE":["tricepsMm","suprailiacMm","abdominalMm"]},"equations":[{"expression":{"args":[{"left":{"denominator":{"else":{"left":{"op":"constant","value":1.1665},"op":"subtract","right":{"args":[{"op":"constant","value":0.07063},{"op":"log10","value":{"name":"skinfoldTotalMm","op":"variable"}}],"op":"multiply"}},"expected":"MALE","field":"profileCriteria.sex","op":"ifEquals","then":{"left":{"op":"constant","value":1.17136},"op":"subtract","right":{"args":[{"op":"constant","value":0.06706},{"op":"log10","value":{"name":"skinfoldTotalMm","op":"variable"}}],"op":"multiply"}}},"numerator":{"op":"constant","value":4.95},"op":"divide"},"op":"subtract","right":{"op":"constant","value":4.5}},{"op":"constant","value":100}],"op":"multiply"},"id":"siri-body-fat-percentage","output":"bodyFatPercentage"},{"expression":{"denominator":{"op":"constant","value":100},"numerator":{"args":[{"name":"weightKg","op":"variable"},{"name":"bodyFatPercentage","op":"variable"}],"op":"multiply"},"op":"divide"},"id":"absolute-fat-mass","output":"fatMassKg"},{"expression":{"left":{"name":"weightKg","op":"variable"},"op":"subtract","right":{"name":"fatMassKg","op":"variable"}},"id":"lean-mass","output":"leanMassKg"}],"inputScales":{"abdominalMm":1,"subscapularMm":1,"suprailiacMm":1,"thighMm":1,"tricepsMm":1,"weightKg":2},"inputUnits":{"abdominalMm":"mm","subscapularMm":"mm","suprailiacMm":"mm","thighMm":"mm","tricepsMm":"mm","weightKg":"kg"},"internalVersion":"1.0.0","limits":{"blocking":{"abdominalMm":{"max":80.0,"min":0.1},"subscapularMm":{"max":80.0,"min":0.1},"suprailiacMm":{"max":80.0,"min":0.1},"thighMm":{"max":80.0,"min":0.1},"tricepsMm":{"max":80.0,"min":0.1},"weightKg":{"max":999.99,"min":0.01}},"warnings":[{"field":"tricepsMm","max":80.0,"message":"A medida informada pode exceder a capacidade de alguns adipômetros. Confirme a capacidade do equipamento e a técnica de medição antes de concluir a avaliação.","min":45.1},{"field":"subscapularMm","max":80.0,"message":"A medida informada pode exceder a capacidade de alguns adipômetros. Confirme a capacidade do equipamento e a técnica de medição antes de concluir a avaliação.","min":45.1},{"field":"suprailiacMm","max":80.0,"message":"A medida informada pode exceder a capacidade de alguns adipômetros. Confirme a capacidade do equipamento e a técnica de medição antes de concluir a avaliação.","min":45.1},{"field":"abdominalMm","max":80.0,"message":"A medida informada pode exceder a capacidade de alguns adipômetros. Confirme a capacidade do equipamento e a técnica de medição antes de concluir a avaliação.","min":45.1},{"field":"thighMm","max":80.0,"message":"A medida informada pode exceder a capacidade de alguns adipômetros. Confirme a capacidade do equipamento e a técnica de medição antes de concluir a avaliação.","min":45.1}]},"missingDataBehavior":{"incompatibleProfile":"Bloquear cálculo e conclusão com motivo estruturado.","missingRequired":"Bloquear cálculo e conclusão, identificando cada medida obrigatória ausente.","unusedSkinfold":"Preservar quando informada, sem exigir nem incluir no cálculo."},"outputUnits":{"bodyDensity":"g/cm3","bodyFatPercentage":"percent","fatMassKg":"kg","leanMassKg":"kg","skinfoldTotalMm":"mm"},"population":{"ageMaxYears":30,"ageMinYears":18,"maturationCriteria":"Maturação não participa da aplicabilidade deste protocolo para adultos jovens.","maturationRule":{"mode":"NOT_REQUIRED"},"sexCriteria":["MALE","FEMALE"]},"precision":{"bodyDensityScale":8,"internalScale":8,"measurementScale":2,"resultScale":2,"skinfoldTotalScale":1},"protocolSex":{"allowedValues":["male","female"],"selection":"Required confirmation by the authenticated professional. Profile sex is retained as a separate snapshot; divergence requires a reason."},"requiredSkinfolds":["tricepsMm","subscapularMm","suprailiacMm","abdominalMm","thighMm"],"rounding":{"mode":"HALF_UP","stage":"FINAL_RESULTS_ONLY"},"schemaVersion":3,"testVectors":[{"expectedResults":{"bodyFatPercentage":18.12,"fatMassKg":14.49,"leanMassKg":65.51,"skinfoldTotalMm":50.0},"id":"male-25-50mm","inputs":{"ageAtAssessment":25,"measurements":{"abdominalMm":20.0,"subscapularMm":10.0,"suprailiacMm":18.0,"thighMm":10.0,"tricepsMm":12.0,"weightKg":80.0},"profileCriteria":{"maturation":null,"sex":"MALE"}},"tolerance":{"bodyFatPercentage":0.01,"fatMassKg":0.01,"leanMassKg":0.01,"skinfoldTotalMm":0.01}},{"expectedResults":{"bodyFatPercentage":25.55,"fatMassKg":16.6,"leanMassKg":48.4,"skinfoldTotalMm":60.0},"id":"female-27-60mm","inputs":{"ageAtAssessment":27,"measurements":{"abdominalMm":10.0,"subscapularMm":15.0,"suprailiacMm":20.0,"thighMm":25.0,"tricepsMm":10.0,"weightKg":65.0},"profileCriteria":{"maturation":null,"sex":"FEMALE"}},"tolerance":{"bodyFatPercentage":0.01,"fatMassKg":0.01,"leanMassKg":0.01,"skinfoldTotalMm":0.01}},{"expectedResults":{"bodyFatPercentage":25.42,"fatMassKg":17.79,"leanMassKg":52.21,"skinfoldTotalMm":87.3},"id":"male-half-up-87.3mm","inputs":{"ageAtAssessment":25,"measurements":{"abdominalMm":37.3,"subscapularMm":10.0,"suprailiacMm":30.0,"thighMm":10.0,"tricepsMm":20.0,"weightKg":70.0},"profileCriteria":{"maturation":null,"sex":"MALE"}},"tolerance":{"bodyFatPercentage":0.01,"fatMassKg":0.01,"leanMassKg":0.01,"skinfoldTotalMm":0.01}}]}'::jsonb, 'GUEDES, Dartagnan Pinto; GUEDES, Joana Elisabete Ribeiro Pinto. Proposição de equações para predição de quantidade de gordura corporal em adultos jovens. Semina: Ciências Biológicas e da Saúde, v. 12, n. 2, p. 61–70, 1991. DOI: https://doi.org/10.5433/1679-0367.1991v12n2p61', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO public."AdipometryProtocol" (id, code, version, name, status, "definitionSnapshot", reference, "createdAt", "updatedAt") VALUES ('adpt_protocol_guedes_adult_v1', 'GUEDES_ADULT', 1, 'Guedes — adultos', 'DISABLED', '{"availability":"blocked","reason":"Clinical formula, population, limits, rounding, reference and test vectors are pending approval","supersededBy":"GUEDES_1991_ADULT_YOUNG"}'::jsonb, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

INSERT INTO public."AdipometryProtocol" (id, code, version, name, status, "definitionSnapshot", reference, "createdAt", "updatedAt") VALUES ('adpt_protocol_slaughter_v1', 'SLAUGHTER', 1, 'Slaughter', 'DISABLED', '{"availability":"blocked","reason":"Variants and applicability criteria are incomplete"}'::jsonb, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP);

DO $issue559_postflight$
DECLARE p oid; a record;
BEGIN
  FOR a IN SELECT * FROM (VALUES
    ('public."createAdipometryDraft"(text,text,text,text,date,timestamp with time zone)'),
    ('public."createAdipometryDraft"(text,text,text,text,timestamp without time zone,timestamp without time zone)')
  ) AS x(sig)
  LOOP
    p := to_regprocedure(a.sig);
    IF p IS NULL OR has_function_privilege(current_user,p,'EXECUTE')
       OR EXISTS (SELECT FROM pg_proc pr CROSS JOIN LATERAL aclexplode(coalesce(pr.proacl,acldefault('f',pr.proowner))) ace
                   WHERE pr.oid=p AND ace.grantee=0 AND ace.privilege_type='EXECUTE')
    THEN RAISE EXCEPTION 'Issue 559: legacy EXECUTE unexpectedly available'; END IF;
  END LOOP;
END;
$issue559_postflight$;
COMMIT;
