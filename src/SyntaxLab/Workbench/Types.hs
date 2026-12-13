module SyntaxLab.Workbench.Types where

import Data.Aeson (ToJSON(..), Value, object, (.=))
import Data.Int (Int64)
import Data.Text (Text)

data StageStatus = SucceededSS | RejectedSS | UnsupportedSS | TimeoutSS | ExceptionSS | SkippedSS
  deriving (Eq, Show)

statusCode :: StageStatus -> Text
statusCode SucceededSS = "succeeded"
statusCode RejectedSS = "rejected"
statusCode UnsupportedSS = "unsupported"
statusCode TimeoutSS = "timeout"
statusCode ExceptionSS = "exception"
statusCode SkippedSS = "skipped"

data StageObservation = StageObservation {
    stageSO :: Text
  , statusSO :: StageStatus
  , elapsedUsSO :: Int64
  , detailSO :: Text
  , dataSO :: Maybe Value
  }
  deriving (Eq, Show)

instance ToJSON StageObservation where
  toJSON obs = object ["stage" .= obs.stageSO, "status" .= statusCode obs.statusSO,
    "elapsedUs" .= obs.elapsedUsSO, "detail" .= obs.detailSO, "data" .= obs.dataSO]

-- Fixed experimental configurations; no mutable global configuration.
data AnalysisCfg = PreservePunctuationAC | OmitPunctuationAC
  deriving (Eq, Show)

codeAC :: AnalysisCfg -> Text
codeAC PreservePunctuationAC = "preserve-punctuation"
codeAC OmitPunctuationAC = "omit-punctuation"

parseCfgCode :: Text -> Maybe AnalysisCfg
parseCfgCode "preserve-punctuation" = Just PreservePunctuationAC
parseCfgCode "omit-punctuation" = Just OmitPunctuationAC
parseCfgCode _ = Nothing

engineCode :: Text
engineCode = "ai_syntax"

-- Contract / adapter release, not the upstream package's version.
engineRelease :: Text
engineRelease = "qa04-1"

sourceBaseline :: Text
sourceBaseline = "caff6d3ab12ee9c81884b522ebd55e9e6f308439"

maxInputChars, maxSentenceTokens, maxSteps, stageBudgetUs :: Int
maxInputChars = 1000
maxSentenceTokens = 40
maxSteps = 20000
stageBudgetUs = 500000
