import { execFileSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { cpSync, copyFileSync, mkdirSync, mkdtempSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { PrismaClient } from '@prisma/client';

const databaseTests = process.env.RUN_DATABASE_INTEGRATION_TESTS === 'true' ? describe : describe.skip;
const migration = '20261126150000_issue_582_exercise_version_identity';
const now = new Date('2026-11-20T00:00:00.000Z');

databaseTests('#582 migration of an existing installation', () => {
  it('preserves different legacy IDs, revisions and historical workout snapshots across two deployments', async () => {
    const origin = new URL(process.env.DATABASE_URL ?? '');
    // Never create or drop a database on a shared/production connection.
    if (!['localhost', '127.0.0.1'].includes(origin.hostname) || origin.pathname !== '/training_system_test') {
      throw new Error('#582 migration replay requires the disposable localhost training_system_test service');
    }
    const name = 'issue582_' + randomUUID().replaceAll('-', '');
    const url = new URL(origin);
    url.pathname = '/' + name;
    const temporary = mkdtempSync(join(tmpdir(), 'issue582-prisma-'));
    const directory = resolve(process.cwd(), 'prisma');
    const schema = join(temporary, 'schema.prisma');
    const migrations = join(temporary, 'migrations');
    mkdirSync(migrations);
    copyFileSync(join(directory, 'schema.prisma'), schema);
    for (const entry of readdirSync(join(directory, 'migrations'))) {
      if (entry.localeCompare(migration) < 0 || entry === 'migration_lock.toml') {
        cpSync(join(directory, 'migrations', entry), join(migrations, entry), { recursive: true });
      }
    }
    const admin = new PrismaClient({ datasources: { db: { url: origin.href } } });
    const scratch = new PrismaClient({ datasources: { db: { url: url.href } } });
    let created = false;
    const deploy = () => execFileSync('pnpm', ['exec', 'prisma', 'migrate', 'deploy', '--schema', schema], {
      env: { ...process.env, DATABASE_URL: url.href }, stdio: 'pipe', timeout: 45000,
    });
    try {
      await admin.$executeRawUnsafe(`CREATE DATABASE "${name}"`);
      created = true;
      deploy();
      const contract = await scratch.companyContract.create({ data: {
        type: 'academy', document: name, name: 'Migração sintética #582',
      } });
      const profile = await scratch.collaboratorFunctionOption.create({ data: {
        contractId: contract.id, name: 'Administrativo', code: 'issue582',
      } });
      const user = await scratch.user.create({ data: {
        email: 'professor@example.test', type: 'professor', passwordHash: 'not-a-password',
      } });
      const professor = await scratch.professor.create({ data: {
        contractId: contract.id, userId: user.id, collaboratorFunctionId: profile.id, role: 'master',
      } });
      const student = await scratch.aluno.create({ data: { contractId: contract.id, professorId: professor.id } });
      const plan = await scratch.trainingPlan.create({ data: {
        professorId: professor.id, alunoId: student.id, name: 'Treino preservado',
        startDate: now, endDate: new Date('2026-12-20T00:00:00.000Z'),
      } });
      const training = await scratch.workoutTemplate.create({ data: {
        planId: plan.id, mesocycleNumber: 1, weekNumber: 1, weekStartDate: now,
      } });
      const day = await scratch.workoutDay.create({ data: { templateId: training.id, dayOfWeek: 1, workoutDate: now } });
      // Use the pre-#582 schema and its real revision trigger. Only the
      // original is eligible for a new workout; the unrelated old copy stays draft.
      await scratch.$executeRaw`
        INSERT INTO "ExerciseLibrary" (
          "id", "contractId", "name", "category", "capacity", "instructions",
          "curationStatus", "reviewedByUserId", "reviewedAt", "lastCurationAction", "updatedAt"
        )
        VALUES (
          'older-exercise', ${contract.id}, 'Exercício sintético', 'MOBILIDADE', 'flexibility',
          ARRAY['Preparar o movimento'], 'approved', ${user.id}, ${now}, 'approve', ${now}
        )
      `;
      await scratch.$executeRaw`
        INSERT INTO "ExerciseLibrary" ("id", "contractId", "name", "updatedAt")
        VALUES ('legacy-copy', ${contract.id}, 'Exercício sintético (nova versão)', ${now})
      `;
      const workout = await scratch.workoutExercise.create({ data: {
        workoutDayId: day.id, exerciseId: 'older-exercise', section: 'principal', exerciseOrder: 1,
      } });
      // The authentic release trigger captures the old catalogue record.
      await scratch.workoutTemplate.update({
        where: { id: training.id }, data: { released: true, releasedAt: now },
      });
      const snapshot = async () => ({
        exercises: await scratch.$queryRaw`
          SELECT to_jsonb(e) - 'versionRootId' - 'supersededAt' AS data
          FROM "ExerciseLibrary" e WHERE "contractId" = ${contract.id} ORDER BY "id"
        `,
        revisions: await scratch.exerciseLibraryRevision.findMany({ where: { contractId: contract.id }, orderBy: { id: 'asc' } }),
        workout: await scratch.workoutExercise.findUnique({ where: { id: workout.id }, include: { releasedCatalog: true } }),
      });
      const before = await snapshot();
      expect(before.revisions).toHaveLength(2);
      expect(before.workout?.exerciseId).toBe('older-exercise');
      expect(before.workout?.releasedCatalog?.catalog).toMatchObject({ name: 'Exercício sintético' });
      cpSync(join(directory, 'migrations', migration), join(migrations, migration), { recursive: true });
      deploy();
      expect(await snapshot()).toEqual(before);
      expect(await scratch.exerciseLibrary.findMany({ where: { contractId: contract.id }, orderBy: { id: 'asc' },
        select: { id: true, versionRootId: true, supersededAt: true } })).toEqual([
        { id: 'legacy-copy', versionRootId: null, supersededAt: null },
        { id: 'older-exercise', versionRootId: null, supersededAt: null },
      ]);
      const records = () => scratch.$queryRaw`
        SELECT "id", "checksum", "finished_at", "applied_steps_count"
        FROM "_prisma_migrations" WHERE "migration_name" = ${migration}
      `;
      const migrationReceipt = await records();
      expect(migrationReceipt).toHaveLength(1);
      deploy();
      expect(await records()).toEqual(migrationReceipt);
      expect(await snapshot()).toEqual(before);
    } finally {
      await scratch.$disconnect();
      try {
        if (created) await admin.$executeRawUnsafe(`DROP DATABASE "${name}"`);
      } finally {
        await admin.$disconnect();
        rmSync(temporary, { recursive: true, force: true });
      }
    }
  }, 140000);
});
