{-# OPTIONS_GHC -Wno-missing-export-lists #-}

module Types where

import Image (Image)
import Relude

type RenderResult = [RenderedGlyph]

data RenderedGlyph = RenderedGlyph
  { rgImage :: !Image
  , rgX :: !Int -- top-left x in pen-coordinate space
  , rgY :: !Int -- top-left y in pen-coordinate space
  }
