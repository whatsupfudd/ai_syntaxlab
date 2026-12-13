{-# LANGUAGE QuasiQuotes #-}
module SyntaxLab.Earley.Statements where

import Data.Int (Int32,Int64)
import Data.Text (Text)
import Hasql.Statement (Statement)
import Hasql.TH (singletonStatement)

-- The nullable measurements use -1 only at the typed statement boundary.
insertProbeStmt :: Statement (Text,Text,Int32,Text,Int32,Int32,Int32,Int32,Int32,Int32,Int32,Text,Int64) Int64
insertProbeStmt = [singletonStatement|
 insert into stxl.earley_probe (fixture,input_text,step_limit,status,expected,observed,missing,extra,items,nodes,alternatives,detail,elapsed_us,engine_release_fk)
 values ($1::text,$2::text,$3::int4,$4::text,nullif($5::int4,-1),nullif($6::int4,-1),nullif($7::int4,-1),nullif($8::int4,-1),nullif($9::int4,-1),nullif($10::int4,-1),nullif($11::int4,-1),$12::text,$13::int8,
 (select uid from stxl.engine_release where engine='ai_syntax' and release='qa05-1')) returning uid::int8 |]

historyStmt :: Statement () Text
historyStmt = [singletonStatement|
 select coalesce(jsonb_agg(to_jsonb(q) order by q.uid desc),'[]'::jsonb)::text
 from (select p.uid,p.fixture,p.input_text as input,p.step_limit as "stepLimit",p.status,p.expected,p.observed,p.missing,p.extra,p.items,p.nodes,p.alternatives,p.detail,p.elapsed_us as "elapsedUs",e.implementation_ref as baseline from stxl.earley_probe p join stxl.engine_release e on e.uid=p.engine_release_fk order by p.uid desc limit 20) q |]
