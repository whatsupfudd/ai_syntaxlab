BEGIN;
SET LOCAL search_path=stxl,public;
CREATE TABLE assessment_run (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, command_id uuid NOT NULL UNIQUE, corpus_revision_fk bigint NOT NULL REFERENCES corpus_revision, engine_release_fk bigint NOT NULL REFERENCES engine_release, partition text NOT NULL CHECK(partition IN ('all','development','regression','heldout')), created_at timestamptz NOT NULL DEFAULT clock_timestamp(), cancelled_at timestamptz, UNIQUE(uid,corpus_revision_fk));
CREATE TABLE assessment_job (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, run_fk bigint NOT NULL REFERENCES assessment_run, case_fk bigint NOT NULL, corpus_revision_fk bigint NOT NULL, state text NOT NULL DEFAULT 'queued' CHECK(state IN ('queued','leased','completed','failed','cancelled')), attempt_no integer NOT NULL DEFAULT 0 CHECK(attempt_no BETWEEN 0 AND 3), lease_token uuid, lease_until timestamptz, UNIQUE(run_fk,case_fk), FOREIGN KEY(run_fk,corpus_revision_fk) REFERENCES assessment_run(uid,corpus_revision_fk), FOREIGN KEY(corpus_revision_fk,case_fk) REFERENCES corpus_revision_member(corpus_revision_fk,case_fk), CHECK((state='leased')=(lease_token IS NOT NULL AND lease_until IS NOT NULL)), CHECK(state='leased' OR (lease_token IS NULL AND lease_until IS NULL)));
CREATE INDEX job_claim_idx ON assessment_job(state,lease_until,uid) WHERE state IN ('queued','leased');
CREATE TABLE job_attempt (job_fk bigint REFERENCES assessment_job, attempt_no integer NOT NULL, lease_token uuid UNIQUE NOT NULL, started_at timestamptz NOT NULL, ended_at timestamptz, outcome text CHECK(outcome IN ('completed','exception','timeout','expired','cancelled')), elapsed_us bigint CHECK(elapsed_us>=0), detail text NOT NULL DEFAULT '', PRIMARY KEY(job_fk,attempt_no), CHECK((ended_at IS NULL)=(outcome IS NULL)));
CREATE TABLE stage_observation (job_fk bigint PRIMARY KEY REFERENCES assessment_job, attempt_no integer NOT NULL, outcome text NOT NULL CHECK(outcome IN ('succeeded','exception','timeout','expired')), observed_count integer CHECK(observed_count>=0), elapsed_us bigint NOT NULL CHECK(elapsed_us>=0), detail text NOT NULL, FOREIGN KEY(job_fk,attempt_no) REFERENCES job_attempt, CHECK((outcome='succeeded')=(observed_count IS NOT NULL)));
CREATE TABLE case_assessment (job_fk bigint PRIMARY KEY REFERENCES stage_observation, passed boolean NOT NULL, expected_count integer NOT NULL CHECK(expected_count>=0));
CREATE TABLE run_event (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, run_fk bigint REFERENCES assessment_run, job_fk bigint REFERENCES assessment_job, kind text NOT NULL, created_at timestamptz NOT NULL DEFAULT clock_timestamp());
CREATE INDEX event_cursor_idx ON run_event(run_fk,uid);
-- One short serialization point for scheduler mutations; no connection during compute.
CREATE TABLE execution_gate (uid integer PRIMARY KEY CHECK(uid=1)); INSERT INTO execution_gate VALUES(1);
CREATE FUNCTION admit_run(p_command uuid,p_revision bigint,p_partition text) RETURNS bigint LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE v_run bigint; v_existing assessment_run%ROWTYPE; v_engine bigint;
BEGIN
 PERFORM uid FROM execution_gate WHERE uid=1 FOR UPDATE;
 SELECT * INTO v_existing FROM assessment_run WHERE command_id=p_command;
 IF FOUND THEN IF v_existing.corpus_revision_fk=p_revision AND v_existing.partition=p_partition THEN RETURN v_existing.uid; ELSE RETURN NULL; END IF; END IF;
 IF NOT EXISTS(SELECT 1 FROM corpus_revision WHERE uid=p_revision AND sealed_at IS NOT NULL) OR NOT EXISTS(SELECT 1 FROM corpus_revision_member WHERE corpus_revision_fk=p_revision AND (p_partition='all' OR partition=p_partition)) THEN RETURN NULL; END IF;
 SELECT uid INTO STRICT v_engine FROM engine_release WHERE engine='bootstrap' AND release='1';
 INSERT INTO assessment_run(command_id,corpus_revision_fk,engine_release_fk,partition) VALUES(p_command,p_revision,v_engine,p_partition) RETURNING uid INTO v_run;
 INSERT INTO assessment_job(run_fk,case_fk,corpus_revision_fk) SELECT v_run,case_fk,p_revision FROM corpus_revision_member WHERE corpus_revision_fk=p_revision AND (p_partition='all' OR partition=p_partition);
 INSERT INTO run_event(run_fk,kind) VALUES(v_run,'run.accepted'); RETURN v_run;
