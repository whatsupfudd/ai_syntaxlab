-- Controlled, non-nullable CFG experiments; not an English grammar.
module SyntaxLab.Earley.Fixtures where

import Data.Int (Int32)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Syntax.Types as Sy
import qualified Syntax.Grammar as Gr
import qualified Syntax.Lexicon as Lx

-- Distinguish a lexical category from a phrasal category even when names agree.
data Symbol = Terminal Sy.Cat | Nonterminal Sy.Cat deriving (Eq, Ord, Show)
data Production = Production {
    lhsPR :: Sy.Cat
  , rhsPR :: [Symbol]
  , headIxPR :: Int
  } deriving (Eq, Ord, Show)
data Fixture = Fixture {
    codeFX :: Text
  , labelFX :: Text
  , rulesFX :: [Production]
  , entriesFX :: [(Text,Sy.Cat)]
  } deriving (Eq, Show)

fixtures :: [Fixture]
fixtures =
  [ Fixture "binary" "Exact two-token recognition" [p Sy.S [t Sy.N,t Sy.V] 1] ab
  , Fixture "left" "Left recursion" [p Sy.S [n Sy.S,t Sy.N] 0,p Sy.S [t Sy.N] 0] ab
  , Fixture "right" "Right recursion" [p Sy.S [t Sy.N,n Sy.S] 1,p Sy.S [t Sy.N] 0] ab
  , Fixture "catalan" "Ambiguous binary branching" [p Sy.S [n Sy.S,n Sy.S] 0,p Sy.S [t Sy.N] 0] ab
  , Fixture "lexical" "Two lexical hypotheses, same surface" [p Sy.S [t Sy.N] 0,p Sy.S [t Sy.V] 0] (("a",Sy.V):ab)
  , Fixture "unary" "Unary chain and ternary production" [p Sy.S [n Sy.NP,t Sy.V,n Sy.NP] 1,p Sy.NP [n Sy.NBar] 0,p Sy.NBar [t Sy.N] 0] ab
  , Fixture "root-kind" "Lexical start-category is not a phrasal root" [p Sy.S [t Sy.N,t Sy.V] 1] (("a",Sy.S):ab)
  , Fixture "late" "Shared constituent and alternative propagation"
      [p Sy.S [n Sy.NP,n Sy.VP] 1,p Sy.NP [t Sy.N] 0,p Sy.NP [n Sy.NBar] 0,p Sy.NBar [t Sy.N] 0,p Sy.VP [t Sy.V] 0] ab
  ]
  where
    p = Production
    t = Terminal
    n = Nonterminal
    ab = [("a",Sy.N),("b",Sy.V)]

findFixture :: Text -> Maybe Fixture
findFixture code = case filter ((==code) . codeFX) fixtures of
  f:_ -> Just f
  [] -> Nothing

maxTokens :: Int
maxTokens = 7

-- Only symbolic input: do not exercise tokeniser, POS heuristics or fallbacks here.
inputWords :: Text -> Maybe [Text]
inputWords txt
  | T.length txt > 64 = Nothing
  | length ws > maxTokens = Nothing
  | all (`elem` ["a","b","x"]) ws = Just ws
  | otherwise = Nothing
  where ws = T.words txt

mkTokens :: [Text] -> [Sy.Token]
mkTokens = zipWith mk [0..]
  where
    mk i w = Sy.Token (Sy.TokId i) (Sy.SentId 0) w w Sy.UnknownPos mempty
      (Sy.Span (2*i) (2*i+1) i (i+1))

controlledLexicon :: [(Text,Sy.Cat,Sy.FeatMap)] -> Lx.Lexicon
controlledLexicon entries = Lx.mkLexicon cfg
  [Lx.LexEntry (Lx.SurfaceLT w) c fs Nothing Nothing [Lx.DomainLexiconLS "SYN-QA-05"] | (w,c,fs) <- entries]
  where cfg = Lx.defaultLexiconCfg {
            Lx.useLemmaLookupLCFG = False
          , Lx.caseFoldLookupLCFG = False
          , Lx.mergeTokenFeatsLCFG = False
          , Lx.injectLemmaFeatLCFG = False
          , Lx.allowPosFallbackLCFG = False
          , Lx.allowShapeFallbackLCFG = False
          , Lx.allowUnknownFallbackLCFG = False
          , Lx.emitMultiwordMatchesLCFG = False }

lexicon :: Fixture -> Lx.Lexicon
lexicon f = controlledLexicon [(w,c,mempty) | (w,c) <- f.entriesFX]

nativeRules :: Fixture -> [Gr.Rule]
nativeRules f = zipWith mk [1..] f.rulesFX
  where
    mk :: Int32 -> Production -> Gr.Rule
    mk i (Production c syms h) = Gr.Rule (Gr.RuleId i) (f.codeFX <> "-" <> T.pack (show i)) c mempty
      (map (\s -> Gr.RuleSym (case s of Terminal k -> Gr.LexCatSG k; Nonterminal k -> Gr.NonTermSG k) mempty) syms)
      h Nothing Nothing
