-- Read-only assertions; no corpus data is changed.
BEGIN;
SET LOCAL search_path=stxl,public;
DO $$
BEGIN
 IF (SELECT max(version) FROM schema_release) <> 4 THEN RAISE EXCEPTION 'Missing migration 004'; END IF;
 IF (SELECT count(*) FROM workbench_configuration c JOIN engine_release e ON e.uid=c.engine_release_fk
   WHERE e.engine='ai_syntax' AND e.release='qa04-1' AND c.profile_fk='en' AND c.max_chars=1000 AND c.max_tokens=40 AND c.max_steps=20000 AND c.stage_budget_us=500000
   AND ((c.code='preserve-punctuation' AND c.preserve_punctuation) OR (c.code='omit-punctuation' AND NOT c.preserve_punctuation))) <> 2
 THEN RAISE EXCEPTION 'Workbench configuration does not match compiled contract'; END IF;
 IF NOT EXISTS(SELECT 1 FROM engine_release WHERE engine='bootstrap' AND release='1') THEN RAISE EXCEPTION 'Bootstrap release removed'; END IF;
END $$;
ROLLBACK;
