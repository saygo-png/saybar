module Bar (writeImage, renderBar) where

import Config
import Data.Vector.Storable qualified as VS
import GHC.IO.Handle (hPutBuf)
import Image
import Module
import Relude hiding (ByteString)
import RenderText
import Types

fi :: forall a b. (Integral a, Num b) => a -> b
fi = fromIntegral

-- | Write an image to a Wayland ARGB8888 buffer.
writeImage :: Handle -> Image -> IO ()
writeImage handle image =
  VS.unsafeWith px $ \ptr ->
    hPutBuf handle ptr (VS.length px * 4)
  where
    px = imagePixels image

{- | Run every module left-to-right, compose their drawings, rasterize.
  Each module's render function returns the pixel width it consumed,
  which is used to advance the pen for the next module.
-}
renderBar :: RenderCtx -> [Either Spacer StartedModule] -> IO Image
renderBar ctx modules = do
  drawings <- mapM (runModule ctx) modules
  let finalGlyphs = map (translateGlyph 0 (-13)) $ composeDrawings drawings
  generateCanvas (fi bufferWidth) (fi bufferHeight) finalGlyphs
  where
    baseline :: Float = fi bufferHeight * 0.75
    composeDrawings :: [Either Spacer (RenderResult, Float)] -> RenderResult
    composeDrawings barElements = go 0 barElements
      where
        -- each element has a gap except the last one
        elementsWidth = subtract ctx.moduleGap . sum $ (+ ctx.moduleGap) . snd <$> rights barElements
        spacerCount = fi . length $ lefts barElements
        -- Avoid division by zero if there are no spacers
        spacerWidth = bool 0 ((fi bufferWidth - elementsWidth) / spacerCount) (spacerCount > 0)

        go :: Float -> [Either Spacer (RenderResult, Float)] -> RenderResult
        go _ [] = []
        go margin (Right (glyphs, width) : rest) =
          let
            -- Shift these glyphs to the current margin and baseline
            positioned = map (translateGlyph margin baseline) glyphs
            -- Continue with the rest
            others = go (margin + width + ctx.moduleGap) rest
           in
            positioned <> others
        go margin (Left Spacer : rest) = go (margin + spacerWidth) rest
