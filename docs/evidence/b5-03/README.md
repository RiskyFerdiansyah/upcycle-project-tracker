# B5-03 local review, 20 December 2026

Prompt 30 verifies P5-06, P5-07 and B5-03 for synthetic local use on 2026-12-20. See TD-002 and TD-003 in the tracker. The owner accepted B5-02 locally under
Prompt 29. [Selected output](checks.txt) and [file list](changed-files.txt).

## Evidence

The final isolated backend run passed all 78 cases. The 12 new scenarios,
nine remake and collection cases and 57 existing Rules and callable checks
ran sequentially.

- **P5-06.** Seven focused backend checks passed before P5-07. Requests
  used synthetic active accounts. Duplicate reaction and comment requests
  converged. Author changes required matching revisions. Two authors'
  activity stayed separate. A 13-comment thread produced 12 then one
  unique row. After archive the old version, activity and notification
  target were inaccessible. The next version had fresh counts and
  preserved the creator follow.
- **P5-07.** Five more cases exercised denied direct grant, queue and
  audit access, ordinary and educator-style profiles, revoked access,
  duplicate reports, stale targets, reporter and subject conflicts,
  concurrent decisions, dismissal, comment removal and publication
  takedown. The losing reviewer got a conflict. Opening and decision
  events persisted. The protected version and private project survived.
- **Flutter.** The analyzer found no issues. The 53 focused tests, 140
  tests in standard order and each of seeds 12345 and 103, and five
  demo-mode checks overlap. The standalone demo was not redeployed.
- **Chrome 159.** The real Flutter UI ran on loopback with three ordinary
  synthetic accounts, one of which received a protected reviewer fixture.
  The harness published two synthetic projects through the existing
  fixture service. Sam used discovery, like, follow, portfolio and
  author-only comment editing. A fresh browser confirmed persistence and
  denied review access. Aina marked a notification read and reported
  Sam's comment. Ravi reviewed it and removed it with a rationale.
  Sam confirmed zero comments, unliked, unfollowed and opened a private
  remake. No unexpected origins, captured exceptions or direct Storage
  requests. Phone-sized captures are Chrome viewports.
- **Harness corrections.** The first regression found an eight-index
  assumption and mixed fixture and ordinary publication modes. Check
  both new creator orders in addition to the original eight. Run fixture
  checks before the ordinary suite. A subsequent publication test process
  remained open after its last assertion and was stopped. That run is
  excluded. Node's test runner now exits after the legacy suite completes.
  This does not establish leak-free teardown. Firebase CLI also flagged
  the existing Functions SDK version. No dependency upgrade was made.

## Screens

[Home](01-home.png), [Explore](02-explore.png), [tutorial controls](03-interactions.png),
[portfolio](04-portfolio.png), [edited comment](05-comment.png),
[Home after sign-in](06-mobile-home.png), [inbox](07-inbox.png),
[report](08-report.png), [review](09-review.png) and [history](10-history.png).

## Repeat locally

Use the existing [local prerequisites](../../B5-01_EVIDENCE.md#repeatable-checks)
and PowerShell 7. Use the reserved loopback ports only. The runner
refuses occupied ports. No dataset import, export or reset is needed.

```powershell
./tool/b501_local.ps1 -Suite b503
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded test/community_social_test.dart test/community_discovery_test.dart test/remakes_collections_test.dart test/routing_session_test.dart test/firestore_database_helper_test.dart
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b503/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b503chrome
```

The reviewer fixture exists only during the isolated run. Production
reviewer designation, escalation, evidence, appeals and retention remain
under OPEN-007 and OPEN-011. No real-data purge, account deletion,
managed deletion or production activation. Owner Chrome, Android, hosted
index, token, least privilege, quota and contention checks remain open.
