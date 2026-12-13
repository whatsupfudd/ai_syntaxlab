{-# LANGUAGE QuasiQuotes #-}
module SyntaxLab.Forest.Statements where
import Data.Int (Int32,Int64)
import Data.Text (Text)
import Hasql.Statement (Statement)
import Hasql.TH (singletonStatement,maybeStatement)

storeStmt :: Statement Text Int64
storeStmt = [singletonStatement| select stxl.store_forest_capture($1::text::jsonb)::int8 |]

readStmt :: Statement (Int64,Int32,Int32,Int32,Int32) (Maybe Text)
readStmt = [maybeStatement|
 with v as materialized (select stxl.forest_capture_view($1::int8,$2::int4,$3::int4,$4::int4,$5::int4) as payload)
 select payload::text from v where payload is not null |]

historyStmt :: Statement () Text
historyStmt = [singletonStatement|
 select coalesce(jsonb_agg(to_jsonb(q) order by q.uid desc),'[]'::jsonb)::text from
 (select uid,mode,input_text as input,status,node_count as "nodeCount",choice_count as "choiceCount",count_stop as stop from stxl.forest_capture where sealed_at is not null order by uid desc limit 20) q |]
