module RenderText (getGlyphs, renderGlyphs, translateGlyph, generateCanvas) where

import Control.Monad (foldM)
import Data.Text qualified as T
import Foreign
import Foreign qualified as Marshal
import Foreign.C
import Generated.Fcft
import Generated.Fcft.FunPtr qualified as FunPtr
import HsBindgen.Runtime.Marshal qualified as Marshal
import HsBindgen.Runtime.PtrConst qualified as PtrConst
import Image
import Manual.Fcft
import Relude
import Types

getGlyphs :: Ptr Fcft_font -> Text -> IO (ForeignPtr Fcft_text_run)
getGlyphs font text =
  withArrayLen
    charCodes
    ( \len charCodesPtr -> do
        ptr <- fcft_rasterize_text_run_utf32 font (fromIntegral len) (PtrConst.unsafeFromPtr charCodesPtr) FCFT_SUBPIXEL_DEFAULT
        newForeignPtr FunPtr.fcft_text_run_destroy ptr
    )
  where
    charCodes = map (fromIntegral . fromEnum) (T.unpack text) :: [Word32]

renderGlyphs ::
  Ptr Fcft_font ->
  ForeignPtr Fcft_text_run ->
  -- | foreground colour
  Color ->
  -- | pen_x
  Int ->
  -- | pen_y (baseline)
  Int ->
  IO ([RenderedGlyph], Float)
renderGlyphs font textRunForeign fgColour penX penY = do
  ascent <- fromIntegral . fcft_font_ascent <$> Marshal.readRaw font
  withForeignPtr
    textRunForeign
    ( \textRunPtr -> do
        textRunVal <- Marshal.readRaw textRunPtr
        glyphsArr <- Marshal.peekArray (fromIntegral textRunVal.fcft_text_run_count) textRunVal.fcft_text_run_glyphs
        bimap reverse fromIntegral . swap <$> foldM (stepGlyph ascent) (penX, []) glyphsArr
    )
  where
    stepGlyph ascent (currentPenX, acc) glyphPtr = do
      (rendered, advanceX) <- renderGlyph ascent currentPenX glyphPtr
      pure (currentPenX + advanceX, rendered : acc)

    renderGlyph ascent currentPenX glyphPtr = do
      glyph <- PtrConst.peek glyphPtr
      let bearingX = fromIntegral (fcft_glyph_x glyph)
          bearingY = fromIntegral (fcft_glyph_y glyph)
          glyphW = fromIntegral (fcft_glyph_width glyph)
          glyphH = fromIntegral (fcft_glyph_height glyph)
          advanceX = fromIntegral (fcft_glyph_advance_x (fcft_glyph_advance glyph))
          originX = currentPenX + bearingX
          originY = penY + ascent - bearingY

      pixelData <- castPtr <$> pixman_image_get_data (fcft_glyph_pix glyph) :: IO (Ptr Word8)
      CInt byteStride <- pixman_image_get_stride (fcft_glyph_pix glyph)
      glyphImage <- generateImageM glyphW glyphH $ \i -> do
        let (row, col) = i `quotRem` glyphW
        colorize <$> peekElemOff pixelData (row * fromIntegral byteStride + col)

      pure (RenderedGlyph glyphImage originX originY, advanceX)

    colorize :: Word8 -> Word32
    colorize 0 = 0
    colorize coverage = premultiplied fgColour coverage

-- | Move a glyph by an offset.
translateGlyph :: Float -> Float -> RenderedGlyph -> RenderedGlyph
translateGlyph dx dy g =
  g
    { rgX = g.rgX + round dx
    , rgY = g.rgY + round dy
    }

-- | Blit glyphs onto a canvas.
generateCanvas :: Int -> Int -> [RenderedGlyph] -> IO Image
generateCanvas w h glyphs = drawCanvas w h [Placed g.rgImage g.rgX g.rgY | g <- glyphs]
