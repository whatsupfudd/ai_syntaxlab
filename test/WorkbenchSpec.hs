module WorkbenchSpec (tests) where

import Control.Exception (evaluate)

import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import qualified Data.Text as T

import Data.Aeson (Value, withObject, (.:), toJSON)
import Data.Aeson.Types (parseEither, Parser)

import Test.Tasty
import Test.Tasty.HUnit
import Test.Tasty.QuickCheck as QC

import qualified Syntax.Grammar as Gr
import qualified Syntax.Lexicon as Lx
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Types as Sy
import qualified Syntax.Tokenize as Tk
import qualified Syntax.Normalize as No
import qualified Syntax.Validate as Va
import qualified Syntax.Parse.Forest as Fo
import SyntaxLab.Workbench.Types
import SyntaxLab.Workbench.Engine

sp :: Sy.Span
sp = Sy.Span 0 4 0 1

tok :: Sy.Token
tok = Sy.Token (Sy.TokId 0) (Sy.SentId 0) "John" "John" Sy.ProperPos Mp.empty sp

leaf :: Sy.PackedNode
leaf = Sy.LeafPN (Sy.NodeId 1) Sy.ProperN Mp.empty Nothing tok

branch :: Sy.PackedNode
branch = Sy.BranchPN (Sy.NodeId 2) Sy.NP Mp.empty Nothing sp [Sy.PackedAlt (Sy.AltId 0) 0 [Sy.NodeId 1]]

forest :: Sy.PackedForest
forest = Sy.PackedForest (Sy.NodeId 2) (Mp.fromList [(Sy.NodeId 1,leaf),(Sy.NodeId 2,branch)])

nestedForest :: Sy.PackedForest
nestedForest = Sy.PackedForest (Sy.NodeId 3) (Mp.insert (Sy.NodeId 3) (Sy.BranchPN (Sy.NodeId 3) Sy.RootCat Mp.empty Nothing sp [Sy.PackedAlt (Sy.AltId 1) 0 [Sy.NodeId 2]]) (Sy.nodesPF forest))

forceValidation :: Sy.SynTree -> IO ()
forceValidation tree = do
  -- Demand every diagnostic, not merely the Either constructor.
  _ <- evaluate (length (show (Va.validateTree (Va.defaultValidateCfg { Va.requireContiguousChildrenCfg = True }) tree)))
  pure ()

stageCodes :: Value -> Either String [(T.Text,T.Text)]
stageCodes = parseEither $ withObject "analysis" $ \o -> do
  xs <- o .: "stages" :: Parser [Value]
  traverse (withObject "stage" $ \s -> (,) <$> s .: "stage" <*> s .: "status") xs

expectCodes :: Value -> IO [(T.Text,T.Text)]
expectCodes value = case stageCodes value of
  Left err -> assertFailure err >> pure []
  Right codes -> pure codes

