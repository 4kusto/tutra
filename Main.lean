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

partial def drainPendingEvents (h : Wlroots.Handle) (debug : Bool) : IO Unit := do
  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    logIfDebug debug s!"[lean] startup event: {repr ev}"

partial def runLoop (h : Wlroots.Handle) (st : State) (debug : Bool) : IO Unit := do
  Wlroots.compRunOnce h
  let mut current := st
  let mut shouldQuit := false

  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    logIfDebug debug s!"[lean] recv event: {repr ev}"
    let (next, cmds) := step current ev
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
    runLoop h current debug

def main : IO Unit := do
  let debug := (← IO.getEnv "TUTRA_DEBUG").isSome
  let pointerFocusCmd := pointerFocusCmdFromEnv (← IO.getEnv "TUTRA_POINTER_FOCUS")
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

    logIfDebug debug "[lean] compositor started"
    runLoop h {} debug
  finally
    Wlroots.compDestroy h
