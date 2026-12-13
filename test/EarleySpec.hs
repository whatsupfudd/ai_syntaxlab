module EarleySpec (tests,extendedTests) where

import Control.Monad (forM_)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import Test.Tasty
import Test.Tasty.HUnit
import qualified Test.Tasty.QuickCheck as QC
import qualified Syntax.Types as Sy
import qualified Syntax.Grammar as Gr
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Parse.Forest as Fo
import SyntaxLab.Earley.Fixtures
import SyntaxLab.Earley.Oracle
import SyntaxLab.Earley.Engine
import SyntaxLab.Earley.Forest

fixture :: Text -> Fixture
fixture code = maybe (error ("Unknown test fixture "<>T.unpack code)) id (findFixture code)

check :: Text -> [Text] -> Int -> Assertion
check code ws expected = do
  let f = fixture code
  St.size (deriveTrees f ws) @?= expected
  p <- runProbe f ws 200000
  assertEqual (show p) "matched" (statusPB p)
  observedPB p @?= Just (fromIntegral expected)
  missingPB p @?= Just 0
  extraPB p @?= Just 0

nativeParse :: Fixture -> [Text] -> Ea.ParseCfg -> Either Text Ea.ParseResult
nativeParse f ws cfg = do
  g <- either (Left . T.pack . show) Right (Gr.mkGrammar (nativeRules f))
  either (Left . T.pack . show) Right (Ea.parseSentResult cfg g (lexicon f) (mkTokens ws))

cfg0 :: Ea.ParseCfg
cfg0 = Ea.defaultParseCfg {Ea.startCatsPC=[Sy.S],Ea.maxStepsPC=Just 200000}

-- This grammar independently specifies singular/plural equality, not English.
featureTest :: Assertion
featureTest = do
  let variable = Gr.varFeatVal "n"
      fs v = Mp.singleton Sy.NumberFK v
      rule = Gr.Rule (Gr.RuleId 1) "agreement" Sy.S mempty
        [Gr.RuleSym (Gr.LexCatSG Sy.N) (fs variable),Gr.RuleSym (Gr.LexCatSG Sy.V) (fs variable)] 1 Nothing Nothing
      lx = controlledLexicon [("a",Sy.N,fs (Sy.AtomF "sg")),("b",Sy.V,fs (Sy.AtomF "sg")),("x",Sy.V,fs (Sy.AtomF "pl"))]
  case Gr.mkGrammar [rule] of
    Left err -> assertFailure (show err)
    Right g -> do
      case Ea.parseSentResult cfg0 g lx (mkTokens ["a","b"]) of
        Left err -> assertFailure (show err)
        Right r -> Fo.validateForest (Ea.forestPR r) @?= Right ()
      case Ea.parseSentResult cfg0 g lx (mkTokens ["a","x"]) of
        Left (Ea.NoCompleteParsePE _) -> pure ()
        other -> assertFailure ("Expected agreement rejection; got "<>show other)

unsupportedTest :: Assertion
unsupportedTest = do
  let lx = lexicon (fixture "binary")
      rule sym = Gr.Rule (Gr.RuleId 1) "unsupported" Sy.S mempty [Gr.RuleSym sym mempty] 0 Nothing Nothing
      attempt sym = case Gr.mkGrammar [rule sym] of
        Left err -> assertFailure (show err) >> pure Nothing
        Right g -> pure (Just (Ea.parseSentResult cfg0 g lx (mkTokens ["a"])))
  ep <- attempt Gr.EpsilonSG
  case ep of
    Just (Left (Ea.UnsupportedEpsilonSymbolPE _ _)) -> pure ()
    _ -> assertFailure ("Wrong epsilon disposition: "<>show ep)
  gp <- attempt (Gr.GapSG Sy.TraceNP)
  case gp of
    Just (Left (Ea.UnsupportedGapSymbolPE _ _ _)) -> pure ()
    _ -> assertFailure ("Wrong gap disposition: "<>show gp)

