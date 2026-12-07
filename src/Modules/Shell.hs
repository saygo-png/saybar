module Modules.Shell (shellModule) where

import Module
import Relude
import System.Process.Typed

-- | Show the output of a command, refreshed every @interval@ milliseconds.
shellModule :: Text -> Int -> BarModule
shellModule cmd interval =
  BarModule
    { start = \env -> getOutput <$ everyMs interval env
    , render = textRender
    }
  where
    getOutput :: IO Text
    getOutput = do
      (out, err) <- readProcess_ $ proc (toString cmd) []
      putStrLn $ decodeUtf8 err
      pure . mconcat . lines $ decodeUtf8 @Text @LByteString out
