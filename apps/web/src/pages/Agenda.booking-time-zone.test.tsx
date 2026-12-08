import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, expect, it, vi } from 'vitest';
import { agendaService } from '../services/agenda.service';
import { Agenda } from './Agenda';

vi.mock('../services/agenda.service', () => ({
  agendaService: {
    getMetadata: vi.fn(),
    listBookings: vi.fn(),
    listAvailabilities: vi.fn(),
    listFixedSlots: vi.fn(),
    listSpaces: vi.fn(),
    createBooking: vi.fn(),
  },
}));

const professor = { id: 'prof', user: { profile: { name: 'Professor' } } };
const aluno = {
  id: 'student', schedulePlan: 'free' as const,
  user: { profile: { name: 'Aluno' } }, professor,
};
const submitted = {
  id: 'booking-explicit', aluno, professor, alunoId: aluno.id, professorId: professor.id,
  bookingDate: '2027-01-11T10:00:00.000Z', bookingCivilDate: '2027-01-12T00:00:00.000Z',
  bookingTimeZone: 'America/Manaus', bookingType: 'free' as const,
  startTime: '08:00', endTime: '09:00', status: 'scheduled' as const,
};
const mockCreate = vi.mocked(agendaService.createBooking);

beforeEach(() => {
  vi.clearAllMocks();
  vi.mocked(agendaService.getMetadata).mockResolvedValue({ professores: [professor], alunos: [aluno], spaces: [] });
  vi.mocked(agendaService.listBookings).mockResolvedValue([]);
  vi.mocked(agendaService.listAvailabilities).mockResolvedValue([]);
  vi.mocked(agendaService.listFixedSlots).mockResolvedValue([]);
  vi.mocked(agendaService.listSpaces).mockResolvedValue([]);
});

async function selectBookingZone() {
  const zone = await screen.findByRole('textbox', { name: 'Fuso horário da reserva (opcional)' });
  expect(zone).toHaveValue('');
  const select = screen.getAllByRole('combobox').find((field) =>
    Array.from((field as HTMLSelectElement).options).some((option) => option.value === aluno.id));
  if (!select) throw new Error('Seletor de aluno da reserva não encontrado.');
  fireEvent.change(select, { target: { value: aluno.id } });
  fireEvent.change(zone, { target: { value: 'America/Manaus' } });
  return { zone, create: screen.getByRole('button', { name: 'Criar Agendamento' }) };
}

it('sends only the zone entered for this booking and labels the persisted result', async () => {
  mockCreate.mockImplementationOnce(async () => {
    vi.mocked(agendaService.listBookings).mockResolvedValueOnce([submitted]);
    return submitted;
  });
  render(<Agenda />);
  const { zone, create } = await selectBookingZone();
  fireEvent.click(create);
  await waitFor(() => expect(mockCreate).toHaveBeenNthCalledWith(1, expect.objectContaining({
    alunoId: aluno.id, professorId: professor.id, bookingTimeZone: 'America/Manaus',
  })));
  expect(await screen.findByText(/12\/01\/2027 - 08:00-09:00 \(America\/Manaus\)/)).toBeInTheDocument();
  expect(zone).toHaveValue('');

  mockCreate.mockResolvedValueOnce({ ...submitted, bookingTimeZone: null });
  fireEvent.click(create);
  await waitFor(() => expect(mockCreate).toHaveBeenNthCalledWith(2, expect.objectContaining({
    bookingTimeZone: undefined,
  })));
});


it('clears the confirmed zone after a successful POST even if the list cannot refresh', async () => {
  mockCreate.mockImplementationOnce(async () => {
    vi.mocked(agendaService.listBookings).mockRejectedValueOnce(new Error('list temporarily unavailable'));
    return submitted;
  });
  render(<Agenda />);
  const { zone, create } = await selectBookingZone();

  fireEvent.click(create);
  await waitFor(() => expect(create).toBeEnabled());
  expect(zone).toHaveValue('');
  expect(screen.getByText(/Agendamento salvo, mas não foi possível atualizar a lista/)).toBeInTheDocument();
  expect(mockCreate).toHaveBeenCalledTimes(1);

  mockCreate.mockResolvedValueOnce({ ...submitted, bookingTimeZone: null });
  fireEvent.click(create);
  await waitFor(() => expect(mockCreate).toHaveBeenNthCalledWith(2, expect.objectContaining({
    bookingTimeZone: undefined,
  })));
});

it('keeps the explicitly chosen zone when the POST itself fails', async () => {
  mockCreate.mockRejectedValueOnce(new Error('booking rejected'));
  render(<Agenda />);
  const { zone, create } = await selectBookingZone();

  fireEvent.click(create);
  expect(await screen.findByText('Não foi possível criar o agendamento.')).toBeInTheDocument();
  expect(zone).toHaveValue('America/Manaus');
  expect(agendaService.listBookings).toHaveBeenCalledTimes(1);
});

it('locks the zone during a pending save and unlocks a blank field after success', async () => {
  let finishSave: () => void = () => { throw new Error('POST não iniciado.'); };
  mockCreate.mockImplementationOnce(() => new Promise((resolve) => {
    finishSave = () => resolve(submitted);
  }));
  render(<Agenda />);
  const { zone, create } = await selectBookingZone();

  fireEvent.click(create);
  expect(zone).toBeDisabled();
  expect(mockCreate).toHaveBeenCalledWith(expect.objectContaining({ bookingTimeZone: 'America/Manaus' }));

  finishSave();
  await waitFor(() => expect(zone).toBeEnabled());
  expect(zone).toHaveValue('');
});
