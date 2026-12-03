# Unit tests for modules/omniwm-shortcuts.nix. Run with `make test`; prints [ ] when all pass.
{ lib }:
let
  s = import ../modules/omniwm-shortcuts.nix { inherit lib; };
  hk = id: binding: { inherit id binding; };
  numbered = base: mk: map (n: hk "${base}.${toString n}" (mk n)) (lib.range 1 9);
in
lib.runTests {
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
    expr = s.rows (numbered "switchWorkspace" (n: "Option+${toString n}"));
    expected = [{ section = "Workspace"; title = "Switch to Workspace 1–9"; keys = "⌥1–9"; }];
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
  testSectionLowercasePrefix = {
    expr = map s.sectionOf [ "workspaceBackAndForth" "monitorSomething" ];
    expected = [ "Workspace" "Monitor" ];
  };
  testCollapsePartial = {
    expr = s.rows [ (hk "switchWorkspace.1" "Option+1") (hk "switchWorkspace.2" "Control+2") ];
    expected = [
      { section = "Workspace"; title = "Switch to Workspace 1"; keys = "⌥1"; }
      { section = "Workspace"; title = "Switch to Workspace 2"; keys = "⌃2"; }
    ];
  };
  testCollapseGap = {
    expr = map (r: r.title) (s.rows [ (hk "switchWorkspace.1" "Option+1") (hk "switchWorkspace.3" "Option+3") ]);
    expected = [ "Switch to Workspace 1" "Switch to Workspace 3" ];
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

  testRealFile = {
    expr = builtins.any (r: r.section == "Layout")
      (s.rows (builtins.fromTOML (builtins.readFile ../dotfiles/omniwm-settings.toml)).hotkeys);
    expected = true;
  };
}
