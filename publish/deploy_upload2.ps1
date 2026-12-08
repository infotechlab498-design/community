$ErrorActionPreference = 'Stop'
$zipPath = 'C:\Users\786\community\publish\neighborhub-deploy.zip'
$cookieJar = 'C:\Users\786\community\publish\cookies.txt'
if (Test-Path $cookieJar) { Remove-Item $cookieJar -Force }

# Login and save cookies with curl
$loginHtml = & curl.exe -s -c $cookieJar 'https://www.freeasphosting.net/'
function Get-Field([string]$html, [string]$name) {
  $m = [regex]::Match($html, ('id="{0}"[^>]*value="([^"]*)"|name="{0}"[^>]*value="([^"]*)"' -f [regex]::Escape($name)))
  if ($m.Groups[1].Success) { return $m.Groups[1].Value }
  if ($m.Groups[2].Success) { return $m.Groups[2].Value }
  return ''
}
$vs = Get-Field $loginHtml '__VIEWSTATE'
$vsg = Get-Field $loginHtml '__VIEWSTATEGENERATOR'
$ev = Get-Field $loginHtml '__EVENTVALIDATION'

& curl.exe -s -b $cookieJar -c $cookieJar -L `
  -X POST 'https://www.freeasphosting.net/' `
  --data-urlencode "__EVENTTARGET=" `
  --data-urlencode "__EVENTARGUMENT=" `
  --data-urlencode "__VIEWSTATE=$vs" `
  --data-urlencode "__VIEWSTATEGENERATOR=$vsg" `
  --data-urlencode "__EVENTVALIDATION=$ev" `
  --data-urlencode "txtUsername=Usama498" `
  --data-urlencode "txtPassword=Info498@" `
  --data-urlencode "btnSign=Log In" `
  -o 'C:\Users\786\community\publish\login_result.html'

$loginResult = Get-Content 'C:\Users\786\community\publish\login_result.html' -Raw
if ($loginResult -notmatch 'Developer Assistant|fileManager|Using') {
  Write-Host 'LOGIN_FAILED'
  exit 2
}
Write-Host 'LOGIN_OK'

# Fetch browsezip for session freshness
& curl.exe -s -b $cookieJar -c $cookieJar 'https://www.freeasphosting.net/cp/browsezip.aspx' -o 'C:\Users\786\community\publish\browsezip2.html'
$bz = Get-Content 'C:\Users\786\community\publish\browsezip2.html' -Raw
$uid = Get-Field $bz 'ContentPlaceHolder1_hdnUID'
$domain = Get-Field $bz 'ContentPlaceHolder1_DomainName'
$dirHome = Get-Field $bz 'ContentPlaceHolder1_hdnDirHome'
if ([string]::IsNullOrWhiteSpace($dirHome)) {
  $dirHome = '\\158.69.27.152\www2\Usama498\'
}
Write-Host "UID=$uid Domain=$domain DirHome=$dirHome"
Write-Host "ZipSizeMB=$([math]::Round((Get-Item $zipPath).Length/1MB,2))"

Write-Host 'UPLOAD_START'
# blueimp fileupload posts field name files[]
$uploadUrl = 'https://www.freeasphosting.net/cp/FileUploadHandler.ashx?upload=start&intTotalDisk=5000'
$resp = & curl.exe -s -b $cookieJar -c $cookieJar `
  -X POST $uploadUrl `
  -H 'Referer: https://www.freeasphosting.net/cp/browsezip.aspx' `
  -F "files[]=@$zipPath;type=application/zip;filename=neighborhub-deploy.zip" `
  -F "homeDir_Path=$dirHome" `
  -F 'Allocated_Disk=5000' `
  -F "DomainName=$domain" `
  -F "UID=$uid" `
  -F "Username=$domain" `
  --max-time 1800 `
  -w "`nHTTP_CODE:%{http_code}`nTIME:%{time_total}`n"

Write-Host 'UPLOAD_RESPONSE:'
Write-Host $resp
$resp | Set-Content 'C:\Users\786\community\publish\upload_response.txt' -Encoding UTF8
