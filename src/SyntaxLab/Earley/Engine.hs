module SyntaxLab.Earley.Engine where

import Control.DeepSeq (force)
import Control.Exception (SomeException,SomeAsyncException,fromException,tryJust,evaluate,displayException)
import Data.Aeson (Value,object,(.=))
import Data.Int (Int32,Int64)
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import Data.Text (Text)
import qualified Data.Text as T
import GHC.Clock (getMonotonicTimeNSec)
import System.Timeout (timeout)
import qualified Syntax.Grammar as Gr
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Types as Sy
import SyntaxLab.Earley.Fixtures
import SyntaxLab.Earley.Oracle
import SyntaxLab.Earley.Forest

baseline :: Text
baseline = "0b7a99448c8649fc48c45dbbd508fdc901a667b7 + SYN-QA-05 root-kind correction"

data Probe = Probe {
    statusPB :: Text
  , expectedPB :: Maybe Int32
  , observedPB :: Maybe Int32
  , missingPB :: Maybe Int32
  , extraPB :: Maybe Int32
  , itemsPB :: Maybe Int32
  , nodesPB :: Maybe Int32
  , altsPB :: Maybe Int32
  , detailPB :: Text
  , elapsedUsPB :: Int64
  } deriving (Eq, Show)

emptyProbe :: Text -> Text -> Probe
emptyProbe status detail = Probe status Nothing Nothing Nothing Nothing Nothing Nothing Nothing detail 0

count :: St.Set a -> Int32
count = fromIntegral . St.size

-- Structural comparison, not grammar competence. Only NoCompleteParsePE and
-- NoLexicalHypothesesPE constitute negative recognition for this closed lexicon.
compareProbe :: Fixture -> [Text] -> Int -> Probe
compareProbe f ws budget =
  let ref = deriveTrees f ws
      base = (emptyProbe "parser-error" "") {expectedPB=Just (count ref)}
      cfg = Ea.defaultParseCfg {Ea.startCatsPC=[Sy.S],Ea.allowPartialRootsPC=False,Ea.maxStepsPC=Just budget,Ea.keepTracePC=False}
      compareTrees b got =
        let missing = ref `St.difference` got; extra = got `St.difference` ref
            ok = St.null missing && St.null extra
        in b {statusPB=if ok then "matched" else "mismatch",observedPB=Just (count got),missingPB=Just (count missing),extraPB=Just (count extra),
              detailPB=if ok then "Canonical tree sets agree" else T.take 4000 ("Missing: "<>T.pack (show (take 2 (St.toList missing)))<>"; extra: "<>T.pack (show (take 2 (St.toList extra))))}
  in case Gr.mkGrammar (nativeRules f) of
    Left err -> base {detailPB=T.pack (show err)}
    Right grammar -> case Ea.parseSentResult cfg grammar (lexicon f) (mkTokens ws) of
      Left err -> case err of
        Ea.NoCompleteParsePE _ -> compareTrees base St.empty
        Ea.NoLexicalHypothesesPE _ _ -> compareTrees base St.empty
        Ea.StepLimitExceededPE _ -> base {statusPB="resource-limit",detailPB=T.pack (show err)}
        _ -> base {detailPB=T.pack (show err)}
      Right result ->
        let forest = Ea.forestPR result
            measured = base {itemsPB=Just (fromIntegral (Ea.itemCountPR result)),nodesPB=Just (fromIntegral (Mp.size (Sy.nodesPF forest))),
              altsPB=Just (fromIntegral (sum [length xs | Sy.BranchPN {Sy.altsBPN=xs} <- Mp.elems (Sy.nodesPF forest)]))}
        in case inspectForest (mkTokens ws) forest of
          Left err -> measured {statusPB="invalid-forest",detailPB=err}
          Right got -> compareTrees measured got

syncException :: SomeException -> Maybe SomeException
syncException err = case fromException err :: Maybe SomeAsyncException of
  Just _ -> Nothing
  Nothing -> Just err

runProbe :: Fixture -> [Text] -> Int -> IO Probe
runProbe f ws budget = do
  t0 <- getMonotonicTimeNSec
  outcome <- tryJust syncException $ timeout 2000000 $ do
    let result = compareProbe f ws budget
    _ <- evaluate (force (show result))
    pure result
  t1 <- getMonotonicTimeNSec
  let result = case outcome of
        Left err -> emptyProbe "exception" (T.take 4000 (T.pack (displayException err)))
        Right Nothing -> emptyProbe "timeout" "Two-second soft experiment budget exceeded"
        Right (Just p) -> p
  pure result {elapsedUsPB=fromIntegral ((t1-t0) `div` 1000)}

probeValue :: Int64 -> Fixture -> [Text] -> Int -> Probe -> Value
probeValue uid f ws budget p = object
  ["uid" .= uid,"fixture" .= codeFX f,"input" .= T.unwords ws,"stepLimit" .= budget,"status" .= statusPB p,
   "expected" .= expectedPB p,"observed" .= observedPB p,"missing" .= missingPB p,"extra" .= extraPB p,
   "items" .= itemsPB p,"nodes" .= nodesPB p,"alternatives" .= altsPB p,"detail" .= detailPB p,"elapsedUs" .= elapsedUsPB p,
   "baseline" .= baseline]
