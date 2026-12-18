param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$source = [System.Drawing.Bitmap]::new((Join-Path $root 'assets/brand/logos/prani_doctor_primary_logo.png'))
try {
  # Extract the existing brand emblem, excluding the wordmark.
  $mark = [System.Drawing.Bitmap]::new(282, 288)
  for ($y = 0; $y -lt 288; $y++) {
    for ($x = 0; $x -lt 282; $x++) {
      $pixel = $source.GetPixel($x + 115, $y + 44)
      if ($y -ge 284 -and (($x + 115) -lt 232 -or ($x + 115) -gt 305)) {
        $pixel = [System.Drawing.Color]::White
      }
      if ($pixel.R -ge 235 -and $pixel.G -ge 235 -and $pixel.B -ge 235) {
        $pixel = [System.Drawing.Color]::White
      }
      $mark.SetPixel($x, $y, $pixel)
    }
  }
  function Save-BrandCanvas([string]$path, [int]$size, [double]$fraction) {
    $canvas = [System.Drawing.Bitmap]::new($size, $size)
    $graphics = [System.Drawing.Graphics]::FromImage($canvas)
    try {
      $graphics.Clear([System.Drawing.Color]::White)
      $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $height = [int]($size * $fraction)
      $width = [int]($height * $mark.Width / $mark.Height)
      $rect = [System.Drawing.Rectangle]::new([int](($size-$width)/2), [int](($size-$height)/2), $width, $height)
      $graphics.DrawImage($mark, $rect)
      $canvas.Save((Join-Path $root $path), [System.Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $canvas.Dispose() }
  }
  $res = 'android/app/src/main/res'
  foreach ($entry in @(@('mdpi',48),@('hdpi',72),@('xhdpi',96),@('xxhdpi',144),@('xxxhdpi',192))) {
    Save-BrandCanvas "$res/mipmap-$($entry[0])/ic_launcher.png" $entry[1] 0.88
  }
  foreach ($dir in @("$res/drawable-nodpi", "$res/drawable-mdpi", 'assets/brand/app_icons')) {
    [System.IO.Directory]::CreateDirectory((Join-Path $root $dir)) | Out-Null
  }
  Save-BrandCanvas "$res/drawable-nodpi/launcher_foreground.png" 432 0.61
  Save-BrandCanvas "$res/drawable-mdpi/splash_mark.png" 144 0.88
  Save-BrandCanvas "$res/drawable-nodpi/system_splash_mark.png" 288 0.61
  Save-BrandCanvas 'assets/brand/app_icons/brand_mark.png' 288 0.88
} finally { if ($mark) { $mark.Dispose() }; $source.Dispose() }
