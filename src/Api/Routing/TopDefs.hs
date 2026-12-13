{-# LANGUAGE DataKinds,TypeOperators #-}
module Api.Routing.TopDefs where
import Api.Types
import Data.Aeson (Value)
import Servant

type Command req = ReqBody '[JSON] req :> Post '[JSON] Value
type MainApi = "health" :> Get '[JSON] Value
  :<|> "ready" :> Get '[JSON] Value
  :<|> "v1" :> ("catalogue" :> Get '[JSON] Value
    :<|> "dashboard" :> Command DashboardReq
    :<|> "corpora" :> Command CorpusReq
    :<|> "cases" :> Command CaseReq
    :<|> "publish" :> Command PublishReq
    :<|> "runs" :> ReqBody '[JSON] RunReq :> Verb 'POST 202 '[JSON] Value
    :<|> "run" :> Command RunReadReq
    :<|> "cancel" :> Command CancelReq
    :<|> "events" :> Command EventsReq
    :<|> "case-history" :> Command CaseHistoryReq
    :<|> "analyse" :> Command AnalysisReq
    :<|> "run-monitor" :> Command RunReadReq
    :<|> "earley-probe" :> Command EarleyProbeReq
    :<|> "earley-history" :> Command EarleyHistoryReq
    :<|> "forest-capture" :> Command ForestCaptureReq
    :<|> "forest-read" :> Command ForestReadReq
    :<|> "forest-history" :> Command ForestHistoryReq)
