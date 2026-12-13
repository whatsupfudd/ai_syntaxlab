module Options (
  module Cl
  , module Fo
  , module Rt
  , mergeOptions
)
where

import Control.Monad.State (MonadState, StateT, State, modify, runStateT)
import Data.Foldable (for_)
import Data.Int (Int32)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Data.UUID (fromString)

import qualified Options.Cli as Cl (CliOptions(..), EnvOptions(..))
import qualified Options.ConfFile as Fo
import qualified DB.Connect as Db
import qualified Options.Runtime as Rt


type ConfError = Either String ()
type RunOptSt = State Rt.RunOptions ConfError
type RunOptIOSt = StateT Rt.RunOptions IO ConfError
type PgDbOptIOSt = StateT Db.PgDbConfig (StateT Rt.RunOptions IO) ConfError
type ServerOptIOSt = StateT Rt.ServerConfig (StateT Rt.RunOptions IO) ConfError


mconf :: MonadState s m => Maybe t -> (t -> s -> s) -> m ()
mconf mbOpt setter =
  case mbOpt of
    Nothing -> pure ()
    Just opt -> modify $ setter opt


innerConf
  :: MonadState s f
  => (t1 -> s -> s)
  -> (t2 -> StateT t1 f (Either a b))
  -> t1
  -> Maybe t2
  -> f ()
innerConf updState innerParser defaultVal mbOpt =
  case mbOpt of
    Nothing -> pure ()
    Just anOpt -> do
      (result, updConf) <- runStateT (innerParser anOpt) defaultVal
      case result of
        Left _ -> pure ()
        Right _ -> modify $ updState updConf


mergeOptions :: Cl.CliOptions -> Fo.FileOptions -> Cl.EnvOptions -> IO (Either String Rt.RunOptions)
mergeOptions cli file _env = do
  (result, runtimeOpts) <- runStateT (parseOptions cli file) Rt.defaultRun
  case result of
    Left errMsg -> pure $ Left errMsg
    Right _ -> pure $ Right runtimeOpts


parseOptions :: Cl.CliOptions -> Fo.FileOptions -> RunOptIOSt
parseOptions cli file = do
  mconf cli.debug $ \value state -> state { Rt.debug = value }
  innerConf (\value state -> state { Rt.server = value }) parseServer Rt.defaultServerConfig file.serverFO
  innerConf (\value state -> state { Rt.pgDbConf = value }) parsePgDb Db.defaultPgDbConf file.dbPg
  pure $ Right ()


parsePgDb :: Fo.PgDbOpts -> PgDbOptIOSt
parsePgDb dbOptions = do
  mconf dbOptions.host $ \value state -> state { Db.host = TE.encodeUtf8 $ T.pack value }
  mconf dbOptions.port $ \value state -> state { Db.port = fromIntegral value }
  mconf dbOptions.user $ \value state -> (state :: Db.PgDbConfig) { Db.user = TE.encodeUtf8 $ T.pack value }
  mconf dbOptions.passwd $ \value state -> state { Db.passwd = TE.encodeUtf8 $ T.pack value }
  mconf dbOptions.dbase $ \value state -> state { Db.dbase = TE.encodeUtf8 $ T.pack value }
  mconf dbOptions.poolSize $ \value state -> state { Db.poolSize = value }
  mconf dbOptions.poolTimeOut $ \value state -> state { Db.poolTimeOut = fromIntegral value }
  pure $ Right ()

parseServer :: Fo.ServerOptions -> ServerOptIOSt
parseServer serverOptions = do
  mconf serverOptions.hostSO $ \value state -> state { Rt.hostSC = value }
  mconf serverOptions.portSO $ \value state -> state { Rt.portSC = value }
  mconf serverOptions.nbrWorkersSO $ \value state -> state { Rt.nbrWorkersSC = value }
  pure $ Right ()
