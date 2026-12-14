# FIBPS Viewer 3D Preview Design

## Intent

Add an interactive 3D height-map preview to the FIBPS viewer (`Viewer.FIBPS`) so users can inspect surface topography, wear tracks, and step heights in 3D without leaving the viewer.

## Approaches Considered

1. **Native Windows OpenGL (`Winapi.OpenGL`) — Chosen**
   - Custom `TCustomControl` (`THeightMap3DControl`) using a Windows OpenGL context (`opengl32.dll`, `wglCreateContext`, `wglUseFontBitmapsW`).
   - Needs no extra runtime DLLs, BPLs, or browser processes, starts instantly, and keeps `ELNPluginCore` and headless MCP hosts free of an OpenGL dependency.
2. **WebView2 (`TEdgeBrowser`) with WebGL**
   - Richer text/shader flexibility, but adds `vcledge` dependency, WebView2 startup/reparenting/teardown complexity, and async round-trips for `Copy Image` and `Save`.
3. **Pure Delphi CPU renderer**
   - Zero GPU/OpenGL dependencies, but slower interactive rotation on large grids and requires custom rasterization and shading code.

## Scope and Non-Goals

- In scope: `Viewer.FIBPS` (`unit_HeightMap3DMesh.pas`, `unit_HeightMap3D.pas`, `frame_FIBPSViewer.pas/.dfm`, `ELNFIBPSViewer.dpk/.dproj`) and DUnitX unit tests for the mesh builder (`test_HeightMap3DMesh.pas`).
- Out of scope: `GetPreviewBitmap` stays 2D (`FBitmap`) so headless thumbnail generation never initializes OpenGL. `ELNPluginCore` and `Viewer.VK4` are not modified in this change, though `unit_HeightMap3DMesh` and `unit_HeightMap3D` are kept decoupled from `TFIBPSData` for future reuse.

## UI and Interaction Contract

- **Toolbar toggle:** `btn3D` (`TRzBitBtn`, `Caption = '3D'`, `AllowAllUp = True`, `GroupIndex = 3`) in `pnlToolbar`, independent of `Flatten` and 2D tools.
- **Layout:** When `3D` is active, `ScrollBox` is hidden and `pnl3DBar` + `pnl3DHost` (hosting `THeightMap3DControl`) are shown in `pnlCenter`. `pbLegend` and the recipe panel remain visible.
- **3D control bar (`pnl3DBar`):**
  - Z-scale slider (`tbZScale`, `0.1x` to `5.0x`, default `1.0x`) with live readout (`lblZScaleVal`).
  - `Wireframe` toggle (`btnWireframe`).
  - `Reset View` button (`btnReset3D`).
- **Tool switching:** Selecting any 2D map tool (`Profile`, `Distance`, `Roughness`, `Step Height`, `Wear Track`) while in 3D automatically switches back to 2D. Pressing `Escape` while in 3D (with no active 2D tool) returns to 2D.
- **Flatten sync:** Toggling `Flatten` updates the 3D surface and display range immediately.
- **Camera controls:** Left-drag orbits (yaw/pitch), right-drag or middle-drag (or Shift+left-drag) pans, mouse wheel zooms, double-click resets to the default isometric view.
- **Export & state:** In 3D mode, `Copy Image` and `Save` (PNG) capture the OpenGL back buffer via `CaptureBitmap`. `SaveState`/`RestoreState` persist `view3D`, `zScale`, `wireframe`, `yaw`, `pitch`, and `distance`.

## Rendering and Edge-Case Contract

- **Downsampling:** Grids larger than `256 x 256` are downsampled to at most `256 x 256`, preserving exact corner endpoints and physical XY aspect ratio (`PhysW / PhysH`, falling back to `PixW / PixH` when physical size is zero).
- **NaN & spikes:** Triangles touching `NaN`/infinite heights are skipped. Heights outside `[MinH, MaxH]` (such as wear-track spikes when spike-capped) are clamped to `[0, 1]`.
- **Z auto-relief:** At `ZScale = 1.0`, the display height span maps to `0.30` of the maximum XY span (`HalfZ = 0.15`).
- **Normals & lighting:** Smooth per-vertex normals from finite-difference slopes (falling back to `(0, 0, 1)` on flat or isolated vertices), two-sided directional lighting with `GL_NORMALIZE` and `GL_COLOR_MATERIAL`, and `FPalette` vertex colors.
- **Axes & theme:** Wireframe bounding box with physical X, Y, and Z min/max labels rendered with `wglUseFontBitmapsW`. Background and label colors follow `unit_ELNThemeHelper`.
- **Fallback:** If OpenGL context creation fails, the control paints a themed fallback message instead of crashing.
