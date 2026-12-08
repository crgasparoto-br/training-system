import { useEffect, useRef, useState } from 'react';
import { AlertTriangle, CalendarClock, RefreshCcw } from 'lucide-react';
import type {
  ConsolidatedCombinedReviewSnapshot,
  FutureTemporalBookingCandidate,
  FutureTemporalPreview,
  FutureTemporalPreviewCommand,
} from '@corrida/types';
import { Button } from '../components/ui/Button';
import { consolidatedPrescriptionService } from '../services/consolidated-prescription.service';

const reasonLabels = {
  invalid_booking_time_zone: 'fuso salvo inválido',
  missing_booking_time_zone: 'fuso não registrado; simulação não autorizada',
  invalid_source_date: 'A data armazenada na agenda não é uma data civil UTC canônica.',
  invalid_local_range: 'O horário registrado na agenda é inválido.',
  nonexistent_local_time: 'O horário não existe nesse fuso devido à mudança de relógio.',
  ambiguous_local_time: 'O horário ocorre mais de uma vez nesse fuso devido à mudança de relógio.',
} as const;
type Props = {
  alunoId: string;
  contractId: string | null;
  summary: ConsolidatedCombinedReviewSnapshot | null;
  currentVersion: number | null;
  canReadAgenda: boolean;
  authorizationKey: string;
  dirty: boolean;
};