tests :: TestTree
tests = testGroup "SYN-QA-05 Earley"
  [ testCase "binary positive and negatives" $ do
      check "binary" ["a","b"] 1
      check "binary" ["b","a"] 0
      check "binary" ["a"] 0
      check "binary" ["a","b","a"] 0
      check "binary" ["a","x"] 0
      check "binary" [] 0
  , testCase "left and right recursion" $ forM_ [1..7] $ \k -> do
      check "left" (replicate k "a") 1
      check "right" (replicate k "a") 1
  , testCase "Catalan independent closed-form checkpoints" $
      forM_ (zip [1..7] [1,1,2,5,14,42,132]) $ \(k,n) -> check "catalan" (replicate k "a") n
  , testCase "lexical alternatives, unary chain, late alternatives" $ do
      check "lexical" ["a"] 2
      check "lexical" ["b"] 1
      check "unary" ["a","b","a"] 1
      check "late" ["a","b"] 2
  , testCase "QI-014: lexical start-category must not become a root" $ do
      check "root-kind" ["a"] 0
      check "root-kind" ["a","b"] 1
      case nativeParse (fixture "root-kind") ["a","a"] (cfg0 {Ea.allowPartialRootsPC=True}) of
        Left err -> assertBool (T.unpack err) ("NoCompleteParsePE" `T.isPrefixOf` err)
        Right r -> assertFailure ("Unexpected lexical prefix root: "<>show r)
  , testCase "partial-root mode is explicit and prefers the longest prefix" $ do
      case nativeParse (fixture "binary") ["a","b","a"] (cfg0 {Ea.allowPartialRootsPC=True}) of
        Left err -> assertFailure (T.unpack err)
        Right r -> do
          let forest=Ea.forestPR r
          Fo.validateForest forest @?= Right ()
          case Mp.lookup (Sy.rootPF forest) (Sy.nodesPF forest) of
            Just Sy.BranchPN {Sy.spanBPN=sp} -> Sy.tokEndSP sp @?= 2
            _ -> assertFailure "Missing partial root"
  , testCase "feature binding agreement" featureTest
  , testCase "epsilon and gap produce typed unsupported errors" unsupportedTest
  , testCase "step-limit distinct from negative recognition" $ do
      p <- runProbe (fixture "catalan") (replicate 7 "a") 1
      statusPB p @?= "resource-limit"
      observedPB p @?= Nothing
      expectedPB p @?= Just 132
  , testCase "trace toggle preserves materialised result" $ do
      let f = fixture "catalan"; ws = replicate 4 "a"
      case (nativeParse f ws cfg0,nativeParse f ws (cfg0 {Ea.keepTracePC=True})) of
        (Right a,Right b) -> do
          Ea.forestPR a @?= Ea.forestPR b
          Ea.itemCountPR a @?= Ea.itemCountPR b
          Ea.tracePR a @?= []
          assertBool "trace enabled" (not (null (Ea.tracePR b)))
        other -> assertFailure (show other)
  , testCase "malformed cyclic forest rejected independently of reconstruction" $ do
      let uid=Sy.NodeId 0; sp=Sy.Span 0 1 0 1
          forest=Sy.PackedForest uid (Mp.singleton uid (Sy.BranchPN uid Sy.RootCat mempty Nothing sp [Sy.PackedAlt (Sy.AltId 0) 0 [uid]]))
      case inspectForest (mkTokens ["a"]) forest of
        Left _ -> pure ()
        Right _ -> assertFailure "Cyclic forest accepted"
  , testCase "rule reordering preserves canonical derivations" $ do
      let f=fixture "late"; ws=["a","b"]; rev=f {rulesFX=reverse (rulesFX f)}
      check "late" ws 2
      p <- runProbe rev ws 200000
      statusPB p @?= "matched"
      observedPB p @?= Just 2
  , QC.testProperty "bounded differential CFG sample" $
      QC.forAll (QC.elements fixtures) $ \f ->
      QC.forAll (QC.chooseInt (0,5) >>= \n -> QC.vectorOf n (QC.elements ["a","b","x"])) $ \ws ->
      QC.ioProperty $ do
        p <- runProbe f ws 200000
        pure (QC.counterexample (show (codeFX f,ws,p)) (statusPB p=="matched"))
  ]

-- Exhaustive deterministic matrix, separate from the default fast profile.
-- 8 grammars * (1 + 2 + 4 + 8 + 16) sequences = 248 experiments.
extendedTests :: TestTree
extendedTests = testGroup "SYN-QA-05 Extended"
  [ testCase (T.unpack (codeFX f)) $ forM_ inputs $ \ws -> do
      p <- runProbe f ws 200000
      assertEqual (show (ws,p)) "matched" (statusPB p)
  | f <- fixtures ]
  where inputs = concat [sequence (replicate n ["a","b"]) | n <- [0..4]]
