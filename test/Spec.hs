{-# LANGUAGE OverloadedStrings #-}
module Main where
import Test.Tasty
import Test.Tasty.HUnit
import Test.Tasty.QuickCheck as QC
import qualified Data.Text as T
import SyntaxLab.Execution.Engine
import Api.Types (CaseReq(..))
import Data.Aeson (eitherDecode)
import qualified WorkbenchSpec as Wb
import qualified EarleySpec as Er
import qualified ForestSpec as Fo
main :: IO ()
main = defaultMain $ testGroup "SyntaxLab"
 [ Wb.tests
 , Er.tests
 , Er.extendedTests
 , Fo.tests
 , Fo.extendedTests
 , testCase "English fixture" $ whitespaceCount "John saw Mary" @?= 3
 , testCase "Arabic fixture" $ whitespaceCount "كتب الطالب التقرير" @?= 3
 , testCase "Chinese is not a word tokenizer" $ whitespaceCount "学生完成任务。" @?= 1
 , testCase "Empty input" $ whitespaceCount " \t\n" @?= 0
 , testCase "case request uses stable wire names and default tag" $ do
     let raw = "{\"corpusId\":1,\"code\":\"CI\",\"expectedRevision\":0,\"profile\":\"en\",\"text\":\"John saw Mary\",\"source\":\"test\",\"expectedCount\":3,\"status\":\"authored\",\"provenance\":\"manual\",\"partition\":\"development\"}"
     case eitherDecode raw of
       Left err -> assertFailure err
       Right req -> capabilityCaR req @?= "BOOT-01"
 , QC.testProperty "space padding preserves count" $ \s -> let txt=T.pack (s::String) in whitespaceCount ("  "<>txt<>"\n") == whitespaceCount txt
 , QC.testProperty "separated concatenation" $ \a b -> let x=T.pack (a::String); y=T.pack (b::String) in whitespaceCount (x<>" "<>y) == whitespaceCount x + whitespaceCount y
 ]
