{-# LANGUAGE DeriveAnyClass #-}

module Modules.Workspaces (
  workspaceModule,
  Workspace (..),
  WorkspaceState (..),
  renderWorkspaces,
) where

import Codec.Picture (PixelRGBA8 (PixelRGBA8))
import Data.Map qualified as Map
import Data.Text qualified as T
import Module
import Relude hiding (get, put)
import Sayland
import Utils

data WorkspaceState = Active | Urgent | Hidden | Inactive
  deriving stock (Show, Eq, Ord, Generic)
  deriving anyclass (NFData)

-- | Accumulation phase: all fields optional as events trickle in.
data PendingWorkspace = PendingWorkspace
  { pwName :: Maybe Text
  , pwCoordinates :: Maybe Int
  , pwState :: Maybe WorkspaceState
  }
  deriving stock (Show, Generic)
  deriving anyclass (NFData)

-- | Render phase: fully resolved, no Maybes, safe to use directly.
data Workspace = Workspace
  { wsName :: Text
  , wsCoordinates :: Int
  , wsState :: WorkspaceState
  }
  deriving stock (Show, Eq, Generic)
  deriving anyclass (NFData)

type WorkspaceMap = Map Word32 PendingWorkspace

-- | `pending` collects events until `done` promotes it to `shown`,
--   so rendering always sees a consistent snapshot.
data WorkspacesState = WorkspacesState
  { pending :: !WorkspaceMap
  , shown :: ![Workspace]
  }

-- | Workspace list, driven by the ext-workspace-v1 protocol.
workspaceModule :: BarModule
workspaceModule =
  BarModule
    { initial = WorkspacesState mempty []
    , subscribe = subscribeWorkspaces
    , view = (.shown)
    , render = renderWorkspaces
    }

-- | Register the workspace event handlers and bind the workspace manager.
subscribeWorkspaces :: ModuleEnv -> ((WorkspacesState -> WorkspacesState) -> IO ()) -> Wayland Client ()
subscribeWorkspaces env update = do
  onEventDo $ \_ -> \case
    Event_ext_workspace_manager_v1_done -> liftIO $ update commit
    _ -> pass

  onEventDo $ \oid ev ->
    liftIO . update $ \s -> s{pending = workspaceEventsHandler s.pending (fromAnyObjectID oid) ev}

  void $ bindToInterface @Ext_workspace_manager_v1 env.registry
  where
    commit s = maybe s (\resolved -> s{shown = resolved}) (resolveWorkspaces s.pending)

workspaceEventsHandler :: WorkspaceMap -> Word32 -> Event_ext_workspace_handle_v1 -> WorkspaceMap
workspaceEventsHandler workspaces oid = \case
  Event_ext_workspace_handle_v1_name name -> update $ \w -> w{pwName = Just $ fromWlText name}
  Event_ext_workspace_handle_v1_coordinates cords -> update $ \w -> w{pwCoordinates = Just . fi . sum $ decodeCoordinates cords}
  Event_ext_workspace_handle_v1_state wState -> update $ \w -> w{pwState = Just $ decodeState wState}
  Event_ext_workspace_handle_v1_removed -> Map.delete oid workspaces
  _ -> workspaces
  where
    update f = Map.insert oid (f current) workspaces
    current = Map.findWithDefault (PendingWorkspace Nothing Nothing Nothing) oid workspaces

    decodeState s
      | s.state_urgent = Urgent
      | s.state_active = Active
      | s.state_hidden = Hidden
      | otherwise = Inactive

    -- Coordinates are an array of uints.
    decodeCoordinates :: WlArray -> [WlUInt]
    decodeCoordinates (WlArray bytes) = unfoldr next bytes
      where
        next rest = case runWireGet getWlUInt [] rest of
          (Right uint, rest', _) -> Just (uint, rest')
          (Left _, _, _) -> Nothing

{- | Promote a WorkspaceMap to a clean sorted [Workspace].
  Returns Nothing if any workspace is still missing fields.
-}
resolveWorkspaces :: WorkspaceMap -> Maybe [Workspace]
resolveWorkspaces m =
  sortOn (.wsCoordinates) <$> traverse promote (Map.elems m)
  where
    promote (PendingWorkspace (Just n) (Just c) (Just s)) = Just (Workspace n c s)
    promote _ = Nothing

{- | Render the workspace list.
  Active workspace is highlighted, Urgent is marked, Hidden is skipped.
-}
renderWorkspaces :: RenderFrom [Workspace]
renderWorkspaces ctx workspaces = textRender ctx visible
  where
    -- TODO: implement different colors
    _activeColor = PixelRGBA8 251 241 199 255
    _urgentColor = PixelRGBA8 251 73 52 255

    visible = T.intercalate " " $ mapMaybe toLabel workspaces

    toLabel w = case w.wsState of
      Hidden -> Nothing
      Active -> Just ("[" <> w.wsName <> "]")
      Urgent -> Just ("!" <> w.wsName <> "!")
      Inactive -> Just w.wsName
