module ForestSpec (tests,extendedTests) where
import Test.Tasty
import Test.Tasty.HUnit
import qualified Test.Tasty.QuickCheck as QC
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import qualified Data.Text as T
import qualified Syntax.Types as Sy
import qualified Syntax.Parse.Forest as Fo
import qualified Syntax.Parse.Earley as Ea
import qualified Syntax.Grammar as Gr
import qualified SyntaxLab.Earley.Fixtures as Fx
import SyntaxLab.Forest.Inspect
import SyntaxLab.Forest.Engine

-- Deliberate graph-only case: shared child occurs twice, so occurrence count
-- is 2*2=4, while a globally consistent assignment has two choices.
-- It is NOT a valid positive-span linguistic forest.
sharedGraph :: Sy.PackedForest
sharedGraph = Sy.PackedForest (Sy.NodeId 0) (Mp.fromList [(Sy.NodeId 0,root),(Sy.NodeId 1,branch),(Sy.NodeId 2,leaf Sy.N 2),(Sy.NodeId 3,leaf Sy.V 3)])
  where
    sp = Sy.Span 0 1 0 1
    tok = Sy.Token (Sy.TokId 0) (Sy.SentId 0) "a" "a" Sy.UnknownPos mempty sp
    leaf cat i = Sy.LeafPN (Sy.NodeId i) cat mempty Nothing tok
    alt i cs = Sy.PackedAlt (Sy.AltId i) 0 (map Sy.NodeId cs)
    branch = Sy.BranchPN (Sy.NodeId 1) Sy.S mempty Nothing sp [alt 1 [2],alt 2 [3]]
    root = Sy.BranchPN (Sy.NodeId 0) Sy.RootCat mempty Nothing sp [alt 0 [1,1]]

withForest :: T.Text -> [T.Text] -> (Sy.PackedForest -> Assertion) -> Assertion
withForest code ws action = case Fx.findFixture code of
  Nothing -> assertFailure "Missing fixture"
  Just fx -> case Gr.mkGrammar (Fx.nativeRules fx) of
    Left e -> assertFailure (show e)
    Right grammar -> case Ea.parseSentResult (Ea.defaultParseCfg {Ea.startCatsPC=[Sy.S],Ea.maxStepsPC=Just 200000}) grammar (Fx.lexicon fx) (Fx.mkTokens ws) of
      Left e -> assertFailure (show e)
      Right pr -> action (Ea.forestPR pr)

assertLeft :: Show a => Either T.Text a -> Assertion
assertLeft (Left _) = pure ()
assertLeft (Right x) = assertFailure ("Expected rejection, got "<>show x)

expectRight :: Either T.Text a -> IO a
expectRight (Right a) = pure a
expectRight (Left e) = assertFailure (T.unpack e) >> fail (T.unpack e)

