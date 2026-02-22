import Wlroots

namespace Tutra

abbrev State := Wlroots.WMState
abbrev Event := Wlroots.Event
abbrev Cmd := Wlroots.Cmd
abbrev Action := Wlroots.WMAction

private def launcherCmd : String := "wofi --show drun --normal-window || wofi --show drun"
private def terminalCmd : String := "foot"
private def browserCmd : String := "firefox || chromium || google-chrome-stable"

private def modShiftBit : UInt32 := (1 : UInt32) <<< 0
private def modCtrlBit : UInt32 := (1 : UInt32) <<< 2
private def modAltBit : UInt32 := (1 : UInt32) <<< 3
private def modSuperBit : UInt32 := (1 : UInt32) <<< 6

private def keySpace : UInt32 := 0x20
private def keyReturn : UInt32 := 0xFF0D
private def keyKPEnter : UInt32 := 0xFF8D
private def keyISOEnter : UInt32 := 0xFE34
private def keyEnterAscii : UInt32 := 0x0D
private def keyEscape : UInt32 := 0xFF1B
private def keyB : UInt32 := 0x62
private def keyD : UInt32 := 0x64
private def keyH : UInt32 := 0x68
private def keyJ : UInt32 := 0x6A
private def keyK : UInt32 := 0x6B
private def keyL : UInt32 := 0x6C
private def keyQ : UInt32 := 0x71

private def hasAltOrSuper (mods : UInt32) : Bool :=
  (mods &&& modAltBit) != 0 || (mods &&& modSuperBit) != 0

private def isEnterSym (sym : UInt32) : Bool :=
  sym == keyReturn || sym == keyKPEnter || sym == keyISOEnter || sym == keyEnterAscii

private def keyActions (mods sym : UInt32) : Array Action :=
  let altOrSuper : Bool := hasAltOrSuper mods
  let hasShift : Bool := (mods &&& modShiftBit) != 0
  let hasCtrl : Bool := (mods &&& modCtrlBit) != 0
  if !altOrSuper then
    #[]
  else if sym == keySpace then
    #[.toggleSplit]
  else if hasCtrl && sym == keyH then
    #[.resizeShrink]
  else if hasCtrl && sym == keyJ then
    #[.resizeShrink]
  else if hasCtrl && sym == keyK then
    #[.resizeGrow]
  else if hasCtrl && sym == keyL then
    #[.resizeGrow]
  else if sym == keyH then
    if hasShift then #[.moveLeft] else #[.focusPrev]
  else if sym == keyJ then
    if hasShift then #[.moveDown] else #[.focusNext]
  else if sym == keyK then
    if hasShift then #[.moveUp] else #[.focusPrev]
  else if sym == keyL then
    if hasShift then #[.moveRight] else #[.focusNext]
  else if sym == keyQ then
    #[.closeFocused]
  else
    #[]

private def keyDirectCmds (mods sym : UInt32) : Array Cmd :=
  let altOrSuper : Bool := hasAltOrSuper mods
  if !altOrSuper then
    #[]
  else if sym == keyEscape then
    #[.quit]
  else if sym == keyD then
    #[.spawn launcherCmd]
  else if sym == keyB then
    #[.spawn browserCmd]
  else if isEnterSym sym then
    #[.spawn terminalCmd]
  else
    #[]

def step (st : State) (ev : Event) : State × Array Cmd :=
  match ev with
  | .key mods sym =>
      Id.run do
        let (base, baseCmds) := Wlroots.handleEvent st ev
        let mut next := base
        let mut cmds := baseCmds ++ keyDirectCmds mods sym
        for a in keyActions mods sym do
          let (s2, cs2) := Wlroots.applyAction next a
          next := s2
          cmds := cmds ++ cs2
        return (next, cmds)
  | _ =>
      Wlroots.handleEvent st ev

end Tutra
