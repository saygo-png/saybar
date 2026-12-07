-- | The interface of bar modules.
--
--   A module is self-contained. Its 'start' action does all the setup the
--   module needs (registering Wayland event handlers, binding globals, forking
--   timer threads, allocating its own state) and hands back an action that reads
--   the module's current data.
module Module (
  BarModule (..),
  ModuleEnv (..),
  RenderCtx (..),
  RenderFrom,
  Spacer (..),
  StartedModule,
  startModule,
  runModule,
  everyMs,
  textRender,
) where

import Codec.Picture (PixelRGBA8)
import Control.Concurrent (forkIO, threadDelay)
import Foreign (Ptr)
import Generated.Fcft (Fcft_font)
import Relude
import RenderText (getGlyphs, renderGlyphs)
import Sayland
import Types

-- | Env that modules have access to.
data ModuleEnv = ModuleEnv
  { registry :: Wl_registry
  -- ^ Already populated (a roundtrip has happened), so globals can be bound.
  , requestRedraw :: IO ()
  -- ^ Ask the bar to render a new frame.
  }

data Spacer = Spacer

data RenderCtx = RenderCtx
  { font :: Ptr Fcft_font
  , fontSize :: Int
  , moduleGap :: Float
  , drawColor :: PixelRGBA8
  }

type RenderFrom a = RenderCtx -> a -> IO (RenderResult, Float)

data BarModule = forall a. BarModule
  { start :: ModuleEnv -> Wayland Client (IO a)
  -- ^ Set the module up and return an action reading its current data.
  , render :: RenderFrom a
  }

-- | A module after 'start': ready to be drawn.
type StartedModule = RenderCtx -> IO (RenderResult, Float)

startModule :: ModuleEnv -> BarModule -> Wayland Client StartedModule
startModule env (BarModule start render) = do
  getData <- start env
  pure $ \ctx -> getData >>= render ctx

runModule :: RenderCtx -> Either Spacer StartedModule -> IO (Either Spacer (RenderResult, Float))
runModule ctx = traverse ($ ctx)

-- | Helper for polling modules: request a redraw every @interval@ milliseconds.
everyMs :: Int -> ModuleEnv -> Wayland Client ()
everyMs interval env =
  liftIO . void . forkIO . forever $ do
    threadDelay (interval * 1000)
    env.requestRedraw

-- | Render a plain line of text at the origin.
textRender :: RenderFrom Text
textRender ctx t = do
  textRun <- getGlyphs ctx.font t
  renderGlyphs ctx.font textRun ctx.drawColor 0 0
