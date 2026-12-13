{-# LANGUAGE ScopedTypeVariables #-}
module SyntaxLab.Execution.Runtime (withAssessmentWorkers) where
import Control.Concurrent (threadDelay)
import Control.Concurrent.Async (withAsync,link)
import Control.Exception (evaluate,tryJust,SomeException,SomeAsyncException,fromException,displayException)
import Control.Monad (forever,void)
import Data.Int (Int32,Int64)
import qualified Data.Text as T
import qualified Data.UUID.V4 as U4
import GHC.Clock (getMonotonicTimeNSec)
import Hasql.Pool (Pool)
import System.Timeout (timeout)
import DB.Opers (runWrite)
import SyntaxLab.Execution.Engine (whitespaceCount)
import qualified SyntaxLab.Execution.Statements as St

-- Only synchronous exceptions are classified; shutdown cancellation propagates.
syncException :: SomeException -> Maybe SomeException
syncException err = case fromException err :: Maybe SomeAsyncException of
  Just _ -> Nothing
  Nothing -> Just err

withAssessmentWorkers :: Int -> Pool -> IO a -> IO a
withAssessmentWorkers n pool action = go n
  where
    go k | k<=0 = action
         | otherwise = withAsync (worker pool) $ \a -> link a >> go (k-1)

worker :: Pool -> IO ()
worker pool = forever $ do
  lease <- U4.nextRandom
  claim <- runWrite pool St.claimStmt lease
  case claim of
    Right (Just (uid,txt,_,_)) -> do
      t0 <- getMonotonicTimeNSec
      outcome <- tryJust syncException (timeout 5000000 (evaluate (whitespaceCount txt)))
      t1 <- getMonotonicTimeNSec
      let elapsed = fromIntegral ((t1-t0) `div` 1000) :: Int64
          (code,count,detail) = case outcome of
            Left err -> ("exception",-1,T.pack (displayException err))
            Right Nothing -> ("timeout",-1,"bootstrap case exceeded 5s")
            Right (Just n) -> ("succeeded",n,"")
      void (runWrite pool St.settleStmt (uid,lease,code,count :: Int32,elapsed,detail))
    _ -> threadDelay 250000
