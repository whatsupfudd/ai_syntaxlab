BEGIN;
SET LOCAL search_path=stxl,public;
CREATE TABLE corpus (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, code text UNIQUE NOT NULL, label text NOT NULL CHECK(length(label)>0));
CREATE TABLE assessment_case (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, code text UNIQUE NOT NULL CHECK(length(code)>0));
CREATE TABLE case_revision (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, case_fk bigint NOT NULL REFERENCES assessment_case, revision integer NOT NULL CHECK(revision>0), profile_fk text NOT NULL REFERENCES language_profile, source_text text NOT NULL CHECK(length(source_text) BETWEEN 1 AND 16000), source_ref text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(case_fk,revision), UNIQUE(case_fk,uid));
CREATE TABLE reference_annotation (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, case_revision_fk bigint NOT NULL REFERENCES case_revision, revision integer NOT NULL CHECK(revision>0), kind text NOT NULL CHECK(kind='whitespace_count'), expected_count integer NOT NULL CHECK(expected_count>=0), status text NOT NULL CHECK(status IN ('draft','authored','reviewed')), provenance text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(case_revision_fk,revision), UNIQUE(case_revision_fk,uid));
CREATE TABLE case_capability (case_revision_fk bigint REFERENCES case_revision, capability_fk text REFERENCES capability, PRIMARY KEY(case_revision_fk,capability_fk));
CREATE TABLE corpus_member (corpus_fk bigint REFERENCES corpus, case_fk bigint REFERENCES assessment_case, partition text NOT NULL CHECK(partition IN ('development','regression','heldout')), PRIMARY KEY(corpus_fk,case_fk));
CREATE TABLE corpus_revision (uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, corpus_fk bigint NOT NULL REFERENCES corpus, revision integer NOT NULL CHECK(revision>0), created_at timestamptz NOT NULL DEFAULT now(), sealed_at timestamptz, UNIQUE(corpus_fk,revision));
CREATE TABLE corpus_revision_member (corpus_revision_fk bigint REFERENCES corpus_revision, case_fk bigint NOT NULL, case_revision_fk bigint NOT NULL, annotation_fk bigint NOT NULL, partition text NOT NULL CHECK(partition IN ('development','regression','heldout')), PRIMARY KEY(corpus_revision_fk,case_fk), FOREIGN KEY(case_fk,case_revision_fk) REFERENCES case_revision(case_fk,uid), FOREIGN KEY(case_revision_fk,annotation_fk) REFERENCES reference_annotation(case_revision_fk,uid));
-- Revision records are append-only, including their source and reference values.
CREATE FUNCTION reject_revision_change() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'immutable revision: %',TG_TABLE_NAME; END $$;
CREATE TRIGGER immutable_case_revision BEFORE UPDATE OR DELETE ON case_revision FOR EACH ROW EXECUTE FUNCTION reject_revision_change();
CREATE TRIGGER immutable_engine_release BEFORE UPDATE OR DELETE ON engine_release FOR EACH ROW EXECUTE FUNCTION reject_revision_change();
CREATE TRIGGER immutable_case_capability BEFORE UPDATE OR DELETE ON case_capability FOR EACH ROW EXECUTE FUNCTION reject_revision_change();
CREATE TRIGGER immutable_reference BEFORE UPDATE OR DELETE ON reference_annotation FOR EACH ROW EXECUTE FUNCTION reject_revision_change();
CREATE FUNCTION seal_corpus_revision() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF TG_OP='UPDATE' AND OLD.sealed_at IS NULL AND NEW.sealed_at IS NOT NULL AND (NEW.uid,NEW.corpus_fk,NEW.revision,NEW.created_at)=(OLD.uid,OLD.corpus_fk,OLD.revision,OLD.created_at) THEN RETURN NEW; END IF; RAISE EXCEPTION 'immutable corpus revision'; END $$;
CREATE TRIGGER immutable_corpus_revision BEFORE UPDATE OR DELETE ON corpus_revision FOR EACH ROW EXECUTE FUNCTION seal_corpus_revision();
CREATE FUNCTION require_open_corpus_revision() RETURNS trigger LANGUAGE plpgsql SET search_path=stxl,public AS $$ BEGIN PERFORM uid FROM corpus_revision WHERE uid=NEW.corpus_revision_fk AND sealed_at IS NULL FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'corpus revision already sealed'; END IF; RETURN NEW; END $$;
CREATE TRIGGER open_corpus_revision BEFORE INSERT ON corpus_revision_member FOR EACH ROW EXECUTE FUNCTION require_open_corpus_revision();
CREATE TRIGGER immutable_corpus_member BEFORE UPDATE OR DELETE ON corpus_revision_member FOR EACH ROW EXECUTE FUNCTION reject_revision_change();
-- Serialize edits/publication with a common corpus lock; separate from job coordination.
CREATE TABLE corpus_gate (uid integer PRIMARY KEY CHECK(uid=1)); INSERT INTO corpus_gate VALUES(1);
CREATE FUNCTION save_case(p_corpus bigint,p_code text,p_expected_revision integer,p_profile text,p_text text,p_source text,p_count integer,p_status text,p_provenance text,p_partition text,p_capability text DEFAULT 'BOOT-01') RETURNS bigint LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE v_case bigint; v_revision integer; v_uid bigint;
BEGIN
 PERFORM uid FROM corpus_gate WHERE uid=1 FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM corpus WHERE uid=p_corpus) THEN RETURN NULL; END IF;
 SELECT uid INTO v_case FROM assessment_case WHERE code=p_code;
 IF v_case IS NULL THEN
   IF p_expected_revision<>0 THEN RETURN NULL; END IF;
   INSERT INTO assessment_case(code) VALUES(p_code) RETURNING uid INTO v_case;
 ELSE
   IF NOT EXISTS(SELECT 1 FROM corpus_member WHERE corpus_fk=p_corpus AND case_fk=v_case) THEN RETURN NULL; END IF;
 END IF;
 SELECT coalesce(max(revision),0) INTO v_revision FROM case_revision WHERE case_fk=v_case;
 IF v_revision<>p_expected_revision THEN RETURN NULL; END IF;
 INSERT INTO case_revision(case_fk,revision,profile_fk,source_text,source_ref) VALUES(v_case,v_revision+1,p_profile,p_text,p_source) RETURNING uid INTO v_uid;
 INSERT INTO reference_annotation(case_revision_fk,revision,kind,expected_count,status,provenance) VALUES(v_uid,1,'whitespace_count',p_count,p_status,p_provenance);
 INSERT INTO case_capability VALUES(v_uid,'BOOT-01');
 IF p_capability<>'BOOT-01' THEN INSERT INTO case_capability VALUES(v_uid,p_capability); END IF;
 INSERT INTO corpus_member VALUES(p_corpus,v_case,p_partition) ON CONFLICT(corpus_fk,case_fk) DO UPDATE SET partition=excluded.partition;
 RETURN v_uid;
