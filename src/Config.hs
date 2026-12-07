module Config (colorChannels, bufferWidth, bufferHeight, poolName, colorFormat, makeModules) where

import Module
import Modules.Date
import Modules.Shell
import Modules.Workspaces
import Relude

bufferWidth :: Word32
bufferWidth = 1920

bufferHeight :: Word32
bufferHeight = 20

poolName :: String
poolName = "saybar-shared-pool"

colorFormat :: Word32
colorFormat = 0 -- ARGB8888

colorChannels :: Word32
colorChannels = 4

{- | The ordered list of bar modules.
  Add, remove, or reorder modules here.
-}
makeModules :: [Either Spacer BarModule]
makeModules =
  [ Right workspaceModule
  , Left Spacer
  , Right $ shellModule "free-space" 30000
  , Right dateModule
  ]
