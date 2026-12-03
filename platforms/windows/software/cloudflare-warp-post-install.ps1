# Cloudflare WARP (Cloudflare One Client) post-install configuration (Windows).
#
# Fleet runs this as SYSTEM right after it installs WARP from the
# Fleet-maintained app on Personal mobile devices.
#
# PLACEHOLDER: replace the body with the company's WARP settings, for
# example writing C:\ProgramData\Cloudflare\mdm.xml with the Zero Trust
# organization name. Exit non-zero if configuration fails so the install
# shows as failed in Fleet.

$turtle = @'
        _____     ____
       /      \  |  o |    Cloudflare WARP is installed!
      |        |/ ___\|    Slow and steady: configuration coming soon.
      |_________/
      |_|_| |_|_|
'@

Write-Output $turtle
exit 0