END $$;
CREATE FUNCTION publish_corpus(p_corpus bigint) RETURNS bigint LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE v_uid bigint; v_revision integer;
BEGIN
 PERFORM uid FROM corpus_gate WHERE uid=1 FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM corpus_member WHERE corpus_fk=p_corpus) THEN RETURN NULL; END IF;
 SELECT coalesce(max(revision),0)+1 INTO v_revision FROM corpus_revision WHERE corpus_fk=p_corpus;
 INSERT INTO corpus_revision(corpus_fk,revision) VALUES(p_corpus,v_revision) RETURNING uid INTO v_uid;
 INSERT INTO corpus_revision_member SELECT v_uid,m.case_fk,r.uid,a.uid,m.partition FROM corpus_member m
 CROSS JOIN LATERAL (SELECT uid FROM case_revision WHERE case_fk=m.case_fk ORDER BY revision DESC LIMIT 1) r
 CROSS JOIN LATERAL (SELECT uid FROM reference_annotation WHERE case_revision_fk=r.uid ORDER BY revision DESC LIMIT 1) a WHERE m.corpus_fk=p_corpus;
 UPDATE corpus_revision SET sealed_at=clock_timestamp() WHERE uid=v_uid;
 RETURN v_uid;
END $$;
-- Initial corpus: synthetic template cases, not independently reviewed linguistic gold.
INSERT INTO corpus(code,label) VALUES('micro','Bootstrap MicroLab'),('venture','Venture feasibility'),('multilingual','Multilingual feasibility');
DO $$ DECLARE v_corpus bigint; v_case bigint; v_i integer:=0; v_subject text; v_verb text; BEGIN
 SELECT uid INTO v_corpus FROM corpus WHERE code='micro';
 FOREACH v_subject IN ARRAY ARRAY['Alice','Bob','Carla','David','Eva','Farah','George','Hana','Ivan','Julia'] LOOP
  FOREACH v_verb IN ARRAY ARRAY['runs','walks','reads','writes','sleeps','works','talks','listens','waits','smiles'] LOOP
   v_i:=v_i+1;
   v_case:=save_case(v_corpus,'MIC-'||lpad(v_i::text,3,'0'),0,'en',v_subject||' '||v_verb||'.','synthetic template: proper name + verb',2,'authored','Authored template with two whitespace units','development','LC-05');
  END LOOP;
 END LOOP;
END $$;
DO $$ DECLARE v record; v_corpus bigint; BEGIN
 FOR v IN SELECT * FROM (VALUES
 ('venture','VP-01','en','The venture targets retailers.',4),('venture','VP-02','en','The launch depends on funding.',5),('venture','VP-03','en','We estimate monthly revenue.',4),('venture','VP-04','en','The team tests the prototype.',5),
 ('venture','SB-01','en','I know Haskell.',3),('venture','SB-02','en','I lack PostgreSQL experience.',4),('venture','SB-03','en','The learner completes the task.',5),('venture','SB-04','en','The student asks a question.',5),
 ('venture','AV-01','en','Interview three customers.',3),('venture','AV-02','en','Identify the main problem.',4),('venture','AV-03','en','Test the proposed solution.',4),('venture','AV-04','en','Compare two opportunities.',3),
 ('multilingual','AR-01','ar-MSA','المشروع جاهز',2),('multilingual','AR-02','ar-MSA','كتب الطالب التقرير',3),('multilingual','AR-03','ar-MSA','لم يبدأ المشروع',3),('multilingual','AR-04','ar-MSA','في السوق المحلي',3),
 ('multilingual','HI-01','hi','विद्यार्थी पुस्तक पढ़ता है।',4),('multilingual','HI-02','hi','कार्य पूरा करो।',3),('multilingual','ZH-01','zh-Hans','学生完成任务。',1),('multilingual','ZH-02','zh-Hans','项目已经开始。',1)
 ) AS t(corpus_code,case_code,profile_code,source_text,word_count) LOOP
 SELECT uid INTO v_corpus FROM corpus WHERE code=v.corpus_code;
 PERFORM save_case(v_corpus,v.case_code,0,v.profile_code,v.source_text,'authored feasibility example',v.word_count,'authored','Whitespace count only; no linguistic gold','development','LC-01');
 END LOOP;
 FOR v IN SELECT uid FROM corpus LOOP PERFORM publish_corpus(v.uid); END LOOP;
END $$;
INSERT INTO schema_release(version) VALUES(2);
COMMIT;
