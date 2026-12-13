module SyntaxLab.Workbench.Engine (analyseText, tokenInvariants, sourceInvariants, observeStage, showText) where

import Control.DeepSeq (force)
import Control.Exception (SomeAsyncException, SomeException, displayException, evaluate, fromException, tryJust)
import Control.Monad (unless)
import Data.Aeson (Value, encode, object, toJSON, (.=))
import qualified Data.ByteString.Lazy as Lbs
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import Data.Text (Text)
import qualified Data.Text as T
import GHC.Clock (getMonotonicTimeNSec)
import System.Timeout (timeout)
import qualified Syntax.Types as Sy
import qualified Syntax.Tokenize as Tk
import qualified Syntax.Lexicon as Lx
import qualified Syntax.Grammar as Gr
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Parse.Forest as Fo
import qualified Syntax.Normalize as No
import qualified Syntax.Validate as Va
import qualified Syntax.Render as Re
import SyntaxLab.Workbench.Types

showText :: Show a => a -> Text
showText = T.pack . show

syncException :: SomeException -> Maybe SomeException
syncException err = case fromException err :: Maybe SomeAsyncException of
  Just _ -> Nothing
  Nothing -> Just err

-- Force the typed result AND its actual projection inside the stage's boundary.
-- No success based on evaluating only the outer Either constructor.
-- Timeout is a soft in-process bound; no claim of memory/process isolation.
observeStage :: Show a => Text -> (a -> Value) -> Either Text a -> IO (Maybe a, StageObservation)
observeStage name project result = do
  t0 <- getMonotonicTimeNSec
  outcome <- tryJust syncException $ timeout stageBudgetUs $ do
    case result of
      Left reason -> do
        reason0 <- evaluate (force reason)
        pure (Left reason0)
      Right val -> do
        _ <- evaluate (force (show val))
        let payload = project val
        _ <- evaluate (Lbs.length (encode payload))
        pure (Right (val,payload))
  t1 <- getMonotonicTimeNSec
  let elapsed = fromIntegral ((t1-t0) `div` 1000)
      obs status detail payload = StageObservation name status elapsed detail payload
  pure $ case outcome of
    Left err -> (Nothing, obs ExceptionSS (T.take 2000 (T.pack (displayException err))) Nothing)
    Right Nothing -> (Nothing, obs TimeoutSS "Stage exceeded its soft time budget" Nothing)
    Right (Just (Left reason)) -> (Nothing, obs RejectedSS (T.take 4000 reason) Nothing)
    Right (Just (Right (val,payload))) -> (Just val, obs SucceededSS "" (Just payload))

skip :: Text -> Text -> StageObservation
skip name = \reason -> StageObservation name SkippedSS 0 reason Nothing

stageNames :: [Text]
stageNames = ["segmentation","tokenisation","representation","lexicalisation","parsing","forest-validation","raw-tree","normalisation","validation"]

skipAfter :: Text -> Text -> [StageObservation]
skipAfter name reason = map (`skip` reason) (drop 1 (dropWhile (/=name) stageNames))

spanValue :: Sy.Span -> Value
spanValue (Sy.Span cs ce ts te) = object ["charStart" .= cs,"charEnd" .= ce,"tokStart" .= ts,"tokEnd" .= te]

tokenValue :: Text -> Sy.Token -> Value
tokenValue txt (Sy.Token (Sy.TokId uid) (Sy.SentId sid) form lemma pos feats span0) =
  let Sy.Span cs ce _ _ = span0
      src = T.pack (take (fromIntegral (ce-cs)) (drop (fromIntegral cs) (T.unpack txt)))
  in object ["uid" .= uid,"sentence" .= sid,"form" .= form,"source" .= src,"lemma" .= lemma,
      "pos" .= showText pos,"features" .= showText feats,"span" .= spanValue span0]

segmentValue :: Tk.TextSpan -> Value
segmentValue (Tk.TextSpan cs ce txt) = object ["charStart" .= cs,"charEnd" .= ce,"text" .= txt]

lexValue :: Lx.LexMatch -> Value
lexValue match = object ["category" .= showText (Lx.catLM match),"features" .= showText (Lx.featsLM match),
  "tokenIds" .= map (\(Sy.TokId n) -> n) (Lx.tokIdsLM match), "span" .= spanValue (Lx.spanLM match),
  "sources" .= map showText (Lx.sourcesLM match), "weight" .= Lx.weightLM match]

