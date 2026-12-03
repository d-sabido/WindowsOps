# Sets the company desktop wallpaper on Windows for every user.
#
# Downloads the image to a local folder, then points Windows at it with the
# PersonalizationCSP registry values (machine-wide, and users can't change it
# in Settings):
#   https://learn.microsoft.com/windows/client-management/mdm/personalization-csp
# It takes effect at each user's next sign-in.
#
# Runs as SYSTEM from the "Windows - Company wallpaper set" policy. Safe to
# run repeatedly.
#
# To change the wallpaper: update $WallpaperUrl here AND the matching URL in
# platforms/windows/policies/company-wallpaper-set.yml. The policy then
# fails on every host and this script reruns with the new image.

$ErrorActionPreference = 'Stop'

$WallpaperUrl  = 'https://d7hftxdivxxvm.cloudfront.net/?height=2000&quality=85&resize_to=fit&src=https%3A%2F%2Fartsy-media-uploads.s3.amazonaws.com%2F2RNK1P0BYVrSCZEy_Sd1Ew%252F3417757448_4a6bdf36ce_o.jpg&width=2000'
$WallpaperDir  = Join-Path $env:SystemRoot 'Web\Wallpaper\Company'
$WallpaperPath = Join-Path $WallpaperDir 'wallpaper.jpg'
$CspKey        = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'

# 1. Download to a temporary file, check it's a real JPEG, then move it into place.
try {
    if (-not (Test-Path $WallpaperDir)) {
        New-Item -Path $WallpaperDir -ItemType Directory -Force | Out-Null
    }
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $tmp = Join-Path $WallpaperDir 'wallpaper.download'
    Invoke-WebRequest -Uri $WallpaperUrl -OutFile $tmp -UseBasicParsing -TimeoutSec 120

    $bytes = [IO.File]::ReadAllBytes($tmp)
    if ($bytes.Length -lt 1024 -or $bytes[0] -ne 0xFF -or $bytes[1] -ne 0xD8) {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        Write-Output "Downloaded file isn't a JPEG image ($($bytes.Length) bytes)."
        exit 1
    }
    Move-Item -Path $tmp -Destination $WallpaperPath -Force
    Write-Output "Saved wallpaper to $WallpaperPath ($($bytes.Length) bytes)"
} catch {
    Write-Output "Failed to download wallpaper: $($_.Exception.Message)"
    exit 1
}

# 2. Point Windows at the image for all users.
try {
    if (-not (Test-Path $CspKey)) {
        New-Item -Path $CspKey -Force | Out-Null
    }
    New-ItemProperty -Path $CspKey -Name 'DesktopImagePath'   -PropertyType String -Value $WallpaperPath -Force | Out-Null
    New-ItemProperty -Path $CspKey -Name 'DesktopImageUrl'    -PropertyType String -Value $WallpaperUrl  -Force | Out-Null
    New-ItemProperty -Path $CspKey -Name 'DesktopImageStatus' -PropertyType DWord  -Value 1              -Force | Out-Null
    Write-Output "Set PersonalizationCSP desktop image values"
} catch {
    Write-Output "Failed to set PersonalizationCSP values: $($_.Exception.Message)"
    exit 1
}

Write-Output 'Company wallpaper is set. Users see it at their next sign-in.'
exit 0
