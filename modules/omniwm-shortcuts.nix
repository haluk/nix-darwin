# Turns OmniWM's [[hotkeys]] (from dotfiles/omniwm-settings.toml) into the Luau list that
# the Control Center "Shortcuts" tab shows (dotfiles/omniwm-widgets/control-center).
# Only assigned keys that work on Dwindle workspaces; sections follow
# https://omniwm.app/guides/keyboard-shortcuts/. Tests: tests/omniwm-shortcuts.nix.
{ lib }:
let
  inherit (lib) hasPrefix hasInfix elem;

  sectionOrder = [ "Workspace" "Focus" "Move" "Monitor" "Layout" "Container" ];

  # Output order is fixed (⌃⌥⇧⌘) whatever order OmniWM writes them in.
  modifiers = [
    { name = "Control"; sym = "⌃"; }
    { name = "Option"; sym = "⌥"; }
    { name = "Shift"; sym = "⇧"; }
    { name = "Command"; sym = "⌘"; }
  ];
  keySymbols = {
    Equal = "="; Minus = "-"; Period = "."; Comma = ","; Slash = "/"; Semicolon = ";";
    Grave = "`"; Backslash = "\\"; Quote = "'";
    Return = "↩"; Tab = "⇥"; Space = "␣"; Escape = "⎋"; Delete = "⌫";
    "Left Arrow" = "←"; "Right Arrow" = "→"; "Up Arrow" = "↑"; "Down Arrow" = "↓";
  };

  formatKeys = binding:
    let
      parts = lib.splitString "+" binding;
      mods = lib.init parts;
      key = lib.last parts;
      # Hyper is OmniWM's name for all four modifiers.
      held = m: elem m.name mods || elem "Hyper" mods;
      modText = lib.concatMapStrings (m: if held m then m.sym else "") modifiers;
      keyText =
        if keySymbols ? ${key} then keySymbols.${key}
        else if builtins.stringLength key == 1 then key
        else " " + key;
    in
    modText + keyText;

  capitalize = s: lib.toUpper (builtins.substring 0 1 s) + builtins.substring 1 (-1) s;
  isUpper = c: c == lib.toUpper c && c != lib.toLower c;
  words = s: builtins.replaceStrings [ " To " ] [ " to " ]
    (capitalize (lib.concatMapStrings (c: if isUpper c then " " + c else c) (lib.stringToCharacters s)));

  titles = {
    "resizeFocusedWindow.grow" = "Grow Focused Window";
    "resizeFocusedWindow.shrink" = "Shrink Focused Window";
    "resizeGrow.horizontal" = "Grow Horizontally";
    "resizeGrow.vertical" = "Grow Vertically";
    "resizeShrink.horizontal" = "Shrink Horizontally";
    "resizeShrink.vertical" = "Shrink Vertically";
    workspaceBackAndForth = "Last Workspace";
    switchWorkspace = "Switch to Workspace";
    moveToWorkspace = "Move Window to Workspace";
    focusPrevious = "Previously Focused Window";
  };

  splitId = id:
    let parts = lib.splitString "." id;
    in { base = builtins.head parts; suffix = lib.concatStringsSep "." (builtins.tail parts); };

  titleOf = id:
    let inherit (splitId id) base suffix;
    in titles.${id} or (
      let baseTitle = titles.${base} or (words base);
      in if suffix == "" then baseTitle else "${baseTitle} ${words suffix}"
    );

  # Niri-only actions (columns, spans, windows within a column) do nothing on Dwindle.
  niriIds = [
    "focusWindowTop" "focusWindowBottom" "focusWindowDownOrTop" "focusWindowUpOrBottom"
    "moveWindowDownOrToWorkspaceDown" "moveWindowUpOrToWorkspaceUp"
  ];
  isNiri = base:
    hasInfix "Column" base || hasInfix "PrimarySpan" base || hasInfix "SecondarySpan" base
    || hasPrefix "traverse" base || elem base niriIds;

  # Guide puts these app/panel toggles under Focus even though some say "Workspace".
  # testSpecialIdsExist checks each name against the real settings.
  focusExtras = [
    "openCommandPalette" "openMenuAnywhere" "toggleOverview" "toggleQuakeTerminal" "toggleShellWidget"
    "toggleWorkspaceBarVisibility" "toggleHiddenBarPanel" "toggleSystemStats" "closeFocusedWindow"
    "setWindowMark" "removeWindowMark" "volumeUp" "volumeDown" "volumeMute"
    "mediaPlayPause" "mediaNext" "mediaPrevious"
  ];

  # Numbered sets whose IDs count from 0 (switchWorkspace.0 is the "1" key); shown from 1.
  zeroBased = [ "switchWorkspace" "moveToWorkspace" "focusColumn" "moveColumnToWorkspace" ];

  sectionOf = id:
    let
      base = (splitId id).base;
      lower = lib.toLower base; # workspaceBackAndForth starts lowercase
    in
    if isNiri base then null
    else if base == "toggleWorkspaceLayout" then "Layout"
    else if elem base focusExtras then "Focus"
    else if hasInfix "monitor" lower then "Monitor"
    else if hasInfix "workspace" lower then "Workspace"
    else if hasPrefix "moveContainer" base then "Container"
    else if hasPrefix "focus" base then "Focus"
    else if hasPrefix "move" base then "Move"
    else "Layout";

  numberOf = id: let m = builtins.match "(.*)\\.([0-9]+)" id; in if m == null then null else lib.toInt (lib.elemAt m 1);

  # Workspace 1..9 bound to Option+1..9 becomes one "1–9" row. Only when the numbers
  # run 1..k without gaps and the bindings differ in nothing but that number.
  collapse = base: entries:
    let
      offset = if elem base zeroBased then 1 else 0;
      baseTitle = titles.${base} or (words base);
      sorted = lib.sort (a: b: a.n < b.n) (map (e: e // { n = e.n + offset; }) entries);
      k = builtins.length sorted;
      first = builtins.head sorted;
      stem = lib.removeSuffix "1" first.binding;
      uniform = k >= 2 && map (e: e.n) sorted == lib.range 1 k
        && lib.hasSuffix "1" first.binding
        && lib.all (e: e.binding == stem + toString e.n) sorted;
      range = "1–${toString k}";
    in
    if uniform then [{
      inherit (first) section idx;
      title = "${baseTitle} ${range}";
      keys = lib.removeSuffix "1" (formatKeys first.binding) + range;
    }]
    else map (e: single e // { title = "${baseTitle} ${toString e.n}"; }) sorted;

  single = e: { inherit (e) section idx; title = titleOf e.id; keys = formatKeys e.binding; };

  rows = hotkeys:
    let
      kept = lib.filter (e: e.section != null) (lib.imap0
        (idx: h: { inherit idx; inherit (h) id binding; section = if h.binding == "Unassigned" then null else sectionOf h.id; n = numberOf h.id; })
        hotkeys);
      plain = map single (lib.filter (e: e.n == null) kept);
      grouped = lib.groupBy (e: (splitId e.id).base) (lib.filter (e: e.n != null) kept);
      numbered = lib.concatLists (lib.mapAttrsToList collapse grouped);
      rank = r: lib.lists.findFirstIndex (s: s == r.section) 0 sectionOrder;
      ordered = lib.sort (a: b: if rank a != rank b then rank a < rank b else a.idx < b.idx) (plain ++ numbered);
    in
    map (r: { inherit (r) section title keys; }) ordered;

  table = hotkeys:
    let line = r: "  { section = ${builtins.toJSON r.section}, title = ${builtins.toJSON r.title}, keys = ${builtins.toJSON r.keys} },\n";
    in "{\n" + lib.concatMapStrings line (rows hotkeys) + "}";

  luau = hotkeys: "return " + table hotkeys + "\n";

  # The widget's init.luau can't require a file from its own folder ("./x" in an init.luau
  # resolves next to the folder), so the list is written into it in place of this marker.
  marker = "{} --[[@SHORTCUTS@]]";
  fill = source: hotkeys:
    assert lib.assertMsg (lib.hasInfix marker source) "omniwm-shortcuts: init.luau has no ${marker} marker";
    builtins.replaceStrings [ marker ] [ (table hotkeys) ] source;

  # init.luau with the list from an OmniWM settings.toml filled in.
  fillFile = initPath: settingsPath:
    fill (builtins.readFile initPath) ((builtins.fromTOML (builtins.readFile settingsPath)).hotkeys or [ ]);
in
{
  inherit sectionOrder formatKeys titleOf sectionOf rows luau fill fillFile focusExtras zeroBased;
}
