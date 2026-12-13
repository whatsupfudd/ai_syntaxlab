{-# LANGUAGE DeriveGeneric #-}
module Api.Types where
import Data.Aeson
import Data.Int (Int32,Int64)
import Data.Text (Text)
import Data.UUID (UUID)
import GHC.Generics (Generic)

-- Field names mirror the wire contract; suffixes distinguish reusable fields.
data DashboardReq = DashboardReq { corpusIdDR :: Int64, caseOffsetDR :: Int32, runOffsetDR :: Int32 } deriving (Show,Generic)
data CorpusReq = CorpusReq { codeCR :: Text, labelCR :: Text } deriving (Show,Generic)
data CaseReq = CaseReq { corpusIdCaR :: Int64, codeCaR :: Text, expectedRevisionCaR :: Int32, profileCaR :: Text, textCaR :: Text, sourceCaR :: Text, expectedCountCaR :: Int32, statusCaR :: Text, provenanceCaR :: Text, partitionCaR :: Text, capabilityCaR :: Text } deriving (Show,Generic)
data PublishReq = PublishReq { corpusIdPR :: Int64 } deriving (Show,Generic)
data RunReq = RunReq { commandIdRR :: UUID, revisionIdRR :: Int64, partitionRR :: Text } deriving (Show,Generic)
data RunReadReq = RunReadReq { runIdRRR :: Int64, offsetRRR :: Int32 } deriving (Show,Generic)
data CancelReq = CancelReq { runIdCnR :: Int64 } deriving (Show,Generic)
data EventsReq = EventsReq { runIdER :: Int64, afterER :: Int64 } deriving (Show,Generic)
instance FromJSON DashboardReq where parseJSON = withObject "DashboardReq" $ \o -> DashboardReq <$> o .: "corpusId" <*> o .:? "caseOffset" .!= 0 <*> o .:? "runOffset" .!= 0
instance FromJSON CorpusReq where parseJSON = withObject "CorpusReq" $ \o -> CorpusReq <$> o .: "code" <*> o .: "label"
instance FromJSON CaseReq where parseJSON = withObject "CaseReq" $ \o -> CaseReq <$> o .: "corpusId" <*> o .: "code" <*> o .: "expectedRevision" <*> o .: "profile" <*> o .: "text" <*> o .: "source" <*> o .: "expectedCount" <*> o .: "status" <*> o .: "provenance" <*> o .: "partition" <*> o .:? "capability" .!= "BOOT-01"
instance FromJSON PublishReq where parseJSON = withObject "PublishReq" $ \o -> PublishReq <$> o .: "corpusId"
instance FromJSON RunReq where parseJSON = withObject "RunReq" $ \o -> RunReq <$> o .: "commandId" <*> o .: "revisionId" <*> o .: "partition"
instance FromJSON RunReadReq where parseJSON = withObject "RunReadReq" $ \o -> RunReadReq <$> o .: "runId" <*> o .:? "offset" .!= 0
instance FromJSON CancelReq where parseJSON = withObject "CancelReq" $ \o -> CancelReq <$> o .: "runId"
instance FromJSON EventsReq where parseJSON = withObject "EventsReq" $ \o -> EventsReq <$> o .: "runId" <*> o .:? "after" .!= 0
data CaseHistoryReq = CaseHistoryReq { caseIdCHR :: Int64, offsetCHR :: Int32 } deriving (Show,Generic)
instance FromJSON CaseHistoryReq where parseJSON = withObject "CaseHistoryReq" $ \o -> CaseHistoryReq <$> o .: "caseId" <*> o .:? "offset" .!= 0

data AnalysisReq = AnalysisReq { profileAR :: Text, configurationAR :: Text, textAR :: Text } deriving (Show,Generic)
instance FromJSON AnalysisReq where
  parseJSON = withObject "AnalysisReq" $ \o -> AnalysisReq <$> o .: "profile" <*> o .: "configuration" <*> o .: "text"

data EarleyProbeReq = EarleyProbeReq { fixtureEPR :: Text, inputEPR :: Text, stepLimitEPR :: Int } deriving (Show,Generic)
instance FromJSON EarleyProbeReq where
  parseJSON = withObject "EarleyProbeReq" $ \o -> EarleyProbeReq <$> o .: "fixture" <*> o .: "input" <*> o .: "stepLimit"

newtype EarleyHistoryReq = EarleyHistoryReq { scopeEHR :: Text } deriving (Show,Generic)
instance FromJSON EarleyHistoryReq where
  parseJSON = withObject "EarleyHistoryReq" $ \o -> EarleyHistoryReq <$> o .: "scope"

data ForestCaptureReq = ForestCaptureReq { modeFCR :: Text, inputFCR :: Text, countLimitFCR :: Int } deriving (Show,Generic)
instance FromJSON ForestCaptureReq where
  parseJSON = withObject "ForestCaptureReq" $ \o -> ForestCaptureReq <$> o .: "mode" <*> o .: "input" <*> o .: "countLimit"

data ForestReadReq = ForestReadReq { snapshotIdFRR :: Int64, offsetFRR :: Int32, nodeIdFRR :: Int32, altOffsetFRR :: Int32, sampleFRR :: Int32 } deriving (Show,Generic)
instance FromJSON ForestReadReq where
  parseJSON = withObject "ForestReadReq" $ \o -> ForestReadReq <$> o .: "snapshotId" <*> o .:? "offset" .!= 0 <*> o .:? "nodeId" .!= (-1) <*> o .:? "altOffset" .!= 0 <*> o .:? "sample" .!= (-1)

newtype ForestHistoryReq = ForestHistoryReq { scopeFHR :: Text } deriving (Show,Generic)
instance FromJSON ForestHistoryReq where
  parseJSON = withObject "ForestHistoryReq" $ \o -> ForestHistoryReq <$> o .: "scope"
