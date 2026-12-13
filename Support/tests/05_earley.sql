BEGIN;
SET LOCAL search_path=stxl,public;
DO $$ DECLARE eid bigint; BEGIN
 IF (SELECT max(version) FROM schema_release)<>5 THEN RAISE EXCEPTION 'release mismatch'; END IF;
 SELECT uid INTO STRICT eid FROM engine_release WHERE engine='ai_syntax' AND release='qa05-1';
 INSERT INTO earley_probe(engine_release_fk,fixture,input_text,step_limit,status,expected,observed,missing,extra,detail,elapsed_us)
 VALUES(eid,'catalan','a a a',20000,'matched',2,2,0,0,'sql qualification',1);
 BEGIN
 INSERT INTO earley_probe(engine_release_fk,fixture,input_text,step_limit,status,expected,observed,missing,extra,detail,elapsed_us)
 VALUES(eid,'catalan','a a a',20000,'matched',2,1,1,0,'invalid match',1);
 RAISE EXCEPTION 'invalid match accepted';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
 INSERT INTO earley_probe(engine_release_fk,fixture,input_text,step_limit,status,expected,observed,missing,extra,detail,elapsed_us)
 VALUES(eid,'binary','a b',1,'resource-limit',1,0,1,0,'invalid resource outcome',1);
 RAISE EXCEPTION 'resource failure mistaken for rejection';
 EXCEPTION WHEN check_violation THEN NULL; END;
END $$;
ROLLBACK;
