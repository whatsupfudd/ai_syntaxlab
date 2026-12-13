-- Independent representation checks before bounded structural expansion.
module SyntaxLab.Earley.Forest (inspectForest) where

import Control.Monad (unless, when, forM_)
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import Data.Text (Text)
import qualified Data.Text as T
import qualified Syntax.Types as Sy
import qualified Syntax.Parse.Forest as Fo
import SyntaxLab.Earley.Oracle (Tree(..))

require :: Bool -> Text -> Either Text ()
require cond msg = unless cond (Left msg)

inspectForest :: [Sy.Token] -> Sy.PackedForest -> Either Text (St.Set Tree)
inspectForest toks forest = do
  let nodes = Sy.nodesPF forest
      root = Sy.rootPF forest
      source = Mp.fromList [(Sy.uidTK t,t) | t <- toks]
      alts = [Sy.uidPA a | Sy.BranchPN {Sy.altsBPN=as} <- Mp.elems nodes, a <- as]
      spanOf node = case node of
        Sy.LeafPN {Sy.tokLPN=t} -> Sy.spanTK t
        Sy.BranchPN {Sy.spanBPN=s} -> s
      get uid = maybe (Left ("Missing node " <> T.pack (show uid))) Right (Mp.lookup uid nodes)
  either (Left . T.pack . show) Right (Fo.validateForest forest)
  require (St.fromList (Fo.reachableNodeIds forest) == Mp.keysSet nodes) "Unreachable materialised nodes"
  require (length alts == St.size (St.fromList alts)) "Duplicate alternative IDs"
  forM_ (Mp.toList nodes) $ \(uid,node) -> case node of
    Sy.LeafPN {Sy.uidLPN=key,Sy.tokLPN=t} -> do
      require (uid==key) "Leaf key/identity mismatch"
      require (Mp.lookup (Sy.uidTK t) source == Just t) "Leaf differs from input token"
    Sy.BranchPN {Sy.uidBPN=key,Sy.spanBPN=sp,Sy.altsBPN=as} -> do
      require (uid==key) "Branch key/identity mismatch"
      forM_ as $ \a -> do
        cs <- traverse get (Sy.childrenPA a)
        let spans = map spanOf cs
        require (Sy.spanHull spans == Just sp) "Branch span differs from child hull"
        require (and (zipWith (\l r -> Sy.tokEndSP l == Sy.tokStartSP r) spans (drop 1 spans))) "Children are not contiguous and ordered"
  rootNode <- get root
  case rootNode of
    Sy.BranchPN {Sy.catBPN=Sy.RootCat,Sy.spanBPN=sp,Sy.altsBPN=as} -> do
      require (Sy.spanHull (map Sy.spanTK toks) == Just sp) "Root is not full input span"
      require (all (\a -> Sy.headChildIxPA a==0 && length (Sy.childrenPA a)==1) as) "Invalid synthetic root alternatives"
      -- Full enumeration only for <=7 tokens and fixed grammars. Bound even a defective forest.
      let expand uid = case Mp.lookup uid nodes of
            Just Sy.LeafPN {Sy.catLPN=c,Sy.tokLPN=t} -> [Leaf c (fromIntegral (Sy.tokStartSP (Sy.spanTK t)))]
            Just Sy.BranchPN {Sy.catBPN=c,Sy.altsBPN=xs} ->
              [Branch c (Sy.headChildIxPA a) ch | a <- xs, ch <- sequence (map expand (Sy.childrenPA a))]
            Nothing -> [] -- unreachable after checks
          trees = take 4097 [tree | a <- as, uid <- Sy.childrenPA a, tree <- expand uid]
      when (length trees > 4096) (Left "Expansion budget exceeded")
      pure (St.fromList trees)
    _ -> Left "Synthetic root missing or not RootCat"
