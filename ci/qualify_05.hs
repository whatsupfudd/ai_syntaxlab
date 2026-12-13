module Main where
import System.Environment (getArgs)
import System.Exit (exitWith,die)
import System.Process (rawSystem)
main :: IO ()
main = do
  args <- getArgs
  code <- case args of
    [] -> rawSystem "stack" ["test","--test-arguments","-p '/SYN-QA-05 Earley/'"]
    ["--extended"] -> rawSystem "stack" ["test","--test-arguments","-p '/SYN-QA-05 Extended/'"]
    ["--all"] -> rawSystem "stack" ["test"]
    ["--sql"] -> rawSystem "psql" ["-X","-v","ON_ERROR_STOP=1","-f","Support/tests/05_earley.sql"]
    ["--live"] -> rawSystem "stack" ["runghc","--package","aeson","--package","http-client","--package","http-types","--package","text","--","ci/verify_05.hs"]
    _ -> die "Usage: runghc ci/qualify_05.hs [--extended|--all|--sql|--live]"
  exitWith code