END $$;
CREATE UNIQUE INDEX run_terminal_idx ON run_event(run_fk) WHERE kind IN ('run.completed','run.failed','run.cancelled');
CREATE FUNCTION record_terminal(p_run bigint) RETURNS void LANGUAGE plpgsql SET search_path=stxl,public AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM assessment_job WHERE run_fk=p_run AND state IN ('queued','leased')) THEN
  INSERT INTO run_event(run_fk,kind) VALUES(p_run,CASE WHEN EXISTS(SELECT 1 FROM assessment_job WHERE run_fk=p_run AND state='failed') THEN 'run.failed' ELSE 'run.completed' END) ON CONFLICT DO NOTHING;
 END IF;
END $$;
CREATE FUNCTION claim_job(p_token uuid) RETURNS TABLE(job_id bigint,source_text text,expected_count integer,attempt_no integer) LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE v_job assessment_job%ROWTYPE;
BEGIN
 PERFORM uid FROM execution_gate WHERE uid=1 FOR UPDATE;
 -- Expired leases become history, never silently overwritten.
 FOR v_job IN SELECT j.* FROM assessment_job j WHERE j.state='leased' AND j.lease_until<=clock_timestamp() ORDER BY j.uid LIMIT 100 LOOP
   UPDATE job_attempt a SET ended_at=clock_timestamp(),outcome='expired' WHERE a.job_fk=v_job.uid AND a.attempt_no=v_job.attempt_no;
   UPDATE assessment_job j SET state=CASE WHEN j.attempt_no>=3 THEN 'failed' ELSE 'queued' END,lease_token=NULL,lease_until=NULL WHERE j.uid=v_job.uid;
   INSERT INTO run_event(run_fk,job_fk,kind) VALUES(v_job.run_fk,v_job.uid,'job.expired');
   IF v_job.attempt_no>=3 THEN INSERT INTO stage_observation VALUES(v_job.uid,v_job.attempt_no,'expired',NULL,0,'lease expired; retry limit reached'); END IF;
   PERFORM record_terminal(v_job.run_fk);
 END LOOP;
 SELECT j.* INTO v_job FROM assessment_job j WHERE j.state='queued' ORDER BY j.uid LIMIT 1 FOR UPDATE SKIP LOCKED;
 IF NOT FOUND THEN RETURN; END IF;
 UPDATE assessment_job j SET state='leased',attempt_no=j.attempt_no+1,lease_token=p_token,lease_until=clock_timestamp()+interval '60 seconds' WHERE j.uid=v_job.uid RETURNING j.* INTO v_job;
 INSERT INTO job_attempt(job_fk,attempt_no,lease_token,started_at) VALUES(v_job.uid,v_job.attempt_no,p_token,clock_timestamp());
 INSERT INTO run_event(run_fk,job_fk,kind) VALUES(v_job.run_fk,v_job.uid,'job.claimed');
 RETURN QUERY SELECT v_job.uid,r.source_text,a.expected_count,v_job.attempt_no FROM corpus_revision_member m JOIN case_revision r ON r.uid=m.case_revision_fk JOIN reference_annotation a ON a.uid=m.annotation_fk WHERE m.corpus_revision_fk=v_job.corpus_revision_fk AND m.case_fk=v_job.case_fk;
