# Rotate the Firebase Android API key after a GitHub secret-scanning alert.
# Writes gitignored app/dart_defines.json (+ updates google-services.json if present).
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$DefinesFile = Join-Path $Root 'app\dart_defines.json'
$GServices = Join-Path $Root 'app\android\app\google-services.json'
$ProjectId = 'base-command-clone-is543'
$CredUrl = "https://console.cloud.google.com/apis/credentials?project=$ProjectId"

Write-Host ""
Write-Host "Rotate Firebase Android API key" -ForegroundColor Cyan
Write-Host "  5 steps — you drive the browser; this script saves the new key locally." -ForegroundColor DarkGray
Write-Host ""

Write-Host "Step 1/5 · Open credentials" -ForegroundColor Cyan
Start-Process $CredUrl
Read-Host "  Press Enter when the Credentials page is open"

Write-Host ""
Write-Host "Step 2/5 · Restrict + regenerate" -ForegroundColor Cyan
Write-Host "  • Open the Firebase Android key (often 'Android key (auto created by Firebase)')."
Write-Host "  • Application restrictions → Android apps → package com.basecommand.base_command + SHA-1s."
Write-Host "  • API restrictions → Firebase-related APIs only (no Gemini/Maps)."
Write-Host "  • Save, then Regenerate key (or create new and delete the old one)."
Write-Host "  Regenerating invalidates the leaked key — that clears the GitHub alert." -ForegroundColor Yellow
Read-Host "  Press Enter when you have the NEW key copied"

Write-Host ""
Write-Host "Step 3/5 · Paste new key" -ForegroundColor Cyan
$secure = Read-Host "  Paste the new Android API key (AIza…)" -AsSecureString
$BSTR = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($BSTR)
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR)
}
$key = $key.Trim()
if (-not $key.StartsWith('AIza')) {
  $cont = Read-Host "  That doesn't look like a Google API key. Continue anyway? [y/N]"
  if ($cont -notmatch '^[Yy]') { throw 'Aborted.' }
}

Write-Host ""
Write-Host "Step 4/5 · Write local gitignored config" -ForegroundColor Cyan
$json = @{ FIREBASE_ANDROID_API_KEY = $key } | ConvertTo-Json
Set-Content -Path $DefinesFile -Value $json -Encoding utf8
Write-Host "  Wrote $DefinesFile" -ForegroundColor Green

if (Test-Path $GServices) {
  $data = Get-Content $GServices -Raw | ConvertFrom-Json
  foreach ($client in $data.client) {
    foreach ($entry in $client.api_key) {
      $entry.current_key = $key
    }
  }
  $data | ConvertTo-Json -Depth 20 | Set-Content -Path $GServices -Encoding utf8
  Write-Host "  Updated google-services.json current_key" -ForegroundColor Green
} else {
  Write-Host "  No google-services.json yet — skipped." -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "Step 5/5 · Finish on GitHub" -ForegroundColor Cyan
Write-Host "  • Commit & push the firebase_options change (key removed from source)."
Write-Host "  • Mark the GitHub secret alert as Revoked."
Write-Host "  • Run: cd app; flutter run --dart-define-from-file=dart_defines.json"
$openGh = Read-Host "  Open GitHub secret-scanning alerts now? [y/N]"
if ($openGh -match '^[Yy]') {
  Start-Process 'https://github.com/tustinbin/BaseCommandCloneIS543Version/security/secret-scanning'
}

Write-Host ""
Write-Host "Done. Do not commit app/dart_defines.json or google-services.json." -ForegroundColor Green
