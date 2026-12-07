module Modules.Date (dateModule) where

import Control.Concurrent (forkIO, threadDelay)
import Data.Time (formatTime)
import Data.Time.Format (defaultTimeLocale)
import Data.Time.LocalTime (LocalTime (..), ZonedTime (..), getZonedTime, todSec)
import Module
import Relude

-- | Current date/time, refreshed at the start of every minute.
dateModule :: BarModule
dateModule =
  BarModule
    { initial = ""
    , subscribe = \_ update -> liftIO . void . forkIO . forever $ do
        now <- getZonedTime
        update . const . toText $ formatTime defaultTimeLocale "%a %Y-%m(%B)-%d %H:%M" now
        threadDelay (untilNextMinute now)
    , view = id
    , render = textRender
    }
  where
    -- Microseconds to the next minute, plus 1 ms so we wake just after it.
    untilNextMinute :: ZonedTime -> Int
    untilNextMinute now = max 0 (ceiling ((60 - secs) * 1e6)) + 1000
      where
        secs = realToFrac (todSec now.zonedTimeToLocalTime.localTimeOfDay) :: Double
