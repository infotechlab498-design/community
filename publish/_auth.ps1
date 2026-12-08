# Dot-source from other deploy scripts. Do not put passwords in git.
$script:FreeAspUser = $env:FREEASP_USERNAME
$script:FreeAspPass = $env:FREEASP_PASSWORD
if ([string]::IsNullOrWhiteSpace($script:FreeAspUser) -or [string]::IsNullOrWhiteSpace($script:FreeAspPass)) {
  throw "Set FREEASP_USERNAME and FREEASP_PASSWORD before running deploy scripts."
}
$script:PublishDir = $PSScriptRoot
