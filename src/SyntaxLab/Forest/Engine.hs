module SyntaxLab.Forest.Engine where

import Control.DeepSeq (force)
import Control.Exception (SomeException,SomeAsyncException,fromException,tryJust,evaluate,displayException)
import Data.Aeson (Value, object, (.=), encode)
import qualified Data.ByteString.Lazy as Lbs
import qualified Data.Map.Strict as Mp
import Data.Int (Int32,Int64)
import Data.Text (Text)
import qualified Data.Text as T
import GHC.Clock (getMonotonicTimeNSec)
import System.Timeout (timeout)
import qualified Syntax.Types as Sy
import qualified Syntax.Grammar as Gr
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Tokenize as Tk
import qualified Syntax.Lexicon as Lx
import qualified SyntaxLab.Earley.Fixtures as Fx
import SyntaxLab.Forest.Inspect

-- Bounded laboratory, not an operational release or package attestation.
baseline :: Text
baseline = "QA06 forest adapter; reviewed ai_syntax 0b7a99448c8649fc48c45dbbd508fdc901a667b7; QA05 local corrections expected"

data Request = Request { modeRQ :: Text, inputRQ :: Text, countLimitRQ :: Int } deriving (Eq,Show)

validRequest :: Request -> Bool
validRequest r = countLimitRQ r >= 1 && countLimitRQ r <= 4096 && T.length (inputRQ r) <= 500 &&
  case Fx.findFixture (modeRQ r) of
    Just _ -> length ws <= 12 && all (`elem` ["a","b","x"]) ws
    Nothing -> modeRQ r `elem` ["english-preserve","english-omit"] && not (T.null (T.strip (inputRQ r)))
  where ws = T.words (inputRQ r)

data Capture = Capture { statusCP :: Text, detailCP :: Text, payloadCP :: Maybe (Sy.PackedForest,GraphMetrics,Integer,ChoiceReport), elapsedCP :: Int64 } deriving (Eq,Show)

failure :: Text -> Text -> Capture
failure s d = Capture s d Nothing 0

prepare :: Request -> Either Text (Gr.Grammar,Lx.Lexicon,[Sy.Token])
prepare r = case Fx.findFixture (modeRQ r) of
  Just f -> do
    g <- either (Left . showT) Right (Gr.mkGrammar (Fx.nativeRules f))
    pure (g,Fx.lexicon f,Fx.mkTokens (T.words (inputRQ r)))
  Nothing -> do
    let cfg = Tk.defaultTokenizeCfg {Tk.preservePunctTokensCfg = modeRQ r == "english-preserve"}
    tss <- either (Left . showT) Right (Tk.tokenizeDocEither cfg (inputRQ r))
    case tss of
      [ts] | not (null ts) && length ts <= 24 -> pure (Gr.defaultGrammar,Lx.defaultLexicon,ts)
      _ -> Left "English forest exploration requires one nonempty sentence with at most 24 retained tokens"

capture :: Request -> Capture
capture r | not (validRequest r) = failure "input-limit" "Invalid mode, input or count limit"
capture r = case prepare r of
  Left e -> failure "input-limit" e
  Right (g,l,ts) ->
    let cfg = Ea.defaultParseCfg { Ea.startCatsPC = if modeRQ r `elem` ["english-preserve","english-omit"] then [Sy.S,Sy.CP] else [Sy.S], Ea.allowPartialRootsPC=False, Ea.maxStepsPC=Just 200000, Ea.keepTracePC=False }
    in case Ea.parseSentResult cfg g l ts of
      Left e -> case e of
        Ea.NoCompleteParsePE _ -> failure "rejected" (showT e)
        Ea.NoLexicalHypothesesPE _ _ -> failure "rejected" (showT e)
        Ea.StepLimitExceededPE _ -> failure "resource-limit" (showT e)
        _ -> failure "parser-error" (showT e)
      Right pr -> let f = Ea.forestPR pr in case qualifySource ts f of
        Left e -> failure (if "capacity exceeded" `T.isSuffixOf` e then "resource-limit" else "invalid-forest") e
        Right () -> case (occurrenceCount 1000000 f,choicesBounded (countLimitRQ r) 100000 16 f) of
          (Right occ,Right cr) -> case traverse (validateChoice f) (samplesCR cr) of
            Left e -> failure "invalid-forest" e
            Right _ -> Capture "captured" "Graph, source and sampled-choice invariants passed; counts are not linguistic correctness scores" (Just (f,metrics f,occ,cr)) 0
          (Left e,_) -> failure "invalid-forest" e
          (_,Left e) -> failure "invalid-forest" e

syncException :: SomeException -> Maybe SomeException
syncException e = case fromException e :: Maybe SomeAsyncException of
  Just _ -> Nothing
  Nothing -> Just e

runCapture :: Request -> IO Capture
runCapture r = do
  t0 <- getMonotonicTimeNSec
  ans <- tryJust syncException $ timeout 3000000 $ do
    let c = capture r
    _ <- evaluate (force (show c))
    _ <- evaluate (Lbs.length (encode (captureValue r c)))
    pure c
  t1 <- getMonotonicTimeNSec
  let c = case ans of
        Left e -> failure "exception" (T.take 4000 (T.pack (displayException e)))
        Right Nothing -> failure "timeout" "Three-second soft capture budget exceeded"
        Right (Just v) -> v
  pure c {elapsedCP = fromIntegral ((t1-t0) `div` 1000)}

