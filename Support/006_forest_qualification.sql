BEGIN;
SET LOCAL search_path=stxl,public;
DO $$ BEGIN
 IF (SELECT max(version) FROM schema_release) IS DISTINCT FROM 5 THEN
   RAISE EXCEPTION 'SyntaxLab migration 006 requires schema release 5';
 END IF;
END $$;
INSERT INTO engine_release(engine,release,implementation_ref) VALUES
 ('ai_syntax','qa06-1','QA06 forest adapter; reviewed ai_syntax 0b7a99448c8649fc48c45dbbd508fdc901a667b7; QA05 local corrections expected');
CREATE TABLE forest_capture (
 uid bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 engine_release_fk bigint NOT NULL REFERENCES engine_release,
 mode text NOT NULL CHECK(mode IN ('binary','left','right','catalan','lexical','unary','late','root-kind','english-preserve','english-omit')),
 input_text text NOT NULL CHECK(length(input_text)<=500),
 count_limit integer NOT NULL CHECK(count_limit BETWEEN 1 AND 4096),
 status text NOT NULL CHECK(status IN ('captured','rejected','input-limit','resource-limit','parser-error','invalid-forest','exception','timeout')),
 detail text NOT NULL CHECK(length(detail)<=4000), elapsed_us bigint NOT NULL CHECK(elapsed_us>=0),
 root_id integer, node_count integer, leaf_count integer, alt_count integer, edge_count integer,
 hotspots integer, duplicate_alts integer, shared_nodes integer, occurrence_count bigint,
 choice_count integer, count_stop text CHECK(count_stop IN ('exhausted','count-limit','work-limit')), work_count integer,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(), sealed_at timestamptz,
 CHECK ((status='captured')=(root_id IS NOT NULL)),
 CHECK ((status='captured' AND node_count BETWEEN 1 AND 512 AND leaf_count BETWEEN 1 AND node_count
     AND alt_count BETWEEN 1 AND 4096 AND edge_count BETWEEN alt_count AND 8192
     AND hotspots BETWEEN 0 AND node_count AND duplicate_alts BETWEEN 0 AND alt_count AND shared_nodes BETWEEN 0 AND node_count
     AND occurrence_count BETWEEN 1 AND 1000001 AND choice_count BETWEEN 0 AND count_limit+1
     AND count_stop IS NOT NULL AND work_count BETWEEN 1 AND 100000
     AND (count_stop<>'count-limit' OR choice_count=count_limit+1))
    OR (status<>'captured' AND node_count IS NULL AND leaf_count IS NULL AND alt_count IS NULL AND edge_count IS NULL
     AND hotspots IS NULL AND duplicate_alts IS NULL AND shared_nodes IS NULL AND occurrence_count IS NULL
     AND choice_count IS NULL AND count_stop IS NULL AND work_count IS NULL)),
 CHECK (status<>'captured' OR (node_count IS NOT NULL AND leaf_count IS NOT NULL AND alt_count IS NOT NULL AND edge_count IS NOT NULL
     AND hotspots IS NOT NULL AND duplicate_alts IS NOT NULL AND shared_nodes IS NOT NULL AND occurrence_count IS NOT NULL
     AND choice_count IS NOT NULL AND work_count IS NOT NULL))
);
CREATE TABLE forest_node (
 capture_fk bigint NOT NULL REFERENCES forest_capture, node_id integer NOT NULL CHECK(node_id>=0),
 kind text NOT NULL CHECK(kind IN ('leaf','branch')), category text NOT NULL,
 char_start integer NOT NULL CHECK(char_start>=0), char_end integer NOT NULL CHECK(char_end>char_start),
 tok_start integer NOT NULL CHECK(tok_start>=0), tok_end integer NOT NULL CHECK(tok_end>tok_start),
 token_id integer, form text, features text NOT NULL CHECK(length(features)<=4000), semantics text NOT NULL CHECK(length(semantics)<=4000),
 PRIMARY KEY(capture_fk,node_id),
 CHECK ((kind='leaf' AND token_id IS NOT NULL AND form IS NOT NULL) OR (kind='branch' AND token_id IS NULL AND form IS NULL))
);
ALTER TABLE forest_capture ADD CONSTRAINT forest_capture_root_fk FOREIGN KEY(uid,root_id) REFERENCES forest_node(capture_fk,node_id) DEFERRABLE INITIALLY DEFERRED;
CREATE TABLE forest_alt (
 capture_fk bigint NOT NULL, node_id integer NOT NULL, alt_ix integer NOT NULL CHECK(alt_ix>=0),
 alt_id integer NOT NULL CHECK(alt_id>=0), head_ix integer NOT NULL CHECK(head_ix>=0),
 PRIMARY KEY(capture_fk,node_id,alt_ix), UNIQUE(capture_fk,alt_id),
 FOREIGN KEY(capture_fk,node_id) REFERENCES forest_node
);
CREATE TABLE forest_child (
 capture_fk bigint NOT NULL, node_id integer NOT NULL, alt_ix integer NOT NULL, child_ix integer NOT NULL CHECK(child_ix>=0), child_id integer NOT NULL,
 PRIMARY KEY(capture_fk,node_id,alt_ix,child_ix), FOREIGN KEY(capture_fk,node_id,alt_ix) REFERENCES forest_alt,
 FOREIGN KEY(capture_fk,child_id) REFERENCES forest_node(capture_fk,node_id)
);
CREATE TABLE forest_sample (
 capture_fk bigint NOT NULL REFERENCES forest_capture, sample_ix integer NOT NULL CHECK(sample_ix BETWEEN 0 AND 15),
 tree_display text NOT NULL CHECK(length(tree_display)<=16000), PRIMARY KEY(capture_fk,sample_ix)
);
CREATE TABLE forest_choice (
 capture_fk bigint NOT NULL, sample_ix integer NOT NULL, node_id integer NOT NULL, alt_ix integer NOT NULL,
 PRIMARY KEY(capture_fk,sample_ix,node_id), FOREIGN KEY(capture_fk,sample_ix) REFERENCES forest_sample,
 FOREIGN KEY(capture_fk,node_id,alt_ix) REFERENCES forest_alt
);
-- Snapshot rows are written once and sealed in the same transaction. Readers
-- never see the unsealed graph. Direct edits of sealed data are rejected.
CREATE FUNCTION guard_forest_child() RETURNS trigger LANGUAGE plpgsql SET search_path=stxl,public AS $$
BEGIN
 IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'forest graph rows are immutable'; END IF;
 PERFORM 1 FROM forest_capture WHERE uid=NEW.capture_fk AND sealed_at IS NULL FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'forest capture is sealed or missing'; END IF;
 RETURN NEW;
