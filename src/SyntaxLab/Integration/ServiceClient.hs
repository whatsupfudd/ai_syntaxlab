{-# LANGUAGE OverloadedStrings #-}
module SyntaxLab.Integration.ServiceClient (postValue,getValue) where
import Control.Exception (try)
import Data.Aeson (Value,encode,eitherDecode)
import Data.ByteString.Lazy (ByteString)
import Network.HTTP.Client
import Network.HTTP.Types.Status (statusCode)

postValue :: Manager -> String -> String -> Value -> IO (Either String (Int,Value))
postValue manager base path = send manager base path "POST" . Just . encode
getValue :: Manager -> String -> String -> IO (Either String (Int,Value))
getValue manager base path = send manager base path "GET" Nothing
send :: Manager -> String -> String -> String -> Maybe ByteString -> IO (Either String (Int,Value))
send manager base path verb payload = do
  answer <- try $ do
    req <- parseRequest (reverse (dropWhile (=='/') (reverse base)) <> path)
    let rq = req { method=if verb=="GET" then "GET" else "POST",requestHeaders=[("Content-Type","application/json"),("Accept","application/json")],requestBody=maybe (RequestBodyLBS "") RequestBodyLBS payload,redirectCount=0,responseTimeout=responseTimeoutMicro 15000000,checkResponse = \_ _ -> pure () }
    httpLbs rq manager
  pure $ case answer of
    Left err -> Left (show (err :: HttpException))
    Right resp -> fmap (\v -> (statusCode (responseStatus resp),v)) (eitherDecode (responseBody resp))
