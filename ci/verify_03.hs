#!/usr/bin/env runghc
-- Run via: stack runghc --package aeson --package http-client --package http-types --package uuid --package text --package bytestring -- ci/verify_03.hs
-- Live HTTP acceptance; creates an explicitly named independent corpus and leaves results for Wapp inspection.
{-# LANGUAGE OverloadedStrings #-}
module Main where
import Control.Concurrent (threadDelay)
import Control.Monad (unless)
import Data.Aeson
import Data.Aeson.Types (parseEither)
import Data.Int (Int64)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.UUID.V4 as U4
import qualified Data.UUID as U
import Network.HTTP.Client
import Network.HTTP.Types.Status (statusCode)
import System.Environment (lookupEnv)
import System.Exit (die)

expect :: Bool -> String -> IO ()
expect ok msg = unless ok (die msg)
request :: Manager -> String -> String -> Maybe Value -> IO (Int,Value)
request manager base path payload = do
  req <- parseRequest (base<>path)
  let rq = req {method=maybe "GET" (const "POST") payload,requestHeaders=[("Content-Type","application/json")],requestBody=maybe (RequestBodyLBS "") (RequestBodyLBS . encode) payload,checkResponse = \_ _ -> pure (),responseTimeout=responseTimeoutMicro 15000000}
  resp <- httpLbs rq manager
  v <- either die pure (eitherDecode (responseBody resp))
  pure (statusCode (responseStatus resp),v)
readUid :: Value -> IO Int64
readUid = either die pure . parseEither (withObject "receipt" (.: "uid"))
main :: IO ()
main = do
  base <- maybe "http://127.0.0.1:8117" id <$> lookupEnv "SYNTAXLAB_URL"
  manager <- newManager defaultManagerSettings
  let get path = request manager base path Nothing
      post path val = request manager base path (Just val)
      good code action = do (status,body) <- action; expect (status==code) ("Unexpected response: "<>show (status,body)); pure body
  _ <- good 200 (get "/health")
  _ <- good 200 (get "/ready")
  _ <- good 200 (get "/v1/catalogue")
  uniq <- U.toText <$> U4.nextRandom
  cid <- good 200 (post "/v1/corpora" (object ["code" .= ("CI-"<>uniq),"label" .= ("QA03 live qualification"::Text)])) >>= readUid
  let fixture code count = object ["corpusId" .= cid,"code" .= (code<>uniq),"expectedRevision" .= (0::Int),"profile" .= ("en"::Text),"text" .= ("John saw Mary"::Text),"source" .= ("CI authored case"::Text),"expectedCount" .= (count::Int),"status" .= ("authored"::Text),"provenance" .= ("fixed reference count"::Text),"partition" .= ("development"::Text),"capability" .= ("LC-05"::Text)]
  _ <- good 200 (post "/v1/cases" (fixture "CI-A-" 3))
  _ <- good 200 (post "/v1/cases" (fixture "CI-B-" 2))
  _ <- good 409 (post "/v1/cases" (fixture "CI-A-" 3))
  rev <- good 200 (post "/v1/publish" (object ["corpusId" .= cid])) >>= readUid
  command <- U4.nextRandom
  let runReq = object ["commandId" .= command,"revisionId" .= rev,"partition" .= ("all"::Text)]
  rid <- good 202 (post "/v1/runs" runReq) >>= readUid
  replay <- good 202 (post "/v1/runs" runReq) >>= readUid
  expect (rid==replay) "Run replay created new identity"
  _ <- good 409 (post "/v1/runs" (object ["commandId" .= command,"revisionId" .= rev,"partition" .= ("development"::Text)]))
  let wait n = do
        projection <- good 200 (post "/v1/run" (object ["runId" .= rid,"offset" .= (0::Int)]))
        (state,passed,mismatched,total) <- either die pure $ parseEither (withObject "projection" (\o -> o .: "run" >>= withObject "run" (\r -> (,,,) <$> r .: "status" <*> r .: "passed" <*> r .: "mismatched" <*> r .: "total"))) projection
        if state==("completed"::Text) then expect ((passed,mismatched,total)==(1::Int,1::Int,2::Int)) "Incorrect counts"
        else if state `elem` ["queued","running"] && n>0 then threadDelay 250000 >> wait (n-1)
        else die ("Run did not complete: "<>show projection)
  wait (120::Int)
  _ <- good 200 (post "/v1/events" (object ["runId" .= rid,"after" .= (0::Int)]))
  putStrLn ("QA03 live qualification passed; inspect run "<>show rid<>" in Wapp")
