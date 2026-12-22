# B4-03 product-owner manual checkpoint

The owner originally reported **12 of 13 Android checks passed**.
[Prompt 38](evidence/p38/README.md) subsequently exercised native Android
cover selection, cancellation, private upload and cold restart. Prompt 39
accepted these tested local workflows as corrective maintenance. P4-05
remains In Review. For a new or existing private draft use **Choose image**
in the editor. Cancel once to verify that the form stays intact, then
select a synthetic JPEG or PNG. Inspect the preview, save and compare
My Projects and details before and after a cold restart. Keep personal
thumbnails out of evidence. The documentation flow below remains available.
See the [corrective evidence](PHASE_4_CORRECTIVE_EVIDENCE.md) for the
separate corrective APK, cross-account, managed-deletion and Chrome
review status. Conditional Phase 4 closure keeps these criteria open.
Use synthetic data in the `demo-upcycle` emulators.

## Prompt 40 regression

[Current evidence](evidence/b9-01/README.md) separates the automated Chrome
journey from physical Android and owner sign-off. Chrome exercised a real
database timeout, conflict reload, cold browser reads, explicit completion
and reopening, cover and note restoration, byte cleanup, foreign denial
and eight versioned entries. P4-07 still requires P4-06 and the remaining
owner and milestone gates. Use only synthetic photos for the phone.

## Start the local backend

Open PowerShell in the Flutter checkout. Use the installed Java 21
runtime if `java -version` reports an older version.

```powershell
Set-Location 'C:\Users\risky\Documents\PMD Project\Lab Session\Session 1\dart_application'
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
java -version
firebase --version
npm.cmd --prefix functions ci --ignore-scripts
firebase emulators:start --project demo-upcycle --only auth,firestore,storage,functions
```

Wait for Auth on `9099`, Firestore on `8080`, Storage on `9199`, and
Functions on `5001`. All listen on host loopback. Keep this terminal running during
every application restart check.

## Launch Chrome

In a second PowerShell from the same checkout:

```powershell
flutter run -d chrome --dart-define=UPCYCLE_FIREBASE_ENV=emulator
```

To verify a real restart, exit the Flutter run with `q`, close its
Chrome window, and run the same command again. Sign back in with the
same synthetic account if prompted. A new app session must read the
project from the running emulators.

## Launch on a physical Android device

Use a USB data cable, enable developer options and USB debugging on the
test device, unlock it, and accept its RSA authorization prompt. Run the
following in the Flutter checkout after the emulator suite has started.

```powershell
$adb = 'C:\Users\risky\AppData\Local\Android\Sdk\platform-tools\adb.exe'
& $adb devices -l
flutter devices
$serial = 'REPLACE_WITH_THE_AUTHORIZED_DEVICE_ID'
& $adb -s $serial reverse tcp:9099 tcp:9099
& $adb -s $serial reverse tcp:8080 tcp:8080
& $adb -s $serial reverse tcp:9199 tcp:9199
& $adb -s $serial reverse tcp:5001 tcp:5001
& $adb -s $serial reverse --list
flutter run -d $serial --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_HOST=127.0.0.1
```

