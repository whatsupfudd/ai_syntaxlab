{-# LANGUAGE QuasiQuotes #-}
module SyntaxLab.Corpus.Statements where
import Data.Int (Int32,Int64)
import Data.Text (Text)
import Hasql.Statement (Statement)
import Hasql.TH (singletonStatement,maybeStatement)

readyStmt :: Statement () Bool
readyStmt = [singletonStatement| select (coalesce(max(version),0)=5)::bool from stxl.schema_release |]

catalogueStmt :: Statement () Text
catalogueStmt = [singletonStatement|
 select jsonb_build_object('languages',(select jsonb_agg(to_jsonb(p) order by p.code) from stxl.language_profile p),
 'capabilities',(select jsonb_agg(to_jsonb(c) order by c.code) from stxl.capability c),
 'engines',(select jsonb_agg(to_jsonb(e) order by e.uid) from stxl.engine_release e),
 'applications',(select jsonb_agg(to_jsonb(a) order by a.code) from stxl.application_profile a))::text |]


-- JSON here is a wire projection, not persisted content.
dashboardStmt :: Statement (Int64,Int32,Int32) Text
dashboardStmt = [singletonStatement|
 select jsonb_build_object('corpusId',$1::int8,'caseOffset',$2::int4,'runOffset',$3::int4,
 'corpora',coalesce((select jsonb_agg(to_jsonb(x) order by x.uid) from (select c.uid,c.code,c.label,(select max(r.uid) from stxl.corpus_revision r where r.corpus_fk=c.uid) as "revisionId" from stxl.corpus c order by c.uid limit 100) x),'[]'::jsonb),
 'cases',coalesce((select jsonb_agg(to_jsonb(x) order by x.uid) from (select c.uid,c.code,r.revision,r.profile_fk as profile,r.source_text as text,r.source_ref as source,a.expected_count as "expectedCount",a.status,a.provenance,m.partition,coalesce((select min(cc.capability_fk) from stxl.case_capability cc where cc.case_revision_fk=r.uid and cc.capability_fk<>'BOOT-01'),'BOOT-01') as capability from stxl.corpus_member m join stxl.assessment_case c on c.uid=m.case_fk cross join lateral (select * from stxl.case_revision where case_fk=c.uid order by revision desc limit 1) r cross join lateral (select * from stxl.reference_annotation where case_revision_fk=r.uid order by revision desc limit 1) a where m.corpus_fk=$1::int8 order by c.uid limit 10 offset $2::int4) x),'[]'::jsonb),
 'revisions',coalesce((select jsonb_agg(to_jsonb(x) order by x.revision desc) from (select uid,revision from stxl.corpus_revision where corpus_fk=$1::int8 and sealed_at is not null order by revision desc limit 100) x),'[]'::jsonb),
 'caseTotal',(select count(*) from stxl.corpus_member where corpus_fk=$1::int8),
 'runs',coalesce((select jsonb_agg(to_jsonb(x) order by x.uid desc) from (select * from stxl.run_projection order by uid desc limit 10 offset $3::int4) x),'[]'::jsonb),
 'runTotal',(select count(*) from stxl.assessment_run),
 'languages',(select jsonb_agg(to_jsonb(p) order by code) from stxl.language_profile p),
 'capabilities',(select jsonb_agg(to_jsonb(c) order by code) from stxl.capability c))::text |]


createCorpusStmt :: Statement (Text,Text) (Maybe Int64)
createCorpusStmt = [maybeStatement| insert into stxl.corpus (code,label) values($1::text,$2::text) on conflict (code) do nothing returning uid::int8 |]


saveCaseStmt :: Statement (Int64,Text,Int32,Text,Text,Text,Int32,Text,Text,Text,Text) (Maybe Int64)
saveCaseStmt = [maybeStatement| with v as materialized (select stxl.save_case($1::int8,$2::text,$3::int4,$4::text,$5::text,$6::text,$7::int4,$8::text,$9::text,$10::text,$11::text) as uid) select uid::int8 from v where uid is not null |]


publishStmt :: Statement Int64 (Maybe Int64)
publishStmt = [maybeStatement| with v as materialized (select stxl.publish_corpus($1::int8) as uid) select uid::int8 from v where uid is not null |]


capabilityExistsStmt :: Statement Text Bool
capabilityExistsStmt = [singletonStatement| select exists(select 1 from stxl.capability where code=$1::text)::bool |]


caseHistoryStmt :: Statement (Int64,Int32) (Maybe Text)
caseHistoryStmt = [maybeStatement|
 select jsonb_build_object('uid',c.uid,'code',c.code,'offset',$2::int4,'total',(select count(*) from stxl.case_revision where case_fk=c.uid),
 'revisions',coalesce((select jsonb_agg(to_jsonb(x) order by x.revision desc) from (select r.revision,r.profile_fk as profile,r.source_text as text,r.source_ref as source,a.expected_count as "expectedCount",a.status,a.provenance,coalesce((select min(cc.capability_fk) from stxl.case_capability cc where cc.case_revision_fk=r.uid and cc.capability_fk<>'BOOT-01'),'BOOT-01') as capability from stxl.case_revision r join stxl.reference_annotation a on a.case_revision_fk=r.uid where r.case_fk=c.uid order by r.revision desc limit 20 offset $2::int4) x),'[]'::jsonb))::text from stxl.assessment_case c where c.uid=$1::int8 |]
