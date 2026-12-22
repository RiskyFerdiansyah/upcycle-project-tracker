# Phase 4 corrective maintenance — acceptance evidence

## Product-owner Android checkpoint

The owner reported 12 of 13 checks passed on 2026-12-14.

1. New account registration.
2. Existing account login.
3. Profile editing.
4. Project creation.
5. Project editing.
6. Materials, tools and tutorial steps.
7. Progress tracking.
8. Progress notes.
9. Completion and reopening.
10. Eligible private-draft deletion.
11. Application restart persistence.
12. Logout and subsequent login.

At that checkpoint the owner deferred manual image selection and upload.
[Prompt 38](evidence/p38/README.md) exercised both on 2026-12-22.
Cross-account UI verification and managed deletion remain separate
manual gaps. The Android startup and authentication diagnostics passed
their local scopes. Their evidence remains in the
[B4-03 record](B4-03_CORE_PROJECT_EVIDENCE.md#physical-android-firebase-startup-retest).
The full Chrome owner checkpoint remains outstanding.

## Owner acceptance and remaining criteria

On 2026-12-14 the owner accepted MT-001 through MT-008 and TD-001
within their verified local scopes and accepted the Android Firebase
startup and authentication diagnostics. Those diagnostics and the
12 reported owner manual passes are separate from the automated Chrome,
emulator and Flutter runs below. Phase 4 is conditionally closed for
sequencing. [Owner decision](07_DECISION_LOG.md#option-a--conditional-phase-4-closure)

Full P4-07 is partially accepted and remains In Review. Its early
Practical 2 checkpoint is Verified independently. B4-03 is partially
accepted. P4-05 remains In Review after the Prompt 38 physical Android
cover checks. Prompt 39 accepted those tested local workflows only.
The historical corrective APK has no separate runtime sign-off.
Manual cross-account and managed-deletion checks and the full owner Chrome
checkpoint remain pending. Full P4-07 also awaits the managed deletion
criterion under P4-06 and remaining Phase 2–4/V0.1 gates. P3-02 and
P4-06 remain Blocked. Hosted Firebase and production deployment are
unverified. [Task tracker](06_TASK_TRACKER.md#phase-4-corrective-maintenance) ·
[B5-01 readiness](B5-01_READINESS.md)

[Prompt 40](evidence/b9-01/README.md) adds a current integrated Chrome
retest of CRUD, eight-entry promotion, checklist, media and denied access.
This is automated evidence. Full P4-07 and V0.1 remain unaccepted.

## Product alignment audit

The audit compared the PRD, UI/UX Guidelines, System Architecture and
Development Roadmap with the mobile screens and green palette in the
[original reference](../documentation/UI_UX_Design_Reference.png). The app
retains the illustrated onboarding, four Community destinations, shared
Material 3 components, project summary, tutorial details and private
tracking. The reference's personalized Home and photo-led discovery are
part of that product direction. The current Gallery explicitly presents
demonstration content and generic artwork. Image-led published discovery
remains a Phase 5 deliverable.

| Finding | Classification | Correction |
|---|---|---|
| MT-001 | Implementation defect | Home reads the current profile name and uses a neutral greeting when the name is blank. |
| MT-002 | Misleading UI state | Profile displays an explicit email verification label only for an authenticated, verified email. Prototype accounts do not display it. |
| MT-003 | Terminology inconsistency | The private account label follows the PRD's Community member terminology. Creator remains an attribution concept for public work. |
| MT-004 | Form usability | Material quantity has common unit choices and a validated custom unit. Existing custom units are retained on edit. |
| MT-005 | Form hierarchy | Project details and structure are grouped, with the save action kept in reach and errors adjacent to it. |
| MT-006 | Responsive layout | Wide layouts use separate project details and structure columns. Phone layouts stack. Home uses more of the available wide space. |
| MT-007 | Misleading counters | Section counts describe saved draft entries. An overall limit message appears when the transaction capacity is reached. |
| MT-008 | Control discoverability | Add material, Add tool and Add step are visible even when the lists are collapsed. Adding an entry opens its section. |
| TD-001 | Approved temporary limitation | The old embedded representation remains compatible. A validated, larger save promotes the project to the versioned structure. |

Image-first cards can read cover and public metadata from the future
versioned publication snapshot. Creator attribution and remake lineage
belong on the publication and independent remake records. Likes,
comments, follows, saved projects and collections can reference those
stable public and user IDs across devices. Public snapshots and social
writes still require Phase 5 authorization. Education remains behind its
claim, context and future class-scoped service boundaries.

## TD-001 and migration

The local callable accepts the authenticated demo UID and expected
parent revision. A single transaction promotes embedded data, writes
ordered stable-ID child rows and replaces embedded fields with a
versioned parent summary. It preserves the project ID, creation time,
ownership, check state for unchanged steps and existing documentation
references. The app retains the legacy reader and existing small-draft
workflow. The code bounds one save to 240 material, tool and step rows
combined and 481 document writes in a complete replacement, including
the parent. The browser demonstrated eight rows across restart.
Operation at the maximum bound remains unverified.

Callable reads use a revision check. Direct clients cannot write
versioned structure or checklist counters. The callable derives the
checklist status from the stored rows, requires explicit completion of a
nonempty satisfied checklist, and supports explicit reopening. Versioned
standalone deletion removes only its own structure rows atomically, and
refuses projects with documentation, checks or protected relationships.
P4-06 managed cleanup and P3-02 account deletion remain Blocked.

## Verification

Run from the Flutter checkout. The corrective emulator suite used
separate synthetic data and ports so the running owner suite could stay
available. Evidence is in
[.dart_tool/phase4-correction](../.dart_tool/phase4-correction/).

- Flutter analyzer, targeted widgets and repositories, the complete suite
  and shuffled seeds 12345 and 103. Analyzer reported zero diagnostics.
  The targeted run passed 52 tests and the standard and two shuffled
  runs passed 98 tests each.
- Firestore and Storage Rules regression using
  `node --test tool/firebase_emulator_smoke.mjs`. All 31 cases passed.
- Trusted callable integration using
  `node --test tool/versioned_project_emulator_smoke.mjs`. It tests lazy
  promotion, stale concurrent writes, owner isolation, rules bypass
  denial, preserved media references, completion validation and standalone
  cleanup. All three integration cases passed.
- Chrome actual-app regression using `tool/database_web_smoke.mjs`
  with the private CRUD, project progress, documentation and versioned
  structure scenarios. The versioned run confirmed eight entries, a
  custom unit, order and checks after restart, and explicit completion
  and reopening with 14 loopback callable requests. The run also verified
  creation after same-account relogin using the live Firebase account scope.
  The final build also passed all eight identity scenarios, eight database
  SDK scenarios, and five profile and workspace scenarios, plus private
  CRUD, checklist restart, and media replacement and cleanup. Browser
  fixtures were removed from the isolated suite.
  [Wide editor](../.dart_tool/phase4-correction/chrome-focused/phase4-editor-wide.png) ·
  [Restored project](../.dart_tool/phase4-correction/chrome-focused/phase4-versioned-restored.png)
- A separate Android APK was built for a native corrective smoke. The
  connected phone was locked and Android declined installation with
  `INSTALL_FAILED_USER_RESTRICTED`. The original APK and its emulator
  mappings were preserved. The new corrective Android run and the
  deferred manual image check remain unverified.

Application changes are in the Home and Profile views, private editor,
project models and repository, local Firebase configuration, versioned
callable and Rules. Tests cover the responsive editor, custom units,
account scope and the Firestore, Storage and callable boundaries.
The batch is maintenance within existing scope. It creates no original
requirement, task or execution unit.

For the isolated verification copy of `firebase.json`, use Auth
`19099`, Firestore `18080`, Storage `19199`, Functions `15001`, Hub
`14400`, Logging `14500`, and Firestore WebSocket `19150`. Start it
with `firebase emulators:start --config firebase.local.json --project demo-upcycle --only auth,firestore,storage,functions`.
Set the three `FIREBASE_*_EMULATOR_HOST` variables and
`UPCYCLE_FUNCTIONS_EMULATOR_HOST` to the matching loopback addresses in
the Node terminal. Set the four `UPCYCLE_FIREBASE_*_PORT` Dart defines
for the Web application and SDK probe. The isolated suite was shut down
after fixture cleanup. The original owner Auth, Firestore and Storage
listeners and the three original Android reverse mappings were verified
afterward. No owner data reset was performed.