-- Document-global token IDs, sentence-local token offsets, source code points.
-- Contraction expansions may share source spans: no invalid non-overlap assumption.
tokenInvariants :: Text -> [[Sy.Token]] -> Either Text ()
tokenInvariants txt sentences = do
  let allTokens = concat sentences
      ids = map Sy.uidTK allTokens
      size = length (T.unpack txt)
      valid sid ix tok = case Sy.spanTK tok of
        Sy.Span cs ce ts te -> Sy.sentTK tok == Sy.SentId sid && cs >= 0 && ce > cs &&
          fromIntegral ce <= size && ts == ix && te == ix+1
  unless (St.size (St.fromList ids) == length ids) (Left "Duplicate document token identity")
  unless (and [valid sid ix tok | (sid,ts) <- zip [0..] sentences, (ix,tok) <- zip [0..] ts])
    (Left "Invalid token span, token offset or sentence identity")

-- Source spans must be half-open, ordered, faithful slices. Token spans must
-- belong to the corresponding segmented sentence, not just to the document.
sourceInvariants :: Text -> [Tk.TextSpan] -> [[Sy.Token]] -> Either Text ()
sourceInvariants txt segments sentences = do
  let chars = T.unpack txt
      size = length chars
      validSegment (Tk.TextSpan cs ce t) = cs>=0 && ce>cs && fromIntegral ce<=size &&
        T.pack (take (fromIntegral (ce-cs)) (drop (fromIntegral cs) chars)) == t
      ordered a b = Tk.charEndTS a <= Tk.charStartTS b
      contained (Tk.TextSpan cs ce _) tok = let sp = Sy.spanTK tok in
        cs <= Sy.charStartSP sp && Sy.charEndSP sp <= ce
  unless (length segments == length sentences && all validSegment segments &&
      and (zipWith ordered segments (drop 1 segments)) &&
      and (zipWith (\seg toks -> all (contained seg) toks) segments sentences))
    (Left "Sentence segmentation or token-to-source alignment is inconsistent")
  tokenInvariants txt sentences

forestValue :: (Sy.PackedForest,Int,Int,Int) -> Value
forestValue (forest,roots,cols,items) = object ["roots" .= roots,"chartColumns" .= cols,"chartItems" .= items,
  "nodes" .= Mp.size (Sy.nodesPF forest)]

forestStatsValue :: Fo.ForestStats -> Value
forestStatsValue stats = object ["nodes" .= Fo.nodeCountFS stats,"leaves" .= Fo.leafCountFS stats,
  "branches" .= Fo.branchCountFS stats,"alternatives" .= Fo.altCountFS stats,
  "ambiguousNodes" .= Fo.ambiguousNodeCountFS stats,"maxAlternatives" .= Fo.maxAltCountFS stats]

-- The raw tree is only a selected derivation. Raw branch heads are placeholders.
firstAlt :: Sy.PackedNode -> Either No.NormalizeErr Sy.PackedAlt
firstAlt (Sy.LeafPN {Sy.uidLPN = uid}) = Left (No.MissingAltChoiceNE uid)
firstAlt (Sy.BranchPN {Sy.uidBPN = uid, Sy.altsBPN = alts}) = case alts of
  a:_ -> Right a
  [] -> Left (No.MissingAltChoiceNE uid)

renderTree :: Sy.SynTree -> Value
renderTree tree = let txt = Re.renderSynTreePretty Re.defaultRenderCfg tree in
  object ["text" .= T.take 20000 txt,"truncated" .= (T.length txt > 20000)]

