-- Store only an explicitly supplied booking zone; existing rows stay NULL.
ALTER TABLE "AgendaBooking" ADD COLUMN "bookingTimeZone" TEXT;
