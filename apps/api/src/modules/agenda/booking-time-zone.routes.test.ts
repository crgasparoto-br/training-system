import express, { type NextFunction, type Request, type Response } from 'express';

const request = require('supertest');
const mockAluno = jest.fn();
const mockProfessor = jest.fn();
const mockAvailability = jest.fn();
const mockBookingList = jest.fn();
const mockBookingLookup = jest.fn();
const mockBookingCreate = jest.fn();
const mockBookingUpdate = jest.fn();
const mockFixedSlot = jest.fn();

jest.mock('../../common/prisma-runtime-client.js', () => ({
  prismaRuntimeClient: {
    aluno: { findFirst: mockAluno },
    professor: { findFirst: mockProfessor },
    professorAvailability: { findMany: mockAvailability },
    fixedScheduleSlot: { findFirst: mockFixedSlot },
    agendaBooking: {
      findMany: mockBookingList, findFirst: mockBookingLookup,
      create: mockBookingCreate, update: mockBookingUpdate,
    },
  },
}));

jest.mock('../auth/auth.middleware.js', () => ({
  authMiddleware: (req: Request, _res: Response, next: NextFunction) => {
    req.user = { contractId: 'contract-allowed' } as Request['user'];
    next();
  },
  professorMiddleware: (_req: Request, _res: Response, next: NextFunction) => next(),
}));

import agendaRouter from './agenda.routes.js';

const app = express();
app.use(express.json());
app.use('/agenda', agendaRouter);

const alunoId = 'c000000000000000000000001';
const professorId = 'c000000000000000000000002';
const fixedSlotId = 'c000000000000000000000003';
const input = {
  alunoId, professorId, bookingDate: '2027-01-12', startTime: '08:00', endTime: '09:00',
  bookingType: 'free',
};

beforeEach(() => {
  jest.clearAllMocks();
  mockAluno.mockResolvedValue({ id: alunoId, professorId, schedulePlan: 'fixed' });
  mockProfessor.mockResolvedValue({ id: professorId });
  mockAvailability.mockResolvedValue([{ startTime: '07:00', endTime: '12:00' }]);
  mockBookingList.mockResolvedValue([]);
  mockBookingLookup.mockResolvedValue({ id: 'booking-own' });
  mockFixedSlot.mockResolvedValue({ id: fixedSlotId });
  mockBookingCreate.mockImplementation(async ({ data }) => ({ id: 'new-booking', ...data }));
  mockBookingUpdate.mockResolvedValue({ id: 'booking-own', status: 'completed' });
});

it.each([
  ['free', 'America/Sao_Paulo'],
  ['fixed_makeup', 'America/Manaus'],
])('stores the explicit zone with the civil date for %s', async (bookingType, bookingTimeZone) => {
  const response = await request(app).post('/agenda/bookings').send({
    ...input, bookingType, bookingTimeZone, contractId: 'foreign-contract',
    ...(bookingType === 'fixed_makeup' ? { fixedSlotId } : {}),
  }).expect(201);

  expect(response.body.data.bookingTimeZone).toBe(bookingTimeZone);
  expect(mockBookingCreate).toHaveBeenCalledWith(expect.objectContaining({
    data: expect.objectContaining({
      contractId: 'contract-allowed', type: bookingType, bookingTimeZone,
      bookingCivilDate: new Date('2027-01-12T00:00:00.000Z'),
    }),
  }));
  expect(mockAluno).toHaveBeenCalledWith(expect.objectContaining({
    where: { id: alunoId, contractId: 'contract-allowed' },
  }));
});

it('leaves the zone unknown for old clients even if a company suggestion is sent', async () => {
  const response = await request(app).post('/agenda/bookings')
    .send({ ...input, companyTimeZone: 'America/Sao_Paulo' }).expect(201);

  expect(response.body.data.bookingTimeZone).toBeNull();
  expect(mockBookingCreate.mock.calls[0][0].data.bookingTimeZone).toBeNull();
});

it.each(['', '+03:00', '+0300', 'America/Not_A_Zone', null, 42])(
  'rejects invalid explicit time zone %p without writing',
  async (bookingTimeZone) => {
    await request(app).post('/agenda/bookings').send({ ...input, bookingTimeZone }).expect(400);
    expect(mockBookingCreate).not.toHaveBeenCalled();
  },
);

it('does not store a booking when the student does not belong to the authenticated contract', async () => {
  mockAluno.mockResolvedValueOnce(null);
  await request(app).post('/agenda/bookings')
    .send({ ...input, bookingTimeZone: 'America/Manaus' }).expect(400);
  expect(mockBookingCreate).not.toHaveBeenCalled();
});

it('does not allow a status transition to replace the recorded zone', async () => {
  await request(app).patch('/agenda/bookings/booking-own/status')
    .send({ status: 'completed', bookingTimeZone: 'America/Manaus' }).expect(200);
  expect(mockBookingLookup).toHaveBeenCalledWith({
    where: { id: 'booking-own', contractId: 'contract-allowed' }, select: { id: true },
  });
  expect(mockBookingUpdate).toHaveBeenCalledWith({
    where: { id: 'booking-own' }, data: { status: 'completed' },
  });
});
