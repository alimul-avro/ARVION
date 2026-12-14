param(
    [Parameter(Mandatory = $true)][string]$WhiteMatte,
    [Parameter(Mandatory = $true)][string]$BlackMatte,
    [string]$OutRoot = "assets"
)

# Rebuilds ARVION brand assets from two screenshots of the same render
# (one over white, one over black). For pixels composited as
#   Cw = a*F + (1-a)*W      Cb = a*F + (1-a)*B
# the original coverage a and colour F can be recovered exactly:
#   a = 1 - (Cw - Cb)/(W - B)     F = Cb / a
# This keeps the approved artwork's own edges instead of hard-cutting a matte.
Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Imaging;

public static class ArvionAssetComposer
{
    public static string Compose(string whitePath, string blackPath, Rectangle tile, string outPath)
    {
        using (var w = new Bitmap(whitePath))
        using (var b = new Bitmap(blackPath))
        {
            var wd = w.LockBits(tile, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var bd = b.LockBits(tile, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);

            int stride = wd.Stride;
            byte[] pw = new byte[stride * tile.Height];
            byte[] pb = new byte[stride * tile.Height];
            System.Runtime.InteropServices.Marshal.Copy(wd.Scan0, pw, 0, pw.Length);
            System.Runtime.InteropServices.Marshal.Copy(bd.Scan0, pb, 0, pb.Length);
            w.UnlockBits(wd);
            b.UnlockBits(bd);

            int minX = tile.Width, minY = tile.Height, maxX = -1, maxY = -1;
            var rgba = new byte[tile.Width * tile.Height * 4];

            for (int y = 0; y < tile.Height; y++)
            {
                for (int x = 0; x < tile.Width; x++)
                {
                    int o = y * stride + x * 4;      // BGRA
                    int d = (y * tile.Width + x) * 4;

                    double diffR = pw[o + 2] - pb[o + 2];
                    double diffG = pw[o + 1] - pb[o + 1];
                    double diffB = pw[o] - pb[o];
                    double diff = (diffR + diffG + diffB) / 3.0;

                    double alpha = 1.0 - diff / 255.0;
                    if (alpha < 0.004) alpha = 0;
                    if (alpha > 1) alpha = 1;

                    if (alpha > 0)
                    {
                        double fB = pb[o] / alpha;
                        double fG = pb[o + 1] / alpha;
                        double fR = pb[o + 2] / alpha;
                        rgba[d] = (byte)Math.Min(255, fR);
                        rgba[d + 1] = (byte)Math.Min(255, fG);
                        rgba[d + 2] = (byte)Math.Min(255, fB);
                        rgba[d + 3] = (byte)Math.Round(alpha * 255);
                        if (rgba[d + 3] > 12)
                        {
                            if (x < minX) minX = x;
                            if (y < minY) minY = y;
                            if (x > maxX) maxX = x;
                            if (y > maxY) maxY = y;
                        }
                    }
                }
            }

            if (maxX < 0) { throw new Exception("No artwork found in tile " + tile); }

            int pad = 1;
            minX = Math.Max(0, minX - pad); minY = Math.Max(0, minY - pad);
            maxX = Math.Min(tile.Width - 1, maxX + pad); maxY = Math.Min(tile.Height - 1, maxY + pad);

            int cw = maxX - minX + 1, ch = maxY - minY + 1;
            using (var outBmp = new Bitmap(cw, ch, PixelFormat.Format32bppArgb))
            {
                var od = outBmp.LockBits(new Rectangle(0, 0, cw, ch), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                byte[] ob = new byte[od.Stride * ch];
                for (int y = 0; y < ch; y++)
                {
                    for (int x = 0; x < cw; x++)
                    {
                        int s = ((y + minY) * tile.Width + (x + minX)) * 4;
                        int t = y * od.Stride + x * 4;
                        ob[t] = rgba[s + 2];
                        ob[t + 1] = rgba[s + 1];
                        ob[t + 2] = rgba[s];
                        ob[t + 3] = rgba[s + 3];
                    }
                }
                System.Runtime.InteropServices.Marshal.Copy(ob, 0, od.Scan0, ob.Length);
                outBmp.UnlockBits(od);
                outBmp.Save(outPath, ImageFormat.Png);
            }
            return outPath + " " + cw + "x" + ch;
        }
    }
}
"@

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$white = (Resolve-Path (Join-Path $root $WhiteMatte)).Path
$black = (Resolve-Path (Join-Path $root $BlackMatte)).Path
$outBase = Join-Path $root $OutRoot

# Grid matches tools/asset_sheet.template.html: four equal columns, content below y=64.
$probe = [System.Drawing.Image]::FromFile($white)
$imgW = $probe.Width
$imgH = $probe.Height
$probe.Dispose()
$tileW = [int][Math]::Floor($imgW / 4)
$top = [int][Math]::Max(64, [Math]::Round($imgH * 0.09))
$tileH = $imgH - $top

$jobs = @(
    @{ Tile = New-Object System.Drawing.Rectangle 0, $top, $tileW, $tileH;              Out = "branding/shared/symbol_light.png" },
    @{ Tile = New-Object System.Drawing.Rectangle $tileW, $top, $tileW, $tileH;         Out = "branding/shared/symbol_dark.png" },
    @{ Tile = New-Object System.Drawing.Rectangle ($tileW * 2), $top, $tileW, $tileH;   Out = "icons/arvion_icon.png" },
    @{ Tile = New-Object System.Drawing.Rectangle ($tileW * 3), $top, $tileW, $tileH;   Out = "icons/arvion_icon_dark.png" }
)

$failed = $false
foreach ($job in $jobs) {
    $target = Join-Path $outBase $job.Out
    $dir = Split-Path $target -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    try {
        $result = [ArvionAssetComposer]::Compose($white, $black, $job.Tile, $target)
        Write-Output "OK   $result"
    }
    catch {
        $failed = $true
        Write-Output "FAIL $($job.Out): $($_.Exception.Message)"
    }
}

if ($failed) { exit 1 }
exit 0
