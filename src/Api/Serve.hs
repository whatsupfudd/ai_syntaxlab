module Api.Serve (launchServant) where
import Data.Proxy (Proxy(..))
import Hasql.Pool (Pool)
import Network.Wai (Application)
import Servant (serve)
import Api.Routing.TopDefs (MainApi)
import Api.Routing.TopHandlers (serverApi)
launchServant :: Pool -> IO Application
launchServant pool = pure (serve (Proxy :: Proxy MainApi) (serverApi pool))
