#!/usr/bin/env runghc
-- Explicit deployment only. The selected PostgreSQL database must be new.
module Main where
import Control.Monad (forM_,unless)
import System.Environment (getArgs,lookupEnv)
import System.Exit (die,ExitCode(..))
import System.Process (readProcess,rawSystem)
main :: IO ()
main = do
  args <- getArgs
  unless (args==["--install-new"]) $ die "Usage: runghc ci/install_03.hs --install-new (PGDATABASE required)"
  db <- lookupEnv "PGDATABASE"
  case db of Nothing -> die "Set PGDATABASE to a dedicated new development database"; Just "" -> die "Empty PGDATABASE"; _ -> pure ()
  prior <- readProcess "psql" ["-X","-A","-t","-v","ON_ERROR_STOP=1","-c","select to_regnamespace('syntaxlab') is not null"] ""
  unless (words prior==["f"]) $ die "syntaxlab schema already exists; no changes made"
  forM_ ["Support/001_syntaxlab_core.sql","Support/002_syntaxlab_corpus.sql","Support/003_syntaxlab_execution.sql"] $ \path -> do
    result <- rawSystem "psql" ["-X","-v","ON_ERROR_STOP=1","-f",path]
    unless (result==ExitSuccess) $ die ("Migration failed: "<>path<>"; inspect schema before retrying")