tests :: TestTree
tests = testGroup "SYN-QA-04"
  [ testGroup "core representation / upstream regression"
    [ testCase "QI-001: packed accessors are total over leaf and branch" $ do
        Sy.uidPacked leaf @?= Sy.NodeId 1
        Sy.uidPacked branch @?= Sy.NodeId 2
        Sy.catPacked leaf @?= Sy.ProperN
        Sy.catPacked branch @?= Sy.NP
        Sy.featsPacked branch @?= Mp.empty
        Sy.semPacked branch @?= Nothing
    , testCase "QI-002: normalisation of nested branches is total" $ do
        Fo.validateForest nestedForest @?= Right ()
        case No.normalizeForest (No.defaultNormalizeCfg { No.collapseUnaryCfg = False }) nestedForest of
          Left err -> assertFailure (show err)
          Right tree -> do
            Sy.headTokSyn tree @?= Just (Sy.TokId 0)
            forceValidation tree
    , testCase "QI-003: validation of a branch containing a branch/leaf" $ do
        let l = Sy.LeafST (Sy.NodeId 1) Sy.ProperN Mp.empty sp (Sy.TokId 0) Nothing tok
            n = Sy.BranchST (Sy.NodeId 2) Sy.NP Mp.empty sp 0 (Sy.TokId 0) Nothing [l]
            r = Sy.BranchST (Sy.NodeId 3) Sy.RootCat Mp.empty sp 0 (Sy.TokId 0) Nothing [n]
        forceValidation r
    , testCase "QI-004: negative alternative index is rejected" $
        No.normalizeWithAlts No.defaultNormalizeCfg (Mp.singleton (Sy.NodeId 2) (-1)) forest @?=
          Left (No.AltIndexOutOfRangeNE (Sy.NodeId 2) (-1))
    , testCase "gap constructor span / feature / head invariants" $ do
        let gapSpan = Sy.Span 4 4 1 1
            gap = Sy.GapST (Sy.NodeId 9) Sy.NP Mp.empty gapSpan Nothing Sy.TraceNP Nothing
        Sy.getFeatsNode gap @?= Mp.empty
        Sy.headTokSyn gap @?= Nothing
        Sy.childrenSyn gap @?= []
        assertBool "zero width gap" (Sy.isZeroWidthSpan gapSpan)
    , testCase "non-contiguous children including lexical nodes never throw" $ do
        let t2 = tok { Sy.uidTK=Sy.TokId 1, Sy.spanTK=Sy.Span 8 12 2 3 }
            l1 = Sy.LeafST (Sy.NodeId 1) Sy.ProperN Mp.empty sp (Sy.TokId 0) Nothing tok
            l2 = Sy.LeafST (Sy.NodeId 2) Sy.ProperN Mp.empty (Sy.spanTK t2) (Sy.TokId 1) Nothing t2
            n = Sy.BranchST (Sy.NodeId 3) Sy.NP Mp.empty (Sy.Span 0 12 0 3) 0 (Sy.TokId 0) Nothing [l1,l2]
            errs = Va.validateTree (Va.defaultValidateCfg { Va.requireContiguousChildrenCfg=True }) n
        case errs of
          Left xs -> assertBool "reports non-contiguity" (any isNonContiguous xs)
          Right () -> assertFailure "non-contiguous tree accepted"
    , QC.testProperty "span hull contains all generated ordered spans" $ \(QC.NonNegative a) (QC.NonNegative b) ->
        let x = fromIntegral (a `mod` (1000::Int)); y=fromIntegral (b `mod` (1000::Int)); s1=Sy.Span x (x+1) 0 1; s2=Sy.Span y (y+1) 1 2
        in case Sy.spanHull [s1,s2] of
             Just h -> Sy.spanContains h s1 && Sy.spanContains h s2
             Nothing -> False
  , testCase "QI-013: Earley preserves constituent identities" $ do
    let
      txt0 = "John saw Mary"
      parseCfg0 = Ea.defaultParseCfg { Ea.maxStepsPC = Just 20000 }
    case Tk.tokenizeDocEither Tk.defaultTokenizeCfg txt0 of
      Left errs0 ->
        assertFailure (show errs0)

      Right [tokens0] ->
        case Ea.parseSentResult
              parseCfg0
              Gr.defaultGrammar
              Lx.defaultLexicon
              tokens0 of

          Left err0 ->
            assertFailure (show err0)

          Right result0 -> do
            let
              forest0 = Ea.forestPR result0

              expected0 =
                St.fromList (map Sy.uidTK tokens0)

              observed0 =
                St.fromList
                  [ Sy.uidTK token0
                  | Sy.LeafPN { Sy.tokLPN = token0 }
                      <- Fo.reachableNodes forest0
                  ]

            Fo.validateForest forest0 @?= Right ()

            assertBool
              "Forest must contain more than the synthetic root"
              (Mp.size (Sy.nodesPF forest0) > 1)

            assertEqual
              "All source token identities must survive parsing"
              expected0
              observed0

            case Mp.lookup
                  (Sy.rootPF forest0)
                  (Sy.nodesPF forest0) of

              Just Sy.BranchPN { Sy.altsBPN = alts0 } -> do
                assertBool
                  "Root must contain alternatives"
                  (not (null alts0))

                assertBool
                  "Root cannot reference itself"
                  (all
                    (notElem (Sy.rootPF forest0)
                      . Sy.childrenPA)
                    alts0)

              _ -> assertFailure "Synthetic root is missing or not a branch"
      Right _ -> assertFailure "Expected exactly one sentence"
    ]
  , testGroup "workbench pipeline"
    [ testCase "document-global IDs and sentence-local token spans" $ do
        let txt = "John saw Mary. Alice walks."
        case Tk.tokenizeDocEither Tk.defaultTokenizeCfg txt of
          Left err -> assertFailure (show err)
          Right ts -> sourceInvariants txt (Tk.segmentText txt) ts @?= Right ()
    , testCase "source alignment uses code points with non-BMP characters" $ do
        let txt = "John saw Mary 😀."
        case Tk.tokenizeDocEither Tk.defaultTokenizeCfg txt of
          Left err -> assertFailure (show err)
          Right ts -> sourceInvariants txt (Tk.segmentText txt) ts @?= Right ()
    , testCase "invalid source alignment is not accepted" $
        sourceInvariants "John" [Tk.TextSpan 0 4 "Mary"] [[tok]] @?=
          Left "Sentence segmentation or token-to-source alignment is inconsistent"
    , testCase "stage distinguishes lazy exception from success" $ do
        (_,obs) <- observeStage "fixture" toJSON (Right ([1,error "deliberate lazy exception"]::[Int]))
        statusSO obs @?= ExceptionSS
    , testCase "stage distinguishes rejection from exception" $ do
        (_,obs) <- observeStage "fixture" toJSON (Left "expected rejection" :: Either T.Text Int)
        statusSO obs @?= RejectedSS
    , testCase "unsupported Arabic must not be processed by English engine" $ do
        v <- analyseText "ar-MSA" PreservePunctuationAC "كتب الطالب التقرير"
        codes <- expectCodes v
        lookup "segmentation" codes @?= Just "unsupported"
        lookup "parsing" codes @?= Just "skipped"
    , testCase "multiple sentences preserve tokenisation, skip parsing" $ do
        v <- analyseText "en" PreservePunctuationAC "John saw Mary. Alice walks."
        codes <- expectCodes v
        lookup "tokenisation" codes @?= Just "succeeded"
        lookup "parsing" codes @?= Just "skipped"
    , testCase "English controlled sentence exercises actual engine" $ do
        v <- analyseText "en" PreservePunctuationAC "John saw Mary"
        codes <- expectCodes v
        lookup "tokenisation" codes @?= Just "succeeded"
        lookup "representation" codes @?= Just "succeeded"
        lookup "lexicalisation" codes @?= Just "succeeded"
        lookup "parsing" codes @?= Just "succeeded"
        lookup "forest-validation" codes @?= Just "succeeded"
        lookup "raw-tree" codes @?= Just "succeeded"
        lookup "normalisation" codes @?= Just "succeeded"
        -- Validator is an independent diagnostic; rejection is not hidden.
        assertBool "validation returns a typed outcome" (lookup "validation" codes `elem` [Just "succeeded",Just "rejected"])
    ]

  ]
 where
  isNonContiguous (Va.NonContiguousChildrenVE _ _) = True
  isNonContiguous _ = False
