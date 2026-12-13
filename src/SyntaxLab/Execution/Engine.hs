module SyntaxLab.Execution.Engine (whitespaceCount) where
import Data.Int (Int32)
import Data.Text (Text)
import qualified Data.Text as T
-- Infrastructure reference only. This is deliberately not an NLP tokenizer.
whitespaceCount :: Text -> Int32
whitespaceCount = fromIntegral . length . T.words
