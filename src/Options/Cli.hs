{-# LANGUAGE DerivingStrategies #-}
module Options.Cli where
import Options.Applicative

newtype EnvOptions = EnvOptions {
    appHome :: Maybe FilePath
  }


data CliOptions = CliOptions {
    debug :: Maybe Int
  , configFile :: Maybe FilePath
  , job :: Maybe Command
  }
  deriving stock (Show)


data Command
  = HelpCmd
  | VersionCmd
  | ServerCmd
  deriving stock (Show)


data GlobalOptions = GlobalOptions {
    confPathGO :: String
  , debugGO :: String
  }


parseCliOptions :: IO (Either String CliOptions)
parseCliOptions = Right <$> execParser parser


parser :: ParserInfo CliOptions
parser =
  info (helper <*> argumentsP) (fullDesc <> progDesc "Start the SyntaxLab service")

argumentsP :: Parser CliOptions
argumentsP = do
  buildOptions <$> globConfFileDef <*> hsubparser commandDefs
  where
    buildOptions :: GlobalOptions -> Command -> CliOptions
    buildOptions globs cmd =
      let
        mbConfPath = case globs.confPathGO of
          "" -> Nothing
          path -> Just path

        mbDebug = case globs.debugGO of
          "" -> Nothing
          value -> Just (read value :: Int)
      in
        CliOptions {
            debug = mbDebug
          , configFile = mbConfPath
          , job = Just cmd
          }


globConfFileDef :: Parser GlobalOptions
globConfFileDef =
  GlobalOptions
    <$> strOption
          (  long "config"
          <> short 'c'
          <> metavar "NARRAVID-CONF"
          <> value ""
          <> showDefault
          <> help "Global config file (default is ~/.narravid/config.yaml)."
          )
    <*> strOption
          (  long "debug"
          <> short 'd'
          <> metavar "DEBUG-LVL"
          <> value ""
          <> showDefault
          <> help "Global debug state."
          )


commandDefs :: Mod CommandFields Command
commandDefs =
  let
    cmdArray =
      [ ("version", pure VersionCmd, "Show the version number.")
      , ("server", pure ServerCmd, "Starts the Narravid REST and production-manager server.")
      ]
  in
    foldl
      (\accum cmdDef -> cmdBuilder cmdDef <> accum)
      (cmdBuilder $ head cmdArray)
      (tail cmdArray)
  where
    cmdBuilder (label, cmdDef, description) =
      command label (info cmdDef $ progDesc description)
