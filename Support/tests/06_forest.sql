BEGIN;
SET LOCAL search_path=stxl,public;
DO $$ DECLARE u bigint; v jsonb; blocked boolean; BEGIN
 IF (SELECT max(version) FROM schema_release)<>6 THEN RAISE EXCEPTION 'Expected release 6'; END IF;
 u := store_forest_capture('{
 "mode":"left","input":"a","limit":32,"status":"captured","detail":"SQL fixture","elapsed":10,
 "root":1,"nodeCount":2,"leafCount":1,"altCount":1,"edgeCount":1,"hotspots":0,"duplicates":0,"shared":0,"occurrence":1,"choiceCount":1,"stop":"exhausted","work":3,
 "nodes":[{"node_id":0,"kind":"leaf","category":"N","char_start":0,"char_end":1,"tok_start":0,"tok_end":1,"token_id":0,"form":"a","features":"","semantics":""},{"node_id":1,"kind":"branch","category":"RootCat","char_start":0,"char_end":1,"tok_start":0,"tok_end":1,"features":"","semantics":""}],
 "alts":[{"node_id":1,"alt_ix":0,"alt_id":0,"head_ix":0}],"edges":[{"node_id":1,"alt_ix":0,"child_ix":0,"child_id":0}],
 "samples":[{"sample_ix":0,"tree_display":"RootCat N a"}],"choices":[{"sample_ix":0,"node_id":1,"alt_ix":0}]}'::jsonb);
 v:=forest_capture_view(u,0,-1,0,0);
 IF (v->>'choiceCount')::int<>1 OR (v->'selected'->>'node_id')::int<>1 OR jsonb_array_length(v->'nodes')<>2 OR jsonb_array_length(v->'choices')<>1 THEN RAISE EXCEPTION 'Incorrect projection %',v; END IF;
 IF forest_capture_view(u,0,999,0,-1) IS NOT NULL THEN RAISE EXCEPTION 'Unknown node accepted'; END IF;
 blocked:=false;
 BEGIN UPDATE forest_node SET category='V' WHERE capture_fk=u; EXCEPTION WHEN raise_exception THEN blocked:=true; END;
 IF NOT blocked THEN RAISE EXCEPTION 'Mutation accepted'; END IF;
 blocked:=false;
 BEGIN INSERT INTO forest_sample VALUES(u,1,'late'); EXCEPTION WHEN raise_exception THEN blocked:=true; END;
 IF NOT blocked THEN RAISE EXCEPTION 'Late insertion accepted'; END IF;
 u:=store_forest_capture('{"mode":"binary","input":"b a","limit":32,"status":"rejected","detail":"SQL negative","elapsed":1,"nodes":[],"alts":[],"edges":[],"samples":[],"choices":[]}'::jsonb);
 v:=forest_capture_view(u,0,-1,0,-1);
 IF v->>'status'<>'rejected' OR jsonb_array_length(v->'nodes')<>0 OR v->>'choiceCount' IS NOT NULL THEN RAISE EXCEPTION 'Incorrect negative projection'; END IF;
END $$;
ROLLBACK;
