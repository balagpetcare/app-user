param(
  [string]$Device = 'emulator-5554',
  [string]$Revision = 'emulator',
  [string]$StopAfter = 'error'
)
$ErrorActionPreference = 'Stop'
$directory = Join-Path $PSScriptRoot "screenshots/preview/$Revision"
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$adb = (Get-Command adb).Source
$log = [System.Diagnostics.Process]::new()
$log.StartInfo.FileName = $adb
$log.StartInfo.Arguments = "-s $Device logcat -v raw -T 1 -s flutter:I"
$log.StartInfo.UseShellExecute = $false
$log.StartInfo.RedirectStandardOutput = $true
$log.StartInfo.CreateNoWindow = $true
$log.Start() | Out-Null
try {
  $seen = @{}
  $started = $false
  while ($null -ne ($line = $log.StandardOutput.ReadLine())) {
    if ($line -match 'RATION_PREVIEW_READY ([a-z0-9-]+)') {
      $scene = $Matches[1]
      if (!$started) {
        if ($scene -ne 'library-empty') { continue }
        $started = $true
      }
      if ($seen.ContainsKey($scene)) { continue }
      $seen[$scene] = $true
      $capture = [System.Diagnostics.Process]::new()
      $capture.StartInfo.FileName = $adb
      $capture.StartInfo.Arguments = "-s $Device exec-out screencap -p"
      $capture.StartInfo.UseShellExecute = $false
      $capture.StartInfo.RedirectStandardOutput = $true
      $capture.StartInfo.CreateNoWindow = $true
      $capture.Start() | Out-Null
      $path = Join-Path $directory "$scene.png"
      $stream = [System.IO.File]::Open($path, [System.IO.FileMode]::CreateNew)
      try { $capture.StandardOutput.BaseStream.CopyTo($stream) } finally { $stream.Dispose() }
      $capture.WaitForExit()
      if ($capture.ExitCode -ne 0) { throw "Capture failed: $scene" }
      $capture.Dispose()
      Write-Output "Captured $scene"
      if ($scene -eq $StopAfter) { break }
    }
  }
} finally {
  if (!$log.HasExited) { $log.Kill() }
  $log.Dispose()
}
