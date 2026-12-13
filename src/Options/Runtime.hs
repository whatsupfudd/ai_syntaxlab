module Options.Runtime (RunOptions(..), defaultRun, ServerConfig(..), defaultServerConfig) where

import Data.Text (Text)

import DB.Connect (PgDbConfig, defaultPgDbConf)


data RunOptions = RunOptions {
  debug :: Int
  , server :: ServerConfig
  , pgDbConf :: PgDbConfig
  , appHome :: Maybe FilePath
  }


data ServerConfig = ServerConfig {
  hostSC :: Text
  , portSC :: Int
  , nbrWorkersSC :: Int
  }

defaultServerConfig = ServerConfig {
  hostSC = "0.0.0.0"
  , portSC = 8080
  , nbrWorkersSC = 1
  }

defaultRun :: RunOptions
defaultRun = RunOptions {
    debug = 1
  , pgDbConf = defaultPgDbConf
  , server = defaultServerConfig
  , appHome = Nothing
  }