END $$;
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['forest_node','forest_alt','forest_child','forest_sample','forest_choice'] LOOP
   EXECUTE format('CREATE TRIGGER forest_immutable BEFORE INSERT OR UPDATE OR DELETE ON %I FOR EACH ROW EXECUTE FUNCTION guard_forest_child()',t);
 END LOOP;
END $$;
CREATE FUNCTION guard_forest_capture() RETURNS trigger LANGUAGE plpgsql SET search_path=stxl,public AS $$
BEGIN
 IF TG_OP='INSERT' THEN
   IF NEW.sealed_at IS NOT NULL THEN RAISE EXCEPTION 'forest must be inserted unsealed'; END IF;
   RETURN NEW;
 END IF;
 IF TG_OP='UPDATE' AND OLD.sealed_at IS NULL AND NEW.sealed_at IS NOT NULL
    AND (to_jsonb(OLD)-'sealed_at')=(to_jsonb(NEW)-'sealed_at') THEN RETURN NEW; END IF;
 RAISE EXCEPTION 'forest capture is immutable';
END $$;
CREATE TRIGGER forest_capture_immutable BEFORE INSERT OR UPDATE OR DELETE ON forest_capture FOR EACH ROW EXECUTE FUNCTION guard_forest_capture();

-- JSONB is ONLY a transient bulk transport parameter, not stored in any column.
CREATE FUNCTION store_forest_capture(p jsonb) RETURNS bigint LANGUAGE plpgsql SET search_path=stxl,public AS $$
DECLARE u bigint; st text := p->>'status';
BEGIN
 INSERT INTO forest_capture(engine_release_fk,mode,input_text,count_limit,status,detail,elapsed_us,
 root_id,node_count,leaf_count,alt_count,edge_count,hotspots,duplicate_alts,shared_nodes,occurrence_count,choice_count,count_stop,work_count)
 VALUES ((SELECT uid FROM engine_release WHERE engine='ai_syntax' AND release='qa06-1'),p->>'mode',p->>'input',(p->>'limit')::int,st,p->>'detail',(p->>'elapsed')::bigint,
 (p->>'root')::int,(p->>'nodeCount')::int,(p->>'leafCount')::int,(p->>'altCount')::int,(p->>'edgeCount')::int,(p->>'hotspots')::int,(p->>'duplicates')::int,(p->>'shared')::int,(p->>'occurrence')::bigint,(p->>'choiceCount')::int,p->>'stop',(p->>'work')::int)
 RETURNING uid INTO u;
 INSERT INTO forest_node SELECT u,n.* FROM jsonb_to_recordset(p->'nodes') AS n(node_id int,kind text,category text,char_start int,char_end int,tok_start int,tok_end int,token_id int,form text,features text,semantics text);
 INSERT INTO forest_alt SELECT u,a.* FROM jsonb_to_recordset(p->'alts') AS a(node_id int,alt_ix int,alt_id int,head_ix int);
 INSERT INTO forest_child SELECT u,e.* FROM jsonb_to_recordset(p->'edges') AS e(node_id int,alt_ix int,child_ix int,child_id int);
 INSERT INTO forest_sample SELECT u,s.* FROM jsonb_to_recordset(p->'samples') AS s(sample_ix int,tree_display text);
 INSERT INTO forest_choice SELECT u,c.* FROM jsonb_to_recordset(p->'choices') AS c(sample_ix int,node_id int,alt_ix int);
 IF st='captured' THEN
   IF (SELECT count(*) FROM forest_node WHERE capture_fk=u) <> (p->>'nodeCount')::int OR
      (SELECT count(*) FROM forest_node WHERE capture_fk=u AND kind='leaf') <> (p->>'leafCount')::int OR
      (SELECT count(*) FROM forest_alt WHERE capture_fk=u) <> (p->>'altCount')::int OR
      (SELECT count(*) FROM forest_child WHERE capture_fk=u) <> (p->>'edgeCount')::int OR
      (SELECT count(*) FROM forest_sample WHERE capture_fk=u) <> least(16,(p->>'choiceCount')::int) THEN
     RAISE EXCEPTION 'forest counts do not match rows';
   END IF;
   IF NOT EXISTS (SELECT 1 FROM forest_node WHERE capture_fk=u AND node_id=(p->>'root')::int AND kind='branch' AND category='RootCat') OR
      EXISTS (SELECT 1 FROM forest_node n WHERE n.capture_fk=u AND (n.kind='branch') <> EXISTS (SELECT 1 FROM forest_alt a WHERE a.capture_fk=u AND a.node_id=n.node_id)) OR
      EXISTS (SELECT 1 FROM forest_alt a WHERE a.capture_fk=u AND NOT EXISTS (SELECT 1 FROM forest_child c WHERE c.capture_fk=u AND c.node_id=a.node_id AND c.alt_ix=a.alt_ix AND c.child_ix=a.head_ix)) THEN
     RAISE EXCEPTION 'invalid root, branch or head reference';
   END IF;
 ELSE
   IF EXISTS (SELECT 1 FROM forest_node WHERE capture_fk=u) OR EXISTS (SELECT 1 FROM forest_sample WHERE capture_fk=u) THEN
     RAISE EXCEPTION 'failed capture cannot contain graph';
   END IF;
 END IF;
 UPDATE forest_capture SET sealed_at=clock_timestamp() WHERE uid=u;
 RETURN u;
