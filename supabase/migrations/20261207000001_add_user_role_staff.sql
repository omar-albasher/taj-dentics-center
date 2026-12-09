-- ============================================================================
-- Phase 2.0 — Add 'staff' role value to public.user_role enum
-- ============================================================================
-- Kept as a single standalone statement (no BEGIN/COMMIT) because PostgreSQL
-- does not allow using a newly added enum value within the same transaction.
-- ============================================================================

ALTER TYPE public.user_role ADD VALUE IF NOT EXISTS 'staff';
