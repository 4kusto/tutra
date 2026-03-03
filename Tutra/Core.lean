import Wlroots

namespace Tutra

abbrev State := Wlroots.WMState
abbrev Event := Wlroots.Event
abbrev Cmd := Wlroots.Cmd
abbrev Action := Wlroots.WMAction

private def sessionEnvPrefix : String :=
  "env DBUS_SESSION_BUS_ADDRESS=\"${DBUS_SESSION_BUS_ADDRESS:-unix:path=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/bus}\" " ++
  "XDG_SESSION_TYPE=\"${XDG_SESSION_TYPE:-wayland}\" " ++
  "XDG_CURRENT_DESKTOP=\"${XDG_CURRENT_DESKTOP:-tutra}\""

private def withSessionEnv (cmd : String) : String :=
  sessionEnvPrefix ++ " " ++ cmd

private def launcherCmd : String := withSessionEnv "wofi --show drun"
private def terminalCmd : String := withSessionEnv "foot"
private def browserCmd : String :=
  withSessionEnv "firefox || chromium || google-chrome-stable"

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

private def clampWeight (w : Int) : Int :=
  max 20 (min 300 w)

private def idWeight (st : State) (id : UInt64) : Nat :=
  Int.toNat <| clampWeight (st.weights.getD id 100)

private def insertCol (cols : Array (Array UInt64)) (idx : Nat) (col : Array UInt64) : Array (Array UInt64) :=
  Id.run do
    let pos := Nat.min idx cols.size
    let mut out : Array (Array UInt64) := #[]
    let mut i := 0
    while i < cols.size do
      if i == pos then
        out := out.push col
      out := out.push cols[i]!
      i := i + 1
    if pos == cols.size then
      out := out.push col
    return out

private def removeEmptyCols (cols : Array (Array UInt64)) : Array (Array UInt64) :=
  cols.filter (fun c => !c.isEmpty)

private def findPos (cols : Array (Array UInt64)) (id : UInt64) : Option (Nat × Nat) :=
  Id.run do
    let mut ci := 0
    while ci < cols.size do
      let col := cols[ci]!
      let mut ri := 0
      while ri < col.size do
        if col[ri]! == id then
          return some (ci, ri)
        ri := ri + 1
      ci := ci + 1
    return none

private def removeIdFromCols (cols : Array (Array UInt64)) (id : UInt64) : Array (Array UInt64) :=
  removeEmptyCols <| cols.map (fun col => col.filter (fun x => x != id))

private def rowLayout (st : State) (col : Array UInt64) (x : Nat) (w : Nat) : List (UInt64 × Nat × Nat × Nat × Nat) :=
  if col.isEmpty then
    []
  else
    let n := col.size
    let sumW := Id.run do
      let mut i := 0
      let mut s := 0
      while i < n do
        s := s + idWeight st col[i]!
        i := i + 1
      if s == 0 then 1 else s
    let rec go (i : Nat) (cursor : Nat) (acc : List (UInt64 × Nat × Nat × Nat × Nat)) :=
      if i >= n then
        acc.reverse
      else
        let id := col[i]!
        let wi := idWeight st id
        let next := if i + 1 == n then st.screenH else cursor + (st.screenH * wi) / sumW
        go (i + 1) next ((id, x, cursor, w, next - cursor) :: acc)
    go 0 0 []

private def layoutCmds (st : State) : Array Cmd :=
  let cols := st.cols
  let n := cols.size
  let rectCmds :=
    if n == 0 then
      #[]
    else
      Id.run do
        let mut cmds : Array Cmd := #[]
        let mut i := 0
        let mut cursor := 0
        while i < n do
          let next := if i + 1 == n then st.screenW else (st.screenW * (i + 1)) / n
          for (id, x, y, w, h) in rowLayout st cols[i]! cursor (next - cursor) do
            cmds := cmds.push (.setRect id (UInt32.ofNat x) (UInt32.ofNat y) (UInt32.ofNat w) (UInt32.ofNat h))
          cursor := next
          i := i + 1
        cmds
  match st.focus with
  | some fid => rectCmds.push (.focusId fid)
  | none => rectCmds

private def toggleSplitFocused (st : State) : State × Array Cmd :=
  match st.focus with
  | none => (st, #[])
  | some fid =>
      match findPos st.cols fid with
      | none => (st, #[])
      | some (ci, _) =>
          let col := st.cols[ci]!
          if col.size > 1 then
            let colsRemoved := removeIdFromCols st.cols fid
            let cols' := insertCol colsRemoved (ci + 1) #[fid]
            let st' := { st with cols := cols', lastEvent := "toggleSplit:splitOut" }
            (st', layoutCmds st')
          else
            let colsRemoved := removeIdFromCols st.cols fid
            if colsRemoved.isEmpty then
              (st, #[])
            else
              let tgtIdx :=
                if ci > 0 then
                  ci - 1
                else
                  0
              if tgtIdx < colsRemoved.size then
                let tgt := colsRemoved[tgtIdx]!
                let st' := { st with cols := colsRemoved.set! tgtIdx (tgt.push fid), lastEvent := "toggleSplit:mergeIn" }
                (st', layoutCmds st')
              else
                (st, #[])

private def keyActions (mods sym : UInt32) : Array Action :=
  let altOrSuper : Bool := hasAltOrSuper mods
  let hasShift : Bool := (mods &&& modShiftBit) != 0
  let hasCtrl : Bool := (mods &&& modCtrlBit) != 0
  if !altOrSuper then
    #[]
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
        if hasAltOrSuper mods && sym == keySpace then
          let (s2, cs2) := toggleSplitFocused next
          next := s2
          cmds := cmds ++ cs2
        for a in keyActions mods sym do
          let (s2, cs2) := Wlroots.applyAction next a
          next := s2
          cmds := cmds ++ cs2
        return (next, cmds)
  | _ =>
      Wlroots.handleEvent st ev

end Tutra
