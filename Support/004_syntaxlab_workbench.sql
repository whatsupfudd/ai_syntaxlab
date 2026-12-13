BEGIN;
SET LOCAL search_path=stxl,public;
DO $$ BEGIN
 IF (SELECT max(version) FROM schema_release) IS DISTINCT FROM 3 THEN
   RAISE EXCEPTION 'SyntaxLab migration 004 requires schema release 3';
 END IF;
END $$;
INSERT INTO engine_release(engine,release,implementation_ref)
VALUES ('ai_syntax','qa04-1','caff6d3ab12ee9c81884b522ebd55e9e6f308439 + SYN-QA-04 core corrections');
CREATE TABLE workbench_configuration (
 code text PRIMARY KEY,
 engine_release_fk bigint NOT NULL REFERENCES engine_release,
 profile_fk text NOT NULL REFERENCES language_profile,
 preserve_punctuation boolean NOT NULL,
 max_chars integer NOT NULL CHECK(max_chars>0),
 max_tokens integer NOT NULL CHECK(max_tokens>0),
 max_steps integer NOT NULL CHECK(max_steps>0),
 stage_budget_us integer NOT NULL CHECK(stage_budget_us>0)
);
INSERT INTO workbench_configuration
 SELECT v.code,e.uid,'en',v.preserve,1000,40,20000,500000
 FROM engine_release e CROSS JOIN (VALUES ('preserve-punctuation',true),('omit-punctuation',false)) v(code,preserve)
 WHERE e.engine='ai_syntax' AND e.release='qa04-1';
INSERT INTO schema_release(version) VALUES (4);
COMMIT;
