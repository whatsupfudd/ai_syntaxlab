module Api.Wai (setupWai) where
import Data.String (fromString)
import Network.Wai.Handler.Warp
setupWai :: Int -> String -> Settings
setupWai port host = setPort port $ setHost (fromString host) $ defaultSettings
