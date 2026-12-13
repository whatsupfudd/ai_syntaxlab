module SyntaxLab.Earley.Store (recordProbe) where

import Data.Int (Int64)
import Data.Text (Text)
import qualified Data.Text as T
import Hasql.Pool (Pool)
import DB.Opers (runWrite)
import SyntaxLab.Earley.Fixtures
import SyntaxLab.Earley.Engine
import SyntaxLab.Earley.Statements

recordProbe :: Pool -> Fixture -> [Text] -> Int -> Probe -> IO (Either Text Int64)
recordProbe pool f ws budget p = runWrite pool insertProbeStmt
  (codeFX f,T.unwords ws,fromIntegral budget,statusPB p,n (expectedPB p),n (observedPB p),n (missingPB p),n (extraPB p),n (itemsPB p),n (nodesPB p),n (altsPB p),detailPB p,elapsedUsPB p)
  where n = maybe (-1) id
