{-# LANGUAGE QuasiQuotes #-}
module SyntaxLab.Workbench.Statements where

import Data.Text (Text)
import Data.Int (Int32)
import Hasql.Statement (Statement)
import Hasql.TH (singletonStatement)

-- Verify the database registry agrees with the fixed compiled adapter profile.
configurationStmt :: Statement (Text,Text,Bool,Int32,Int32,Int32,Int32) Bool
configurationStmt = [singletonStatement|
 select exists(select 1 from stxl.workbench_configuration c
 join stxl.engine_release e on e.uid=c.engine_release_fk
 where c.code=$1::text and e.release=$2::text and e.engine='ai_syntax' and c.profile_fk='en'
 and c.preserve_punctuation=$3::bool and c.max_chars=$4::int4 and c.max_tokens=$5::int4
 and c.max_steps=$6::int4 and c.stage_budget_us=$7::int4)::bool |]