The device uses `127.0.0.1`, and ADB reverse forwards its emulator ports
to the host. The default Android host `10.0.2.2` addresses an Android
virtual device. The physical-device route uses the explicit loopback
define. The Android debug build permits emulator HTTP to `127.0.0.1`
and `10.0.2.2`. The main manifest does not enable this debug policy.
[Android Network Security Configuration](https://developer.android.com/privacy-and-security/security-config)

If the device is missing or unauthorized, capture the output of the
two device-list commands and report the environment issue.

## Perform the same checklist on each target

| Step | Action | Expected result |
|---|---|---|
| 1 | Register two different synthetic accounts using addresses under `example.test`. Use local throwaway credentials. Sign in as owner A. | The profile appears and My Projects starts empty for a fresh account. |
| 2 | Create an empty private draft and attempt completion. | The project appears in My Projects. Completion asks for a required step. Community Gallery keeps its demo examples. |
| 3 | Edit the draft. Add three materials, two tools, two required steps and one optional step. Include a custom unit. Move a required step and save. | All eight entries persist and the details show the new order. The first save outside the legacy capacity uses the trusted structure command. |
| 4 | Check the optional step and then one required step. Attempt completion. | The optional check leaves required progress at zero. The first required check gives 1 of 2. Completion asks for the remaining required check. |
| 5 | Add a cover using **Add cover image → Choose image**. Add a progress note with a second photo and edit the note. | The picker opens. The preview appears before save. The uploaded cover and progress photo are displayed with the edited note and history. Use synthetic photos, such as the generated `.dart_tool/b403-evidence/synthetic-image.png` if present. For Android, put a synthetic test image in the device's gallery through the normal Photos or Files workflow. |
| 6 | Restart the app while the emulators stay up. Open the same project as owner A. | Order, checks, profile, note and both images are restored. |
| 7 | Check the remaining required step, complete explicitly, and reopen. | A full checklist stays In Progress until Complete is tapped. Reopening restores In Progress with checks intact. |
| 8 | Replace the cover, remove the progress note after confirmation, and remove the cover. Create a separate empty draft and delete it. | The old images disappear from the project. The documented project still requires managed deletion. The separate empty draft is removed and stays absent after an app restart. |
| 9 | Sign out, sign in as B and open My Projects. On Chrome, also try A's private project URL. | A's project and documentation are absent for B. The direct link is denied. Sign back in as A and verify that its project is still present. |

On Chrome, the optional failure check blocks Storage requests to
`http://127.0.0.1:9199/*` in DevTools while saving a photo. Wait for the
upload failure, remove the block, and retry with the preview still
present. A failed save should leave the prior attachment intact. A PNG
or JPEG over 5 MB, or a file from an unsupported format, should be
rejected. Existing saved notes should remain available.

Record target, app start command, date, step, expected and actual
result, and Pass/Fail/Blocked. Capture the picker preview, restored
history, incomplete-completion feedback, reopened checklist, deletion
behavior and account isolation. Exclude passwords, tokens and device
identifiers from screenshots shared for review.

## Troubleshoot startup

For **Local Firebase could not start**, check that the terminal is in
the Flutter checkout, the CLI is running with project `demo-upcycle`,
and the three configured ports are listed as ready. On the host,
`Test-NetConnection 127.0.0.1 -Port 9099` can be repeated for `8080`
and `9199`. If an existing process owns a port, identify it before
starting another suite. Check Java and the Firebase CLI versions if the
suite fails before reporting readiness.

On Chrome, confirm the static Firebase SDK modules from `www.gstatic.com`
loaded in DevTools. The data services should connect to loopback. On a
physical Android device, recheck device authorization, the three
`adb reverse` mappings, and the exact `UPCYCLE_FIREBASE_HOST` define.
Use Retry in the app after the environment is ready, or restart the app
if its previous connection was stale.

If a previous Android build still fails with all three ports reachable,
rebuild with the command above. The earlier build created only the named
`demo-upcycle` app. Native Firestore queried Firebase's default app during
initialization and raised `[core/no-app]`. The current Android bootstrap
registers the same demo project as the default app before binding the SDKs
to their local emulator ports.

### If Android opens but registration or login fails

An ADB reverse mapping can remain listed after the host emulator stops.
Check the Auth listener and HTTP response in the Windows Flutter checkout:

```powershell
Get-NetTCPConnection -State Listen -LocalPort 9099,8080,9199
curl.exe --noproxy '*' --max-time 4 -s -o NUL -w '%{http_code}\n' http://127.0.0.1:9099/
& $adb -s $serial reverse --list
```

Auth should respond with HTTP 200. If the suite has stopped, start it
with the existing local command and wait for readiness before using the
same installed app again. The app can initialize its SDKs before Auth
has a working connection. An unexpected end of stream with an empty
reCAPTCHA token or an App Check warning can accompany this transport
failure. The Auth HTTP response establishes whether the listener is up.

## Stop and optionally retain synthetic data

Stop Flutter with `q`, then press Ctrl+C in the emulator terminal.
Without export, this emulator run's data is discarded when the suite
stops. An application restart while the suite stays running preserves
server data. To retain only a synthetic manual run, start with an export
directory and stop cleanly:

```powershell
firebase emulators:start --project demo-upcycle --only auth,firestore,storage,functions --export-on-exit=.emulator-data/b403-manual
```

For a later session, once the export exists:

```powershell
firebase emulators:start --project demo-upcycle --only auth,firestore,storage,functions --import=.emulator-data/b403-manual --export-on-exit=.emulator-data/b403-manual
```

After the physical test, remove these test mappings if they are no
longer in use:

```powershell
& $adb -s $serial reverse --remove tcp:9099
& $adb -s $serial reverse --remove tcp:8080
& $adb -s $serial reverse --remove tcp:9199
& $adb -s $serial reverse --remove tcp:5001
```
