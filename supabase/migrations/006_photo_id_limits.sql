-- ============================================================
-- BirdDex — Photo ID daily limits
-- Run in Supabase SQL Editor after 005_friends_only_sightings.sql,
-- and BEFORE deploying the server.py change that calls it.
--
-- Every Photo ID costs money (Anthropic). The Railway server calls
-- claim_photo_id() with the user's own login before each one. It
-- returns:
--   'ok'            go ahead (and one use has been counted)
--   'user_limit'    this person has used up today's photos
--   'app_limit'     all of BirdDex has used up today's photos
--   'not_logged_in' no valid user
--
-- Counts live here, not on the server, because the server forgets
-- everything each time it goes to sleep.
--
-- To change the limits: edit the two numbers below and run this
-- file again. Existing counts are kept.
-- ============================================================

BEGIN;

CREATE TABLE IF NOT EXISTS public.photo_id_usage (
  user_id UUID    NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  day     DATE    NOT NULL,
  used    INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, day)
);

-- Nobody can read or edit the counts directly; only the function can.
ALTER TABLE public.photo_id_usage ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.photo_id_usage FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.claim_photo_id()
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  per_user_limit CONSTANT INTEGER := 20;   -- photos per person per day
  app_limit      CONSTANT INTEGER := 100;  -- photos per day, everyone combined
  uid      UUID := auth.uid();
  today    DATE := (now() AT TIME ZONE 'America/Los_Angeles')::date;
  my_used  INTEGER;
  all_used INTEGER;
BEGIN
  IF uid IS NULL THEN
    RETURN 'not_logged_in';
  END IF;

  -- One claim at a time, so simultaneous photos can't slip past a limit.
  PERFORM pg_advisory_xact_lock(hashtext('birddex.claim_photo_id'));

  SELECT COALESCE(SUM(u.used) FILTER (WHERE u.user_id = uid), 0),
         COALESCE(SUM(u.used), 0)
    INTO my_used, all_used
    FROM public.photo_id_usage u
   WHERE u.day = today;

  IF my_used >= per_user_limit THEN RETURN 'user_limit'; END IF;
  IF all_used >= app_limit     THEN RETURN 'app_limit';  END IF;

  INSERT INTO public.photo_id_usage AS u (user_id, day, used)
  VALUES (uid, today, 1)
  ON CONFLICT (user_id, day) DO UPDATE SET used = u.used + 1;

  RETURN 'ok';
END;
$$;

-- Logged-in users only.
REVOKE ALL ON FUNCTION public.claim_photo_id() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_photo_id() TO authenticated;

COMMIT;
