module Commands.Server (serverCmd) where

import Control.Monad.Cont (runContT)

import Data.Text (unpack)
import System.Exit (die)

import qualified Network.Wai.Handler.Warp as Wrp

import DB.Connect (startPg)
import DB.Opers (runStatement)
import Api.Serve (launchServant)
import Api.Wai (setupWai)
import qualified SyntaxLab.Corpus.Statements as C
import SyntaxLab.Execution.Runtime (withAssessmentWorkers)

import Options.Runtime (RunOptions(..), ServerConfig(..))


serverCmd :: RunOptions -> IO ()
serverCmd opts = runContT (startPg opts.pgDbConf) $ \pool -> do
  result <- runStatement pool C.readyStmt ()
  case result of
    Right True -> do
      app <- launchServant pool
      putStrLn ("@[SyntaxLab.server] listening on " <> unpack opts.server.hostSC <> ":" <> show opts.server.portSC)
      withAssessmentWorkers opts.server.nbrWorkersSC pool (Wrp.runSettings (setupWai opts.server.portSC (unpack opts.server.hostSC)) app)
    _ -> die "SyntaxLab schema release 6 required"
