import Tutra
import Wlroots

open Tutra

partial def drainPendingEvents (h : Wlroots.Handle) : IO Unit := do
  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    IO.println s!"[lean] startup event: {repr ev}"

partial def runLoop (h : Wlroots.Handle) (st : State) : IO Unit := do
  Wlroots.compRunOnce h
  let mut current := st

  while (← Wlroots.compPollEvent h) != 0 do
    let ev ← Wlroots.readEvent h
    IO.println s!"[lean] recv event: {repr ev}"
    let (next, cmds) := step current ev
    current := next

    if cmds.isEmpty then
      let _ ← Wlroots.compApplyNoCmds h
      pure ()
    else
      for cmd in cmds do
        let _ ← Wlroots.applyCmd h cmd
        pure ()

  runLoop h current

def main : IO Unit := do
  let h ← Wlroots.compCreate
  if h == 0 then
    throw <| IO.userError "comp_create failed"

  try
    let rc ← Wlroots.compStart h
    if rc != 0 then
      drainPendingEvents h
      throw <| IO.userError s!"comp_start failed: rc={rc}"

    IO.println "[lean] compositor started"
    runLoop h {}
  finally
    Wlroots.compDestroy h
