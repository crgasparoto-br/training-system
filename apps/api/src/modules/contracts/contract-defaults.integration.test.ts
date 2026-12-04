import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { PrismaClient } from '@prisma/client';
import { createCapacityExerciseMappingService } from '../capacity-prescriptions/capacity-exercise-mapping.service.js';
import { libraryService } from '../library/library.service.js';
import { workoutService } from '../workout/workout.service.js';
import { assertApprovedWorkoutExerciseIds } from '../workout/workout-planning.helpers.js';
import {
  PRODUCT_ASSESSMENT_TYPES,
  PRODUCT_TRAINING_PARAMETERS,
} from '../../common/product-defaults.js';
import {
  installContractDefaults,
  loadProductExerciseDefaults,
} from './contract-defaults.service.js';

const describeDatabase =
  process.env.RUN_DATABASE_INTEGRATION_TESTS === 'true' ? describe : describe.skip;

const prisma = new PrismaClient();
const concurrentPrisma = new PrismaClient();

describeDatabase('installContractDefaults database integration', () => {
  let targetContractId: string | null = null;
  let actorUserId: string | null = null;
  const originalDefaultContractId = process.env.DEFAULT_CONTRACT_ID;

  afterEach(async () => {
    if (targetContractId) {
      await prisma.companyContract.deleteMany({ where: { id: targetContractId } });
      targetContractId = null;
    }
    if (actorUserId) {
      await prisma.user.delete({ where: { id: actorUserId } });
      actorUserId = null;
    }
    if (originalDefaultContractId === undefined) delete process.env.DEFAULT_CONTRACT_ID;
    else process.env.DEFAULT_CONTRACT_ID = originalDefaultContractId;
  });

  afterAll(async () => {
    await prisma.$disconnect();
    await concurrentPrisma.$disconnect();
  });

  it('persiste os padrões criando somente o contrato alvo da fixture e ignora DEFAULT_CONTRACT_ID inválido', async () => {
    const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    const target = await prisma.companyContract.create({
      data: {
        type: 'academy',
        document: `defaults-target-${suffix}`,
        name: 'Defaults integration target',
      },
    });
    targetContractId = target.id;
    process.env.DEFAULT_CONTRACT_ID = `missing-source-${suffix}`;

    const result = await installContractDefaults(target.id, prisma);

    expect(result.trainingParameters.installed).toBe(PRODUCT_TRAINING_PARAMETERS.length);
    expect(result.assessmentTypes.installed).toBe(PRODUCT_ASSESSMENT_TYPES.length);
    expect(result.exercises.installed).toBe(loadProductExerciseDefaults().length);
    expect(await prisma.trainingParameter.count({ where: { contractId: target.id } })).toBe(
      PRODUCT_TRAINING_PARAMETERS.length
    );
    expect(await prisma.assessmentType.count({ where: { contractId: target.id } })).toBe(
      PRODUCT_ASSESSMENT_TYPES.length
    );
    expect(await prisma.exerciseLibrary.count({ where: { contractId: target.id } })).toBe(
      loadProductExerciseDefaults().length
    );
    expect(await prisma.exerciseLibrary.count({
      where: { contractId: target.id, curationStatus: 'approved', systemDefault: true, legacyGrandfathered: false },
    })).toBe(loadProductExerciseDefaults().length);
    const official = await libraryService.listExercises(target.id);
    expect(official).toHaveLength(loadProductExerciseDefaults().length);
    expect(official.find((entry) => entry.videoUrl)).toBeUndefined(); // unlicensed source URL is admin-only
    const adminCatalog = await libraryService.listExercises(target.id, { scope: 'all' });
    expect(adminCatalog.some((entry) => Boolean(entry.videoUrl))).toBe(true);
    const first = await prisma.exerciseLibrary.findFirstOrThrow({ where: { contractId: target.id } });
    const revision = await prisma.exerciseLibraryRevision.findFirstOrThrow({
      where: { exerciseId: first.id, version: 1, action: 'system_defaults_install' },
    });
    await expect(prisma.exerciseLibraryRevision.update({
      where: { id: revision.id }, data: { action: 'tampered' },
    })).rejects.toThrow();
    await expect(prisma.exerciseLibraryRevision.delete({ where: { id: revision.id } }))
      .rejects.toThrow();
    await prisma.exerciseLibrary.update({
      where: { id: first.id },
      data: { aliases: ['Alternativa exclusiva XyZzY'], curationStatus: 'approved',
        capacity: 'resisted', category: 'RESISTIDO', instructions: ['Posicionar o corpo'],
        videoUrl: null, reviewedByUserId: 'fixture-reviewer', reviewedAt: new Date(),
        lastCurationAction: 'approve' },
    });
    expect((await libraryService.listExercises(target.id, { search: 'xyZZy' }))
      .map((entry) => entry.id)).toContain(first.id);
    expect(await libraryService.listExercises('unknown-foreign-contract', { search: 'xyZZy' }))
      .toEqual([]);
  });


  it('#582: regularizes the same identity and keeps publication eligible during concurrent review', async () => {
    const database = new URL(process.env.DATABASE_URL ?? '');
    if (!['localhost', '127.0.0.1'].includes(database.hostname) || database.pathname !== '/training_system_test') {
      throw new Error('#582 historical release requires the disposable localhost training_system_test service');
    }
    // Released exercise rows are deliberately undeletable. As other release
    // integrations do, leave this unique fixture for the disposable CI DB
    // lifecycle, rather than attempting to bypass the production guard.
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue582-${randomUUID()}`, name: 'Exercise versions' },
    });
    const option = await prisma.collaboratorFunctionOption.create({
      data: { contractId: target.id, name: 'Administrativo', code: `admin-${randomUUID()}` },
    });
    const user = await prisma.user.create({
      data: { email: `issue582-${randomUUID()}@example.com`, type: 'professor', passwordHash: 'test-only' },
    });
    const professor = await prisma.professor.create({
      data: { contractId: target.id, userId: user.id, collaboratorFunctionId: option.id, role: 'master' },
    });
    const root = await prisma.exerciseLibrary.create({ data: {
      contractId: target.id, name: 'Mobilidade de Quadril - Iliopsoas', category: 'MOBILIDADE',
      capacity: 'flexibility', instructions: ['Preparar o movimento'],
      curationStatus: 'approved', systemDefault: true, lastCurationAction: 'system_defaults_install',
    } });
    const technical = await prisma.capacityTechnicalCatalogItem.create({ data: {
      id: randomUUID(), contractId: target.id, category: 'exercise',
      code: 'issue-582-mapping', name: 'Movimento técnico', createdByProfessorId: professor.id,
    } });
    const context = { contractId: target.id, actorProfessorId: professor.id };
    let lockObserved = 0;
    const probeClient = prisma.$extends({
      query: {
        capacityTechnicalCatalogItem: {
          async update({ args, query }) {
            // Independent database session, before the actual mapping write.
            // NOWAIT gives a deterministic proof, not timing-based sleep/polling.
            await expect(concurrentPrisma.$queryRaw`
              SELECT "id" FROM "ExerciseLibrary"
              WHERE "id" = ${root.id} AND "contractId" = ${target.id}
              FOR UPDATE NOWAIT
            `).rejects.toMatchObject({ code: 'P2010', meta: { code: '55P03' } });
            lockObserved++;
            return query(args);
          },
        },
      },
    });
    const mappingWithProbe = createCapacityExerciseMappingService(probeClient as unknown as PrismaClient);
    await expect(mappingWithProbe.setMapping(context, technical.id, root.id, 0))
      .resolves.toMatchObject({ exerciseLibraryId: root.id, mappingRevision: 1 });
    expect(lockObserved).toBe(1);
    const aluno = await prisma.aluno.create({ data: { contractId: target.id, professorId: professor.id } });
    const plan = await prisma.trainingPlan.create({ data: {
      professorId: professor.id, alunoId: aluno.id, name: 'Plano sintético de histórico',
      startDate: new Date('2026-12-01T00:00:00.000Z'), endDate: new Date('2026-12-31T00:00:00.000Z'),
    } });
    const makeDay = async (weekNumber: number) => {
      const date = new Date(Date.UTC(2026, 11, weekNumber === 1 ? 7 : 14));
      const template = await prisma.workoutTemplate.create({ data: {
        planId: plan.id, mesocycleNumber: 1, weekNumber, weekStartDate: date,
      } });
      const day = await prisma.workoutDay.create({ data: { templateId: template.id, dayOfWeek: 1, workoutDate: date } });
      return { template, day };
    };
    const historical = await makeDay(1);
    const planned = await makeDay(2);
    const input = { workoutDayId: historical.day.id, exerciseId: root.id,
      section: 'principal', exerciseOrder: 1 };
    const oldWorkout = await workoutService.addExerciseToDay(input, target.id);
    await expect(workoutService.releaseTemplate(historical.template.id, target.id))
      .resolves.toMatchObject({ released: true });
    const readHistory = () => prisma.workoutExercise.findUniqueOrThrow({
      where: { id: oldWorkout.id }, include: { releasedCatalog: true },
    });
    const frozenWorkout = await readHistory();
    expect(frozenWorkout.exerciseId).toBe(root.id);
    expect(frozenWorkout.releasedCatalog).not.toBeNull();
    const executionDate = new Date('2026-12-07T12:00:00.000Z');
    const oldExecution = await workoutService.recordExecution({
      workoutExerciseId: oldWorkout.id, alunoId: aluno.id, executionDate, repsCompleted: 6, loadUsed: 4,
    });
    const oldProgressKey = { alunoId: aluno.id, exerciseId: root.id };
    const oldProgress = await prisma.alunoExerciseProgress.findUniqueOrThrow({
      where: { alunoId_exerciseId: oldProgressKey },
    });
    expect(oldProgress).toMatchObject({ lastLoad: 4, maxLoad: 4 });
    const results = await Promise.allSettled([
      libraryService.createExerciseVersion(target.id, root.id, { notes: 'Nova orientação' }, root.version, user.id),
      libraryService.createExerciseVersion(target.id, root.id, { notes: 'Candidato concorrente' }, root.version, user.id),
    ]);
    expect(results.filter(result => result.status === 'fulfilled')).toHaveLength(1);
    expect(results.filter(result => result.status === 'rejected')).toHaveLength(1);
    const candidate = await prisma.exerciseLibrary.findFirstOrThrow({ where: { contractId: target.id, versionRootId: root.id } });
    expect(candidate).toMatchObject({ name: root.name, curationStatus: 'draft', contentVersion: root.contentVersion + 1 });
    await expect(prisma.exerciseLibraryVersionProvenance.findUniqueOrThrow({ where: { candidateId: candidate.id } }))
      .resolves.toEqual({ candidateId: candidate.id, sourceId: root.id, sourceExpectedVersion: root.version });
    expect((await libraryService.listExercises(target.id)).map(row => row.id)).toEqual([root.id]);
    expect(await libraryService.listExercises(target.id, { scope: 'all' })).toEqual([
      expect.objectContaining({ id: candidate.id, activeVersion: expect.objectContaining({ id: root.id }) }),
    ]);
    await expect(libraryService.createExerciseVersion('foreign-contract', root.id, {}, root.version, user.id))
      .rejects.toMatchObject({ kind: 'forbidden' });
    const review = await libraryService.reviewExercise(target.id, candidate.id, candidate.version, 'submit', user.id);
    const returned = await libraryService.reviewExercise(target.id, candidate.id, review.version, 'request_changes', user.id);
    expect(returned.contentVersion).toBe(candidate.contentVersion);
    expect((await libraryService.listExercises(target.id)).map(row => row.id)).toEqual([root.id]);
    const pending = await libraryService.reviewExercise(target.id, candidate.id, returned.version, 'submit', user.id);
    const published = await libraryService.reviewExercise(target.id, candidate.id, pending.version, 'approve', user.id);
    expect(published.contentVersion).toBe(candidate.contentVersion);
    const official = await libraryService.listExercises(target.id);
    expect(official.map(row => row.id)).toEqual([candidate.id]);
    const progress = await libraryService.getExerciseById(target.id, candidate.id, true);
    for (const publicRow of [published, official[0], progress]) {
      expect(publicRow).not.toBeNull();
      expect(publicRow).not.toHaveProperty('versionProvenance');
      expect(publicRow).not.toHaveProperty('versionProvenanceUses');
      expect(publicRow).not.toHaveProperty('sourceId');
      expect(publicRow).not.toHaveProperty('sourceExpectedVersion');
    }
    const mapping = createCapacityExerciseMappingService(prisma);
    // If publication wins first, the retired ID cannot be applied again.
    await expect(mapping.setMapping(context, technical.id, root.id, 1))
      .rejects.toMatchObject({ code: 'INVALID_INPUT' });
    await expect(mapping.resolveMapping(target.id, technical.id))
      .resolves.toMatchObject({ exerciseLibraryId: root.id, mappingRevision: 1, currentExerciseAvailable: false });
    await expect(mapping.setMapping(context, technical.id, candidate.id, 1))
      .resolves.toMatchObject({ exerciseLibraryId: candidate.id, mappingRevision: 2 });
    await expect(readHistory()).resolves.toEqual(frozenWorkout);
    await expect(workoutService.releaseTemplate(historical.template.id, target.id))
      .resolves.toMatchObject({ released: true });
    await expect(workoutService.addExerciseToDay({ ...input, workoutDayId: planned.day.id }, target.id))
      .rejects.toMatchObject({ code: 'INVALID_RESISTANCE_STRUCTURE' });
    const newWorkout = await workoutService.addExerciseToDay({
      ...input, workoutDayId: planned.day.id, exerciseId: candidate.id,
    }, target.id);
    expect(newWorkout.exerciseId).toBe(candidate.id);
    expect(newWorkout.id).not.toBe(oldWorkout.id);
    await expect(readHistory()).resolves.toEqual(frozenWorkout);
    await expect(workoutService.releaseTemplate(planned.template.id, target.id)).resolves.toMatchObject({ released: true });
    const newExecution = await workoutService.recordExecution({
      workoutExerciseId: newWorkout.id, alunoId: aluno.id,
      executionDate: new Date('2026-12-14T12:00:00.000Z'), repsCompleted: 8, loadUsed: 7,
    });
    const executions = await workoutService.getExecutionsByAluno(aluno.id,
      new Date('2026-12-01T00:00:00.000Z'), new Date('2026-12-31T23:59:59.999Z'));
    for (const execution of executions) {
      expect(execution.workoutExercise.exercise).not.toHaveProperty('versionProvenance');
      expect(execution.workoutExercise.exercise).not.toHaveProperty('sourceId');
      expect(execution.workoutExercise.exercise).not.toHaveProperty('sourceExpectedVersion');
    }
    expect(executions).toEqual([
      expect.objectContaining({ id: newExecution.id, workoutExerciseId: newWorkout.id, repsCompleted: 8, loadUsed: 7,
        workoutExercise: expect.objectContaining({ exerciseId: candidate.id }) }),
      expect.objectContaining({ id: oldExecution.id, workoutExerciseId: oldWorkout.id, repsCompleted: 6, loadUsed: 4,
        workoutExercise: expect.objectContaining({ exerciseId: root.id,
          exercise: expect.objectContaining({ name: root.name, notes: root.notes }) }) }),
    ]);
    await expect(prisma.alunoExerciseProgress.findUniqueOrThrow({
      where: { alunoId_exerciseId: oldProgressKey },
    })).resolves.toEqual(oldProgress);
    await expect(prisma.alunoExerciseProgress.findUniqueOrThrow({
      where: { alunoId_exerciseId: { alunoId: aluno.id, exerciseId: candidate.id } },
    })).resolves.toMatchObject({ lastLoad: 7, maxLoad: 7 });
    const previous = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } });
    expect(previous).toMatchObject({ name: root.name, notes: root.notes, curationStatus: 'inactive' });
    expect(previous.supersededAt).not.toBeNull();
    const history = await libraryService.listExerciseRevisions(target.id, candidate.id);
    for (const event of history) {
      expect(event.snapshot).not.toHaveProperty('sourceId');
      expect(event.snapshot).not.toHaveProperty('sourceExpectedVersion');
      expect(event.snapshot).not.toHaveProperty('versionProvenance');
    }
    expect(history.some(event => event.exerciseId === root.id && event.action === 'supersede')).toBe(true);
    expect(history.some(event => event.exerciseId === candidate.id && event.action === 'approve')).toBe(true);
    await installContractDefaults(target.id);
    await installContractDefaults(target.id);
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: candidate.id } })).toEqual(published);
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } })).toEqual(previous);
  });

  it('#570: editorial version is unchanged by curation, and advances only when content changes', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue570-version-${randomUUID()}`, name: 'Version semantics' },
    });
    targetContractId = target.id;
    const initial = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Movimento demonstrativo #570', curationStatus: 'draft' },
    });
    expect(initial).toMatchObject({ version: 1, contentVersion: 1 });
    const submitted = await prisma.exerciseLibrary.update({
      where: { id: initial.id }, data: { curationStatus: 'in_review', lastCurationAction: 'submit' },
    });
    expect(submitted).toMatchObject({ version: 2, contentVersion: 1 });
    const edited = await prisma.exerciseLibrary.update({
      where: { id: initial.id }, data: {
        curationStatus: 'draft', notes: 'Orientação diferente', lastCurationAction: 'edit',
      },
    });
    expect(edited).toMatchObject({ version: 3, contentVersion: 2 });
    const identical = await prisma.exerciseLibrary.update({
      where: { id: initial.id }, data: { curationStatus: 'in_review', lastCurationAction: 'submit' },
    });
    expect(identical).toMatchObject({ version: 4, contentVersion: 2 });
    const revisionRows = await prisma.exerciseLibraryRevision.findMany({
      where: { exerciseId: initial.id }, orderBy: { version: 'desc' },
    });
    expect(revisionRows).toHaveLength(4);
    const decorated = await libraryService.listExerciseRevisions(target.id, initial.id);
    expect(decorated.map((event) => event.contentVersion)).toEqual([2, 2, 1, 1]);
  });

  it('#570: only proven system defaults receive repaired video links, without touching a professionally approved exercise', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue570-video-${randomUUID()}`, name: 'Source video repair' },
    });
    targetContractId = target.id;
    const canonical = loadProductExerciseDefaults().find((row) => row.name === 'Abdominal Bicicleta');
    expect(canonical?.videoUrl).toBeTruthy();
    const managed = await prisma.exerciseLibrary.create({ data: {
      contractId: target.id, name: canonical!.name, curationStatus: 'approved',
      systemDefault: true, lastCurationAction: 'system_defaults_install', videoUrl: null,
    } });
    const initialEditorialVersion = managed.contentVersion;
    const other = await prisma.exerciseLibrary.create({ data: {
      contractId: target.id, name: 'Exercício próprio do professor', curationStatus: 'draft',
      videoUrl: null, systemDefault: false,
    } });
    await installContractDefaults(target.id, prisma);
    const repaired = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: managed.id } });
    expect(repaired).toMatchObject({
      videoUrl: canonical!.videoUrl, curationStatus: 'approved', systemDefault: true,
      contentVersion: initialEditorialVersion + 1,
    });
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: other.id } }))
      .toMatchObject({ curationStatus: 'draft', videoUrl: null, systemDefault: false });
    await installContractDefaults(target.id, prisma);
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: managed.id } }))
      .toMatchObject({ contentVersion: repaired.contentVersion, videoUrl: repaired.videoUrl });
  });

  it('#394 A-394-006: reuses a case/whitespace variant in PostgreSQL without a duplicate or media backfill', async () => {
    const canonical = loadProductExerciseDefaults().find((item) => item.name === 'Abdominal Canoa');
    expect(canonical?.videoUrl).toBeTruthy();
    const target = await prisma.companyContract.create({
      data: {
        type: 'academy', document: `issue394-canonical-${randomUUID()}`,
        name: 'Canonical defaults regression',
      },
    });
    targetContractId = target.id;
    const legacyName = '  ABDOMINAL   CANOA  ';
    const historical = await prisma.exerciseLibrary.create({
      data: {
        contractId: target.id, name: legacyName, category: null,
        loadType: null, videoUrl: null, curationStatus: 'approved', legacyGrandfathered: true,
      },
    });

    const first = await installContractDefaults(target.id, prisma);
    const second = await installContractDefaults(target.id, prisma);
    expect(first.exercises.installed).toBe(loadProductExerciseDefaults().length - 1);
    expect(second.exercises.installed).toBe(0);
    expect(second.exercises.skipped).toBe(loadProductExerciseDefaults().length);

    const matches = await prisma.$queryRaw<Array<{ id: string }>>`
      SELECT "id" FROM "ExerciseLibrary"
      WHERE "contractId" = ${target.id}
        AND issue394_exercise_canonical_name("name")
          = issue394_exercise_canonical_name(${canonical!.name})
    `;
    expect(matches).toEqual([{ id: historical.id }]);
    const after = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: historical.id } });
    expect(after.name).toBe(legacyName);
    expect(after.loadType).toBe(canonical!.loadType);
    expect(after.videoUrl).toBeNull();
    expect(after.curationStatus).toBe('approved');
    expect(await prisma.exerciseLibraryRevision.findFirst({
      where: { exerciseId: historical.id, action: 'system_defaults_repair' },
    })).not.toBeNull();
  });

  it('#394 A-394-006: JSON import is canonical and idempotent, including dry runs', async () => {
    const target = await prisma.companyContract.create({
      data: {
        type: 'academy', document: `issue394-import-${randomUUID()}`,
        name: 'Canonical import regression',
      },
    });
    targetContractId = target.id;
    await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: '  REMADA   BAIXA  ' },
    });
    const directory = mkdtempSync(path.join(tmpdir(), 'issue394-import-'));
    const file = path.join(directory, 'exercise-input.json');
    writeFileSync(file, JSON.stringify([
      { name: 'remada baixa' },
      { name: 'Flexão lateral' },
      { name: '  FLEXÃO     LATERAL ' },
    ]), 'utf8');

    // Exercise the real CLI against the same PostgreSQL used by this suite.
    const executable = path.resolve(process.cwd(), 'node_modules/.bin/tsx');
    const run = (dryRun: boolean) => execFileSync(
      executable, [
        'src/scripts/import-exercises.ts',
        ...(dryRun ? ['--dry-run'] : []),
        file,
      ], {
        cwd: process.cwd(),
        env: { ...process.env, CONTRACT_ID: target.id },
        encoding: 'utf8',
      },
    );

    try {
      expect(run(true)).toContain('Importáveis: 1');
      expect(await prisma.exerciseLibrary.count({ where: { contractId: target.id } })).toBe(1);
      expect(run(false)).toContain('Importados: 1');
      expect(run(false)).toContain('Importados: 0');
      const rows = await prisma.exerciseLibrary.findMany({
        where: { contractId: target.id }, orderBy: { name: 'asc' },
      });
      expect(rows).toHaveLength(2);
      expect(rows.find((entry) => entry.name === 'Flexão Lateral')).toMatchObject({
        curationStatus: 'draft', legacyGrandfathered: false,
      });
      expect(rows.some((entry) => entry.name === '  REMADA   BAIXA  ')).toBe(true);
    } finally {
      rmSync(directory, { recursive: true, force: true });
    }
  });

  it('#394 A-394-01: defaults of Prisma and raw SQL inserts are drafts, never approved legacy', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue394-defaults-${randomUUID()}`, name: 'Curadoria default' },
    });
    targetContractId = target.id;
    const viaPrisma = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Flexão de braço sem revisão' },
    });
    const rawId = `issue394-raw-${randomUUID()}`;
    await prisma.$executeRaw`
      INSERT INTO "ExerciseLibrary" ("id", "contractId", "name", "createdAt", "updatedAt")
      VALUES (${rawId}, ${target.id}, 'Remada unilateral sem revisão', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
    `;
    const viaRaw = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: rawId } });
    for (const exercise of [viaPrisma, viaRaw]) {
      expect(exercise.curationStatus).toBe('draft');
      expect(exercise.legacyGrandfathered).toBe(false);
      expect(exercise.reviewedByUserId).toBeNull();
    }
    expect(await libraryService.listExercises(target.id)).toEqual([]);
    expect(await prisma.exerciseLibraryRevision.count({
      where: { contractId: target.id, action: 'bootstrap' },
    })).toBe(2);
  });

  it('#394 A-394-03: disallows canonical duplicates across API/SQL and simultaneous inserts', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue394-dup-${randomUUID()}`, name: 'Curadoria nomes' },
    });
    targetContractId = target.id;
    const first = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Agachamento Livre', curationStatus: 'approved', legacyGrandfathered: true },
    });
    await expect(prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: '  AGACHAMENTO   LIVRE  ' },
    })).rejects.toThrow();
    const other = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Supino Reto' },
    });
    await expect(prisma.exerciseLibrary.update({
      where: { id: other.id }, data: { name: ' agachamento \t livre ' },
    })).rejects.toThrow();
    expect((await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: other.id } })).name)
      .toBe('Supino Reto');
    expect((await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: first.id } })).curationStatus)
      .toBe('approved');

    const competing = await Promise.allSettled([
      prisma.exerciseLibrary.create({ data: { contractId: target.id, name: 'Remada Fechada' } }),
      concurrentPrisma.exerciseLibrary.create({ data: { contractId: target.id, name: '  REMADA   FECHADA ' } }),
    ]);
    expect(competing.filter((outcome) => outcome.status === 'fulfilled')).toHaveLength(1);
    expect(competing.filter((outcome) => outcome.status === 'rejected')).toHaveLength(1);
    const normalized = await prisma.$queryRaw<Array<{ id: string }>>`
      SELECT "id" FROM "ExerciseLibrary"
      WHERE "contractId" = ${target.id}
        AND issue394_exercise_canonical_name("name") = 'remada fechada'
    `;
    expect(normalized).toHaveLength(1);

    const anotherContract = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue394-other-${randomUUID()}`, name: 'Contrato distinto' },
    });
    try {
      await expect(prisma.exerciseLibrary.create({
        data: { contractId: anotherContract.id, name: ' AGACHAMENTO  LIVRE ' },
      })).resolves.toMatchObject({ curationStatus: 'draft' });
    } finally {
      await prisma.companyContract.delete({ where: { id: anotherContract.id } });
    }
  });

  it('#394 A-394-02: validates master role and active user within the definitive transaction', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue394-actor-${randomUUID()}`, name: 'Curadoria administrativa' },
    });
    targetContractId = target.id;
    const functionOption = await prisma.collaboratorFunctionOption.create({
      data: { contractId: target.id, name: 'Administrativo', code: `admin-${randomUUID()}` },
    });
    const user = await prisma.user.create({
      data: { email: `issue394-${randomUUID()}@example.com`, type: 'professor', passwordHash: 'test-only' },
    });
    actorUserId = user.id;
    const professor = await prisma.professor.create({
      data: { contractId: target.id, userId: user.id, collaboratorFunctionId: functionOption.id, role: 'master' },
    });
    const approved = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Agachamento revisado', category: 'RESISTIDO',
        capacity: 'resisted', instructions: ['Posicionar os pés'] },
    });
    const inReview = await prisma.exerciseLibrary.update({
      where: { id: approved.id }, data: { curationStatus: 'in_review' },
    });
    await expect(libraryService.reviewExercise(
      target.id, approved.id, inReview.version, 'approve', user.id,
    )).resolves.toMatchObject({ curationStatus: 'approved', reviewedByUserId: user.id });

    const draft = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Remada aguardando revisão', category: 'RESISTIDO',
        capacity: 'resisted', instructions: ['Ajustar escápulas'] },
    });
    const pending = await prisma.exerciseLibrary.update({
      where: { id: draft.id }, data: { curationStatus: 'in_review' },
    });
    const originalRevisions = await prisma.exerciseLibraryRevision.count({ where: { exerciseId: draft.id } });
    await prisma.professor.update({ where: { id: professor.id }, data: { role: 'professor' } });
    await expect(libraryService.reviewExercise(
      target.id, draft.id, pending.version, 'approve', user.id,
    )).rejects.toMatchObject({ kind: 'forbidden' });
    expect(await prisma.exerciseLibraryRevision.count({ where: { exerciseId: draft.id } }))
      .toBe(originalRevisions);
    expect((await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: draft.id } })).curationStatus)
      .toBe('in_review');

    await prisma.professor.update({ where: { id: professor.id }, data: { role: 'master' } });
    await prisma.user.update({ where: { id: user.id }, data: { isActive: false } });
    await expect(libraryService.reviewExercise(
      target.id, draft.id, pending.version, 'approve', user.id,
    )).rejects.toMatchObject({ kind: 'forbidden' });
    await expect(libraryService.createExercise(
      target.id, { name: 'Sem acesso' }, user.id,
    )).rejects.toMatchObject({ kind: 'forbidden' });
    expect(await prisma.exerciseLibraryRevision.count({ where: { exerciseId: draft.id } }))
      .toBe(originalRevisions);
  });

  it('#394 A-007/A-008: separates legacy history, canonical validation and operational eligibility in PostgreSQL', async () => {
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `issue394-legacy-${randomUUID()}`,
        name: 'Curadoria legado operacional' },
    });
    targetContractId = target.id;
    const historical = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Vídeo legado sem licença',
        videoUrl: 'https://example.org/third-party',
        curationStatus: 'approved', legacyGrandfathered: true },
    });
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: historical.id } }))
      .toMatchObject({ videoUrl: 'https://example.org/third-party', curationStatus: 'approved' });
    expect((await libraryService.getExerciseById(target.id, historical.id, false))?.id).toBe(historical.id);
    expect(await libraryService.getExerciseById(target.id, historical.id, true)).toBeNull();
    expect(await libraryService.listExercises(target.id)).toEqual([]);
    await expect(assertApprovedWorkoutExerciseIds(prisma as never, [historical.id], target.id))
      .rejects.toMatchObject({ code: 'INVALID_RESISTANCE_STRUCTURE' });

    const draft = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: 'Nova versão regularizada',
        category: 'RESISTIDO', capacity: 'resistance', instructions: ['Preparar'],
      },
    });
    const approvalMetadata = { curationStatus: 'approved' as const,
      reviewedByUserId: 'fixture-reviewer', reviewedAt: new Date(),
      lastCurationAction: 'approve' };
    await expect(prisma.exerciseLibrary.update({ where: { id: draft.id },
      data: approvalMetadata })).rejects.toThrow();
    await prisma.exerciseLibrary.update({ where: { id: draft.id },
      data: { capacity: 'resisted' } });
    await expect(prisma.exerciseLibrary.update({ where: { id: draft.id },
      data: { ...approvalMetadata, videoUrl: 'https://example.org/no-license' } }))
      .rejects.toThrow();
    await expect(prisma.exerciseLibrary.update({ where: { id: draft.id },
      data: approvalMetadata })).resolves.toMatchObject({ curationStatus: 'approved',
        legacyGrandfathered: false });
    expect((await libraryService.listExercises(target.id)).map(({ id }) => id)).toEqual([draft.id]);
    expect((await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: historical.id } }))
      .videoUrl).toBe('https://example.org/third-party');
  });

  it('does not backfill media without provenance into a legacy approved record', async () => {
    const canonical = loadProductExerciseDefaults().find(
      (item) => item.name === 'Abdominal Bicicleta'
    );
    expect(canonical?.videoUrl).toBeTruthy();
    const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
    const target = await prisma.companyContract.create({
      data: { type: 'academy', document: `defaults-media-${suffix}`, name: 'Defaults media boundary' },
    });
    targetContractId = target.id;
    const exercise = await prisma.exerciseLibrary.create({
      data: {
        contractId: target.id,
        name: canonical!.name,
        videoUrl: null,
        loadType: null,
        curationStatus: 'approved',
        legacyGrandfathered: true,
      },
    });

    await installContractDefaults(target.id, prisma);

    const after = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: exercise.id } });
    expect(after.curationStatus).toBe('approved');
    expect(after.videoUrl).toBeNull();
    expect(after.mediaLicense).toBeNull();
    expect(after.mediaOrigin).toBeNull();
    expect(after.loadType).toBe(canonical!.loadType);
    const revision = await prisma.exerciseLibraryRevision.findFirstOrThrow({
      where: { exerciseId: exercise.id, action: 'system_defaults_repair' },
    });
    expect(revision.actorUserId).toBeNull();
  });
  it('#394 A-394-013: preserves approved curated exercises across repeat defaults installs', async () => {
    const defaults = loadProductExerciseDefaults();
    const renamed = defaults.find((item) => item.name === 'Abdominal Canoa');
    const exact = defaults.find((item) => item.name === 'Abdominal Bicicleta');
    const draftDefault = defaults.find((item) =>
      item.name !== renamed?.name && item.name !== exact?.name && item.loadType != null
    );
    expect(renamed).toBeDefined();
    expect(exact).toBeDefined();
    expect(draftDefault).toBeDefined();

    const target = await prisma.companyContract.create({
      data: {
        type: 'academy', document: `issue394-approved-defaults-${randomUUID()}`,
        name: 'Immutable curated defaults regression',
      },
    });
    targetContractId = target.id;
    const reviewedAt = new Date('2026-11-10T12:00:00.000Z');
    const approvedData = {
      contractId: target.id,
      category: 'RESISTIDO',
      capacity: 'resisted',
      instructions: ['Preparar o movimento'],
      curationStatus: 'approved' as const,
      legacyGrandfathered: false,
      reviewedByUserId: 'reviewer-394',
      reviewedAt,
      lastCurationAction: 'approve',
      loadType: null,
    };
    // The first row would be renamed; the second would receive a missing
    // loadType from defaults. Neither operation may edit a curated approval.
    const curated = await Promise.all([
      prisma.exerciseLibrary.create({
        data: { ...approvedData, name: '  Abdominal   Canoa  ' },
      }),
      prisma.exerciseLibrary.create({
        data: { ...approvedData, name: exact!.name },
      }),
    ]);
    const draft = await prisma.exerciseLibrary.create({
      data: { contractId: target.id, name: draftDefault!.name, loadType: null },
    });
    const initialRevisionCounts = await Promise.all(curated.map((row) =>
      prisma.exerciseLibraryRevision.count({ where: { exerciseId: row.id } })
    ));

    const first = await installContractDefaults(target.id, prisma);
    const second = await installContractDefaults(target.id, prisma);
    expect(first.exercises.installed).toBe(defaults.length - 3);
    expect(second.exercises.installed).toBe(0);

    for (const [index, before] of curated.entries()) {
      const after = await prisma.exerciseLibrary.findUniqueOrThrow({
        where: { id: before.id },
      });
      expect(after).toMatchObject({
        name: before.name,
        category: 'RESISTIDO',
        loadType: null,
        curationStatus: 'approved',
        legacyGrandfathered: false,
        reviewedByUserId: 'reviewer-394',
        reviewedAt,
        lastCurationAction: 'approve',
        version: before.version,
      });
      expect(await prisma.exerciseLibraryRevision.count({
        where: { exerciseId: before.id },
      })).toBe(initialRevisionCounts[index]);
    }
    const afterDraft = await prisma.exerciseLibrary.findUniqueOrThrow({
      where: { id: draft.id },
    });
    expect(afterDraft).toMatchObject({
      curationStatus: 'draft',
      legacyGrandfathered: false,
      loadType: draftDefault!.loadType,
    });
    expect(await prisma.exerciseLibraryRevision.findFirst({
      where: { exerciseId: draft.id, action: 'system_defaults_repair' },
    })).not.toBeNull();
  });

});
