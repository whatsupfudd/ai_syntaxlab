{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE DerivingStrategies #-}

module Options.ConfFile where

import qualified Control.Exception as Cexc

import Data.Text (Text)

import GHC.Generics (Generic)

import System.Exit (die)
import qualified System.Directory as Sdir
import qualified System.FilePath.Posix as Spsx

import Data.Aeson (FromJSON(..), withObject, (.:), (.:?))
import Data.Yaml (decodeFileEither, prettyPrintParseException)
import qualified Data.Yaml as Yaml

import DB.Connect (PgDbConfig)


data FileOptions = FileOptions {
    debug :: Maybe Int
  , dbPg :: Maybe PgDbOpts
  , serverFO :: Maybe ServerOptions
  }
  deriving (Generic)


instance FromJSON FileOptions where
  parseJSON = withObject "FileOptions" $ \obj ->
    FileOptions
      <$> obj .:? "debug"
      <*> obj .:? "dbPg"
      <*> obj .:? "server"


data PgDbOpts = PgDbOpts {
    port :: Maybe Int
  , host :: Maybe String
  , user :: Maybe String
  , passwd :: Maybe String
  , dbase :: Maybe String
  , poolSize :: Maybe Int
  , poolTimeOut :: Maybe Int
  }
  deriving stock (Show, Generic)

-- | HTTP server settings. Values are optional so runtime-options construction
-- can apply defaults and validate them.
data ServerOptions = ServerOptions {
    hostSO :: Maybe Text
  , portSO :: Maybe Int
  , nbrWorkersSO :: Maybe Int
  }
  deriving stock (Show, Generic)

instance FromJSON ServerOptions where
  parseJSON = withObject "ServerOptions" $ \obj ->
    ServerOptions
      <$> obj .:? "host"
      <*> obj .:? "port"
      <*> obj .:? "nbrWorkers"



defaultConfName :: FilePath
defaultConfName = ".fudd/syntaxlab/config.yaml"


defaultConfigFilePath :: IO (Either String FilePath)
defaultConfigFilePath = do
  result <- Cexc.try Sdir.getHomeDirectory :: IO (Either Cexc.IOException FilePath)
  case result of
    Left err -> pure . Left $ "@[defaultConfigFilePath] err: " <> show err
    Right homeDir -> pure . Right $ Spsx.joinPath [homeDir, defaultConfName]

instance FromJSON PgDbOpts where
  parseJSON = withObject "PgDbOpts" $ \obj ->
    PgDbOpts
      <$> obj .:? "port"
      <*> obj .:? "host"
      <*> obj .:? "user"
      <*> obj .:? "passwd"
      <*> obj .:? "dbase"
      <*> obj .:? "poolSize"
      <*> obj .:? "poolTimeOut"


parseFileOptions :: FilePath -> IO (Either String FileOptions)
parseFileOptions filePath =
  case Spsx.takeExtension filePath of
    ".yaml" -> parseYamlFile filePath
    extension ->
      pure . Left $
        "@[parseFileOptions] unknown conf-file extension: " <> extension


parseYamlFile :: FilePath -> IO (Either String FileOptions)
parseYamlFile filePath = do
  result <- decodeFileEither filePath
  case result of
    Left err -> pure . Left $ "@[parseYamlFile] err: " <> show err
    Right options -> pure $ Right options