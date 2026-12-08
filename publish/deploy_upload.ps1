$ErrorActionPreference = 'Stop'

$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$loginPage = Invoke-WebRequest -Uri 'https://www.freeasphosting.net/' -WebSession $session -UseBasicParsing

function Get-Field([string]$html, [string]$name) {
  $pattern = 'name="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"'
  $m = [regex]::Match($html, $pattern)
  if ($m.Success) { return $m.Groups[1].Value }
  $pattern2 = 'id="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"'
  $m2 = [regex]::Match($html, $pattern2)
  if ($m2.Success) { return $m2.Groups[1].Value }
  return $null
}

$vs = Get-Field $loginPage.Content '__VIEWSTATE'
$vsg = Get-Field $loginPage.Content '__VIEWSTATEGENERATOR'
$ev = Get-Field $loginPage.Content '__EVENTVALIDATION'

$body = @{
  '__EVENTTARGET' = ''
  '__EVENTARGUMENT' = ''
  '__VIEWSTATE' = $vs
  '__VIEWSTATEGENERATOR' = $vsg
  '__EVENTVALIDATION' = $ev
  'txtUsername' = 'Usama498'
  'txtPassword' = 'Info498@'
  'btnSign' = 'Log In'
}

$after = Invoke-WebRequest -Uri 'https://www.freeasphosting.net/' -Method POST -Body $body -WebSession $session -UseBasicParsing -MaximumRedirection 5
Write-Host "AfterLoginURL=$($after.BaseResponse.ResponseUri)"

$fm = Invoke-WebRequest -Uri 'https://www.freeasphosting.net/cp/browsezip.aspx' -WebSession $session -UseBasicParsing
Write-Host "BrowseZipStatus=$($fm.StatusCode) Len=$($fm.RawContentLength)"
$title = [regex]::Match($fm.Content, '<title>([^<]*)</title>').Groups[1].Value
Write-Host "BrowseTitle=$title"

$cookieNames = ($session.Cookies.GetCookies('https://www.freeasphosting.net/') | ForEach-Object { $_.Name }) -join ','
Write-Host "Cookies=$cookieNames"

# Extract likely upload URLs / jquery-file-upload config
$urls = [regex]::Matches($fm.Content, 'url\s*:\s*[''"]([^''"]+)[''"]') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
Write-Host '--- urls ---'
$urls | ForEach-Object { Write-Host $_ }

$actions = [regex]::Matches($fm.Content, 'action=[''"]([^''"]+)[''"]') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
Write-Host '--- actions ---'
$actions | ForEach-Object { Write-Host $_ }

$fm.Content | Set-Content -Path 'C:\Users\786\community\publish\browsezip.html' -Encoding UTF8
Write-Host 'Saved browsezip.html'

# If still on login page, fail early
if ($fm.Content -match 'txtPassword' -and $fm.Content -notmatch 'Multiple Files Upload|fileupload') {
  Write-Host 'LOGIN_FAILED_OR_REDIRECTED'
  exit 2
}
