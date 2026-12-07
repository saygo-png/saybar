-- | The interface of bar modules.
--
--   Each module declares its state, how it changes and how to draw it.
--   The bar stores the state and redraws when a module's view changes.
module Module (
  BarModule (..),
  ModuleEnv (..),
  RenderCtx (..),
  RenderFrom,
  Spacer (..),
  StartedModule,
  startModule,
  runModule,
  poll,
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
newtype ModuleEnv = ModuleEnv
  { registry :: Wl_registry
  -- ^ Already populated (a roundtrip has happened), so globals can be bound.
  }

data Spacer = Spacer

data RenderCtx = RenderCtx
  { font :: Ptr Fcft_font
  , fontSize :: Int
  , moduleGap :: Float
  , drawColor :: PixelRGBA8
  }

type RenderFrom a = RenderCtx -> a -> IO (RenderResult, Float)

data BarModule = forall s v. (Eq v) => BarModule
  { initial :: s
  -- ^ State before any update arrives.
  , subscribe :: ModuleEnv -> ((s -> s) -> IO ()) -> Wayland Client ()
  -- ^ Connect event sources (Wayland events, timers) to the update function.
  , view :: s -> v
  -- ^ The part of the state that is drawn. Redraws happen only when it changes.
  , render :: RenderFrom v
  }

-- | A module whose state is live, ready to be drawn.
type StartedModule = RenderCtx -> IO (RenderResult, Float)

-- | Create the module's state and subscribe it. @redraw@ runs when the view changes.
startModule :: ModuleEnv -> STM () -> BarModule -> Wayland Client StartedModule
startModule env redraw (BarModule initial subscribe view render) = do
  stateVar <- newTVarIO initial
  let update f = atomically $ do
        old <- readTVar stateVar
        let !new = f old
        writeTVar stateVar new
        when (view new /= view old) redraw
  subscribe env update
  -- Re-render only when this module's view changed since its last render.
  cache <- newIORef Nothing
  pure $ \ctx -> do
    v <- view <$> readTVarIO stateVar
    readIORef cache >>= \case
      Just (cachedView, result) | cachedView == v -> pure result
      _ -> do
        result <- render ctx v
        writeIORef cache $ Just (v, result)
        pure result

runModule :: RenderCtx -> Either Spacer StartedModule -> IO (Either Spacer (RenderResult, Float))
runModule ctx = traverse ($ ctx)

-- | Run @fetch@ now and every @interval@ ms, replacing the state with the result.
poll :: Int -> IO s -> ((s -> s) -> IO ()) -> Wayland Client ()
poll interval fetch update =
  liftIO . void . forkIO . forever $ do
    new <- fetch
    update (const new)
    threadDelay (interval * 1000)

-- | Render a plain line of text at the origin.
textRender :: RenderFrom Text
textRender ctx t = do
  textRun <- getGlyphs ctx.font t
  renderGlyphs ctx.font textRun ctx.drawColor 0 0
