#!/usr/bin/env runghc
-- Guarded bootstrap overlay: source package -> independent destination checkout.
-- No Git commits, DB operations or overwriting locally modified files.
module Main where
import Control.Monad (forM,forM_,unless,when)
import qualified Data.ByteString as BS
import System.Directory
import System.Environment (getArgs)
import System.Exit (die)
import System.FilePath
import Data.List (sort)
roots :: [FilePath]
roots = ["syntaxlabs","src","Support","test","ci","docs","examples","Native","Wapp","package.yaml","stack.yaml","README.md","VERIFICATION.md","syntaxlab.yaml","project.sh",".gitignore","LICENSE"]
filesUnder :: FilePath -> IO [FilePath]
filesUnder p = do
  link <- pathIsSymbolicLink p
  when link (die ("Refusing symbolic link: "<>p))
  isDir <- doesDirectoryExist p
  if isDir then do
    entries <- sort <$> listDirectory p
    concat <$> mapM (filesUnder . (p </>)) (filter (`notElem` [".stack-work","elm-stuff","build"]) entries)
  else do
    isFile <- doesFileExist p
    unless isFile (die ("Missing delivery file: "<>p))
    pure [p]
main :: IO ()
main = do
  args <- getArgs
  target <- case args of [path] -> makeAbsolute path; _ -> die "Usage: runghc ci/integrate_03.hs TARGET_CHECKOUT"
  source <- getCurrentDirectory >>= canonicalizePath
  targetCanonical <- canonicalizePath target
  when (source==targetCanonical || addTrailingPathSeparator source `prefixOf` targetCanonical) (die "Choose an independent target outside delivery directory")
  files <- concat <$> mapM filesUnder roots
  forM_ files $ \p -> do
    let out=target </> p
    exists <- doesPathExist out
    when exists $ do
      isFile <- doesFileExist out
      unless isFile (die ("Conflicting path: "<>out))
      a <- BS.readFile p; b <- BS.readFile out
      unless (a==b) (die ("Conflicting local file: "<>out<>"; no files copied"))
  forM_ files $ \p -> do
    let out=target </> p
    createDirectoryIfMissing True (takeDirectory out)
    exists <- doesFileExist out
    unless exists (copyFile p out)
  putStrLn ("Integrated "<>show (length files)<>" files; no DB operations performed.")
 where prefixOf x y = take (length x) y==x