analyseText :: Text -> AnalysisCfg -> Text -> IO Value
analyseText profile cfg txt = do
  stages <- if profile /= "en" then pure
      (StageObservation "segmentation" UnsupportedSS 0 "This experimental adapter processes English only; no other language engine is installed" Nothing :
       skipAfter "segmentation" "Unsupported language profile")
    else if T.null (T.strip txt) || length (T.unpack txt) > maxInputChars then pure
      (StageObservation "segmentation" RejectedSS 0 "Enter nonempty text of at most 1000 Unicode code points" Nothing :
       skipAfter "segmentation" "Invalid input")
    else pipeline
  pure $ object ["contract" .= ("syntaxlab.workbench/1"::Text),"engine" .= engineCode,
    "release" .= engineRelease,"sourceBaseline" .= sourceBaseline,"profile" .= profile,
    "configuration" .= codeAC cfg,"text" .= txt,"maxSteps" .= maxSteps,
    "stageBudgetUs" .= stageBudgetUs,"stages" .= stages]
 where
  tkCfg = Tk.defaultTokenizeCfg { Tk.preservePunctTokensCfg = cfg == PreservePunctuationAC }
  parseCfg = Ea.defaultParseCfg { Ea.maxStepsPC = Just maxSteps }
  pipeline = do
    (mbSeg, segObs) <- observeStage "segmentation" (toJSON . map segmentValue) (Right (Tk.segmentTextWith tkCfg txt))
    case mbSeg of
      Nothing -> pure (segObs : skipAfter "segmentation" "Segmentation did not succeed")
      Just segments -> do
        (mbTokens, tokObs) <- observeStage "tokenisation" (toJSON . map (map (tokenValue txt))) $
          either (Left . showText) Right (Tk.tokenizeDocEither tkCfg txt)
        rest <- case mbTokens of
          Nothing -> pure (skipAfter "tokenisation" "Tokenisation did not succeed")
          Just tokens -> do
            (mbOK, invObs) <- observeStage "representation" (const (object ["valid" .= True])) (sourceInvariants txt segments tokens)
            next <- case (mbOK,tokens) of
              (Nothing,_) -> pure (skipAfter "representation" "Token invariants did not hold")
              (Just (),[ts]) | not (null ts) && length ts <= maxSentenceTokens -> sentenceStages ts
              _ -> pure (skipAfter "representation" "Parsing requires exactly one nonempty sentence of at most 40 tokens")
            pure (invObs:next)
        pure (segObs:tokObs:rest)
  sentenceStages ts = do
    (mbLex, lexObs) <- observeStage "lexicalisation" (\xs -> object ["count" .= length xs,
      "matches" .= map lexValue (take 200 xs),"truncated" .= (length xs>200)]) $
      Right (Lx.lexicalizeSentMatches Lx.defaultLexicon ts)
    rest <- case mbLex of
      Nothing -> pure (skipAfter "lexicalisation" "Lexicalisation did not succeed")
      Just _ -> do
        let parsed = fmap (\r -> (Ea.forestPR r,Ea.rootCountPR r,Ea.chartColCountPR r,Ea.itemCountPR r))
              (Ea.parseSentResult parseCfg Gr.defaultGrammar Lx.defaultLexicon ts)
        (mbParsed, parseObs) <- observeStage "parsing" forestValue (either (Left . showText) Right parsed)
        next <- case mbParsed of
          Nothing -> pure (skipAfter "parsing" "Parser did not produce a forest")
          Just (forest,_,_,_) -> do
            (mbValid, forestObs) <- observeStage "forest-validation" forestStatsValue $
              either (Left . showText) (const (Right (Fo.forestStats forest))) (Fo.validateForest forest)
            afterForest <- case mbValid of
              Nothing -> pure (skipAfter "forest-validation" "Forest did not pass structural validation")
              Just _ -> do
                (mbRaw,rawObs) <- observeStage "raw-tree" renderTree $
                  either (Left . showText) Right (No.rebuildFromForest (Sy.rootPF forest) firstAlt forest)
                afterRaw <- case mbRaw of
                  Nothing -> pure (skipAfter "raw-tree" "First derivation could not be reconstructed")
                  Just raw -> do
                    (mbNorm,normObs) <- observeStage "normalisation" renderTree $
                      either (Left . showText) Right (No.normalizeTree No.defaultNormalizeCfg raw)
                    afterNorm <- case mbNorm of
                      Nothing -> pure (skipAfter "normalisation" "Normalisation did not succeed")
                      Just tree -> do
                        (_,valObs) <- observeStage "validation" (const (object ["valid" .= True])) $
                          either (Left . showText) Right (Va.validateTree Va.defaultValidateCfg tree)
                        pure [valObs]
                    pure (normObs:afterNorm)
                pure (rawObs:afterRaw)
            pure (forestObs:afterForest)
        pure (parseObs:next)
    pure (lexObs:rest)
