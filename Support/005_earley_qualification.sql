BEGIN;
SET LOCAL search_path=stxl,public;
DO $$ BEGIN
 IF (SELECT max(version) FROM schema_release) IS DISTINCT FROM 4 THEN
   RAISE EXCEPTION 'SyntaxLab migration 005 requires schema release 4';
 END IF;
END $$;
INSERT INTO engine_release(engine,release,implementation_ref)
VALUES ('ai_syntax','qa05-1','0b7a99448c8649fc48c45dbbd508fdc901a667b7 + SYN-QA-05 root-kind correction');
CREATE TABLE earley_probe (
 uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 engine_release_fk bigint NOT NULL REFERENCES engine_release,
 fixture text NOT NULL CHECK(fixture IN ('binary','left','right','catalan','lexical','unary','late','root-kind')),
 input_text text NOT NULL CHECK(length(input_text)<=64),
 step_limit integer NOT NULL CHECK(step_limit BETWEEN 1 AND 200000),
 status text NOT NULL CHECK(status IN ('matched','mismatch','resource-limit','invalid-forest','parser-error','exception','timeout')),
 expected integer CHECK(expected>=0), observed integer CHECK(observed>=0),
 missing integer CHECK(missing>=0), extra integer CHECK(extra>=0),
 items integer CHECK(items>=0), nodes integer CHECK(nodes>=0), alternatives integer CHECK(alternatives>=0),
 detail text NOT NULL CHECK(length(detail)<=4000), elapsed_us bigint NOT NULL CHECK(elapsed_us>=0),
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK((status IN ('matched','mismatch'))=(observed IS NOT NULL)),
 CHECK((observed IS NULL)=(missing IS NULL) AND (observed IS NULL)=(extra IS NULL)),
 CHECK(observed IS NULL OR (expected IS NOT NULL AND missing<=expected AND extra<=observed AND expected-missing=observed-extra)),
 CHECK(status<>'matched' OR (missing=0 AND extra=0)),
 CHECK(status<>'mismatch' OR (missing>0 OR extra>0))
);
INSERT INTO schema_release(version) VALUES (5);
COMMIT;
