#!/usr/bin/env runghc
module Main where
import Control.Monad (unless)
import System.Environment (getArgs,lookupEnv)
import System.Exit (die,ExitCode(..))
import System.Process (rawSystem)
run cmd args = do
  rc <- rawSystem cmd args
  unless (rc==ExitSuccess) (die (cmd<>" failed"))
main :: IO ()
main = do
  args <- getArgs
  case args of
    [] -> run "stack" ["test"]
    ["--sql"] -> do
      db <- lookupEnv "PGDATABASE"
      case db of Nothing -> die "PGDATABASE must identify isolated test DB"; Just "" -> die "Empty PGDATABASE"; _ -> pure ()
      run "psql" ["-X","-v","ON_ERROR_STOP=1","-f","Support/tests/03_lifecycle.sql"]
    ["--live"] -> run "stack" ["runghc","--package","aeson","--package","http-client","--package","http-types","--package","uuid","--package","text","--package","bytestring","--","ci/verify_03.hs"]
    _ -> die "Usage: runghc ci/qualify_03.hs [--sql|--live]"