-- Keep the previous oracle comparison and production enumeration as distinct
-- tests; Fo.rootChoices is used only on small, already validated forests.
tests :: TestTree
tests = testGroup "SYN-QA-06 Forest"
  [ testCase "shared DAG semantics distinguish occurrence and assignment counts" $ do
      qualifyGraph sharedGraph @?= Right ()
      occurrenceCount 100 sharedGraph @?= Right 4
      r <- expectRight (choicesBounded 10 100 16 sharedGraph)
      countCR r @?= 2
      stopCR r @?= ExhaustedCS
      St.fromList (samplesCR r) @?= St.fromList (Fo.rootChoices sharedGraph)
      assertLeft (qualifySource (Fx.mkTokens ["a"]) sharedGraph)
  , testCase "strict selection rejects missing, negative, invalid and extraneous choices" $ do
      let choices = Mp.fromList [(Sy.NodeId 0,0),(Sy.NodeId 1,1)]
      validateChoice sharedGraph choices @?= Right ()
      assertLeft (validateChoice sharedGraph (Mp.delete (Sy.NodeId 1) choices))
      assertLeft (validateChoice sharedGraph (Mp.insert (Sy.NodeId 1) (-1) choices))
      assertLeft (validateChoice sharedGraph (Mp.insert (Sy.NodeId 1) 2 choices))
      assertLeft (validateChoice sharedGraph (Mp.insert (Sy.NodeId 2) 0 choices))
  , testCase "malformed graph: cycle" $ do
      let f = sharedGraph {Sy.nodesPF=Mp.adjust (\n -> case n of Sy.BranchPN {} -> n {Sy.altsBPN=[Sy.PackedAlt (Sy.AltId 0) 0 [Sy.NodeId 0]]}; _ -> n) (Sy.NodeId 0) (Sy.nodesPF sharedGraph)}
      assertLeft (qualifyGraph f)
      assertLeft (occurrenceCount 10 f)
      assertLeft (choicesBounded 10 100 2 f)
  , testCase "malformed graph: missing child" $ do
      assertLeft (qualifyGraph (sharedGraph {Sy.nodesPF=Mp.delete (Sy.NodeId 2) (Sy.nodesPF sharedGraph)}))
  , testCase "malformed graph: key mismatch" $ do
      let f = sharedGraph {Sy.nodesPF=Mp.adjust (\n -> case n of Sy.LeafPN {} -> n {Sy.uidLPN=Sy.NodeId 9}; _ -> n) (Sy.NodeId 2) (Sy.nodesPF sharedGraph)}
      assertLeft (qualifyGraph f)
  , testCase "malformed graph: duplicate alternative IDs" $ do
      let f = sharedGraph {Sy.nodesPF=Mp.adjust (\n -> case n of Sy.BranchPN {} -> n {Sy.altsBPN=[Sy.PackedAlt (Sy.AltId 0) 0 [Sy.NodeId 2],Sy.PackedAlt (Sy.AltId 2) 0 [Sy.NodeId 3]]}; _ -> n) (Sy.NodeId 1) (Sy.nodesPF sharedGraph)}
      assertLeft (qualifyGraph f)
  , testCase "malformed graph: unreachable materialised node" $ do
      case Mp.lookup (Sy.NodeId 2) (Sy.nodesPF sharedGraph) of
        Just n@Sy.LeafPN {} -> assertLeft (qualifyGraph (sharedGraph {Sy.nodesPF=Mp.insert (Sy.NodeId 9) (n {Sy.uidLPN=Sy.NodeId 9}) (Sy.nodesPF sharedGraph)}))
        _ -> assertFailure "Fixture missing leaf"
  , testCase "builder interns repeated leaves and alternatives" $ do
      case Fx.mkTokens ["a"] of
        [t] -> do
          let seed=Fo.PackedLeafSeed Sy.N mempty Nothing t
              (u,b1)=Fo.internLeaf seed Fo.emptyForestBuilder
              (u2,b2)=Fo.internLeaf seed b1
              bs=Fo.PackedBranchSeed Sy.S mempty Nothing (Sy.spanTK t) 0 [u]
          u @?= u2
          Fo.builderNodeCount b2 @?= 1
          case (do
            (v,b3) <- Fo.internBranchAlt bs b2
            (v2,b4) <- Fo.internBranchAlt bs b3
            pure (v,v2,b4)) of
            Left e -> assertFailure (show e)
            Right (v,v2,b4) -> do
              v @?= v2
              Fo.builderAltCount b4 @?= 1
              case Fo.finalizeForest v b4 of
                Left e -> assertFailure (show e)
                Right f -> qualifyGraph f @?= Right ()
        _ -> assertFailure "Expected single token"
  , testCase "Catalan exact, bounded and fuel stop" $ withForest "catalan" (replicate 4 "a") $ \f -> do
      qualifySource (Fx.mkTokens (replicate 4 "a")) f @?= Right ()
      occurrenceCount 100 f @?= Right 5
      occurrenceCount 2 f @?= Right 3
      r <- expectRight (choicesBounded 10 10000 16 f)
      countCR r @?= 5
      stopCR r @?= ExhaustedCS
      St.fromList (samplesCR r) @?= St.fromList (Fo.rootChoices f)
      Fo.analysisCountBounded 5 f @?= Just 5
      Fo.analysisCountBounded 4 f @?= Nothing
      limited <- expectRight (choicesBounded 2 10000 1 f)
      countCR limited @?= 3
      stopCR limited @?= CountLimitCS
      length (samplesCR limited) @?= 1
      fuelled <- expectRight (choicesBounded 10 1 16 f)
      stopCR fuelled @?= WorkLimitCS
      workCR fuelled @?= 1
  , testCase "English capture reports actual result without fallback grammar" $ do
      c <- runCapture (Request "english-preserve" "John saw Mary" 32)
      assertEqual (T.unpack (detailCP c)) "captured" (statusCP c)
  , testCase "Negative recognition and invalid input remain separate" $ do
      statusCP (capture (Request "binary" "b a" 32)) @?= "rejected"
      statusCP (capture (Request "binary" "not-symbolic" 32)) @?= "input-limit"
  , QC.testProperty "Catalan reference count and production choice agreement (1..6)" $ QC.forAll (QC.chooseInt (1,6)) $ \n ->
      case capture (Request "catalan" (T.unwords (replicate n "a")) 4096) of
        Capture "captured" _ (Just (f,_,occ,r)) _ ->
          let expected = [1,1,2,5,14,42] !! (n-1)
          in QC.counterexample (show r) (occ == expected && stopCR r == ExhaustedCS && fromIntegral (countCR r)==expected && Fo.analysisCount f==expected)
        c -> QC.counterexample (show c) False
  ]

extendedTests :: TestTree
extendedTests = testGroup "SYN-QA-06 Extended"
  [ testCase "Catalan larger stress cap without unbounded enumeration" $ do
      c <- runCapture (Request "catalan" (T.unwords (replicate 9 "a")) 16)
      case payloadCP c of
        Just (_,_,occ,r) -> do
          occ @?= 1430
          stopCR r @?= CountLimitCS
          countCR r @?= 17
          length (samplesCR r) @?= 16
        Nothing -> assertFailure (show c)
  ]
