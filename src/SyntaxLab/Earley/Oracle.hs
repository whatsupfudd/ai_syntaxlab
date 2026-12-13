-- Independent exhaustive span-split oracle for the fixed fixture grammar DSL.
-- No dependency on Earley, grammar unification, lexicon lookup or forest APIs.
module SyntaxLab.Earley.Oracle (Tree(..), deriveTrees) where

import qualified Data.Set as St
import Data.Text (Text)
import qualified Syntax.Types as Sy
import SyntaxLab.Earley.Fixtures

-- Canonical identity ignores allocated node/rule IDs, preserves lexical category,
-- token position, phrasal category, head position and ordered children.
data Tree = Leaf Sy.Cat Int | Branch Sy.Cat Int [Tree]
  deriving (Eq, Ord, Show)

deriveTrees :: Fixture -> [Text] -> St.Set Tree
deriveTrees f ws = St.fromList (derive St.empty (Nonterminal Sy.S) 0 (length ws))
  where
    derive path sym lo hi
      | lo >= hi = []
      | St.member (sym,lo,hi) path = []
      | otherwise = case sym of
          Terminal c -> [Leaf c lo | hi == lo+1, w <- take 1 (drop lo ws), (w,c) `elem` f.entriesFX]
          Nonterminal c ->
            [ Branch c r.headIxPR children
            | r <- f.rulesFX, r.lhsPR == c
            , bounds <- partitions (length r.rhsPR) lo hi
            , children <- sequence [derive path1 s a b | (s,(a,b)) <- zip r.rhsPR bounds] ]
      where path1 = St.insert (sym,lo,hi) path
    partitions 0 lo hi = [[] | lo == hi]
    partitions k lo hi = [(lo,mid):rest | mid <- [lo+1..hi-k+1], rest <- partitions (k-1) mid hi]
