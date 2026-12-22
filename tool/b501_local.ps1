# Run from the Flutter checkout. Never export, import or clear owner data.
param([ValidateSet('publication','all','chrome','perf','lifecycle','journey','review','backend','remake','b502','b502chrome','social','b503','b503chrome','education','b601','b601chrome','assignments','b602','b602chrome','assessment','b603','b603chrome','learning','b604','b604chrome','b701','b702','b703','b703chrome','b801','b801chrome','b802','b802chrome','b901','b901chrome')][string]$Suite = 'publication', [switch]$LegacyOnly, [switch]$B901Web)
if ($LegacyOnly -and $Suite -ne 'b604') { throw 'LegacyOnly is a B6-04 regression group.' }
if ($B901Web -and $Suite -notin 'journey','b601chrome','b603chrome','b703chrome','b802chrome') { throw 'Expected a B9-01 review journey.' }
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path .).Path
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:FLUTTER_ROOT = Split-Path (Split-Path (Get-Command flutter.bat).Source)
$env:CHROME_EXECUTABLE = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"
$env:UPCYCLE_FUNCTIONS_EMULATOR_HOST = '127.0.0.1:35001'
$env:GCLOUD_PROJECT = 'demo-upcycle'
$env:CI = 'true'
$env:P205_EVIDENCE = Join-Path $root '.dart_tool/b501/screens'
$env:B501_SUITE = $Suite
if ($Suite -eq 'journey') { $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b501/journey' }
$ports = @{ auth = 39099; firestore = 38080; storage = 39199; functions = 35001; hub = 34400; logging = 34500 }
if ($Suite -in 'remake','b502','b502chrome') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b502/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b502/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'social','b503','b503chrome') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b503/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b503/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'education','b601','b601chrome') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b601/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b601/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'assignments','b602','b602chrome') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b602/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b602/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'assessment','b603','b603chrome') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b603/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b603/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'learning','b604','b604chrome','b701','b702') {
  $env:P205_EVIDENCE = Join-Path $root '.dart_tool/b604/screens'
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b604/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'b703','b703chrome') {
  $env:P205_EVIDENCE = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b703/screens')).FullName
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b703/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'b801','b801chrome') {
  $env:P205_EVIDENCE = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b801/screens')).FullName
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b801/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -in 'b802','b802chrome') {
  $env:P205_EVIDENCE = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b802/screens')).FullName
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b802/temp')).FullName
  $env:TMP = $env:TEMP
}
if ($Suite -eq 'b901chrome') {
  # Separate from the full class suite. Match the private Android and web builds.
  $ports = @{ auth = 29099; firestore = 28080; storage = 29199; functions = 25001; hub = 24400; logging = 24500 }
  $env:UPCYCLE_FUNCTIONS_EMULATOR_HOST = '127.0.0.1:25001'
}
if ($Suite -in 'b901','b901chrome') {
  $env:P205_EVIDENCE = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b901/screens')).FullName
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root ".dart_tool/b901/$Suite-temp")).FullName
  $env:TMP = $env:TEMP
}
if ($B901Web) {
  $env:P205_EVIDENCE = (New-Item -Force -Type Directory (Join-Path $root ".dart_tool/b901/$Suite")).FullName
  $env:TEMP = (New-Item -Force -Type Directory (Join-Path $root '.dart_tool/b901/review-temp')).FullName
  $env:TMP = $env:TEMP
}
$config = Get-Content -Raw firebase.json | ConvertFrom-Json
foreach ($key in $ports.Keys) {
  $config.emulators.$key.host = '127.0.0.1'
  $config.emulators.$key.port = $ports[$key]
}
$extra = if ($Suite -eq 'b901chrome') { 29150,29299,29499 } else { 39150,39299,39499 }
$config.emulators.firestore | Add-Member websocketPort $extra[0]
$config.emulators | Add-Member eventarc @{host='127.0.0.1';port=$extra[1]}
$config.emulators | Add-Member tasks @{host='127.0.0.1';port=$extra[2]}
$busy = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners() |
  Where-Object { $_.Port -in $ports.Values -or $_.Port -in $extra }
