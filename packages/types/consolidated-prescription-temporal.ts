import type { ConsolidatedCombinedHistoryPreview } from './consolidated-prescription.js';
import type { PhysicalCapacityType } from './capacity-prescription.js';

export interface FutureTemporalBookingCandidate {
  bookingId: string;
  /** Null means a legacy booking without a provable civil-day source. */
  bookingDate: string | null;
  startTime: string;
  endTime: string;
  sourceUpdatedAt: string;
  /** Zone explicitly stored on the reservation, never inferred. */
  bookingTimeZone?: string | null;
}
export interface FutureTemporalBinding {
  bookingId: string;
  capacityPrescriptionVersionId: string;
  expectedBookingUpdatedAt: string;
}
export interface FutureTemporalPreviewCommand {
  expectedCurrentVersion: number;
  windowStart: string;
  windowEnd: string;
  /** Null requires stored booking zones only; no fallback simulation. */
  timeZone: string | null;
  bindings: FutureTemporalBinding[];
}
export type FutureTemporalProof = 'verified' | 'invalid_source_date' | 'invalid_local_range'
  | 'nonexistent_local_time' | 'ambiguous_local_time' | 'invalid_booking_time_zone' | 'missing_booking_time_zone';
export type FutureTemporalZoneSource = 'booking' | 'preview_assumption' | 'unavailable';
export interface FutureTemporalMappedSession {
  bookingId: string;
  bookingVersion: string;
  assemblyVersionId: string;
  capacity: PhysicalCapacityType;
  capacityPrescriptionVersionId: string;
  capacityVersion: number;
  startAtUtc: string | null;
  endAtUtc: string | null;
  proof: FutureTemporalProof;
  effectiveTimeZone?: string | null;
  timeZoneSource?: FutureTemporalZoneSource;
}
export interface FutureTemporalGap {
  previousBookingId: string;
  nextBookingId: string;
  hoursFromEndToStart: number;
  overlapsInTime: boolean;
  timeZoneSource?: 'booking' | 'preview_assumption';
}
export interface FutureTemporalPreview {
  protocolVersion: 'combined-conflict-v1';
  assemblyVersionId: string;
  assemblyVersion: number;
  timeZone: string | null;
  timeZoneBasis: 'explicit_preview_assumption' | 'saved_bookings_only';
  coverage: 'partial';
  state: 'no_active_rules' | 'evaluated';
  temporalEvidenceStatus: 'verified_bindings_only' | 'insufficient_data';
  mappedSessions: FutureTemporalMappedSession[];
  gaps: FutureTemporalGap[];
  unlinkedCapacities: PhysicalCapacityType[];
  evaluations: ConsolidatedCombinedHistoryPreview['evaluations'];
  mayConcludeNoConflict: false;
  changesWorkoutAutomatically: false;
}
