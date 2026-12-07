import express, { type NextFunction, type Request, type Response } from 'express';

const request = require('supertest');
const mockFindProfessor = jest.fn();
const mockFindAluno = jest.fn();
const mockCanAccessBlock = jest.fn();
const mockScope = jest.fn();
const mockGetReport = jest.fn();

jest.mock('@prisma/client', () => ({
  PrismaClient: jest.fn().mockImplementation(() => ({
    professor: { findFirst: mockFindProfessor },
    aluno: { findFirst: mockFindAluno },
  })),
}));

jest.mock('../auth/auth.middleware.js', () => ({
  authMiddleware: (req: Request, _res: Response, next: NextFunction) => {
    req.user = { contractId: 'authorized-contract', professorId: 'professor' } as Request['user'];
    next();
  },
  professorMiddleware: (_req: Request, _res: Response, next: NextFunction) => next(),
}));

jest.mock('../access-control/access-control.service.js', () => ({
  canProfessorAccessBlock: (...args: unknown[]) => mockCanAccessBlock(...args),
  getEffectiveDataScopeForProfessor: (...args: unknown[]) => mockScope(...args),
}));
jest.mock('./combined-training-conflicts.service.js', () => ({
  CombinedConflictSourceError: class extends Error {},
  combinedConflictSourceService: { getReport: (...args: unknown[]) => mockGetReport(...args) },
}));
jest.mock('./consolidated-prescription.service.js', () => ({
  ConsolidatedPrescriptionDomainError: class extends Error {},
  consolidatedPrescriptionService: {},
}));
jest.mock('./combined-future-temporal.service.js', () => ({ combinedFutureTemporalService: {} }));

const router = require('./consolidated-prescription.routes').default;
const app = express();
app.use('/consolidated-prescriptions', router);
const endpoint = '/consolidated-prescriptions/alunos/subject/combined-conflicts';
const period = { start: '2026-11-01T00:00:00.000Z', end: '2026-11-10T00:00:00.000Z' };
const checkIn = 'students.details.preWorkoutCheckIn';
const feedback = 'students.details.postWorkoutFeedback';
const viewAssembly = 'plans.consolidatedPrescriptions.view';
const syntheticReport = {
  state: 'no_active_rules', evaluations: [], changesWorkoutAutomatically: false,
  observations: [{
    capacity: 'cyclic',
    numeric: {
      checkInPainLevel: { value: 1, source: { kind: 'check_in', recordId: 'fake-check', version: '1' } },
      postWorkoutPainLevel: { value: 2, source: { kind: 'feedback', recordId: 'fake-feedback', version: '2' } },
    },
  }],
};

function allowBlocks(...requested: string[]) {
  const allowed = new Set([viewAssembly, ...requested]);
  mockCanAccessBlock.mockImplementation(async (_professor, key: string) => allowed.has(key));
}

describe('#403 combined conflicts HTTP grants', () => {
  beforeEach(() => {
    jest.resetAllMocks();
    mockFindProfessor.mockResolvedValue({ id: 'professor', role: 'professor' });
    mockFindAluno.mockResolvedValue({ id: 'subject', professorId: 'professor' });
    mockScope.mockResolvedValue('contract');
    mockGetReport.mockResolvedValue(syntheticReport);
  });

  it.each([
    ['check-in apenas', [checkIn]],
    ['feedback apenas', [feedback]],
    ['nenhuma permissão sensível', []],
  ])('nega a prévia com %s mesmo quando o aluno e a montagem são permitidos', async (_name, keys) => {
    allowBlocks(...keys);
    const response = await request(app).get(endpoint).query(period);
    expect(response.status).toBe(403);
    expect(response.body.error).toBe('Sem permissão para os sinais sensíveis do treino');
    expect(mockGetReport).not.toHaveBeenCalled();
    expect(JSON.stringify(response.body)).not.toMatch(/checkInPainLevel|postWorkoutPainLevel|fake-check|fake-feedback/);
  });

  it('encaminha o contrato autenticado e mantém as duas origens somente com ambas as permissões', async () => {
    allowBlocks(checkIn, feedback);
    const response = await request(app).get(endpoint).query(period);
    expect(response.status).toBe(200);
    expect(response.body.data).toEqual(syntheticReport);
    expect(mockGetReport).toHaveBeenCalledWith({
      alunoId: 'subject', contractId: 'authorized-contract', ...period,
    });
  });

  it('nega antes de consultar sinais quando o aluno não está no contrato autenticado', async () => {
    allowBlocks(checkIn, feedback);
    mockFindAluno.mockResolvedValueOnce(null);
    const response = await request(app).get(endpoint).query(period);
    expect(response.status).toBe(404);
    expect(mockFindAluno).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: 'subject', contractId: 'authorized-contract' },
    }));
    expect(mockGetReport).not.toHaveBeenCalled();
  });
});
