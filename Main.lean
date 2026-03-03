import Tutra
import Wlroots

open Tutra

private def logIfDebug (debug : Bool) (msg : String) : IO Unit := do
  if debug then
    IO.println msg

private def checkRc (label : String) (rc : UInt32) : IO Unit := do
  if rc != 0 then
    throw <| IO.userError s!"{label} failed: rc={rc}"

private def pointerFocusCmdFromEnv (mode? : Option String) : Wlroots.Cmd :=
  match mode? with
  | some "hover" => .pointerFocusHover
  | _ => .pointerFocusClick

private def parseAutoQuitTicks (v? : Option String) : Option UInt64 :=
  match v? with
  | none => none
  | some s =>
      match s.trimAscii.toString.toNat? with
      | some n =>
          if n == 0 then none else some (UInt64.ofNat n)
      | none => none

partial def drainPendingEvents (h : Wlroots.Handle) (debug : Bool) : IO Unit := do
  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    logIfDebug debug s!"[lean] startup event: {repr ev}"

partial def runLoop (h : Wlroots.Handle) (st : State) (debug : Bool) (autoQuitTick? : Option UInt64) : IO Unit := do
  Wlroots.compRunOnce h
  let mut current := st
  let mut shouldQuit := false

  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    logIfDebug debug s!"[lean] recv event: {repr ev}"
    let (next, rawCmds) := step current ev
    let mut cmds := rawCmds
    match autoQuitTick? with
    | some n =>
        match ev with
        | .tick id =>
            if id >= n then
              logIfDebug debug s!"[lean] auto-quit on tick={id}"
              cmds := cmds.push .quit
        | _ => pure ()
    | none => pure ()
    current := next

    if cmds.isEmpty then
      let rc ← Wlroots.compApplyNoCmds h
      checkRc "compApplyNoCmds" rc
      pure ()
    else
      for cmd in cmds do
        let rc ← Wlroots.applyCmd h cmd
        checkRc s!"applyCmd({repr cmd})" rc
        match cmd with
        | .quit => shouldQuit := true
        | _ => pure ()
        pure ()

  if shouldQuit then
    logIfDebug debug "[lean] compositor stopping"
  else
    runLoop h current debug autoQuitTick?

def main : IO Unit := do
  let debug := (← IO.getEnv "TUTRA_DEBUG").isSome
  let pointerFocusCmd := pointerFocusCmdFromEnv (← IO.getEnv "TUTRA_POINTER_FOCUS")
  let autoQuitTick? := parseAutoQuitTicks (← IO.getEnv "TUTRA_AUTO_QUIT_TICKS")
  let h ← Wlroots.compCreate
  if h == 0 then
    throw <| IO.userError "comp_create failed"

  try
    let rc ← Wlroots.compStart h
    if rc != 0 then
      drainPendingEvents h debug
      throw <| IO.userError s!"comp_start failed: rc={rc}"

    let pointerRc ← Wlroots.applyCmd h pointerFocusCmd
    checkRc s!"applyCmd({repr pointerFocusCmd})" pointerRc
    logIfDebug debug s!"[lean] pointer focus mode: {repr pointerFocusCmd}"
    if let some n := autoQuitTick? then
      logIfDebug debug s!"[lean] auto-quit enabled at tick >= {n}"

    logIfDebug debug "[lean] compositor started"
    runLoop h {} debug autoQuitTick?
  finally
    Wlroots.compDestroy h
