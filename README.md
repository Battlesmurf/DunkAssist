# DunkAssist

DunkAssist is a native macOS app built with SwiftUI and AppKit. It captures displays or selected apps with ScreenCaptureKit and recognizes local text and image patterns using Apple Vision and Core Graphics.

## Detector

- Live capture of the whole selected display, with DunkAssist excluded from the captured image.
- Separate live previews for selected apps.
- Multiple named search regions, each scoped to a source and holding its own rule.
- Region editing, activation, color-wheel labeling, zoom, pan, and pixel selection.
- Text, HA/SH/Perf star, Male/Female, free color, signed integer, and six-value IV searches.

## Macro builder

The macro builder is a three-panel Scratch-style editor: categories and draggable blocks on the left, an open workspace in the middle, and settings for the selected block on the right. It supports multiple independent start scripts, each triggered by the Run button, a configurable global shortcut, or a named message.

Control blocks include wait, wait-until, repeat-count, repeat-until, forever, if/elif/else, and stop. A repeat-until condition is an expression socket: drag a detector or operator block into it. It does not have a built-in “hit in region” condition. Expressions include and, or, not, contains, equality, numeric comparisons, text and numeric constants, and variable reads.

Detector blocks can scan text, color, gender, star, number, or IV combinations in a chosen region. Mouse blocks move, click, or drag; keyboard blocks press, hold, or release a key. Variables can be set, changed, and read. Selected blocks can be saved as reusable functions and called from any script. A notification block can display a macOS notification, and message blocks can start message-triggered scripts.

The editor supports drag placement before, after, and inside compatible blocks; deep copy with fresh IDs; Delete; undo/redo through the buttons and ⌘Z/⌘⇧Z; and local save/open. Start scripts can be freely positioned on the sandbox and their locations are saved. Scroll over the workspace to zoom, with toolbar controls for precise adjustments, and right-drag to pan around the code. A saved global default post-action delay (0 ms by default, with ms or s units) is applied when new mouse and keyboard blocks are added; clicks and key presses can also repeat a chosen number of times with a configurable gap. The Wait block accepts ms, s, and minutes.

Comments are text-only blocks with color and font-size controls. Sound blocks play built-in macOS sounds or a selected MP3. A repeat-until-key block can stop on a physical key or the floating overlay button created by an overlay-button block. While running, the current block and enclosing loops are outlined; the optional numbered log reports actions such as key presses, scans, and cursor movement. The app navigation sidebar can collapse, and the code/inspector split can be resized. Action blocks use distinct blue shades. Ctrl+Shift+P pauses or resumes the armed macro globally. Ctrl+Shift+S stops all running scripts.

## Architecture and extending the block set

- `MacroScript` stores one trigger and an ordered list of root blocks. `SavedMacro` stores scripts and reusable functions and can still decode the earlier saved format containing a single `blocks` list.
- `MacroBlock` is a Codable tree node with a unique UUID, a block kind, editable string values, named expression inputs, command children, an else branch, and optional elif branches.
- `MacroEditorStore` owns the editable program, persistence, history, safe tree insertion/removal, and block movement. Palette drops construct new nodes. Moving checks compatibility and rejects a target inside the source subtree. `deepCopy()` recursively generates fresh UUIDs.
- `MacroBuilderView` and `MacroBlockCard` render the native panels, sockets, stacks, and drop targets. `MacroRunner` interprets scripts asynchronously and shares pause/stop state across concurrently triggered scripts.
- Detector blocks call back into the detector with a `MacroBlock`, so block kind and selected region map to the existing region detector. The detector keeps its rule settings on the region.

To add a block, add its kind and category/icon/input-slot behavior to `MacroBlockKind`, give it defaults in `MacroBlock.init(kind:)`, add its inspector controls in `MacroBuilderView.blockInspector`, then implement command execution in `MacroRunner.execute` or expression evaluation in `evaluate`/`value`. Add named inputs to `inputSlots` when it needs nested expressions. For a new container, render its child drop list in `MacroBlockCard` and add its destination to `MacroContainer` and `MacroEditorStore.insert` so tree movement stays validated and undoable.

## Build

Open `DunkAssist.xcodeproj` in Xcode 16.2 or newer and run the `DunkAssist` scheme on macOS 15 or newer. The app requires Screen Recording permission for capture and Accessibility permission for mouse and keyboard actions.

A universal macOS build can be produced with `ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO`.

## Beta installer

The 0.2.0 beta DMG contains a universal app for Apple Silicon and Intel, plus the `Egg Test 1` saved macro. DunkAssist uses only Apple frameworks shipped with macOS; there are no third-party runtime dependencies to install. On first launch and after each app build update, a setup sheet checks macOS 15+, Screen Recording, and Accessibility/Post Event access. It reports `DA-000`, `DA-001`, `DA-101`, or `DA-201` with a repair path. The app menu also includes the setup checks and uninstall choices. Uninstall can keep saved macros or remove app preferences and saved macros.

This beta is ad hoc signed and not notarized. When macOS blocks the first launch, Control-click DunkAssist.app and choose **Open**. A Developer ID certificate is needed for a signed and notarized public release.
