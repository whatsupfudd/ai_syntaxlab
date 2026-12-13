-- Run against isolated development database, with service stopped. All mutations roll back.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path=stxl,public;
DO $$
DECLARE v_corpus bigint; v_rev bigint; v_rev2 bigint; v_case bigint; v_run bigint; v_other bigint; v_cancel bigint; v_job record; v_token uuid:='00000000-0000-4000-8000-000000000001'; v_token2 uuid:='00000000-0000-4000-8000-000000000002'; v_token3 uuid:='00000000-0000-4000-8000-000000000003'; v_ok boolean;
BEGIN
 IF EXISTS(SELECT 1 FROM assessment_job WHERE state IN ('queued','leased')) THEN RAISE EXCEPTION 'Stop server and use a quiescent test database'; END IF;
 IF (SELECT count(*) FROM assessment_case WHERE code LIKE 'MIC-%')<>100 THEN RAISE EXCEPTION 'seed mismatch'; END IF;
 INSERT INTO corpus(code,label) VALUES('TEST-QA03','QA03 lifecycle') RETURNING uid INTO v_corpus;
 v_case:=save_case(v_corpus,'TEST-QA03-01',0,'en','John saw Mary','synthetic SQL test',3,'authored','independent fixed count','development','LC-05');
 IF v_case IS NULL OR save_case(v_corpus,'TEST-QA03-01',0,'en','changed','source',1,'draft','test','development') IS NOT NULL THEN RAISE EXCEPTION 'CAS failure'; END IF;
 v_rev:=publish_corpus(v_corpus);
 IF v_rev IS NULL THEN RAISE EXCEPTION 'publication failed'; END IF;
 IF save_case(v_corpus,'TEST-QA03-01',1,'en','Alice walks','revised source',2,'authored','test','development') IS NULL THEN RAISE EXCEPTION 'revision failed'; END IF;
 v_rev2:=publish_corpus(v_corpus);
 IF v_rev2=v_rev THEN RAISE EXCEPTION 'revision identity reused'; END IF;
 BEGIN
  UPDATE case_revision SET source_text='illegal' WHERE uid=v_case;
  RAISE EXCEPTION 'immutable case update permitted';
 EXCEPTION WHEN raise_exception THEN IF SQLERRM='immutable case update permitted' THEN RAISE; END IF; END;
 v_run:=admit_run('10000000-0000-4000-8000-000000000001',v_rev,'all');
 IF v_run IS NULL OR admit_run('10000000-0000-4000-8000-000000000001',v_rev,'all')<>v_run OR admit_run('10000000-0000-4000-8000-000000000001',v_rev2,'all') IS NOT NULL THEN RAISE EXCEPTION 'run admission replay failed'; END IF;
 SELECT * INTO STRICT v_job FROM claim_job(v_token);
 IF v_job.source_text<>'John saw Mary' OR v_job.expected_count<>3 OR v_job.attempt_no<>1 THEN RAISE EXCEPTION 'pinned snapshot failure'; END IF;
 UPDATE assessment_job SET lease_until=clock_timestamp()-interval '1 second' WHERE uid=v_job.job_id;
 SELECT * INTO STRICT v_job FROM claim_job(v_token2);
 IF v_job.attempt_no<>2 THEN RAISE EXCEPTION 'expired claim not recovered'; END IF;
 IF settle_job(v_job.job_id,v_token,'succeeded',3,1,'stale') THEN RAISE EXCEPTION 'stale settlement accepted'; END IF;
 IF NOT settle_job(v_job.job_id,v_token2,'succeeded',2,1,'intentional mismatch') THEN RAISE EXCEPTION 'settlement failed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM run_projection WHERE uid=v_run AND status='completed' AND mismatched=1 AND failed=0) THEN RAISE EXCEPTION 'assessment and execution conflated'; END IF;
 IF settle_job(v_job.job_id,v_token2,'succeeded',3,1,'duplicate') THEN RAISE EXCEPTION 'duplicate settlement accepted'; END IF;
 v_cancel:=admit_run('10000000-0000-4000-8000-000000000002',v_rev2,'all');
 SELECT * INTO STRICT v_job FROM claim_job(v_token3);
 IF NOT cancel_run(v_cancel) OR settle_job(v_job.job_id,v_token3,'succeeded',2,1,'after cancellation') THEN RAISE EXCEPTION 'cancellation fence failed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM run_projection WHERE uid=v_cancel AND status='cancelled' AND cancelled=1) THEN RAISE EXCEPTION 'cancel projection failure'; END IF;
 IF (SELECT count(*) FROM job_attempt WHERE lease_token=v_token AND outcome='expired')<>1 THEN RAISE EXCEPTION 'missing attempt history'; END IF;
 RAISE NOTICE 'QA03 lifecycle qualification passed (transaction rolled back)';
END $$;
ROLLBACK;
