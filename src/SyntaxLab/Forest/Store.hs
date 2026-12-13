module SyntaxLab.Forest.Store (recordCapture) where
import Data.Aeson (encode)
import qualified Data.ByteString.Lazy as Lbs
import Data.Int (Int64)
import Data.Text (Text)
import Data.Text.Encoding (decodeUtf8)
import Hasql.Pool (Pool)
import DB.Opers (runWrite)
import SyntaxLab.Forest.Engine
import SyntaxLab.Forest.Statements

recordCapture :: Pool -> Request -> Capture -> IO (Either Text Int64)
recordCapture pool req c = runWrite pool storeStmt (decodeUtf8 (Lbs.toStrict (encode (captureValue req c))))
