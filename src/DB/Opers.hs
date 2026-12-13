module DB.Opers (runSession,runStatement,runWrite) where
import qualified Hasql.Pool as P
import qualified Hasql.Session as S
import Hasql.Statement (Statement)
import qualified Hasql.Transaction as Tx
import qualified Hasql.Transaction.Sessions as TS
import Data.Text (Text)
import qualified Data.Text as T
import System.IO (hPutStrLn,stderr)
runSession :: P.Pool -> S.Session a -> IO (Either Text a)
runSession pool session = do
  result <- P.use pool session
  case result of
    Left err -> do
      hPutStrLn stderr ("@[SyntaxLab.DB] " <> show err)
      pure (Left (T.pack (show err)))
    Right val -> pure (Right val)
runStatement :: P.Pool -> Statement a b -> a -> IO (Either Text b)
runStatement pool stmt params = runSession pool (S.statement params stmt)

runWrite :: P.Pool -> Statement a b -> a -> IO (Either Text b)
runWrite pool stmt params = runSession pool (TS.transaction TS.ReadCommitted TS.Write (Tx.statement params stmt))
