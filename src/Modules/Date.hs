module Modules.Date (dateModule) where

import Data.Time (formatTime)
import Data.Time.Format (defaultTimeLocale)
import Data.Time.LocalTime (getZonedTime)
import Module
import Relude

-- | Current date/time, refreshed every 3 seconds.
dateModule :: BarModule
dateModule =
  BarModule
    { start = \env -> getDate <$ everyMs 3000 env
    , render = textRender
    }
  where
    getDate :: IO Text
    getDate = do
      now <- getZonedTime
      pure . toText $ formatTime defaultTimeLocale "%a %Y-%m(%B)-%d %H:%M" now