if ($busy) { throw 'Isolated verification ports in use. No listeners changed.' }
$dir = Join-Path $root $(if ($Suite -eq 'b901chrome') { '.dart_tool/b901/emulator' } else { '.dart_tool/b501/emulator' })
New-Item -Force -ItemType Directory "$dir/functions" | Out-Null
$config | ConvertTo-Json -Depth 8 | Set-Content "$dir/firebase.json" -Encoding utf8NoBOM
Copy-Item firestore.rules,firestore.indexes.json,storage.rules $dir
Copy-Item functions/*.js,functions/package*.json "$dir/functions"
if ($Suite -in 'b703','b703chrome') {
  New-Item -Force -Type Directory "$dir/ml" | Out-Null
  Copy-Item ml/__init__.py,ml/features.py,ml/service.py "$dir/ml"
}
if (!(Test-Path "$dir/functions/node_modules/sharp")) {
  Copy-Item -Recurse functions/node_modules "$dir/functions/"
}
Push-Location $dir
try {
  $education = 'node --test --test-concurrency=1 ../../../tool/education_contract_test.mjs ../../../tool/education_test.mjs'
  $assignments = 'node --test --test-concurrency=1 ../../../tool/assignment_test.mjs'
  $assessment = 'node --test --test-concurrency=1 ../../../tool/assessment_test.mjs'
  $learning = 'node --test --test-concurrency=1 ../../../tool/learning_test.mjs'
  $legacy = 'node --test --test-concurrency=1 ../../../tool/firebase_emulator_smoke.mjs ../../../tool/versioned_project_emulator_smoke.mjs ../../../tool/publication_emulator_smoke.mjs ../../../tool/publication_lifecycle.mjs'
  $script = switch ($Suite) {
    # Complement the backend and b703 suites without enabling ML outside its own harness.
    'b901' {
      'node --test --test-concurrency=1 ../../../tool/education_contract_test.mjs ../../../tool/education_test.mjs ../../../tool/assignment_test.mjs ../../../tool/assessment_test.mjs ../../../tool/moderation_test.mjs ../../../tool/notification_test.mjs ../../../tool/remake_emulator_test.mjs ../../../tool/saved_projects_test.mjs ../../../tool/social_test.mjs'
    }
    'b901chrome' { 'node ../../../tool/database_web_smoke.mjs ../../b901/private/web ../../b901/private/probe --private-crud --project-progress --documentation --versioned-structure --workspace' }
    'b802' { 'node --test --test-concurrency=1 ../../../tool/firebase_emulator_smoke.mjs ../../../tool/notification_test.mjs ../../../tool/education_test.mjs ../../../tool/social_test.mjs' }
    'b802chrome' {'node ../../../tool/database_web_smoke.mjs ../../b802/web ../../b802/web --notifications'}
    'b801' { 'node --test --test-concurrency=1 ../../../tool/notification_test.mjs ../../../tool/assessment_test.mjs ../../../tool/social_test.mjs ../../../tool/assignment_test.mjs' }
    'b801chrome' {'node ../../../tool/database_web_smoke.mjs ../../b801/web ../../b801/web --notifications'}
    'b703' { 'node --test --test-concurrency=1 ../../../tool/analytics_test.mjs ../../../tool/engagement_test.mjs ../../../tool/learning_test.mjs' }
    'b703chrome' {'node ../../../tool/database_web_smoke.mjs ../../b703/web ../../b703/web --analytics'}
    'b702' { 'node --test --test-concurrency=1 ../../../tool/engagement_test.mjs ../../../tool/learning_test.mjs' }
    'b701' { $learning }
    'learning' { $learning }
    'b604chrome' {'node ../../../tool/database_web_smoke.mjs ../../b604/web ../../b604/web --learning'}
    'assessment' { $assessment }
    'b603chrome' {'node ../../../tool/database_web_smoke.mjs ../../b603/web ../../b603/web --assessment'}
    'assignments' { $assignments }
    'b602chrome' {'node ../../../tool/database_web_smoke.mjs ../../b602/web ../../b602/web --assignments'}
    'education' { $education }
    'b601chrome' {'node ../../../tool/database_web_smoke.mjs ../../b601/web ../../b601/web --education'}
    'perf' {'node --trace-warnings --expose-gc ../../../tool/publication_perf.mjs'}
    'lifecycle' {'node --test ../../../tool/publication_lifecycle.mjs'}
    'review' {'node ../../../tool/publication_review.mjs'}
    'journey' {'node ../../../tool/database_web_smoke.mjs ../lifecycle-web ../lifecycle-web --journey'}
    'publication' {'node --test ../../../tool/publication_emulator_smoke.mjs'}
    'chrome' {'node ../../../tool/database_web_smoke.mjs ../web ../web --community'}
    'social' {'node --test ../../../tool/social_test.mjs'}
    'b503chrome' {'node ../../../tool/database_web_smoke.mjs ../../b503/web ../../b503/web --social'}
    { $_ -in 'b503','b601','b602','b603','b604' } {'node --test --test-concurrency=1 ../../../tool/social_test.mjs ../../../tool/moderation_test.mjs && node --test --test-concurrency=1 ../../../tool/remake_emulator_test.mjs ../../../tool/saved_projects_test.mjs && ' + $legacy}
    'b502chrome' {'node ../../../tool/database_web_smoke.mjs ../../b502/web ../../b502/web --remakes'}
    'b502' {'node --test --test-concurrency=1 ../../../tool/remake_emulator_test.mjs ../../../tool/saved_projects_test.mjs && node --test --test-concurrency=1 ../../../tool/firebase_emulator_smoke.mjs ../../../tool/versioned_project_emulator_smoke.mjs ../../../tool/publication_emulator_smoke.mjs ../../../tool/publication_lifecycle.mjs'}
    'remake' {'node --test ../../../tool/remake_emulator_test.mjs'}
    'backend' { $legacy }
    'all' {'node --test --test-concurrency=1 ../../../tool/firebase_emulator_smoke.mjs ../../../tool/versioned_project_emulator_smoke.mjs ../../../tool/publication_emulator_smoke.mjs'}
  }
  if ($Suite -eq 'b604') {
    $script = if ($LegacyOnly) { $legacy } else { "$education && $assignments && $assessment && $learning && $script" }
  }
  if ($Suite -eq 'b603') { $script = "$education && $assignments && $assessment && $script" }
  if ($Suite -eq 'b602') { $script = "$education && $assignments && $script" }
  if ($Suite -eq 'b601') { $script = "$education && $script" }
  if ($B901Web) {
    # Preserve the original suite identity and authorization checks. Change only the web artifact.
    $option = ($script -split ' ')[-1]
    $script = "node ../../../tool/database_web_smoke.mjs ../../b901/web ../../b901/web $option"
  }
  firebase.cmd emulators:exec --project demo-upcycle --config firebase.json --only 'auth,firestore,storage,functions' $script
  if ($LASTEXITCODE) { throw "Emulator suite failed ($LASTEXITCODE)" }
} finally { Pop-Location }
