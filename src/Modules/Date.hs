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
    { initial = ""
    , subscribe = \_ -> poll 3000 getDate
    , view = id
    , render = textRender
    }
  where
    getDate :: IO Text
    getDate = do
      now <- getZonedTime
      pure . toText $ formatTime defaultTimeLocale "%a %Y-%m(%B)-%d %H:%M" now
