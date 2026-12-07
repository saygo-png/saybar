{-# OPTIONS_GHC -Wno-missing-export-lists #-}

module Types where

import Codec.Picture (Image, PixelRGBA8)
import Relude

type RenderResult = [RenderedGlyph]

data RenderedGlyph = RenderedGlyph
  { rgImage :: !(Image PixelRGBA8)
  , rgX :: !Int -- top-left x in pen-coordinate space
  , rgY :: !Int -- top-left y in pen-coordinate space
  }
