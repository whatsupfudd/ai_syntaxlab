module MainLogic where

import qualified System.Environment as Env

import qualified Commands as Cmd
import qualified Commands.Server as Server
import Options.Runtime (RunOptions)
import qualified Options as Opt
import qualified Options.Cli as Opt (CliOptions(..), EnvOptions(..), Command(..))
import qualified Options.ConfFile as Opt (FileOptions(..))


runWithOptions :: Opt.CliOptions -> Opt.FileOptions -> IO ()
runWithOptions cliOptions fileOptions =
  case cliOptions.job of
    Nothing -> putStrLn "@[runWithOptions] start on nil command."
    Just command -> do
      mbHome <- Env.lookupEnv "narravidHOME"
      let
        envOptions = Opt.EnvOptions { Opt.appHome = mbHome }
      eiRunOptions <- Opt.mergeOptions cliOptions fileOptions envOptions
      case eiRunOptions of
        Left errMsg -> ioError $ userError $ "@[runWithOptions] mergeOptions err: " <> errMsg
        Right runOptions -> runCommand runOptions command


runCommand :: RunOptions -> Opt.Command -> IO ()
runCommand runOptions command =
  let
    execCmd = case command of
      Opt.ServerCmd -> Server.serverCmd
    in
      execCmd runOptions
