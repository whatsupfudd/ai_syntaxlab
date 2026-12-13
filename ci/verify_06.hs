{-# LANGUAGE OverloadedStrings #-}
module Main where
import Control.Monad (unless)
import Data.Aeson
import Data.Aeson.Types (parseEither)
import Data.Int (Int64)
import Data.Text (Text)
import qualified Data.Text as T
import Network.HTTP.Client
import Network.HTTP.Types.Status (statusCode)
import System.Environment (lookupEnv)
import System.Exit (die)
expect :: Bool -> String -> IO ()
expect b s = unless b (die s)
main :: IO ()
main = do
  base <- maybe "http://127.0.0.1:8117" id <$> lookupEnv "SYNTAXLAB_URL"
  manager <- newManager defaultManagerSettings
  let post path body = do
        rq <- parseRequest (base<>path)
        resp <- httpLbs (rq {method="POST",requestHeaders=[("Content-Type","application/json")],requestBody=RequestBodyLBS (encode body),responseTimeout=responseTimeoutMicro 15000000,checkResponse = \_ _ -> pure ()}) manager
        v <- either die pure (eitherDecode (responseBody resp) :: Either String Value)
        pure (statusCode (responseStatus resp),v)
      good path body = do
        (status,v) <- post path body
        expect (status==200) (show (status,v))
        pure v
      cap mode txt limit = good "/v1/forest-capture" (object ["mode" .= (mode::Text),"input" .= (txt::Text),"countLimit" .= (limit::Int)])
      readCap uid node sample = good "/v1/forest-read" (object ["snapshotId" .= (uid::Int64),"offset" .= (0::Int),"nodeId" .= (node::Int),"altOffset" .= (0::Int),"sample" .= (sample::Int)])
  v <- cap "catalan" "a a a a" 32
  (uid,status,occ,count,stop,samples) <- either die pure (parseEither (withObject "capture" (\o -> (,,,,,) <$> o .: "uid" <*> o .: "status" <*> o .: "occurrence" <*> o .: "choiceCount" <*> o .: "stop" <*> o .: "sampleCount")) v :: Either String (Int64,Text,Int,Int,Text,Int))
  expect ((status,occ,count,stop,samples)==("captured",5,5,"exhausted",5)) (show v)
  selected <- readCap uid (-1) 0
  tree <- either die pure (parseEither (withObject "tree" (.: "tree")) selected :: Either String Text)
  expect (not (T.null tree)) "Missing tree display"
  limited <- cap "catalan" "a a a a" 2
  outcome <- either die pure (parseEither (withObject "limit" (\o -> (,) <$> o .: "stop" <*> o .: "choiceCount")) limited :: Either String (Text,Int))
  expect (outcome==("count-limit",3)) (show limited)
  rejected <- cap "binary" "b a" 32
  s <- either die pure (parseEither (withObject "negative" (.: "status")) rejected :: Either String Text)
  expect (s=="rejected") (show rejected)
  (bad,_) <- post "/v1/forest-capture" (object ["mode" .= ("unknown"::Text),"input" .= ("a"::Text),"countLimit" .= (1::Int)])
  expect (bad==400) "Unknown mode accepted"
  _ <- good "/v1/forest-history" (object ["scope" .= ("recent"::Text)])
  putStrLn "QA06 live qualification passed"
