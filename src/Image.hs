{-# LANGUAGE NoImplicitPrelude #-}
{-# OPTIONS_GHC -fplugin=LiquidHaskell #-}

-- | Minimal image type: pixels stored in Wayland's ARGB8888 format.
--
--   Checked by Liquid Haskell: an image always holds exactly
--   @width * height@ pixels, and drawing onto a canvas never indexes out of
--   bounds, so the copies below need no runtime bounds checks.
module Image (
  Color (..),
  Image,
  imagePixels,
  premultiplied,
  generateImageM,
  Placed (..),
  drawCanvas,
) where

import Data.Bits (shiftL, (.|.))
import Data.Vector.Storable qualified as VS
import Data.Vector.Storable.Mutable qualified as MVS
import Relude
import Prelude ()

{-@ type NonNeg = {v:Int | 0 <= v} @-}
{-@ embed Word32 as int @-}
{-@ embed Word8 as int @-}

-- | Straight (non-premultiplied) RGBA color.
data Color = Color !Word8 !Word8 !Word8 !Word8

-- | The pixel of a color drawn with the given coverage (0-255).
premultiplied :: Color -> Word8 -> Word32
premultiplied (Color r g b a) coverage =
  (alpha `shiftL` 24) .|. (scale r `shiftL` 16) .|. (scale g `shiftL` 8) .|. scale b
  where
    alpha = fromIntegral coverage * fromIntegral a `div` 255 :: Word32
    scale c = fromIntegral c * alpha `div` 255

-- Trusted wrappers. Each spec states the bounds rule `vector` documents for
-- the function it calls; everything else in this module is verified.

{-@ measure vlen :: VS.Vector a -> Int @-}
{-@ measure mlen :: MVS.IOVector a -> Int @-}
{-@ invariant {v:VS.Vector a | 0 <= vlen v} @-}
{-@ invariant {v:MVS.IOVector a | 0 <= mlen v} @-}

{-@ assume generateM :: n:NonNeg -> (Int -> IO Word32) -> IO ({v:VS.Vector Word32 | vlen v == n}) @-}
generateM :: Int -> (Int -> IO Word32) -> IO (VS.Vector Word32)
generateM = VS.generateM

{-@ assume newCanvas :: n:NonNeg -> IO ({v:MVS.IOVector Word32 | mlen v == n}) @-}
newCanvas :: Int -> IO (MVS.IOVector Word32)
newCanvas n = MVS.replicate n 0

-- The canvas is never written after it is frozen.
{-@ assume freeze :: m:MVS.IOVector Word32 -> IO ({v:VS.Vector Word32 | vlen v == mlen m}) @-}
freeze :: MVS.IOVector Word32 -> IO (VS.Vector Word32)
freeze = VS.unsafeFreeze

{-@ assume copyRow
      :: i:NonNeg -> n:NonNeg -> {dst:MVS.IOVector Word32 | i + n <= mlen dst}
      -> j:NonNeg -> {src:VS.Vector Word32 | j + n <= vlen src}
      -> IO () @-}
copyRow :: Int -> Int -> MVS.IOVector Word32 -> Int -> VS.Vector Word32 -> IO ()
copyRow i n dst j src = VS.unsafeCopy (MVS.unsafeSlice i n dst) (VS.unsafeSlice j n src)

-- Verified code.

-- | Row-major premultiplied ARGB8888 pixels, as native-endian 'Word32's.
data Image = Image Int Int (VS.Vector Word32)

{-@ data Image = Image
      { imgWidth  :: NonNeg
      , imgHeight :: NonNeg
      , imgPixels :: {v:VS.Vector Word32 | vlen v == imgWidth * imgHeight}
      } @-}

imagePixels :: Image -> VS.Vector Word32
imagePixels (Image _ _ px) = px

-- | Build an image from a function of the pixel index. Negative sizes become 0.
generateImageM :: Int -> Int -> (Int -> IO Word32) -> IO Image
generateImageM w0 h0 f = Image w h <$> generateM (w * h) f
  where
    w = max 0 w0
    h = max 0 h0

-- | An image at a position on a canvas.
data Placed = Placed Image Int Int

-- | Draw images onto a transparent canvas, clipped to its bounds.
drawCanvas :: Int -> Int -> [Placed] -> IO Image
drawCanvas w0 h0 placed = do
  canvas <- newCanvas (w * h)
  mapM_ (blit w h canvas) placed
  Image w h <$> freeze canvas
  where
    w = max 0 w0
    h = max 0 h0

{-@ blit :: w:NonNeg -> h:NonNeg -> {c:MVS.IOVector Word32 | mlen c == w * h} -> Placed -> IO () @-}
blit :: Int -> Int -> MVS.IOVector Word32 -> Placed -> IO ()
blit w h canvas (Placed (Image gw gh src) gx gy) =
  if x0 < x1 then copyRows w h canvas gw gh src gx gy x0 x1 y0 y1 y0 else pass
  where
    -- Part of the image that lies on the canvas, in image coordinates.
    x0 = max 0 (negate gx)
    x1 = min gw (w - gx)
    y0 = max 0 (negate gy)
    y1 = min gh (h - gy)

{-@ copyRows
      :: w:NonNeg -> h:NonNeg -> {c:MVS.IOVector Word32 | mlen c == w * h}
      -> gw:NonNeg -> gh:NonNeg -> {src:VS.Vector Word32 | vlen src == gw * gh}
      -> gx:Int -> gy:Int
      -> {x0:NonNeg | 0 <= gx + x0} -> {x1:Int | x0 < x1 && x1 <= gw && gx + x1 <= w}
      -> {y0:NonNeg | 0 <= gy + y0} -> {y1:Int | y1 <= gh && gy + y1 <= h}
      -> {row:Int | y0 <= row}
      -> IO () / [y1 - row] @-}
copyRows :: Int -> Int -> MVS.IOVector Word32 -> Int -> Int -> VS.Vector Word32 -> Int -> Int -> Int -> Int -> Int -> Int -> Int -> IO ()
copyRows w h canvas gw gh src gx gy x0 x1 y0 y1 row
  | row < y1 = do
      copyRow ((gy + row) * w + gx + x0) (x1 - x0) canvas (row * gw + x0) src
      copyRows w h canvas gw gh src gx gy x0 x1 y0 y1 (row + 1)
  | otherwise = pass
