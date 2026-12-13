{-# LANGUAGE OverloadedStrings #-}
-- Execute using stack runghc with the server's package universe.
module Main where
import Control.Monad (unless)
import Data.Aeson
import Data.Aeson.Types (parseEither)
import Data.Int (Int64)
import Data.Text (Text)
import Network.HTTP.Client
import Network.HTTP.Types.Status (statusCode)
import System.Environment (lookupEnv)
import System.Exit (die)

expect :: Bool -> String -> IO ()
expect ok msg = unless ok (die msg)

main :: IO ()
main = do
  base <- maybe "http://127.0.0.1:8117" id <$> lookupEnv "SYNTAXLAB_URL"
  manager <- newManager defaultManagerSettings
  let post path body = do
        req <- parseRequest (base<>path)
        resp <- httpLbs (req {method="POST", requestHeaders=[("Content-Type","application/json")],requestBody=RequestBodyLBS (encode body),responseTimeout=responseTimeoutMicro 15000000,checkResponse = \_ _ -> pure ()}) manager
        value <- either die pure (eitherDecode (responseBody resp) :: Either String Value)
        pure (statusCode (responseStatus resp),value)
      probe f ws n = post "/v1/earley-probe" (object ["fixture" .= (f::Text),"input" .= (ws::Text),"stepLimit" .= (n::Int)])
      result f ws limit status expected observed = do
        (http,body) <- probe f ws limit
        expect (http==200) (show (http,body))
        (uid,actual,e,o) <- either die pure (parseEither (withObject "probe" (\v -> (,,,) <$> v .: "uid" <*> v .: "status" <*> v .: "expected" <*> v .: "observed")) body :: Either String (Int64,Text,Maybe Int,Maybe Int))
        expect ((actual,e,o)==(status,expected,observed)) (show body)
        pure uid
  _ <- result "catalan" "a a a a" 200000 "matched" (Just 5) (Just 5)
  _ <- result "binary" "b a" 200000 "matched" (Just 0) (Just 0)
  _ <- result "root-kind" "a" 200000 "matched" (Just 0) (Just 0)
  uid <- result "catalan" "a a a a a a a" 1 "resource-limit" (Just 132) Nothing
  (bad,_) <- probe "binary" "other" 200000
  expect (bad==400) "Invalid symbolic input was accepted"
  (status,history) <- post "/v1/earley-history" (object ["scope" .= ("recent"::Text)])
  expect (status==200) (show history)
  ids <- either die pure (parseEither (withArray "history" (traverse (withObject "row" (.: "uid")) . foldr (:) [])) history :: Either String [Int64])
  expect (uid `elem` ids) "Persisted probe missing from history"
  putStrLn "QA05 live qualification passed"
