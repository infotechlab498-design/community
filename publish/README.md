Deploy scripts login with environment variables, not passwords in git.

```powershell
$env:FREEASP_USERNAME = "your-host-username"
$env:FREEASP_PASSWORD = "your-host-password"
.\deploy_upload_api.ps1
.\deploy_web_responsive.ps1
```

Put zip files next to these scripts when you deploy. Do not commit zips, cookies, or `appsettings.Production.json`.
