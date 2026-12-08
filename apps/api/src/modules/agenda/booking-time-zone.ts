// Do not infer a zone from the host, browser, space, or company.
export function parseBookingTimeZone(value: string | undefined): string | null {
  if (value === undefined) return null;
  if (typeof value === 'string' && value.length <= 90 && /^[A-Za-z][A-Za-z0-9_+/-]*$/u.test(value)) {
    try {
      return new Intl.DateTimeFormat('en-GB', { timeZone: value }).resolvedOptions().timeZone;
    } catch {
      // Intl rejects identifiers outside the runtime's IANA data.
    }
  }
  throw new Error('Informe um fuso IANA válido para a reserva.');
}
