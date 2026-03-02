import Lake

open System Lake DSL

private def splitWS (s : String) : Array String :=
  (s.splitToList (fun c => c.isWhitespace)).filter (fun t => t != "") |>.toArray

private def readPkgConfig (args : Array String) : IO (Array String) := do
  try
    let out ← IO.Process.output { cmd := "pkg-config", args := args }
    if out.exitCode == 0 then
      return splitWS out.stdout
    return #[]
  catch _ =>
    return #[]

private def readPkgConfigFirst (argSets : Array (Array String)) : IO (Array String) := do
  for args in argSets do
    let out ← readPkgConfig args
    if !out.isEmpty then
      return out
  return #[]

private def wlrootsLibs : Array String :=
  run_io do
    let wlr ← readPkgConfigFirst #[
      #["--libs", "wlroots"],
      #["--libs", "wlroots-0.19"]
    ]
    if wlr.isEmpty then
      throw <| IO.userError
        "wlroots pkg-config libs were not found. Run inside nix develop and regenerate .lake/config."
    let wl ← readPkgConfig #["--libs", "wayland-server"]
    let xkb ← readPkgConfig #["--libs", "xkbcommon"]
    return wlr ++ wl ++ xkb

package tutra where
  moreLinkArgs := wlrootsLibs

require Wlroots from git "https://github.com/4kusto/wlroots-lean" @ "main"

lean_lib Tutra

@[default_target]
lean_exe tutra where
  root := `Main