nid :: Sy.NodeId -> Int32
nid (Sy.NodeId i) = i
aid :: Sy.AltId -> Int32
aid (Sy.AltId i) = i
tid :: Sy.TokId -> Int32
tid (Sy.TokId i) = i

-- Display only: selected derivation, not normalised syntax or a semantic assertion.
selectedTree :: Sy.PackedForest -> Sy.AltChoiceMap -> Text
selectedTree f choices =
  let txt = T.unlines (go 0 (Sy.rootPF f))
  in if T.length txt > 16000 then T.take 15950 txt <> "\n[display truncated]" else txt
  where
    go depth u = case Mp.lookup u (Sy.nodesPF f) of
      Just Sy.LeafPN {Sy.catLPN=c,Sy.tokLPN=t} -> [indent depth <> showT c <> " · " <> Sy.formTK t <> " [" <> showT (nid u) <> "]"]
      Just Sy.BranchPN {Sy.catBPN=c,Sy.altsBPN=as} -> case Mp.lookup u choices >>= (\i -> if i<0 then Nothing else case drop i as of a:_ -> Just a; [] -> Nothing) of
        Just a -> (indent depth <> showT c <> " [" <> showT (nid u) <> "] alt " <> showT (aid (Sy.uidPA a)) <> " head " <> showT (Sy.headChildIxPA a)) : concatMap (go (depth+1)) (Sy.childrenPA a)
        Nothing -> [indent depth <> "Invalid choice"]
      Nothing -> [indent depth <> "Missing node"]
    indent d = T.replicate d "  "

stopCode :: CountStop -> Text
stopCode ExhaustedCS = "exhausted"
stopCode CountLimitCS = "count-limit"
stopCode WorkLimitCS = "work-limit"

-- JSON is a bulk statement parameter and wire projection only. Storage is relational.
captureValue :: Request -> Capture -> Value
captureValue r c = object $ ["mode" .= modeRQ r,"input" .= (case Fx.findFixture (modeRQ r) of Just _ -> T.unwords (T.words (inputRQ r)); Nothing -> inputRQ r),"limit" .= countLimitRQ r,"status" .= statusCP c,"detail" .= T.take 4000 (detailCP c),"elapsed" .= elapsedCP c] ++
  case payloadCP c of
    Nothing -> ["nodes" .= ([]::[Value]),"alts" .= ([]::[Value]),"edges" .= ([]::[Value]),"samples" .= ([]::[Value]),"choices" .= ([]::[Value])]
    Just (f,m,occ,cr) ->
      let ns = Mp.elems (Sy.nodesPF f)
          as = [(nodeId n,ix,a) | n <- ns,(ix,a) <- zip [0::Int ..] (nodeAlts n)]
          samples = zip [0::Int ..] (samplesCR cr)
          node n =
            let Sy.Span cs ce ts te = nodeSpan n
                (tok,form,feats,sem,kind) = case n of
                  Sy.LeafPN {Sy.tokLPN=t,Sy.featsLPN=fs,Sy.semLPN=s} -> (Just (tid (Sy.uidTK t)),Just (Sy.formTK t),showT fs,showT s,"leaf"::Text)
                  Sy.BranchPN {Sy.featsBPN=fs,Sy.semBPN=s} -> (Nothing,Nothing,showT fs,showT s,"branch")
            in object ["node_id" .= nid (nodeId n),"kind" .= kind,"category" .= showT (nodeCat n),"char_start" .= cs,"char_end" .= ce,"tok_start" .= ts,"tok_end" .= te,"token_id" .= tok,"form" .= form,"features" .= T.take 4000 feats,"semantics" .= T.take 4000 sem]
      in ["root" .= nid (Sy.rootPF f),"nodeCount" .= nodesGM m,"leafCount" .= leavesGM m,"altCount" .= altsGM m,"edgeCount" .= edgesGM m,"hotspots" .= hotspotsGM m,"duplicates" .= duplicateAltsGM m,"shared" .= sharedGM m,"occurrence" .= occ,"choiceCount" .= countCR cr,"stop" .= stopCode (stopCR cr),"work" .= workCR cr,
          "nodes" .= map node ns,
          "alts" .= [object ["node_id" .= nid u,"alt_ix" .= ix,"alt_id" .= aid (Sy.uidPA a),"head_ix" .= Sy.headChildIxPA a] | (u,ix,a) <- as],
          "edges" .= [object ["node_id" .= nid u,"alt_ix" .= ix,"child_ix" .= ci,"child_id" .= nid ch] | (u,ix,a) <- as,(ci,ch) <- zip [0::Int ..] (Sy.childrenPA a)],
          "samples" .= [object ["sample_ix" .= i,"tree_display" .= selectedTree f ch] | (i,ch) <- samples],
          "choices" .= [object ["sample_ix" .= i,"node_id" .= nid u,"alt_ix" .= ix] | (i,ch) <- samples,(u,ix) <- Mp.toList ch]]
