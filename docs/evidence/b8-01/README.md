# B8-01 notifications, settings and privacy

**22 December 2026. Verified locally in Prompt 39.** The owner verified P7-05, P7-06 and
[B7-03](../b7-03/README.md) in Prompt 37 for synthetic local foundations
only. Phase 7 local development is closed. [Operational V0.4](../../B7-03_READINESS.md)
remains blocked. The owner accepted P8-01, P8-02 and B8-01 within this scope.
The following counts are the original Prompt 37 review snapshot.

| [Tracker](../../06_TASK_TRACKER.md#3-baseline-summary) | Verified or completed | In Review | Blocked | Partially accepted units | Not Started |
|---|---:|---:|---:|---:|---:|
| Original tasks | 40/52 | 4 | 2 | — | 6 |
| Execution units | 23/29 | 1 | — | 2 | 3 |

## P8-01

SUP-01 and NFR-01, 02, 04. Extended the [existing Community inbox](../../../lib/features/community/presentation/community_activity.dart).
The [Education panel](../../../lib/features/notifications/presentation/class_notices.dart)
uses guarded assignment routes, scoped pages, explicit read controls
and generic labels. Workspace access drives group availability. A URL
cannot grant a role. Loading, retry, empty and revoked states suppress
prior class results. A denied tap refreshes the page.

| Confirmed event | Recipient | Payload and protection |
|---|---|---|
| Like, comment, follow | Publication owner, excluding self | Existing active version and matching source event. Hidden previews use generic text. Retracted activity has no target. |
| Submission or resubmission | Verified owner of that active class | Only a generic submission notice, UTC time and authorized assignment link. Replaying confirmation adds no notice. |
| Released assessment or revision request | Submitting learner in that active class | Same generic review text for both outcomes. No grade, feedback, status, learner name, prediction or project content. |

[Server logic](../../../functions/notifications.js) reads preferences
inside the same transaction as the originating action. Both class
groups use the [Education callable](../../../functions/education.js)
and recheck the source, current member, active grant, account, class
and role. The [Community callable](../../../functions/community.js)
retains scoped command receipts. Server-side records are private under
default-deny Rules. See the [record contract](../../04_DATABASE_DESIGN.md#b8-01-private-notification-records).
The P8-01 emulator checks passed before integrating the settings screen.
No FCM message, token registration, OS permission prompt or background
delivery. Payload checks cover local projections and rejection of
unsupported fields. No device delivery claim.

## P8-02

SUP-02 and NFR-02–03. Open [settings](../../../lib/features/notifications/presentation/settings_screen.dart)
from Profile or Notifications. Choose five independent event preferences
and Community preview visibility. All start on for a missing record.
Muting changes future delivery. Masking also hides existing preview
details on the next read. Neither erases records. The server derives
the UID, accepts exact typed fields and requires the current revision.
Cancel discards drafts. The [form](../../../lib/features/notifications/presentation/notice_preferences.dart)
disables duplicate saves, waits for confirmation, retries failed loads,
preserves a failed draft and reloads after conflicts.

Review my projects reaches the existing project-specific sharing and
withdrawal flow. Only eligible standalone private drafts may be deleted.
No blanket consent, invented expiry, purge, managed or account deletion.
Existing staging safeguards, version-bound consent, archive and protected
history rules are unchanged. No real activity or model access.

## Verification

[Selected output](checks.txt) excludes credentials, UIDs and raw emulator logs.

| Run | Result |
|---|---|
| Analyzer and isolated web build | No issues. Local web build passed. No deployment. |
| Flutter focused | 51/51 including [nine new tests](../../../test/notification_test.dart). Checked login guard, invalid fields, retry, cancel, save confirmation, conflict, read state, dual-role isolation, denial, 320 px at 1.6× text and 1200 px. |
| Flutter regression | 188/188 including Community, Education, analytics and session changes. Demo configuration 5/5. Focused and full totals overlap. |
| Auth, Firestore, Storage and Functions emulators | 32/32 comprising [5 notification scenarios](../../../tool/notification_test.mjs), 11 assessment, 9 assignment and 7 social checks. Covered forged UID, invalid settings, duplicate confirmations, another account’s read ID and cursor, revoked claims, inactive grants, archive and removal. Direct record access, account deletion and protected academic deletion were denied. Consent withdrawal archived the public version and preserved history. |
| Corrections | First focused run passed 50/51. Reloading an unchanged revision could keep the unsaved draft. Reset it explicitly before refresh. Resolved three analyzer diagnostics in the new test helper. Both reruns passed. |

### Chrome journeys

[Isolated workflow](../../../tool/notification_journey.mjs) using synthetic accounts.

1. [Teaching](01-teaching.png) opened the correct assignment without
   showing learner identity. [Learning](02-learning.png) showed a generic
   review on a 390 px screen. Marking it read persisted on the server.
2. Switched to Community and saved [two choices](03-settings.png).
   A [fresh browser](04-restored.png) restored them and showed a
   [masked earlier like](05-private.png). The review stayed read.
3. [Removal](06-removed.png) cleared the learner link while Community
   remained usable.
4. Opened settings through Profile. Another authenticated write muted
   follows before the draft was saved. A conflict forced reload. The
   next confirmed save kept follows off, discarded the stale comment
   change and retained hidden previews. Review my projects opened the
   learner’s own projects. Chrome recorded no blocked requests or errors.

### Reproduction

Run from the Flutter checkout in PowerShell 7 with the existing SDKs,
Chrome, Node 24 and Firebase CLI. Use the reserved loopback ports and
synthetic demo-upcycle suite. Run emulator commands sequentially.

```powershell
./tool/b501_local.ps1 -Suite b801
flutter.bat test --no-pub -r expanded test/notification_test.dart test/community_social_test.dart test/assessment_test.dart test/education_test.dart test/routing_session_test.dart test/workspace_access_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b801/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b801chrome
```

### Limits

No physical device, hosted environment, FCM, native permission recovery
or production retention verification. OPEN-003, OPEN-007, OPEN-010,
OPEN-011, OPEN-012, P3-02, P4-05, P4-06, P4-07, prior release gates,
TD-002 and the recurring TD-003 Functions warning remain. No operational
ML, model activation, real learning data, demo redeployment or change to
ML-11 deferral. UI-009–011 belong to [B8-02](../b8-02/README.md).
