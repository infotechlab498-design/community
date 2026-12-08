$ErrorActionPreference = 'Stop'

function Get-Field([string]$html, [string]$name) {
  $m = [regex]::Match($html, 'id="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"')
  if ($m.Success) { return $m.Groups[1].Value }
  $m2 = [regex]::Match($html, 'name="' + [regex]::Escape($name) + '"[^>]*value="([^"]*)"')
  if ($m2.Success) { return $m2.Groups[1].Value }
  return ''
}

$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
$loginPage = Invoke-WebRequest -Uri 'https://www.freeasphosting.net/' -WebSession $session -UseBasicParsing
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
if ($after.Content -notmatch 'Developer Assistant|Using') { throw 'LOGIN_FAILED' }
Write-Host 'LOGIN_OK'

$bz = Invoke-WebRequest -Uri 'https://www.freeasphosting.net/cp/browsezip.aspx' -WebSession $session -UseBasicParsing
$uid = Get-Field $bz.Content 'ContentPlaceHolder1_hdnUID'
$domain = Get-Field $bz.Content 'ContentPlaceHolder1_DomainName'
$dirHome = Get-Field $bz.Content 'ContentPlaceHolder1_hdnDirHome'
if ([string]::IsNullOrWhiteSpace($dirHome)) { $dirHome = '\\158.69.27.152\www2\Usama498\' }
Write-Host "UID=$uid Domain=$domain DirHome=$dirHome"

$zipPath = 'C:\Users\786\community\publish\neighborhub-update.zip'
Write-Host "ZipMB=$([math]::Round((Get-Item $zipPath).Length/1MB,2))"

# Build multipart manually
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

$header = "--$boundary`r`nContent-Disposition: form-data; name=`"files[]`"; filename=`"neighborhub-update.zip`"`r`nContent-Type: application/zip`r`n`r`n"
$hb = $enc.GetBytes($header)
$ms.Write($hb, 0, $hb.Length)
$ms.Write($zipBytes, 0, $zipBytes.Length)
$end = $enc.GetBytes("`r`n--$boundary--`r`n")
$ms.Write($end, 0, $end.Length)
$bodyBytes = $ms.ToArray()
$ms.Dispose()

Write-Host "BodyMB=$([math]::Round($bodyBytes.Length/1MB,2)) UPLOAD_START=$(Get-Date -Format o)"

$req = [System.Net.HttpWebRequest]::Create('https://www.freeasphosting.net/cp/FileUploadHandler.ashx?upload=start&intTotalDisk=5000')
$req.Method = 'POST'
$req.ContentType = "multipart/form-data; boundary=$boundary"
$req.CookieContainer = $session.Cookies
$req.Referer = 'https://www.freeasphosting.net/cp/browsezip.aspx'
$req.Timeout = 1800000
$req.ReadWriteTimeout = 1800000
$req.AllowWriteStreamBuffering = $false
$req.SendChunked = $false
$req.ContentLength = $bodyBytes.Length
$stream = $req.GetRequestStream()
$chunk = 256KB
for ($i = 0; $i -lt $bodyBytes.Length; $i += $chunk) {
  $len = [Math]::Min($chunk, $bodyBytes.Length - $i)
  $stream.Write($bodyBytes, $i, $len)
  if (($i / 1MB) % 10 -lt ($chunk / 1MB)) {
    Write-Host ("uploadedMB={0:N1}" -f ($i / 1MB))
  }
}
$stream.Close()

try {
  $resp = $req.GetResponse()
  $sr = New-Object IO.StreamReader($resp.GetResponseStream())
  $text = $sr.ReadToEnd()
  $sr.Close(); $resp.Close()
  Write-Host "UPLOAD_HTTP=$([int]$resp.StatusCode)"
  Write-Host "UPLOAD_BODY=$text"
  $text | Set-Content 'C:\Users\786\community\publish\upload_response.txt'
} catch [System.Net.WebException] {
  $ex = $_.Exception
  Write-Host "UPLOAD_ERROR=$($ex.Message)"
  if ($ex.Response) {
    $sr = New-Object IO.StreamReader($ex.Response.GetResponseStream())
    $err = $sr.ReadToEnd(); $sr.Close()
    Write-Host "UPLOAD_ERR_BODY=$err"
    $err | Set-Content 'C:\Users\786\community\publish\upload_response.txt'
  }
  exit 1
}

Write-Host "UPLOAD_DONE=$(Get-Date -Format o)"