function rangeNow() {
  const start = new Date();
  const end = new Date(start.getTime() + 30 * 86_400_000);
  return { start: start.toISOString(), end: end.toISOString() };
}
type WindowMode = 'rolling' | 'custom';
const DAY_MS = 86_400_000;
const MAX_PREVIEW_BOOKINGS = 80;
const UTC_MINUTE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/u;
function utcMinute(date: Date) {
  return date.toISOString().slice(0, 16);
}
/** Date/time-local fields are explicitly UTC search boundaries, not inferred agenda timezones. */
function selectedWindow(mode: WindowMode, startUtc: string, endUtc: string) {
  if (mode === 'rolling') return rangeNow();
  if (!UTC_MINUTE.test(startUtc) || !UTC_MINUTE.test(endUtc)) return null;
  const from = new Date(`${startUtc}:00.000Z`);
  const to = new Date(`${endUtc}:00.000Z`);
  if (!Number.isFinite(from.getTime()) || !Number.isFinite(to.getTime()) ||
      utcMinute(from) !== startUtc || utcMinute(to) !== endUtc) return null;
  const now = new Date();
  // The review may last longer than the API's five-minute clock tolerance.
  const currentStart = new Date(Math.max(from.getTime(), now.getTime()));
  if (to <= currentStart || to.getTime() > now.getTime() + 31 * DAY_MS) return null;
  return { start: currentStart.toISOString(), end: to.toISOString() };
}
function defaultTimeZone() {
  return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
}
export function CombinedFutureTemporalPanel({
  alunoId, contractId, summary, currentVersion, canReadAgenda, authorizationKey, dirty,
}: Props) {
  const actualSummary = summary?.assemblyVersion === currentVersion ? summary : null;
  const identity = JSON.stringify([
    alunoId, contractId, actualSummary?.assemblyVersionId, currentVersion, authorizationKey, canReadAgenda, dirty,
  ]);
  const latestIdentity = useRef(identity);
  latestIdentity.current = identity;
  const sequence = useRef(0);
  const [candidates, setCandidates] = useState<{
    identity: string; range: { start: string; end: string }; page: number;
    rows: FutureTemporalBookingCandidate[];
  } | null>(null);
  const [preview, setPreview] = useState<{ identity: string; signature: string; report: FutureTemporalPreview } | null>(null);
  const [bindings, setBindings] = useState<Array<FutureTemporalPreviewCommand['bindings'][number] & { savedZoneObserved: boolean }>>([]);
  const [windowMode, setWindowMode] = useState<WindowMode>('rolling');
  const [customStartUtc, setCustomStartUtc] = useState(() => utcMinute(new Date()));
  const [customEndUtc, setCustomEndUtc] = useState(() => utcMinute(new Date(Date.now() + DAY_MS)));
  const [timeZone, setTimeZone] = useState(defaultTimeZone);
  const [timeZoneConfirmed, setTimeZoneConfirmed] = useState(false);
  const [loading, setLoading] = useState<'list' | 'preview' | null>(null);
  const [error, setError] = useState<string | null>(null);
  const current = candidates?.identity === identity && canReadAgenda && !dirty ? candidates : null;
  const needsFallback = bindings.some((binding) => !binding.savedZoneObserved);
  const selectedBookingCount = new Set(bindings.map((binding) => binding.bookingId)).size;
  const signature = JSON.stringify([identity, windowMode, customStartUtc, customEndUtc,
    timeZone, timeZoneConfirmed, [...bindings].sort((a, b) =>
      a.bookingId.localeCompare(b.bookingId) ||
      a.capacityPrescriptionVersionId.localeCompare(b.capacityPrescriptionVersionId))]);
  const result = preview?.identity === identity && preview.signature === signature && canReadAgenda && !dirty
    ? preview.report : null;

  useEffect(() => {
    sequence.current += 1;
    setCandidates(null);
    setPreview(null);
    setBindings([]);
    setTimeZoneConfirmed(false);
    setError(null);
    setLoading(null);
    return () => { sequence.current += 1; };
  }, [identity]);

  const invalidateSelection = () => {
    sequence.current += 1;
    setCandidates(null); setBindings([]); setPreview(null); setError(null);
  };

  const load = async (page = 1, navigate = false) => {
    if (!canReadAgenda || !actualSummary || dirty || loading || (navigate && !current)) return;
    // Navigation reuses the same query and selections, including when returning to page 1.
    const range = navigate ? current?.range : selectedWindow(windowMode, customStartUtc, customEndUtc);
    if (navigate && range && Date.parse(range.start) < Date.now() - 5 * 60_000) {
      setError('A janela de consulta expirou. Recarregue a primeira página para atualizar o período.');
      return;
    }
    const id = ++sequence.current;
    if (!navigate) {
      setCandidates(null);
      setBindings([]);
      setTimeZoneConfirmed(false);
    }
    setPreview(null); setError(null); setLoading('list');
    if (!range) {
      setError('Informe um período UTC válido dentro dos próximos 31 dias, com início anterior ao término.');
      setLoading(null);
      return;
    }
    try {
      const rows = await consolidatedPrescriptionService.getFutureBookingCandidates(alunoId, range.start, range.end, page);
      if (id === sequence.current && latestIdentity.current === identity) {
        // Never silently adopt a new source revision for a previously confirmed binding.
        const revisions = new Map(rows.map((row) => [row.bookingId, row.sourceUpdatedAt]));
        const changed = new Set(bindings.filter((binding) =>
          revisions.has(binding.bookingId) && revisions.get(binding.bookingId) !== binding.expectedBookingUpdatedAt
        ).map((binding) => binding.bookingId));
        if (changed.size > 0) {
          setBindings((prior) => prior.filter((binding) => !changed.has(binding.bookingId)));
          setError('Agendamentos alterados desde a seleção foram desmarcados. Confira as versões antes de selecionar novamente.');
        }
        setCandidates({ identity, range, page, rows });
      }
    } catch (failure) {
      if (id === sequence.current && latestIdentity.current === identity) {
        const response = (failure as { response?: { status?: number; data?: { message?: string; error?: string } } }).response;
        const reason = response?.data?.message ?? response?.data?.error;
        if (response?.status === 401 || response?.status === 403 || response?.status === 404 || response?.status === 409) {
          setCandidates(null); setBindings([]); setTimeZoneConfirmed(false);
          setError('O acesso ou as fontes da agenda mudaram. Refaça a consulta para selecionar agendamentos.');
        } else {
          setError(response?.status === 400 && typeof reason === 'string' && reason.includes('Página')
            ? 'Página indisponível. Volte à primeira página e refaça a consulta.'
            : navigate
              ? 'Não foi possível consultar a agenda. A seleção foi preservada; tente novamente.'
              : 'Não foi possível consultar a agenda. Revise o período e o acesso, depois tente novamente.');
        }
      }
    } finally {
      if (id === sequence.current && latestIdentity.current === identity) setLoading(null);
    }
  };
  const toggle = (booking: FutureTemporalBookingCandidate, capacityPrescriptionVersionId: string, checked: boolean) => {
    if (checked && !bindings.some((binding) => binding.bookingId === booking.bookingId) &&
        selectedBookingCount >= MAX_PREVIEW_BOOKINGS) {
      setError('A prévia aceita até 80 agendamentos distintos. Desmarque um agendamento ou limpe a seleção.');
      return;
    }
    setBindings((prior) => checked ? [
      ...prior.filter((item) => item.bookingId !== booking.bookingId ||
        item.capacityPrescriptionVersionId !== capacityPrescriptionVersionId),
      { bookingId: booking.bookingId, capacityPrescriptionVersionId, expectedBookingUpdatedAt: booking.sourceUpdatedAt,
        savedZoneObserved: typeof booking.bookingTimeZone === 'string' },
    ] : prior.filter((item) => item.bookingId !== booking.bookingId ||
      item.capacityPrescriptionVersionId !== capacityPrescriptionVersionId));
    setError(null); setPreview(null);
  };
  const evaluate = async () => {
    if (!current || !actualSummary || !canReadAgenda || (needsFallback && !timeZoneConfirmed) || bindings.length === 0 || dirty || loading) return;
    const range = selectedWindow(windowMode, customStartUtc, customEndUtc);
    if (!range) {
      setPreview(null);
      setError('O período UTC expirou ou ultrapassa 31 dias. Ajuste-o e consulte a agenda novamente.');
      return;
    }
    const id = ++sequence.current;
    setError(null); setPreview(null); setLoading('preview');
    try {
      // The candidate list was fetched earlier; a manual review must not reuse its expired cutoff.
      // Booking IDs/updatedAt still undergo fresh server-side eligibility checks in the POST.
      const report = await consolidatedPrescriptionService.previewFutureTemporal(alunoId, {
        expectedCurrentVersion: actualSummary.assemblyVersion,
        windowStart: range.start, windowEnd: range.end,
        timeZone: needsFallback ? timeZone : null,
        bindings: bindings.map(({ bookingId, capacityPrescriptionVersionId, expectedBookingUpdatedAt }) =>
          ({ bookingId, capacityPrescriptionVersionId, expectedBookingUpdatedAt })),
      });
      if (id === sequence.current && latestIdentity.current === identity) {
        setPreview({ identity, signature, report });
      }
    } catch (failure) {
      if (id === sequence.current && latestIdentity.current === identity) {
        const status = (failure as { response?: { status?: number } }).response?.status;
        if (status === 401 || status === 403 || status === 404 || status === 409) {
          // A proven access/source/version change requires a fresh list; never reuse stale bindings.
          setError('As fontes, versões ou permissões mudaram. Recarregue a agenda antes de nova avaliação.');
          setCandidates(null); setBindings([]); setTimeZoneConfirmed(false);
        } else {
          // Temporary failures and validation races must not discard the professor's selection.
          setError('Não foi possível conferir os horários. Os vínculos foram preservados; tente novamente.');
        }
      }
    } finally {
      if (id === sequence.current && latestIdentity.current === identity) setLoading(null);
    }
  };

  return (
    <section className="mt-4 rounded-lg border border-border bg-muted/10 p-4" aria-label="Avaliação temporal futura">
      <div className="flex items-start gap-3">
        <CalendarClock className="mt-0.5 h-5 w-5 shrink-0 text-muted-foreground" aria-hidden="true" />
        <div className="min-w-0 flex-1 space-y-3">
          <h3 className="text-sm font-semibold text-foreground">Avaliação temporal das sessões futuras</h3>
          <p className="text-xs text-muted-foreground">
            A agenda não identifica a capacidade por si só. Associe cada agendamento à prescrição correta.
            Confirme um fuso de simulação apenas se a seleção incluir reservas sem fuso salvo. A associação é válida apenas nesta prévia;
            não cria treino, modifica agenda, aprova nem libera a montagem.
          </p>
          {!actualSummary ? (
            <p className="text-sm text-muted-foreground">Salve e recarregue a montagem para verificar sua versão.</p>
          ) : !canReadAgenda ? (
            <p className="text-sm text-muted-foreground">
              A avaliação futura exige acesso à Montagem e à Agenda. Nenhum agendamento foi consultado.
            </p>
          ) : (
            <>
              <div className="space-y-2">
                <label htmlFor="future-temporal-window-mode" className="block text-sm font-medium">
                  Período da consulta à agenda
                </label>
                <select id="future-temporal-window-mode" className="ts-input w-full max-w-xs"
                  value={windowMode} disabled={loading !== null} onChange={(event) => {
                    const next = event.target.value as WindowMode;
                    if (next === 'custom') {
                      setCustomStartUtc(utcMinute(new Date()));
                      setCustomEndUtc(utcMinute(new Date(Date.now() + DAY_MS)));
                    }
                    setWindowMode(next);
                    invalidateSelection();
                  }}>
                  <option value="rolling">Próximos 30 dias</option>
                  <option value="custom">Período personalizado (UTC)</option>
                </select>
                {windowMode === 'custom' && (
                  <div className="grid gap-3 sm:grid-cols-2">
                    <label className="text-xs font-medium">
                      Início do recorte (UTC)
                      <input type="datetime-local" className="ts-input mt-1 w-full"
                        value={customStartUtc} disabled={loading !== null}
                        onChange={(event) => { setCustomStartUtc(event.target.value); invalidateSelection(); }} />
                    </label>
                    <label className="text-xs font-medium">
                      Fim do recorte (UTC)
                      <input type="datetime-local" className="ts-input mt-1 w-full"
                        value={customEndUtc} disabled={loading !== null}
                        onChange={(event) => { setCustomEndUtc(event.target.value); invalidateSelection(); }} />
                    </label>
                  </div>
                )}
                <p className="text-xs text-muted-foreground">
                  O recorte usa UTC apenas para pesquisar a agenda. O fuso IANA dos horários será confirmado separadamente na prévia.
                  A lista mostra até 80 agendamentos por página. A seleção é mantida entre páginas da mesma consulta,
                  até 80 agendamentos distintos por prévia. Para recortes mais precisos, reduza o intervalo (inclusive para algumas horas).
                </p>
              </div>
              <Button type="button" variant="outline" size="sm"
                disabled={dirty || loading !== null} isLoading={loading === 'list'}
                loadingText="Consultando agenda..." onClick={() => { void load(); }}>
                <RefreshCcw size={15} aria-hidden="true" />
                {current ? 'Recarregar agendamentos futuros' : 'Consultar agendamentos futuros'}
              </Button>
              {dirty && <p className="text-xs text-amber-900">Salve as alterações locais antes de avaliar horários futuros.</p>}
              {error && <p role="alert" className="text-xs text-red-800">{error}</p>}
              {current && (
                <div className="space-y-3 border-t border-border pt-3">
                  <div className="flex flex-wrap items-center gap-2 text-xs">
                    <span className="font-medium">Página {current.page} da consulta</span>
                    {current.page > 1 && <Button type="button" size="sm" variant="outline"
                      disabled={dirty || loading !== null} onClick={() => { void load(current.page - 1, true); }}>
                      Página anterior
                    </Button>}
                    {current.rows.length === 80 && current.page < 100 &&
                      <Button type="button" size="sm" variant="outline"
                        disabled={dirty || loading !== null} onClick={() => { void load(current.page + 1, true); }}>
                        Próxima página
                      </Button>}
                  </div>
                  <div className="flex flex-wrap items-center gap-3 text-xs">
                    <span role="status" aria-live="polite">
                      {selectedBookingCount} de {MAX_PREVIEW_BOOKINGS} agendamentos selecionados nesta consulta
                    </span>
                    {selectedBookingCount > 0 && <Button type="button" size="sm" variant="outline"
                      disabled={dirty || loading !== null} onClick={() => {
                        setBindings([]); setPreview(null); setError(null);
                      }}>
                      Limpar seleção
                    </Button>}
                  </div>
                  {current.rows.length === 0 ? (
                    <p className="text-sm text-muted-foreground">
                      Nenhum agendamento elegível nesta página. Volte à página anterior ou ajuste o período.
                    </p>
                  ) : (
                    <div className="space-y-3">
                      {current.rows.map((booking) => (
                        <fieldset key={booking.bookingId} className="rounded-md border border-border bg-background p-3">
                          <legend className="px-1 text-sm font-medium">
                            {booking.bookingDate ?? 'Data civil não comprovada (registro legado)'} • {booking.startTime}–{booking.endTime}
                          </legend>
                          <p className="mb-2 text-xs text-muted-foreground">Agendamento: {booking.bookingId} • Versão {booking.sourceUpdatedAt}</p>
                          <div className="flex flex-wrap gap-x-4 gap-y-2">
                            {actualSummary.capacitySources.map((source) => {
                              const key = booking.bookingId + ':' + source.capacityPrescriptionVersionId;
                              return (
                                <label key={key} className="flex items-center gap-2 text-xs">
                                  <input type="checkbox" checked={bindings.some((item) =>
                                    item.bookingId === booking.bookingId &&
                                    item.capacityPrescriptionVersionId === source.capacityPrescriptionVersionId &&
                                    item.expectedBookingUpdatedAt === booking.sourceUpdatedAt)}
                                    onChange={(e) => toggle(booking, source.capacityPrescriptionVersionId, e.target.checked)}
                                    disabled={dirty || loading !== null}
                                  />
                                  {source.capacity} v{source.capacityVersion}
                                </label>
                              );
                            })}
                          </div>
                        </fieldset>
                      ))}
                    </div>
                  )}
                  <label className="block text-sm font-medium" htmlFor="future-temporal-time-zone">
                    Fuso IANA para simulação
                  </label>
                  <input id="future-temporal-time-zone" type="text"
                    className="ts-input w-full max-w-xs"
                    value={timeZone} maxLength={90}
                    onChange={(e) => { setTimeZone(e.target.value); setTimeZoneConfirmed(false); setPreview(null); }}
                  />
                  <label className="flex items-start gap-2 text-xs">
                    <input type="checkbox" checked={timeZoneConfirmed} onChange={(e) => {
                      setTimeZoneConfirmed(e.target.checked); setPreview(null);
                    }} />
                    Confirmar fuso para simular as reservas sem fuso salvo.
                  </label>
                  <Button type="button" size="sm" variant="outline"
                    disabled={dirty || loading !== null || (needsFallback && !timeZoneConfirmed) || bindings.length === 0}
                    isLoading={loading === 'preview'} loadingText="Conferindo..."
                    onClick={() => { void evaluate(); }}>
                    <CalendarClock size={15} aria-hidden="true" /> Conferir intervalos futuros
                  </Button>
                  {result && (
                    <div role="status" className="space-y-3 rounded-md border border-amber-200 bg-amber-50/50 p-3">
                      <div className="flex items-start gap-2">
                        <AlertTriangle size={16} className="shrink-0" aria-hidden="true" />
                        <p className="text-sm font-semibold">
                          {result.state === 'no_active_rules'
                            ? 'Regras clínicas ainda não ativas — sem conclusão de segurança'
                            : 'Prévia temporal: dados parciais, sem autorização automática'}
                        </p>
                      </div>
                      <p className="text-xs">
                        Versão da montagem v{result.assemblyVersion} • {result.timeZoneBasis === 'saved_bookings_only'
                          ? 'Somente fusos salvos, sem simulação. Cobertura parcial.'
                          : `Fuso assumido: ${result.timeZone} • A hipótese só vale para reservas sem fuso registrado. Cobertura parcial.`}
                      </p>
                      {result.mappedSessions.map((item) => (
                        <p key={item.bookingId + ':' + item.capacityPrescriptionVersionId} className="break-all text-xs">
                          {item.capacity} v{item.capacityVersion} • Agendamento {item.bookingId} • Fonte {item.bookingVersion}
                          {' • '}{item.proof === 'verified'
                            ? (item.timeZoneSource === 'booking'
                              ? 'Fuso da reserva: ' + item.effectiveTimeZone + ' • '
                              : 'Simulação com fuso assumido • ') + item.startAtUtc + ' — ' + item.endAtUtc
                            : 'Horário não comprovado: ' + reasonLabels[item.proof]}
                        </p>
                      ))}
                      {result.gaps.map((gap) => (
                        <p key={gap.previousBookingId + ':' + gap.nextBookingId} className="text-xs">
                          {gap.timeZoneSource === 'booking' ? 'Intervalo pelos fusos das reservas' : 'Intervalo simulado'}: {gap.hoursFromEndToStart} h
                          {gap.overlapsInTime ? ' (sobreposição cronológica)' : ''}
                          {' • '}sem classificação clínica
                        </p>
                      ))}
                      {result.unlinkedCapacities.length > 0 && (
                        <p className="text-xs text-amber-900">
                          Capacidades sem horário vinculado e comprovado: {result.unlinkedCapacities.join(', ')}
                        </p>
                      )}
                      <p className="text-xs text-amber-900">
                        A hipótese da prévia não altera o fuso salvo, o horário da reserva nem o treino.
                        A consulta só abrange os agendamentos vinculados. Outros treinos podem existir.
                        Não conclua que não há riscos.
                      </p>
                    </div>
                  )}
                </div>
              )}
            </>
          )}
        </div>
      </div>
    </section>
  );
}
