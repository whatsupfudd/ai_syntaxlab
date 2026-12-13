{-# LANGUAGE DataKinds,TypeOperators #-}
{-# LANGUAGE FlexibleContexts #-}
module Api.Routing.TopHandlers (serverApi) where
import Api.Types
import Api.Routing.TopDefs
import Control.Monad (unless)
import Control.Monad.IO.Class (liftIO)
import Data.Aeson
import Data.Text (Text)
import qualified Data.Text as T
import Data.Text.Encoding (encodeUtf8)
import Data.Int (Int64)
import qualified Data.UUID.V4 as U4
import Hasql.Pool (Pool)
import Servant
import DB.Opers
import qualified SyntaxLab.Corpus.Statements as C
import qualified SyntaxLab.Execution.Statements as X
import qualified SyntaxLab.Workbench.Types as Wb
import qualified SyntaxLab.Workbench.Engine as We
import qualified SyntaxLab.Workbench.Statements as Ws
import qualified SyntaxLab.Earley.Fixtures as Ef
import qualified SyntaxLab.Earley.Engine as Ee
import qualified SyntaxLab.Earley.Store as Es
import qualified SyntaxLab.Earley.Statements as Est
import qualified SyntaxLab.Forest.Engine as Fe
import qualified SyntaxLab.Forest.Store as Fs
import qualified SyntaxLab.Forest.Statements as Fst

problem :: ServerError -> Text -> Handler a
problem err msg = throwError err {errBody=encode (object ["ok" .= False,"code" .= msg]),errHeaders=[("Content-Type","application/json")]}
checked :: Bool -> Text -> Handler ()
checked cond msg = unless cond (problem err400 msg)
db :: IO (Either Text a) -> Handler a
db io = liftIO io >>= either (const (problem err503 "database_unavailable")) pure
projection :: Text -> Handler Value
projection txt = either (const (problem err500 "invalid_projection")) pure (eitherDecodeStrict' (encodeUtf8 txt))
receipt :: Int64 -> Value
receipt uid = object ["uid" .= uid]
found :: Maybe a -> Handler a
found = maybe (problem err404 "not_found") pure
changed :: Maybe a -> Handler a
changed = maybe (problem err409 "conflict_or_empty_selection") pure
partitionValid :: Text -> Bool
partitionValid p = p `elem` ["development","regression","heldout"]
nonempty :: Int -> Text -> Bool
nonempty n s = not (T.null (T.strip s)) && T.length s <= n

serverApi :: Pool -> Server MainApi
serverApi pool = health :<|> ready :<|> (catalogue :<|> dashboard :<|> createCorpus :<|> saveCase :<|> publish :<|> startRun :<|> readRun :<|> cancel  :<|> events :<|> caseHistory :<|> analyse :<|> monitorRun :<|> earleyProbe :<|> earleyHistory :<|> forestCapture :<|> forestRead :<|> forestHistory)
 where
  health = pure (object ["service" .= ("syntaxlab"::Text),"release" .= ("0.1.0.6"::Text)])
  ready = do
    ok <- db (runStatement pool C.readyStmt ())
    unless ok (problem err503 "schema_not_ready")
    pure (object ["ready" .= True])
  catalogue = db (runStatement pool C.catalogueStmt ()) >>= projection
  dashboard req = do
    checked (req.corpusIdDR>0 && req.caseOffsetDR>=0 && req.runOffsetDR>=0) "invalid_page"
    v <- db (runStatement pool C.dashboardStmt (req.corpusIdDR,req.caseOffsetDR,req.runOffsetDR)) >>= projection
    key <- liftIO U4.nextRandom
    pure (object ["dashboard" .= v,"commandId" .= key])
  createCorpus req = do
    checked (nonempty 80 req.codeCR && nonempty 200 req.labelCR) "invalid_corpus"
    db (runWrite pool C.createCorpusStmt (req.codeCR,req.labelCR)) >>= changed >>= pure . receipt
  saveCase req = do
    checked (req.corpusIdCaR>0 && req.expectedRevisionCaR>=0 && req.expectedCountCaR>=0 && nonempty 80 req.codeCaR && nonempty 16000 req.textCaR && nonempty 1000 req.sourceCaR && nonempty 1000 req.provenanceCaR && req.profileCaR `elem` ["en","ar-MSA","hi","zh-Hans"] && req.statusCaR `elem` ["draft","authored","reviewed"] && partitionValid req.partitionCaR) "invalid_case"
    known <- db (runStatement pool C.capabilityExistsStmt req.capabilityCaR)
    checked known "unknown_capability"
    db (runWrite pool C.saveCaseStmt (req.corpusIdCaR,req.codeCaR,req.expectedRevisionCaR,req.profileCaR,req.textCaR,req.sourceCaR,req.expectedCountCaR,req.statusCaR,req.provenanceCaR,req.partitionCaR,req.capabilityCaR)) >>= changed >>= \uid -> pure (object ["uid" .= uid,"corpusId" .= req.corpusIdCaR])
  publish req = do
    checked (req.corpusIdPR>0) "invalid_corpus"
    db (runWrite pool C.publishStmt req.corpusIdPR) >>= changed >>= \uid -> pure (object ["uid" .= uid,"corpusId" .= req.corpusIdPR])
  startRun req = do
    checked (req.revisionIdRR>0 && (req.partitionRR=="all" || partitionValid req.partitionRR)) "invalid_run"
    db (runWrite pool X.admitStmt (req.commandIdRR,req.revisionIdRR,req.partitionRR)) >>= changed >>= pure . receipt
  readRun req = do
    checked (req.runIdRRR>0 && req.offsetRRR>=0) "invalid_page"
    db (runStatement pool X.runStmt (req.runIdRRR,req.offsetRRR)) >>= found >>= projection
  cancel req = do
    checked (req.runIdCnR>0) "invalid_run"
    ok <- db (runWrite pool X.cancelStmt req.runIdCnR)
    unless ok (problem err404 "not_found")
    pure (receipt req.runIdCnR)
  events req = do
    checked (req.runIdER>0 && req.afterER>=0) "invalid_cursor"
    db (runStatement pool X.eventsStmt (req.runIdER,req.afterER)) >>= projection
  caseHistory req = do
    checked (req.caseIdCHR>0 && req.offsetCHR>=0) "invalid_page"
    db (runStatement pool C.caseHistoryStmt (req.caseIdCHR,req.offsetCHR)) >>= found >>= projection
  analyse req = do
    checked (req.profileAR `elem` ["en","ar-MSA","hi","zh-Hans"]) "unknown_language_profile"
    checked (length (T.unpack req.textAR) <= Wb.maxInputChars && not (T.null (T.strip req.textAR))) "invalid_analysis_input"
    cfg <- maybe (problem err400 "unknown_analysis_configuration") pure (Wb.parseCfgCode req.configurationAR)
    -- Verify the registered configuration; do not run a mismatched engine profile.
    ok <- db (runStatement pool Ws.configurationStmt (Wb.codeAC cfg,Wb.engineRelease,cfg==Wb.PreservePunctuationAC,
      fromIntegral Wb.maxInputChars,fromIntegral Wb.maxSentenceTokens,fromIntegral Wb.maxSteps,fromIntegral Wb.stageBudgetUs))
    unless ok (problem err503 "workbench_configuration_mismatch")
    liftIO (We.analyseText req.profileAR cfg req.textAR)
  monitorRun req = do
    checked (req.runIdRRR>0) "invalid_run"
    db (runStatement pool X.monitorStmt req.runIdRRR) >>= found >>= projection
  earleyProbe req = do
    fixture <- maybe (problem err400 "unknown_earley_fixture") pure (Ef.findFixture req.fixtureEPR)
    ws <- maybe (problem err400 "invalid_symbol_sequence") pure (Ef.inputWords req.inputEPR)
    checked (req.stepLimitEPR >= 1 && req.stepLimitEPR <= 200000) "invalid_step_limit"
    result <- liftIO (Ee.runProbe fixture ws req.stepLimitEPR)
    uid <- db (Es.recordProbe pool fixture ws req.stepLimitEPR result)
    pure (Ee.probeValue uid fixture ws req.stepLimitEPR result)
  earleyHistory req = do
    checked (req.scopeEHR=="recent") "invalid_history_scope"
    db (runStatement pool Est.historyStmt ()) >>= projection
  forestCapture req = do
    let r = Fe.Request req.modeFCR req.inputFCR req.countLimitFCR
    checked (Fe.validRequest r) "invalid_forest_request"
    c <- liftIO (Fe.runCapture r)
    uid <- db (Fs.recordCapture pool r c)
    db (runStatement pool Fst.readStmt (uid,0,-1,0,-1)) >>= found >>= projection
  forestRead req = do
    checked (req.snapshotIdFRR>0 && req.offsetFRR>=0 && req.offsetFRR<=512 && req.nodeIdFRR>=(-1) && req.altOffsetFRR>=0 && req.altOffsetFRR<=4096 && req.sampleFRR>=(-1) && req.sampleFRR<=15) "invalid_forest_selection"
    db (runStatement pool Fst.readStmt (req.snapshotIdFRR,req.offsetFRR,req.nodeIdFRR,req.altOffsetFRR,req.sampleFRR)) >>= found >>= projection
  forestHistory req = do
    checked (req.scopeFHR=="recent") "invalid_history_scope"
    db (runStatement pool Fst.historyStmt ()) >>= projection
