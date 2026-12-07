-- | Minimal image type: pixels stored in Wayland's ARGB8888 format.
module Image (Color (..), Image (..), premultiplied) where

import Data.Bits (unsafeShiftL, (.|.))
import Data.Vector.Storable qualified as VS
import Relude

-- | Straight (non-premultiplied) RGBA color.
data Color = Color !Word8 !Word8 !Word8 !Word8

-- | Row-major premultiplied ARGB8888 pixels, as native-endian 'Word32's.
data Image = Image
  { width :: !Int
  , height :: !Int
  , pixels :: !(VS.Vector Word32)
  }

-- | The pixel of a color drawn with the given coverage (0-255).
premultiplied :: Color -> Word8 -> Word32
premultiplied (Color r g b a) coverage =
  (alpha `unsafeShiftL` 24) .|. (scale r `unsafeShiftL` 16) .|. (scale g `unsafeShiftL` 8) .|. scale b
  where
    alpha = fromIntegral coverage * fromIntegral a `div` 255 :: Word32
    scale c = fromIntegral c * alpha `div` 255
