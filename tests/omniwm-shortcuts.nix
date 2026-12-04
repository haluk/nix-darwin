# Unit tests for modules/omniwm-shortcuts.nix. Run with `make test`; prints [ ] when all pass.
{ lib }:
let
  s = import ../modules/omniwm-shortcuts.nix { inherit lib; };
  hk = id: binding: { inherit id binding; };
  numbered = base: mk: map (n: hk "${base}.${toString n}" (mk n)) (lib.range 1 9);
  doc = body: "local settings: OmniWMSettings = {\n    hotkeys = {\n${body}    },\n}\nreturn settings\n";
  entry = "        {\n            binding = \"Option+Return\",\n            id = \"toggleFullscreen\",\n        },\n";
  fails = text: !(builtins.tryEval (builtins.deepSeq (s.parseHotkeys text) true)).success;
  real = s.parseHotkeys (builtins.readFile ../dotfiles/omniwm-settings.luau);
in
lib.runTests {
  testParse = {
    expr = s.parseHotkeys (doc entry);
    expected = [{ binding = "Option+Return"; id = "toggleFullscreen"; }];
  };
  testParseSkipsComments = {
    expr = builtins.length (s.parseHotkeys (doc ("        -- mine\n\n" + entry)));
    expected = 1;
  };
  testParseEmpty = {
    expr = s.parseHotkeys "local settings = {\n    hotkeys = {},\n}\n";
    expected = [ ];
  };
  testParseRejects = {
    expr = map fails [
      "local settings = {\n}\n"
      (doc (builtins.replaceStrings [ "\"Option+Return\"" ] [ "mod .. \"+Return\"" ] entry))
      (doc (builtins.replaceStrings [ "\"Option+Return\"" ] [ "{ keyCode = 36, modifiers = 1 }" ] entry))
      (doc "        makeHotkey(),\n")
      (doc "        {\n            id = \"toggleFullscreen\",\n        },\n")
      "    hotkeys = {\n${entry}"
    ];
    expected = lib.genList (_: true) 6;
  };
  # Keys that only work inside the palette or Overview are not window shortcuts.
  testInPanelKeysDropped = {
    expr = map s.sectionOf [ "paletteMode.windows" "paletteNextResult" "overviewCloseSelection" "toggleOverview" ];
    expected = [ null null null "Focus" ];
  };
  testNoDefaultRows = {
    expr = lib.filter (r: lib.hasInfix "Default" r.keys) (s.rows real);
    expected = [ ];
  };
  testNewIds = {
    expr = map s.sectionOf [ "setVisibleContainers.2" "openSettings" ];
    expected = [ null "Focus" ];
  };
  testKeysMods = {
    expr = s.formatKeys "Option+Shift+Equal";
    expected = "⌥⇧=";
  };
  testKeysArrow = {
    expr = s.formatKeys "Control+Option+Left Arrow";
    expected = "⌃⌥←";
  };
  testKeysModifierOrder = {
    expr = s.formatKeys "Shift+Option+Control+K";
    expected = "⌃⌥⇧K";
  };
  testKeysMisc = {
    expr = map s.formatKeys [ "Option+Return" "Option+Grave" "Control+Command+Tab" "Option+Period" "Option+Minus" ];
    expected = [ "⌥↩" "⌥`" "⌃⌘⇥" "⌥." "⌥-" ];
  };
  testUnknownKey = {
    expr = s.formatKeys "Option+Page Up";
    expected = "⌥ Page Up";
  };

  testTitleOverride = {
    expr = map s.titleOf [ "resizeFocusedWindow.grow" "resizeGrow.horizontal" "resizeShrink.vertical" "workspaceBackAndForth" ];
    expected = [ "Grow Focused Window" "Grow Horizontally" "Shrink Vertically" "Last Workspace" ];
  };
  testTitleDerived = {
    expr = map s.titleOf [ "focus.left" "toggleFullscreen" "balanceSizes" "openCommandPalette" ];
    expected = [ "Focus Left" "Toggle Fullscreen" "Balance Sizes" "Open Command Palette" ];
  };

  testSections = {
    expr = map s.sectionOf [ "switchWorkspace.3" "focus.up" "move.down" "focusMonitorNext" "toggleSplit" "moveContainer.left" "someFutureAction" ];
    expected = [ "Workspace" "Focus" "Move" "Monitor" "Layout" "Container" "Layout" ];
  };
  testNiriDropped = {
    expr = map s.sectionOf [
      "focusColumn.2" "moveColumnToFirst" "toggleColumnTabbed" "toggleContainerFullPrimarySpan"
      "expandContainerToAvailablePrimarySpan" "resizeContainerPrimarySpan.grow" "resetWindowSecondarySpan"
      "moveColumnToWorkspaceUp"
    ];
    expected = lib.genList (_: null) 8;
  };

  testRowsFilter = {
    expr = s.rows [ (hk "toggleSplit" "Unassigned") (hk "focusColumnFirst" "Option+Home") (hk "balanceSizes" "Option+Shift+B") ];
    expected = [{ section = "Layout"; title = "Balance Sizes"; keys = "⌥⇧B"; }];
  };
  testCollapse = {
    expr = s.rows (numbered "toggleScratchpad" (n: "Option+${toString n}"));
    expected = [{ section = "Layout"; title = "Toggle Scratchpad 1–9"; keys = "⌥1–9"; }];
  };
  # OmniWM numbers workspaces from 0 in IDs (switchWorkspace.0 is the "1" key).
  testCollapseZeroBased = {
    expr = s.rows (map (n: hk "switchWorkspace.${toString n}" "Option+${toString (n + 1)}") (lib.range 0 8));
    expected = [{ section = "Workspace"; title = "Switch to Workspace 1–9"; keys = "⌥1–9"; }];
  };
  testZeroBasedSingleTitle = {
    expr = map (r: r.title) (s.rows [ (hk "switchWorkspace.0" "Option+1") (hk "switchWorkspace.1" "Control+2") ]);
    expected = [ "Switch to Workspace 1" "Switch to Workspace 2" ];
  };
  # Review finding 1: 0-based numbering comes from the ID set, not from whether .0 is bound.
  testZeroBasedWithoutZeroBound = {
    expr = s.rows (map (n: hk "switchWorkspace.${toString n}" "Option+${toString (n + 1)}") (lib.range 1 3));
    expected = [
      { section = "Workspace"; title = "Switch to Workspace 2"; keys = "⌥2"; }
      { section = "Workspace"; title = "Switch to Workspace 3"; keys = "⌥3"; }
      { section = "Workspace"; title = "Switch to Workspace 4"; keys = "⌥4"; }
    ];
  };
  testOneBasedStaysOneBased = {
    expr = map (r: r.title) (s.rows [ (hk "toggleScratchpad.1" "Option+F1") (hk "toggleScratchpad.2" "Control+F2") ]);
    expected = [ "Toggle Scratchpad 1" "Toggle Scratchpad 2" ];
  };
  # Review finding 2: Niri-only actions without "Column"/"Span" in their ID.
  testNiriDroppedWindowInColumn = {
    expr = map s.sectionOf [
      "focusWindowTop" "focusWindowBottom" "focusWindowDownOrTop" "focusWindowUpOrBottom"
      "moveWindowDownOrToWorkspaceDown" "moveWindowUpOrToWorkspaceUp"
    ];
    expected = lib.genList (_: null) 6;
  };
  # Review finding 3: media/volume/panel toggles go to Focus, by their real IDs.
  testFocusExtrasRealIds = {
    expr = map s.sectionOf [
      "volumeMute" "mediaPlayPause" "mediaNext" "mediaPrevious" "closeFocusedWindow" "setWindowMark"
      "removeWindowMark" "toggleWorkspaceBarVisibility" "toggleHiddenBarPanel" "toggleSystemStats"
    ];
    expected = lib.genList (_: "Focus") 10;
  };
  # Every special-cased ID must exist in the real settings, so a rename in OmniWM gets caught.
  testSpecialIdsExist = {
    expr =
      let
        ids = map (h: builtins.head (lib.splitString "." h.id)) real;
      in
      # 0.9 writes no entries for unassigned toggleShellWidget actions.
      lib.filter (id: !(lib.elem id ids)) (lib.remove "toggleShellWidget" s.focusExtras ++ s.zeroBased);
    expected = [ ];
  };
  testSectionLowercasePrefix = {
    expr = map s.sectionOf [ "workspaceBackAndForth" "monitorSomething" ];
    expected = [ "Workspace" "Monitor" ];
  };
  testCollapsePartial = {
    expr = s.rows [ (hk "toggleScratchpad.1" "Option+1") (hk "toggleScratchpad.2" "Control+2") ];
    expected = [
      { section = "Layout"; title = "Toggle Scratchpad 1"; keys = "⌥1"; }
      { section = "Layout"; title = "Toggle Scratchpad 2"; keys = "⌃2"; }
    ];
  };
  testCollapseGap = {
    expr = map (r: r.title) (s.rows [ (hk "toggleScratchpad.1" "Option+1") (hk "toggleScratchpad.3" "Option+3") ]);
    expected = [ "Toggle Scratchpad 1" "Toggle Scratchpad 3" ];
  };
  testOrder = {
    expr = map (r: r.section) (s.rows [ (hk "balanceSizes" "Option+Shift+B") (hk "focus.left" "Option+Left Arrow") ]);
    expected = [ "Focus" "Layout" ];
  };

  testLuauEmpty = {
    expr = s.luau [ ];
    expected = "return {\n}\n";
  };
  testLuauEscaping = {
    expr = lib.hasInfix ''keys = "⌥\\"'' (s.luau [ (hk "balanceSizes" "Option+Backslash") ]);
    expected = true;
  };
  testLuauRow = {
    expr = s.luau [ (hk "balanceSizes" "Option+Shift+B") ];
    expected = "return {\n  { section = \"Layout\", title = \"Balance Sizes\", keys = \"⌥⇧B\" },\n}\n";
  };

  # The list is written into init.luau in place of a marker (a widget's init.luau can't
  # require files from its own folder: "./x" resolves next to the folder).
  testFill = {
    expr = s.fill "local S = {} --[[@SHORTCUTS@]]\n" [ (hk "balanceSizes" "Option+Shift+B") ];
    expected = "local S = {\n  { section = \"Layout\", title = \"Balance Sizes\", keys = \"⌥⇧B\" },\n}\n";
  };
  testFillNeedsMarker = {
    expr = (builtins.tryEval (s.fill "local S = {}\n" [ ])).success;
    expected = false;
  };

  testRealFile = {
    expr = builtins.any (r: r.section == "Layout")
      (s.rows real);
    expected = true;
  };
}
