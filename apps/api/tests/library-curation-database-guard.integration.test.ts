import { randomUUID } from 'node:crypto';
import { PrismaClient, type Prisma } from '@prisma/client';

const describeDatabase = process.env.RUN_DATABASE_INTEGRATION_TESTS === 'true' ? describe : describe.skip;
const prisma = new PrismaClient();

describeDatabase('#394 A-394-011: PostgreSQL approval guard is NULL-safe', () => {
  let contractId: string | null = null;

  beforeEach(async () => {
    const contract = await prisma.companyContract.create({
      data: {
        type: 'academy',
        document: `issue394-guard-${randomUUID()}`,
        name: 'Curadoria - SQL approval guard',
      },
    });
    contractId = contract.id;
  });

  afterEach(async () => {
    if (contractId) await prisma.companyContract.deleteMany({ where: { id: contractId } });
    contractId = null;
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  const approvedData = (tenant: string, name: string) => ({
    contractId: tenant,
    name,
    category: 'RESISTIDO',
    capacity: 'resisted',
    instructions: ['Preparar a posicao'],
    curationStatus: 'approved' as const,
    legacyGrandfathered: false,
    reviewedByUserId: 'reviewer-394',
    reviewedAt: new Date('2026-11-10T12:00:00.000Z'),
    lastCurationAction: 'approve',
  });

  const SOURCE_REQUIRED = false; // The separately deployed enforcement migration changes this expectation.
  const sourceDraft = (root: { contractId: string; name: string; id: string }) => ({
    ...approvedData(root.contractId, root.name), versionRootId: root.id,
    curationStatus: 'draft' as const, reviewedAt: null, reviewedByUserId: null,
    createdByUserId: 'reviewer-394', lastCurationAction: 'create_version',
  });
  async function insertSourcedDraft(
    tx: Prisma.TransactionClient, data: ReturnType<typeof sourceDraft>, sourceId: string, sourceExpectedVersion: number,
  ) {
    const id = randomUUID();
    await tx.exerciseLibraryVersionProvenance.create({ data: { candidateId: id, sourceId, sourceExpectedVersion } });
    return tx.exerciseLibrary.create({ data: { ...data, id } });
  }
  const sourcedDraft = (
    data: ReturnType<typeof sourceDraft>, sourceId: string, sourceExpectedVersion: number,
  ) => prisma.$transaction(tx => insertSourcedDraft(tx, data, sourceId, sourceExpectedVersion));
  const moveToReview = (id: string) => prisma.exerciseLibrary.update({ where: { id },
    data: { curationStatus: 'in_review', lastCurationAction: 'submit' } });
  const retire = (tx: Prisma.TransactionClient, id: string) => tx.exerciseLibrary.update({ where: { id },
    data: { curationStatus: 'inactive', supersededAt: new Date(), lastCurationAction: 'supersede' } });
  const publish = (tx: Prisma.TransactionClient, id: string, reviewedByUserId: string | null = 'reviewer-394') =>
    tx.exerciseLibrary.update({ where: { id }, data: {
      curationStatus: 'approved', lastCurationAction: 'approve', reviewedByUserId, reviewedAt: new Date(),
    } });

  it('#582 accepts the old writer only in expand mode and never backfills predecessors', async () => {
    const [mode] = await prisma.$queryRaw<Array<{ required: boolean }>>`SELECT issue582_requires_version_source() AS required`;
    expect(mode.required).toBe(SOURCE_REQUIRED);
    const root = await prisma.exerciseLibrary.create({ data: approvedData(contractId!, 'Fallback sem linhagem') });
    const oldRequest = prisma.exerciseLibrary.create({ data: sourceDraft(root) });
    if (SOURCE_REQUIRED) {
      await expect(oldRequest).rejects.toThrow();
      expect(await prisma.exerciseLibrary.count({ where: { contractId: contractId!, versionRootId: root.id } })).toBe(0);
      const accepted = await sourcedDraft(sourceDraft(root), root.id, root.version);
      await expect(prisma.exerciseLibraryVersionProvenance.findUniqueOrThrow({ where: { candidateId: accepted.id } }))
        .resolves.toHaveProperty('sourceId', root.id);
    } else {
      const oldDraft = await oldRequest;
      const [blocked] = await prisma.$queryRaw<Array<{ ready: boolean }>>`SELECT issue582_no_unproven_pending_successors() AS ready`;
      expect(blocked.ready).toBe(false);
      await expect(prisma.exerciseLibraryVersionProvenance.findUnique({ where: { candidateId: oldDraft.id } }))
        .resolves.toBeNull();
      await expect(prisma.exerciseLibraryVersionProvenance.create({ data: {
        candidateId: oldDraft.id, sourceId: root.id, sourceExpectedVersion: root.version,
      } })).rejects.toThrow();
      await moveToReview(oldDraft.id);
      await prisma.$transaction(async tx => { await retire(tx, root.id); await publish(tx, oldDraft.id); });
      const [ready] = await prisma.$queryRaw<Array<{ ready: boolean }>>`SELECT issue582_no_unproven_pending_successors() AS ready`;
      expect(ready.ready).toBe(true);
      await expect(prisma.exerciseLibraryVersionProvenance.findUnique({ where: { candidateId: oldDraft.id } }))
        .resolves.toBeNull();
    }
  });

  it('#582 preserves the active publication, rejects unrelated duplicates and atomically switches versions', async () => {
    const root = await prisma.exerciseLibrary.create({ data: approvedData(contractId!, 'Mobilidade de Quadril - Iliopsoas') });
    const candidateData = {
      ...approvedData(contractId!, root.name), versionRootId: root.id,
      curationStatus: 'draft' as const, reviewedAt: null, reviewedByUserId: null,
      createdByUserId: 'reviewer-394', lastCurationAction: 'create_version',
    };
    const draft = await sourcedDraft(candidateData, root.id, root.version);
    expect(draft.contentVersion).toBe(root.contentVersion);
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } })).toMatchObject({ curationStatus: 'approved' });
    await expect(sourcedDraft(candidateData, root.id, root.version)).rejects.toThrow();
    await expect(prisma.exerciseLibrary.create({ data: { contractId: contractId!, name: root.name } })).rejects.toThrow();
    await expect(prisma.exerciseLibrary.update({ where: { id: draft.id }, data: { name: 'Outra identidade' } })).rejects.toThrow();
    const edited = await prisma.exerciseLibrary.update({ where: { id: draft.id }, data: { notes: 'Revisão editorial' } });
    expect(edited.contentVersion).toBe(root.contentVersion + 1);
    const submitted = await prisma.exerciseLibrary.update({ where: { id: draft.id }, data: { curationStatus: 'in_review', lastCurationAction: 'submit' } });
    expect(submitted.contentVersion).toBe(edited.contentVersion);
    await expect(prisma.exerciseLibrary.update({ where: { id: draft.id }, data: {
      curationStatus: 'approved', lastCurationAction: 'approve', reviewedByUserId: 'reviewer-394', reviewedAt: new Date(),
    } })).rejects.toThrow();
    await prisma.$transaction(async tx => {
      await tx.exerciseLibrary.update({ where: { id: root.id }, data: {
        curationStatus: 'inactive', supersededAt: new Date(), lastCurationAction: 'supersede',
      } });
      await tx.exerciseLibrary.update({ where: { id: draft.id }, data: {
        curationStatus: 'approved', lastCurationAction: 'approve', reviewedByUserId: 'reviewer-394', reviewedAt: new Date(),
      } });
    });
    const previous = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } });
    expect(previous).toMatchObject({ curationStatus: 'inactive', notes: root.notes, contentVersion: root.contentVersion });
    expect(previous.supersededAt).not.toBeNull();
    expect(await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: draft.id } }))
      .toMatchObject({ curationStatus: 'approved', contentVersion: edited.contentVersion, versionRootId: root.id });
    await expect(prisma.exerciseLibrary.update({ where: { id: root.id }, data: { notes: 'Não pode' } })).rejects.toThrow();
    const second = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: draft.id } });
    const thirdData = { ...candidateData, notes: second.notes };
    const revisionCount = () => prisma.exerciseLibraryRevision.count({ where: { contractId: contractId! } });
    const before = await revisionCount();
    await expect(sourcedDraft(thirdData, root.id, previous.version)).rejects.toThrow();
    await expect(sourcedDraft(thirdData, second.id, second.version + 1)).rejects.toThrow();
    const strayId = randomUUID();
    // An orphan proof may be provisional inside a transaction, but cannot commit by itself.
    await expect(prisma.$transaction(tx => tx.exerciseLibraryVersionProvenance.create({ data: {
      candidateId: strayId, sourceId: second.id, sourceExpectedVersion: second.version,
    } }))).rejects.toThrow();
    await expect(prisma.exerciseLibraryVersionProvenance.findUnique({ where: { candidateId: strayId } })).resolves.toBeNull();
    expect(await revisionCount()).toBe(before);
    expect(await prisma.exerciseLibrary.count({ where: { contractId: contractId!, curationStatus: 'draft' } })).toBe(0);
    const third = await sourcedDraft(thirdData, second.id, second.version);
    expect(third).toMatchObject({ versionRootId: root.id, contentVersion: second.contentVersion });
    const exact = { candidateId: third.id, sourceId: second.id, sourceExpectedVersion: second.version };
    await expect(prisma.exerciseLibraryVersionProvenance.update({ where: { candidateId: third.id }, data: {
      sourceId: root.id,
    } })).rejects.toThrow();
    await expect(prisma.exerciseLibraryVersionProvenance.delete({ where: { candidateId: third.id } })).rejects.toThrow();
    await expect(prisma.exerciseLibraryVersionProvenance.findUniqueOrThrow({ where: { candidateId: third.id } }))
      .resolves.toEqual(exact);
    await moveToReview(third.id);
    const beforeRollback = await revisionCount();
    await expect(prisma.$transaction(async tx => { await retire(tx, second.id); await publish(tx, third.id, null); }))
      .rejects.toThrow();
    expect(await revisionCount()).toBe(beforeRollback);
    await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: second.id } }))
      .resolves.toMatchObject({ curationStatus: 'approved', supersededAt: null });
    await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: third.id } }))
      .resolves.toMatchObject({ curationStatus: 'in_review' });
    await prisma.$transaction(async tx => { await retire(tx, second.id); await publish(tx, third.id); });
    expect(await prisma.exerciseLibrary.findMany({ where: { contractId: contractId!, curationStatus: 'approved' },
      select: { id: true } })).toEqual([{ id: third.id }]);
    await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } })).resolves.toEqual(previous);
  });

  it('#582 rejects origin from a different family or contract and a superseded publication', async () => {
    const root = await prisma.exerciseLibrary.create({ data: approvedData(contractId!, 'Família alvo') });
    const different = await prisma.exerciseLibrary.create({ data: approvedData(contractId!, 'Família distinta') });
    const tenant = await prisma.companyContract.create({ data: {
      type: 'academy', document: `issue582-source-${randomUUID()}`, name: 'Origem de outro contrato',
    } });
    try {
      const foreign = await prisma.exerciseLibrary.create({ data: approvedData(tenant.id, root.name) });
      const before = await prisma.exerciseLibraryRevision.count({ where: { contractId: contractId! } });
      for (const source of [different, foreign]) {
        await expect(sourcedDraft(sourceDraft(root), source.id, source.version)).rejects.toThrow();
      }
      expect(await prisma.exerciseLibraryRevision.count({ where: { contractId: contractId! } })).toBe(before);
      const child = await sourcedDraft(sourceDraft(root), root.id, root.version);
      await moveToReview(child.id);
      await prisma.$transaction(async tx => {
        await tx.exerciseLibrary.update({ where: { id: root.id }, data: {
          curationStatus: 'inactive', lastCurationAction: 'deactivate',
        } });
        await publish(tx, child.id);
      });
      const inactive = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: root.id } });
      expect(inactive).toMatchObject({ curationStatus: 'inactive', supersededAt: null });
      const after = await prisma.exerciseLibraryRevision.count({ where: { contractId: contractId! } });
      await expect(sourcedDraft(sourceDraft(root), inactive.id, inactive.version)).rejects.toThrow();
      expect(await prisma.exerciseLibraryRevision.count({ where: { contractId: contractId! } })).toBe(after);
      expect(await prisma.exerciseLibrary.count({ where: { contractId: contractId!, curationStatus: 'draft' } })).toBe(0);
    } finally {
      await prisma.companyContract.delete({ where: { id: tenant.id } });
    }
  });

  it('#582 rechecks source revision after waiting for the family lock', async () => {
    const root = await prisma.exerciseLibrary.create({ data: approvedData(contractId!, 'Família concorrente') });
    const child = await sourcedDraft(sourceDraft(root), root.id, root.version);
    await moveToReview(child.id);
    await prisma.$transaction(async tx => { await retire(tx, root.id); await publish(tx, child.id); });
    const source = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: child.id } });
    const holder = new PrismaClient();
    const waiter = new PrismaClient();
    let unlock!: () => void;
    const release = new Promise<void>(resolve => { unlock = resolve; });
    let reportLock!: (pid: number) => void;
    const lockReady = new Promise<number>(resolve => { reportLock = resolve; });
    let reportWaiter!: (pid: number) => void;
    const waiterReady = new Promise<number>(resolve => { reportWaiter = resolve; });
    const holderResult = holder.$transaction(async tx => {
      const [locked] = await tx.$queryRaw<Array<{ pid: number }>>`
        SELECT pg_backend_pid() AS pid FROM "ExerciseLibrary" WHERE "id" = ${root.id} FOR UPDATE`;
      await tx.exerciseLibrary.update({ where: { id: source.id }, data: { version: { increment: 1 } } });
      reportLock(locked.pid);
      await release;
    }, { timeout: 15000 }).then(() => null, (error: unknown) => error);
    let waiterResult: Promise<{ error?: unknown }> | undefined;
    try {
      const holderPid = await Promise.race([
        lockReady, holderResult.then(error => { throw error ?? new Error('holder ended before barrier'); }),
      ]);
      waiterResult = waiter.$transaction(async tx => {
        const [running] = await tx.$queryRaw<Array<{ pid: number }>>`SELECT pg_backend_pid() AS pid`;
        reportWaiter(running.pid);
        await insertSourcedDraft(tx, sourceDraft(root), source.id, source.version);
      }, { timeout: 15000 }).then(() => ({}), (error: unknown) => ({ error }));
      const waiterPid = await Promise.race([
        waiterReady, waiterResult.then(result => { throw result.error ?? new Error('waiter ended before barrier'); }),
      ]);
      let blocked = false;
      const deadline = Date.now() + 4000;
      while (!blocked && Date.now() < deadline) {
        const [observed] = await prisma.$queryRaw<Array<{ blocked: boolean }>>`
          SELECT ${holderPid}::int = ANY(pg_blocking_pids(${waiterPid}::int)) AS blocked`;
        blocked = observed.blocked;
        if (!blocked) await new Promise(resolve => setTimeout(resolve, 25));
      }
      expect(blocked).toBe(true);
      unlock();
      expect(await holderResult).toBeNull();
      expect((await waiterResult).error).toBeDefined();
      expect(await prisma.exerciseLibrary.count({ where: { contractId: contractId!, versionRootId: root.id } })).toBe(1);
      const latest = await prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: source.id } });
      expect(latest.version).toBe(source.version + 1);
      await expect(sourcedDraft(sourceDraft(root), source.id, latest.version))
        .resolves.toMatchObject({ versionRootId: root.id });
    } finally {
      unlock();
      await holderResult;
      await waiterResult;
      await Promise.all([holder.$disconnect(), waiter.$disconnect()]);
    }
  }, 20000);

  it.each(['capacity', 'lastCurationAction'] as const)(
    'rejects direct SQL removal of mandatory %s from a previously approved exercise',
    async (column) => {
      const approved = await prisma.exerciseLibrary.create({
        data: approvedData(contractId!, `Aprovado ${column}`),
      });
      const revisions = await prisma.exerciseLibraryRevision.count({
        where: { exerciseId: approved.id },
      });

      const update = column === 'capacity'
        ? prisma.$executeRaw`UPDATE "ExerciseLibrary" SET "capacity" = NULL WHERE "id" = ${approved.id}`
        : prisma.$executeRaw`UPDATE "ExerciseLibrary" SET "lastCurationAction" = NULL WHERE "id" = ${approved.id}`;

      await expect(update).rejects.toThrow();
      await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: approved.id } }))
        .resolves.toMatchObject({
          capacity: 'resisted', lastCurationAction: 'approve', curationStatus: 'approved',
        });
      expect(await prisma.exerciseLibraryRevision.count({
        where: { exerciseId: approved.id },
      })).toBe(revisions);
    },
  );

  it.each(['capacity', 'lastCurationAction'] as const)(
    'rejects Prisma insertion of a non-legacy approval with NULL %s',
    async (column) => {
      await expect(prisma.exerciseLibrary.create({
        data: { ...approvedData(contractId!, `Invalido ${column}`), [column]: null },
      })).rejects.toThrow();
      expect(await prisma.exerciseLibrary.count({ where: { contractId: contractId! } }))
        .toBe(0);
    },
  );

  it('#579 accepts own media without license but rejects unlicensed third-party media and SQL bypasses', async () => {
    const owned = await prisma.exerciseLibrary.create({
      data: {
        ...approvedData(contractId!, 'Vídeo próprio aprovado'),
        videoUrl: 'https://example.org/owned',
        mediaOrigin: 'Própria', mediaLicense: null,
      },
    });
    expect(owned).toMatchObject({ curationStatus: 'approved', mediaOrigin: 'Própria', mediaLicense: null });

    await expect(prisma.exerciseLibrary.create({
      data: {
        ...approvedData(contractId!, 'Terceiro sem autorização'),
        videoUrl: 'https://example.org/third-party',
        mediaOrigin: 'Licenciada', mediaLicense: null,
      },
    })).rejects.toThrow();

    await expect(prisma.$executeRaw`UPDATE "ExerciseLibrary"
      SET "mediaOrigin" = 'Licenciada' WHERE "id" = ${owned.id}`).rejects.toThrow();
    await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: owned.id } }))
      .resolves.toMatchObject({ mediaOrigin: 'Própria', mediaLicense: null });
  });

  it.each([' Própria', 'Própria ', ' Própria ', '\tPrópria', 'Própria\u00a0', 'Própria\u2003', 'própria'])(
    '#579 A-001 rejects noncanonical origin %j on insert and direct SQL update',
    async (mediaOrigin) => {
      const data = {
        ...approvedData(contractId!, 'Vídeo em revisão'),
        videoUrl: 'https://example.org/video',
        mediaOrigin: 'Própria', mediaLicense: null,
      };
      await expect(prisma.exerciseLibrary.create({
        data: { ...data, mediaOrigin },
      })).rejects.toThrow();
      const owned = await prisma.exerciseLibrary.create({ data });
      await expect(prisma.$executeRaw`UPDATE "ExerciseLibrary"
        SET "mediaOrigin" = ${mediaOrigin} WHERE "id" = ${owned.id}`).rejects.toThrow();
      await expect(prisma.$executeRaw`UPDATE "ExerciseLibrary"
        SET "mediaOrigin" = ${mediaOrigin}, "mediaLicense" = ${' \t\u00a0'}
        WHERE "id" = ${owned.id}`).rejects.toThrow();
      await expect(prisma.$executeRaw`UPDATE "ExerciseLibrary"
        SET "mediaOrigin" = ${mediaOrigin}, "mediaLicense" = 'Autorização'
        WHERE "id" = ${owned.id}`).resolves.toBe(1);
      await expect(prisma.exerciseLibrary.findUniqueOrThrow({ where: { id: owned.id } }))
        .resolves.toMatchObject({ mediaOrigin, mediaLicense: 'Autorização' });
    },
  );

  it('allows a fully reviewed approval, a draft, and a grandfathered historical row', async () => {
    const approved = await prisma.exerciseLibrary.create({
      data: approvedData(contractId!, 'Valido e revisado'),
    });
    const draft = await prisma.exerciseLibrary.create({
      data: {
        contractId: contractId!, name: 'Rascunho nao revisado',
        capacity: null, lastCurationAction: null,
      },
    });
    const historical = await prisma.exerciseLibrary.create({
      data: {
        contractId: contractId!, name: 'Historico legado',
        curationStatus: 'approved', legacyGrandfathered: true,
        capacity: null, lastCurationAction: null,
      },
    });

    expect(approved).toMatchObject({
      curationStatus: 'approved', capacity: 'resisted', legacyGrandfathered: false,
    });
    expect(draft).toMatchObject({ curationStatus: 'draft', capacity: null });
    expect(historical).toMatchObject({
      curationStatus: 'approved', legacyGrandfathered: true, capacity: null,
    });
  });
});
