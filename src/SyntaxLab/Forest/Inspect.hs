-- Graph qualification and bounded, globally consistent choice traversal.
module SyntaxLab.Forest.Inspect where

import Control.Monad (unless, forM_)
import Control.Monad.State.Strict (State, evalState, gets, modify')
import qualified Data.Map.Strict as Mp
import qualified Data.Set as St
import Data.Text (Text)
import qualified Data.Text as T
import qualified Syntax.Types as Sy
import qualified Syntax.Parse.Forest as Fo

require :: Bool -> Text -> Either Text ()
require ok msg = unless ok (Left msg)

nodeId :: Sy.PackedNode -> Sy.NodeId
nodeId Sy.LeafPN {Sy.uidLPN=u} = u
nodeId Sy.BranchPN {Sy.uidBPN=u} = u

nodeCat :: Sy.PackedNode -> Sy.Cat
nodeCat Sy.LeafPN {Sy.catLPN=c} = c
nodeCat Sy.BranchPN {Sy.catBPN=c} = c

nodeSpan :: Sy.PackedNode -> Sy.Span
nodeSpan Sy.LeafPN {Sy.tokLPN=t} = Sy.spanTK t
nodeSpan Sy.BranchPN {Sy.spanBPN=s} = s

nodeAlts :: Sy.PackedNode -> [Sy.PackedAlt]
nodeAlts Sy.LeafPN {} = []
nodeAlts Sy.BranchPN {Sy.altsBPN=as} = as

showT :: Show a => a -> Text
showT = T.pack . show

-- All nodes must be reachable; duplicate structural alternatives with distinct
-- IDs are reported, not silently merged (rule provenance is not retained by v1).
qualifyGraph :: Sy.PackedForest -> Either Text ()
qualifyGraph f = do
  let ns = Sy.nodesPF f
      as = concatMap nodeAlts (Mp.elems ns)
      ids = map Sy.uidPA as
  require (Mp.size ns <= 512) "Node capacity exceeded"
  require (length as <= 4096 && sum (map (length . Sy.childrenPA) as) <= 8192) "Edge/alternative capacity exceeded"
  either (Left . showT) Right (Fo.validateForest f)
  require (Mp.keysSet ns == St.fromList (Fo.reachableNodeIds f)) "Unreachable nodes"
  require (length ids == St.size (St.fromList ids)) "Duplicate alternative identity"
  forM_ (Mp.toList ns) $ \(u,n) -> do
    require (u == nodeId n) "Node map key differs from node identity"
    let Sy.NodeId i = u
    require (i >= 0) "Negative node identity"
  require (all (\(Sy.AltId i) -> i >= 0) ids) "Negative alternative identity"

qualifySource :: [Sy.Token] -> Sy.PackedForest -> Either Text ()
qualifySource ts f = do
  qualifyGraph f
  let ns = Sy.nodesPF f
      source = Mp.fromList [(Sy.uidTK t,t) | t <- ts]
      lookupN u = maybe (Left ("Missing node " <> showT u)) Right (Mp.lookup u ns)
      positive s = Sy.tokStartSP s < Sy.tokEndSP s && Sy.charStartSP s < Sy.charEndSP s
      ordered l r = Sy.tokEndSP l == Sy.tokStartSP r && Sy.charEndSP l <= Sy.charStartSP r
  require (not (null ts) && Mp.size source == length ts) "Empty or duplicate source tokens"
  require (all (positive . Sy.spanTK) ts && and (zipWith ordered (map Sy.spanTK ts) (drop 1 (map Sy.spanTK ts)))) "Invalid source spans"
  forM_ (Mp.elems ns) $ \n -> do
    require (positive (nodeSpan n)) "Nonpositive node span"
    case n of
      Sy.LeafPN {Sy.tokLPN=t} -> require (Mp.lookup (Sy.uidTK t) source == Just t) "Leaf differs from pinned token"
      Sy.BranchPN {Sy.spanBPN=s,Sy.altsBPN=as} -> forM_ as $ \a -> do
        spans <- map nodeSpan <$> traverse lookupN (Sy.childrenPA a)
        require (Sy.spanHull spans == Just s) "Branch span differs from child hull"
        require (and (zipWith ordered spans (drop 1 spans))) "Noncontiguous or overlapping children"
  root <- lookupN (Sy.rootPF f)
  case root of
    Sy.BranchPN {Sy.catBPN=Sy.RootCat,Sy.altsBPN=as} -> do
      require (Sy.spanHull (map Sy.spanTK ts) == Just (nodeSpan root)) "Root does not cover input"
      require (all (\a -> Sy.headChildIxPA a == 0 && length (Sy.childrenPA a)==1) as) "Invalid synthetic root"
    _ -> Left "Expected synthetic RootCat branch"
  require (St.fromList [Sy.uidTK t | Sy.LeafPN {Sy.tokLPN=t} <- Mp.elems ns] == Mp.keysSet source) "Source token coverage mismatch"

data GraphMetrics = GraphMetrics {
    nodesGM :: Int, leavesGM :: Int, altsGM :: Int, edgesGM :: Int,
    hotspotsGM :: Int, duplicateAltsGM :: Int, sharedGM :: Int
  } deriving (Eq,Show)

metrics :: Sy.PackedForest -> GraphMetrics
metrics f = GraphMetrics (length ns) (length [() | Sy.LeafPN {} <- ns]) (length as)
  (length edges) (length (filter ((>1) . length . nodeAlts) ns))
  (sum [length xs - St.size (St.fromList [(Sy.headChildIxPA a,Sy.childrenPA a) | a <- xs]) | n <- ns, let xs = nodeAlts n])
  (length (filter (>1) (Mp.elems (Mp.fromListWith (+) [(u,1::Int) | u <- edges]))))
  where ns = Mp.elems (Sy.nodesPF f); as = concatMap nodeAlts ns; edges = concatMap Sy.childrenPA as

-- Counts unfolded occurrences, NOT globally shared assignments. Saturate at cap+1.
-- The public entry point validates the graph before memoised DAG traversal.
occurrenceCount :: Integer -> Sy.PackedForest -> Either Text Integer
occurrenceCount cap f = do
  require (cap >= 0) "Negative occurrence count limit"
  qualifyGraph f
  pure (evalState (go (Sy.rootPF f)) Mp.empty)
  where
    sat = min (cap+1)
    go :: Sy.NodeId -> State (Mp.Map Sy.NodeId Integer) Integer
    go u = do
      cached <- gets (Mp.lookup u)
      case cached of
        Just n -> pure n
        Nothing -> do
          n <- case Mp.lookup u (Sy.nodesPF f) of
            Just Sy.LeafPN {} -> pure 1
            Just Sy.BranchPN {Sy.altsBPN=as} -> do
              counts <- traverse (\a -> foldl (\x y -> sat (x*y)) 1 <$> traverse go (Sy.childrenPA a)) as
              pure (foldl (\x y -> sat (x+y)) 0 counts)
            Nothing -> pure 0 -- prevalidated
          modify' (Mp.insert u n)
          pure n

data CountStop = ExhaustedCS | CountLimitCS | WorkLimitCS deriving (Eq,Show)
data ChoiceReport = ChoiceReport {
    countCR :: Int, stopCR :: CountStop, workCR :: Int, samplesCR :: [Sy.AltChoiceMap]
  } deriving (Eq,Show)

-- Visit only nodes reachable under the selected alternatives. Each branch is
-- assigned once, including shared DAG nodes. No cross-product materialisation.
-- Each DFS state consumes fuel, including repeated visits and completed maps.
-- Exhausted is the ONLY exact result; other counts are lower bounds.
choicesBounded :: Int -> Int -> Int -> Sy.PackedForest -> Either Text ChoiceReport
choicesBounded cap fuel sampleCap f = do
  require (cap >= 0 && fuel >= 0 && sampleCap >= 0) "Negative traversal budget"
  qualifyGraph f
  go 0 0 [] [([Sy.rootPF f],St.empty,Mp.empty)]
  where
    ns = Sy.nodesPF f
    done n stop work samples = Right (ChoiceReport n stop work (reverse samples))
    go work n samples [] = done n ExhaustedCS work samples
    go work n samples ((todo,seen,choice):rest)
      | n > cap = done n CountLimitCS work samples
      | work >= fuel = done n WorkLimitCS work samples
      | otherwise = case todo of
          [] -> go (work+1) (n+1) (if n < sampleCap then choice:samples else samples) rest
          u:us | St.member u seen -> go (work+1) n samples ((us,seen,choice):rest)
          u:us -> let seen1 = St.insert u seen in case Mp.lookup u ns of
            Just Sy.LeafPN {} -> go (work+1) n samples ((us,seen1,choice):rest)
            Just Sy.BranchPN {Sy.altsBPN=as} -> go (work+1) n samples
              ([(Sy.childrenPA a ++ us,seen1,Mp.insert u ix choice) | (ix,a) <- zip [0..] as] ++ rest)
            Nothing -> Left "Missing node during choice traversal"

-- A complete choice map must assign exactly the reached branches, once each.
-- Missing choices must not fall back to the first alternative. No unreachable
-- choices, lexical node choices, or negative/out-of-range indexes are allowed.
validateChoice :: Sy.PackedForest -> Sy.AltChoiceMap -> Either Text ()
validateChoice f ch = do
  qualifyGraph f
  reached <- go St.empty St.empty [Sy.rootPF f]
  require (reached == Mp.keysSet ch) "Choice includes a leaf or unreachable node"
  where
    go _ branches [] = Right branches
    go seen branches (u:us)
      | St.member u seen = go seen branches us
      | otherwise = case Mp.lookup u (Sy.nodesPF f) of
          Just Sy.LeafPN {} -> go (St.insert u seen) branches us
          Just Sy.BranchPN {Sy.altsBPN=as} -> do
            ix <- maybe (Left ("Missing choice at "<>showT u)) Right (Mp.lookup u ch)
            require (ix >= 0 && ix < length as) ("Invalid choice index at "<>showT u)
            case drop ix as of
              a:_ -> go (St.insert u seen) (St.insert u branches) (Sy.childrenPA a ++ us)
              [] -> Left "Invalid choice index"
          Nothing -> Left "Missing node"
