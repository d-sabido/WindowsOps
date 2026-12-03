# Zoom post-install configuration (Windows).
#
# Fleet runs this as SYSTEM right after it installs Zoom from the
# Fleet-maintained app (self-service, setup experience, or automation).
#
# PLACEHOLDER: replace the body with the company's Zoom settings, for
# example registry policies under HKLM:\SOFTWARE\Policies\Zoom\Zoom Meetings\General.
# Exit non-zero if configuration fails so the install shows as failed in Fleet.

$owl = @'
   ,_,
  (O,O)    Zoom is installed!
  (   )    Configuration coming soon.
  -"-"-
'@

Write-Output $owl
exit 0
