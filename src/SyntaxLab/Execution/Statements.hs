{-# LANGUAGE QuasiQuotes #-}
module SyntaxLab.Execution.Statements where
import Data.Int (Int32,Int64)
import Data.Text (Text)
import Data.UUID (UUID)
import Hasql.Statement (Statement)
import Hasql.TH (singletonStatement,maybeStatement)

admitStmt :: Statement (UUID,Int64,Text) (Maybe Int64)
admitStmt = [maybeStatement| with v as materialized (select stxl.admit_run($1::uuid,$2::int8,$3::text) as uid) select uid::int8 from v where uid is not null |]

claimStmt :: Statement UUID (Maybe (Int64,Text,Int32,Int32))
claimStmt = [maybeStatement| select job_id::int8,source_text::text,expected_count::int4,attempt_no::int4 from stxl.claim_job($1::uuid) |]

-- Sentinel count is used only at the wire/statement boundary on unsuccessful attempts.
settleStmt :: Statement (Int64,UUID,Text,Int32,Int64,Text) Bool
settleStmt = [singletonStatement| select stxl.settle_job($1::int8,$2::uuid,$3::text,nullif($4::int4,-1),$5::int8,$6::text)::bool |]

cancelStmt :: Statement Int64 Bool
cancelStmt = [singletonStatement| select stxl.cancel_run($1::int8)::bool |]

runStmt :: Statement (Int64,Int32) (Maybe Text)
runStmt = [maybeStatement|
 select jsonb_build_object('run',to_jsonb(p),'offset',$2::int4,
 'results',coalesce((select jsonb_agg(to_jsonb(x) order by x.uid) from (select j.uid,c.code,r.source_text as text,j.state,j.attempt_no,a.expected_count as expected,o.observed_count as observed,s.passed,o.outcome,o.elapsed_us,o.detail from stxl.assessment_job j join stxl.corpus_revision_member m on (m.corpus_revision_fk,m.case_fk)=(j.corpus_revision_fk,j.case_fk) join stxl.assessment_case c on c.uid=j.case_fk join stxl.case_revision r on r.uid=m.case_revision_fk join stxl.reference_annotation a on a.uid=m.annotation_fk left join stxl.stage_observation o on o.job_fk=j.uid left join stxl.case_assessment s on s.job_fk=j.uid where j.run_fk=p.uid order by j.uid limit 20 offset $2::int4) x),'[]'::jsonb))::text from stxl.run_projection p where p.uid=$1::int8 |]

monitorStmt :: Statement Int64 (Maybe Text)
monitorStmt = [maybeStatement| select jsonb_build_object('run',to_jsonb(p))::text from stxl.run_projection p where p.uid=$1::int8 |]

eventsStmt :: Statement (Int64,Int64) Text
eventsStmt = [singletonStatement| select coalesce(jsonb_agg(to_jsonb(e) order by e.uid),'[]'::jsonb)::text from (select * from stxl.run_event where run_fk=$1::int8 and uid>$2::int8 order by uid limit 100) e |]
