$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '_auth.ps1')

function Get-Field([string]$html, [string]$name) {
  $m = [regex]::Match($html, 'id="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"')
  if (-not $m.Success) {
    $m = [regex]::Match($html, 'name="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"')
  }
  if ($m.Success) { return [System.Net.WebUtility]::HtmlDecode($m.Groups[1].Value) }
  return ''
}

$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$loginPage = Invoke-WebRequest -Uri 'https://freeasphosting.net/' -WebSession $session -UseBasicParsing
$body = @{
  '__EVENTTARGET' = ''
  '__EVENTARGUMENT' = ''
  '__VIEWSTATE' = (Get-Field $loginPage.Content '__VIEWSTATE')
  '__VIEWSTATEGENERATOR' = (Get-Field $loginPage.Content '__VIEWSTATEGENERATOR')
  '__EVENTVALIDATION' = (Get-Field $loginPage.Content '__EVENTVALIDATION')
  'txtUsername' = $env:FREEASP_USERNAME
  'txtPassword' = $env:FREEASP_PASSWORD
  'btnSign' = 'Log In'
}
$after = Invoke-WebRequest -Uri 'https://freeasphosting.net/' -Method POST -Body $body -WebSession $session -UseBasicParsing -MaximumRedirection 5
if ($after.Content -notmatch 'Developer Assistant|fileManager|Using') { throw 'LOGIN_FAILED' }
Write-Host 'LOGIN_OK'

$bz = Invoke-WebRequest -Uri 'https://freeasphosting.net/cp/browsezip.aspx' -WebSession $session -UseBasicParsing
$uid = Get-Field $bz.Content 'ContentPlaceHolder1_hdnUID'
$domain = Get-Field $bz.Content 'ContentPlaceHolder1_DomainName'
$dirHome = Get-Field $bz.Content 'ContentPlaceHolder1_hdnDirHome'
if ([string]::IsNullOrWhiteSpace($dirHome)) { $dirHome = '\\158.69.27.152\www2\Usama498\' }
if ([string]::IsNullOrWhiteSpace($domain)) { $domain = 'Usama498' }
Write-Host "UID=$uid Domain=$domain"

$zipPath = Join-Path $PSScriptRoot 'neighborhub-web-prefixed.zip'
$zipName = 'neighborhub-web-prefixed.zip'
Write-Host "ZipMB=$([math]::Round((Get-Item $zipPath).Length/1MB,2))"

$boundary = [Guid]::NewGuid().ToString('N')
$zipBytes = [IO.File]::ReadAllBytes($zipPath)
$enc = [Text.Encoding]::UTF8

function Add-TextPart([IO.MemoryStream]$ms, [string]$name, [string]$value, [string]$boundary, [Text.Encoding]$enc) {
  $part = "--$boundary`r`nContent-Disposition: form-data; name=`"$name`"`r`n`r`n$value`r`n"
  $bytes = $enc.GetBytes($part)
  $ms.Write($bytes, 0, $bytes.Length)
}

$ms = New-Object IO.MemoryStream
Add-TextPart $ms 'homeDir_Path' $dirHome $boundary $enc
Add-TextPart $ms 'Allocated_Disk' '5000' $boundary $enc
Add-TextPart $ms 'DomainName' $domain $boundary $enc
Add-TextPart $ms 'UID' $uid $boundary $enc
Add-TextPart $ms 'Username' $domain $boundary $enc
$header = "--$boundary`r`nContent-Disposition: form-data; name=`"files[]`"; filename=`"$zipName`"`r`nContent-Type: application/zip`r`n`r`n"
$hb = $enc.GetBytes($header)
$ms.Write($hb, 0, $hb.Length)
$ms.Write($zipBytes, 0, $zipBytes.Length)
$end = $enc.GetBytes("`r`n--$boundary--`r`n")
$ms.Write($end, 0, $end.Length)
$bodyBytes = $ms.ToArray()
$ms.Dispose()

$req = [System.Net.HttpWebRequest]::Create('https://freeasphosting.net/cp/FileUploadHandler.ashx?upload=start&intTotalDisk=5000')
$req.Method = 'POST'
$req.ContentType = "multipart/form-data; boundary=$boundary"
$req.CookieContainer = $session.Cookies
$req.Referer = 'https://freeasphosting.net/cp/browsezip.aspx'
$req.Timeout = 1800000
$req.ReadWriteTimeout = 1800000
$req.AllowWriteStreamBuffering = $false
$req.ContentLength = $bodyBytes.Length
$stream = $req.GetRequestStream()
$stream.Write($bodyBytes, 0, $bodyBytes.Length)
$stream.Close()
try {
  $resp = $req.GetResponse()
  Write-Host "UPLOAD_STATUS=$([int]$resp.StatusCode)"
  $resp.Close()
} catch [System.Net.WebException] {
  $ex = $_.Exception
  $code = 0
  if ($ex.Response) { $code = [int]$ex.Response.StatusCode }
  Write-Host "UPLOAD_WEBEX=$code $($ex.Message)"
}

$fm = Invoke-WebRequest -Uri 'https://freeasphosting.net/cp/fileManager.aspx' -WebSession $session -UseBasicParsing
if ($fm.Content -notmatch 'neighborhub-web-prefixed\.zip') { throw 'ZIP_PRESENT_MISSING' }
Write-Host 'ZIP_PRESENT_OK'

$idx = $fm.Content.IndexOf('neighborhub-web-prefixed.zip')
$start = [Math]::Max(0, $idx - 1200)
$slice = $fm.Content.Substring($start, $idx - $start)
$chkMatch = [regex]::Matches($slice, 'name="([^"]*chkChecked)"')
if ($chkMatch.Count -eq 0) { throw 'CHECKBOX_NOT_FOUND' }
$chk = $chkMatch[$chkMatch.Count - 1].Groups[1].Value
Write-Host "CHECKBOX=$chk"

$post = @{
  '__EVENTTARGET' = 'lnkunzip'
  '__EVENTARGUMENT' = ''
  '__VIEWSTATE' = (Get-Field $fm.Content '__VIEWSTATE')
  '__VIEWSTATEGENERATOR' = (Get-Field $fm.Content '__VIEWSTATEGENERATOR')
  '__EVENTVALIDATION' = (Get-Field $fm.Content '__EVENTVALIDATION')
  'txtZipName' = $zipName
  $chk = 'on'
}
$unzip = Invoke-WebRequest -Uri 'https://freeasphosting.net/cp/fileManager.aspx' -Method POST -Body $post -WebSession $session -UseBasicParsing -TimeoutSec 300
Write-Host "UNZIP_STATUS=$($unzip.StatusCode) LEN=$($unzip.Content.Length)"
if ($unzip.Content -match 'neighborhub-web-prefixed\.zip') { Write-Host 'UNZIP_PAGE_STILL_LISTS_ZIP' }
Write-Host 'UNZIP_DONE'