END $$;
CREATE FUNCTION settle_job(p_job bigint,p_token uuid,p_outcome text,p_count integer,p_elapsed bigint,p_detail text) RETURNS boolean LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE v_job assessment_job%ROWTYPE; v_expected integer;
BEGIN
 PERFORM uid FROM execution_gate WHERE uid=1 FOR UPDATE;
 SELECT * INTO v_job FROM assessment_job WHERE uid=p_job;
 IF NOT FOUND OR v_job.state<>'leased' OR v_job.lease_token<>p_token OR v_job.lease_until<=clock_timestamp() THEN RETURN false; END IF;
 IF p_outcome NOT IN ('succeeded','exception','timeout') THEN RAISE EXCEPTION 'invalid outcome'; END IF;
 UPDATE job_attempt SET ended_at=clock_timestamp(),outcome=CASE WHEN p_outcome='succeeded' THEN 'completed' ELSE p_outcome END,elapsed_us=p_elapsed,detail=p_detail WHERE job_fk=p_job AND attempt_no=v_job.attempt_no;
 IF p_outcome='succeeded' OR v_job.attempt_no>=3 THEN
   INSERT INTO stage_observation VALUES(p_job,v_job.attempt_no,p_outcome,p_count,p_elapsed,p_detail);
   IF p_outcome='succeeded' THEN
     SELECT a.expected_count INTO STRICT v_expected FROM corpus_revision_member m JOIN reference_annotation a ON a.uid=m.annotation_fk WHERE m.corpus_revision_fk=v_job.corpus_revision_fk AND m.case_fk=v_job.case_fk;
     INSERT INTO case_assessment VALUES(p_job,p_count=v_expected,v_expected);
   END IF;
 END IF;
 UPDATE assessment_job SET state=CASE WHEN p_outcome='succeeded' THEN 'completed' WHEN v_job.attempt_no>=3 THEN 'failed' ELSE 'queued' END,lease_token=NULL,lease_until=NULL WHERE uid=p_job;
 INSERT INTO run_event(run_fk,job_fk,kind) VALUES(v_job.run_fk,p_job,'job.'||p_outcome); PERFORM record_terminal(v_job.run_fk); RETURN true;
END $$;
CREATE FUNCTION cancel_run(p_run bigint) RETURNS boolean LANGUAGE plpgsql SET search_path=stxl,public AS $$
BEGIN
 PERFORM uid FROM execution_gate WHERE uid=1 FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM assessment_run WHERE uid=p_run) THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM assessment_job WHERE run_fk=p_run AND state IN ('queued','leased')) THEN RETURN true; END IF;
 UPDATE assessment_run SET cancelled_at=clock_timestamp() WHERE uid=p_run;
 UPDATE job_attempt a SET ended_at=clock_timestamp(),outcome='cancelled' FROM assessment_job j WHERE a.job_fk=j.uid AND a.attempt_no=j.attempt_no AND j.run_fk=p_run AND j.state='leased';
 UPDATE assessment_job SET state='cancelled',lease_token=NULL,lease_until=NULL WHERE run_fk=p_run AND state IN ('queued','leased');
 INSERT INTO run_event(run_fk,kind) VALUES(p_run,'run.cancelled'); RETURN true;
END $$;
CREATE VIEW run_projection AS SELECT r.uid,r.corpus_revision_fk,r.created_at,r.partition,e.engine,e.release,
 count(j.uid)::int AS total,count(*) FILTER(WHERE j.state='queued')::int AS queued,count(*) FILTER(WHERE j.state='leased')::int AS running,count(*) FILTER(WHERE j.state='completed')::int AS completed,count(*) FILTER(WHERE j.state='failed')::int AS failed,count(*) FILTER(WHERE j.state='cancelled')::int AS cancelled,
 count(*) FILTER(WHERE a.passed)::int AS passed,count(*) FILTER(WHERE a.passed=false)::int AS mismatched,
 CASE WHEN r.cancelled_at IS NOT NULL THEN 'cancelled' WHEN bool_or(j.state='leased') THEN 'running' WHEN bool_or(j.state='queued') THEN CASE WHEN bool_or(j.attempt_no>0) THEN 'running' ELSE 'queued' END WHEN bool_or(j.state='failed') THEN 'failed' ELSE 'completed' END AS status
 FROM assessment_run r JOIN engine_release e ON e.uid=r.engine_release_fk JOIN assessment_job j ON j.run_fk=r.uid LEFT JOIN case_assessment a ON a.job_fk=j.uid GROUP BY r.uid,e.engine,e.release;
INSERT INTO schema_release(version) VALUES(3);
COMMIT;