END $$;

-- Server-side LOD: 20 nodes and 20 alternatives of a selected node, not a
-- complete graph on every navigation. Sample text and choice map are pinned.
CREATE FUNCTION forest_capture_view(p_uid bigint,p_offset int,p_node int,p_alt_offset int,p_sample int) RETURNS jsonb LANGUAGE sql STABLE SET search_path=stxl,public AS $$
 SELECT jsonb_build_object(
 'uid',c.uid,'mode',c.mode,'input',c.input_text,'limit',c.count_limit,'status',c.status,'detail',c.detail,'elapsedUs',c.elapsed_us,
 'root',c.root_id,'nodeCount',c.node_count,'leafCount',c.leaf_count,'altCount',c.alt_count,'edgeCount',c.edge_count,'hotspots',c.hotspots,'duplicates',c.duplicate_alts,'shared',c.shared_nodes,
 'occurrence',c.occurrence_count,'choiceCount',c.choice_count,'stop',c.count_stop,'work',c.work_count,'offset',p_offset,'altOffset',p_alt_offset,'sample',p_sample,
 'nodes',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.alt_count DESC,q.node_id) FROM (SELECT n.node_id,n.kind,n.category,n.tok_start,n.tok_end,(SELECT count(*) FROM forest_alt a WHERE a.capture_fk=n.capture_fk AND a.node_id=n.node_id) AS alt_count FROM forest_node n WHERE n.capture_fk=c.uid ORDER BY alt_count DESC,n.node_id LIMIT 20 OFFSET p_offset) q),'[]'::jsonb),
 'selected', (SELECT to_jsonb(n) - 'capture_fk' FROM forest_node n WHERE n.capture_fk=c.uid AND n.node_id=CASE WHEN p_node=-1 THEN c.root_id ELSE p_node END),
 'selectedAltCount',(SELECT count(*) FROM forest_alt a WHERE a.capture_fk=c.uid AND a.node_id=CASE WHEN p_node=-1 THEN c.root_id ELSE p_node END),
 'alts',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.alt_ix) FROM (SELECT a.alt_ix,a.alt_id,a.head_ix,
 (SELECT jsonb_agg(jsonb_build_object('child_ix',ch.child_ix,'child_id',ch.child_id,'category',n.category) ORDER BY ch.child_ix) FROM forest_child ch JOIN forest_node n ON (n.capture_fk,n.node_id)=(ch.capture_fk,ch.child_id) WHERE (ch.capture_fk,ch.node_id,ch.alt_ix)=(a.capture_fk,a.node_id,a.alt_ix)) AS children
 FROM forest_alt a WHERE a.capture_fk=c.uid AND a.node_id=CASE WHEN p_node=-1 THEN c.root_id ELSE p_node END ORDER BY a.alt_ix LIMIT 20 OFFSET p_alt_offset) q),'[]'::jsonb),
 'sampleCount',(SELECT count(*) FROM forest_sample s WHERE s.capture_fk=c.uid),
 'tree',(SELECT s.tree_display FROM forest_sample s WHERE s.capture_fk=c.uid AND s.sample_ix=p_sample),
 'choices',coalesce((SELECT jsonb_agg(jsonb_build_object('node_id',ch.node_id,'alt_ix',ch.alt_ix) ORDER BY ch.node_id) FROM forest_choice ch WHERE ch.capture_fk=c.uid AND ch.sample_ix=p_sample),'[]'::jsonb),
 'baseline',e.implementation_ref)
 FROM forest_capture c JOIN engine_release e ON e.uid=c.engine_release_fk
 WHERE c.uid=p_uid AND c.sealed_at IS NOT NULL
 AND (p_node=-1 OR EXISTS (SELECT 1 FROM forest_node n WHERE n.capture_fk=c.uid AND n.node_id=p_node))
 AND (p_sample=-1 OR EXISTS (SELECT 1 FROM forest_sample s WHERE s.capture_fk=c.uid AND s.sample_ix=p_sample));
$$;
INSERT INTO schema_release(version) VALUES (6);
COMMIT;
