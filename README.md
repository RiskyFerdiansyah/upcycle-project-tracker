# Upcycle Project Tracker & Education

Create · Learn · Share · Grow

A Flutter application for discovering upcycling ideas, documenting
personal projects, sharing reproducible creations, and supporting
project-based sustainability education. The intended product combines a
community platform and a Mini LMS with educator-only engagement
analytics. It aligns with SDG 4 (Quality Education) and SDG 12
(Responsible Consumption and Production); impact has not yet been
measured.

## Public demo · Upcycle v0.1.0-beta.1

[Explore the beta](https://upcycle-beta-1.web.app/) and choose **Explore Demo**.
No account is needed. Browse illustrative tutorials and track sample projects
on this browser. Anyone using the same browser profile can see those drafts.
Use no personal or sensitive details. **Profile → Reset Demo Data** clears
the demo's projects. If storage is unavailable, changes reset on reload.

The standalone `UPCYCLE_FIREBASE_ENV=demo` build uses static Firebase Hosting
only. It has no cloud sync, uploads, publishing, real accounts or Education.
See the [release evidence, commands and rollback](docs/BETA_01_DEPLOYMENT.md).
This extra release checkpoint leaves task counts and product gates unchanged.

## Product overview

| Area                 | Intended capabilities                                                                                                           |
|----------------------|---------------------------------------------------------------------------------------------------------------------------------|
| Community            | Discover, create, track, remake, publish and interact with upcycling projects.                                                  |
| Education — Student  | Join classes, complete assignments, access resources, participate in attendance, discussions and quizzes, and receive feedback. |
| Education — Educator | Manage classes, assignments, submissions, assessment, publication approval and engagement analytics.                            |
| Shared services      | One account, workspace switching, profile, notifications and shared gallery.                                                    |

Community access is the default. Education access is activated through
class membership or educator verification. Only completed projects can
be published; educational publication requires educator approval and
student consent. Remakes retain original attribution. Engagement
classifications are restricted to authorized educators and are never
automatic grades.

## Technology stack

| Layer                        | Planned technology                                      |
|------------------------------|---------------------------------------------------------|
| Application | Flutter, Dart and Material 3. Locally bundled Plus Jakarta Sans with platform fallback. |
| State and routing | Riverpod for state and dependency injection, GoRouter for authentication-driven declarative navigation |
| Identity and persistence     | Firebase Authentication, Cloud Firestore                |
| Media and trusted operations | Cloud Storage, Cloud Functions, Firebase Security Rules |
| Notifications                | Firebase Cloud Messaging                                |
| ML                           | Python, Scikit-learn, TensorFlow/Keras, FastAPI         |
| Academic ML demonstration    | Streamlit (separate from production integration)        |
| Version control              | Git and GitHub                                          |

The hybrid architecture uses Firebase for application services and a
restricted Python service for validated ML inference. The existing
academic model must be evaluated against compatible application features
before production use. Insufficient data must not produce a misleading
engagement label.

## Getting started

### Prerequisites

- Git and Flutter SDK compatible with the repository's `pubspec.yaml`.
- VS Code or Android Studio with Flutter/Dart tooling.
- A physical Android device is the preferred native verification target.
  The local Android startup and authentication diagnostics passed, and
  the owner reported 12 passing manual checks. Corrective APK runtime,
  manual image upload and the other manual gaps remain open.
- For the local Firebase suite, use Node.js, Firebase CLI and a Java 21
  runtime. FlutterFire CLI is needed when approved hosted client
  configuration is generated.

Use Flutter 3.44.0 stable and Dart 3.12.0 for the accepted local baseline.
Check the executable version if the SDK directory name differs.
On the recovery workspace, VS Code imports Gradle with the installed
Android Studio JDK 21. Confirm remaining diagnostics in VS Code Problems.

### Local Flutter development

``` bash
git clone https://github.com/RiskyFerdiansyah/upcycle-project-tracker.git
cd upcycle-project-tracker
flutter doctor
flutter pub get
flutter devices
flutter run
```

If the repository is already open locally, skip cloning. Select an
available device if prompted. Resolve environment issues using the
actual diagnostic output. The repository URL is based on the Practical 1
project reference and has not been independently checked for current
access.

### Local Firebase development

P2-03 uses the `demo-upcycle` project. Use synthetic identities and data.
The verified tools are Node.js 24.20.0, npm 11.7.0, Java 21.0.10,
Firebase CLI 15.18.0, FlutterFire CLI 1.5.0 and Firestore emulator 1.21.0.
An installed Firebase CLI and Java 21 can be reused. The CLI can download
the Firestore emulator on first run. A demo project can be started without
signing in to Firebase.

From the repository root, install the locked local Functions
dependencies with `npm.cmd --prefix functions ci --ignore-scripts` if
needed. Start the emulators in one terminal and run Flutter in a second.

```sh
firebase emulators:start --project demo-upcycle --only auth,firestore,storage,functions
flutter run -d chrome --dart-define=UPCYCLE_FIREBASE_ENV=emulator
```

Stop the emulators with Ctrl+C in the first terminal. For a bounded
Firestore Rules check that starts and stops its required services, run:

```sh
firebase emulators:exec --project demo-upcycle --only auth,firestore "node --test tool/firebase_emulator_smoke.mjs"
```

Auth binds to `127.0.0.1:9099` and Firestore to `127.0.0.1:8080`.
The hub and logging ports are 4400 and 4500, and Firestore may open its
local WebSocket port. The Emulator Suite UI is disabled in the repository
configuration. If a port is busy, copy `firebase.json` to the ignored
`firebase.local.json`, change the port there, and run the Firebase command
with `--config firebase.local.json`. Match changed Auth and Firestore
ports with `--dart-define=UPCYCLE_FIREBASE_AUTH_PORT=<port>` and
`--dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=<port>`.

`UPCYCLE_FIREBASE_ENV=emulator` is the default. Register a synthetic
account in the app. Firebase Auth restores the UID, and the app creates
or reads its private `users/{uid}` document before opening protected
routes. Use **My Projects** to create a private draft, view its details,
edit its title and description, or delete an eligible standalone draft.
Home and Explore read authenticated, active publication cards. The
separate demo catalog remains available when the gallery is empty.
Private projects never populate discovery. Explore supports title
prefixes, category and difficulty, newest first or ascending title.
A title prefix uses ascending title order.
Find verification and password recovery messages in the Auth
emulator output. Use `UPCYCLE_FIREBASE_ENV=prototype` explicitly for an
in-memory demonstration, then register a disposable demo account.
The emulator host defaults to `127.0.0.1` on Web and `10.0.2.2` on native
Android. `--dart-define=UPCYCLE_FIREBASE_HOST=127.0.0.1` also supports an
Android target with an already configured local port reverse. Hosted mode
cannot be selected in the current bootstrap. The local rules allow initial
private profile and standalone draft operations for their owners. The
rules suite checks allowed and denied requests using synthetic accounts.
See the [testing guidelines](docs/08_TESTING_GUIDELINES.md#emulator-identity-and-chrome-sdk)
for the browser identity and SDK checks. The [B4-01 checkpoint](docs/B4-01_PRACTICAL_2_CHECKPOINT.md)
records real-app CRUD, restart checks and evidence files.

B4-03 adds cover images and progress documentation in the private project
view. For this flow, start Auth, Firestore **and Storage** with the local
commands in the [manual checkpoint guide](docs/B4-03_MANUAL_TESTING.md).
Larger private project structures also need the local Functions emulator.
Install its locked dependencies with `npm.cmd --prefix functions ci --ignore-scripts`
and include `functions` in the emulator selection. Its default port is
`5001`. Use the build define `UPCYCLE_FIREBASE_FUNCTIONS_PORT` for a
different port.

### Reviewing B5-01 locally

The [ordinary-user journey](docs/B5-01_LIFECYCLE.md) covers upload,
preview, consent, restart, archive and republication with two accounts.
Production is prohibited. The fixture and ordinary suites use separate
authorization mechanisms.

Normal builds have no publish action. Empty discovery is expected without
authorized synthetic publications. The [review guide](docs/B5-01_EVIDENCE.md)
includes the exact Web build, isolated ports, prerequisites and tests.
From PowerShell 7, run `./tool/b501_local.ps1 -Suite all` for the local
Rules, callable and query suites. After the documented Web build, run
`./tool/b501_local.ps1 -Suite chrome` for real Flutter app screenshots.
These commands use temporary in-memory emulator data and do not import,
reset or seed the default suite.

### Hosted Firebase backend setup pending approval

1. Confirm the owner, IAM access, separate development and production
   projects, and their project IDs. Keep `demo-upcycle` for the local suite.
2. Approve the Firestore location, planned Auth providers, database
   configuration, and billing and usage controls before enabling them.
3. Approve registration of the Android application
   `com.example.dart_application` and the Web app in the intended
   development project. Confirm the final Android application ID and Web
   origins before registration.
4. After approval, the owner can sign in with `firebase login` and
   generate reviewed client options for the approved development project:

   ```sh
   flutterfire configure --project=<approved-development-project-id> --platforms=android,web
   ```

5. Review environment selection and deployment procedures separately.
   Confirm the target project and P2-05 rules evidence before any rules
   deployment.

Firebase client options contain public application metadata. Service
account keys, developer credentials and emulator exports are private.
Generated Firebase client configuration stays local until the hosted
registration and configuration are approved.

### ML setup (planned)

The Python service will require a pinned dependency manifest, a
versioned preprocessing/model artifact, authenticated service access and
a validated feature contract. Its exact directory, startup commands and
deployment configuration are not yet verified; follow the architecture
document and authorized ML tasks rather than assuming a working endpoint
exists.

## Repository structure

The following is the intended documentation layout, not an audited
source inventory.

``` text
upcycle-project-tracker/
├── AGENTS.md
├── README.md
├── CHANGELOG.md
├── docs/
│   ├── 01_PRODUCT_REQUIREMENTS.md
│   ├── 02_SYSTEM_ARCHITECTURE.md
│   ├── 03_UI_UX_GUIDELINES.md
│   ├── 04_DATABASE_DESIGN.md
│   ├── 05_DEVELOPMENT_ROADMAP.md
│   ├── 06_TASK_TRACKER.md
│   ├── 07_DECISION_LOG.md
│   └── 08_TESTING_GUIDELINES.md
├── lib/
├── assets/
├── test/
└── pubspec.yaml
```

The approved direction is incremental feature-first organization with
presentation, domain and data boundaries. Preserve reusable prototype
components during authorized migrations.

## Documentation

| Document                                                | Purpose                                 |
|---------------------------------------------------------|-----------------------------------------|
| [Product requirements](docs/01_PRODUCT_REQUIREMENTS.md) | Scope, requirements and business rules  |
| [System architecture](docs/02_SYSTEM_ARCHITECTURE.md)   | Technical boundaries and integration    |
| [UI/UX guidelines](docs/03_UI_UX_GUIDELINES.md)         | Unified design system                   |
| [Database design](docs/04_DATABASE_DESIGN.md)           | Schema, queries and access rules        |
| [Development roadmap](docs/05_DEVELOPMENT_ROADMAP.md)   | Phases and milestone gates              |
| [Task tracker](docs/06_TASK_TRACKER.md)                 | Task status, dependencies and evidence  |
| [Decision log](docs/07_DECISION_LOG.md)                 | Approved decisions and open questions   |
| [Testing guidelines](docs/08_TESTING_GUIDELINES.md)     | Acceptance and verification standards   |
| [Agent instructions](AGENTS.md)                         | Codex development workflow              |
| [Changelog](CHANGELOG.md)                               | Implementation history                  |
| [Original UI/UX reference](documentation/UI_UX_Design_Reference.png) | Historical design reference |

## Development milestones

| Target                     | Scope                                                                                                       |
|----------------------------|-------------------------------------------------------------------------------------------------------------|
| V0.1 Functional Foundation | Audit, application foundation, authentication, workspace and persistent project CRUD; Practical 2 milestone |
| V0.2 Community Edition     | Gallery, publishing, remakes and community interactions                                                     |
| V0.3 Education Edition     | Mini LMS and project-based learning                                                                         |
| V0.4 Intelligent Edition   | Validated engagement analytics                                                                              |
| V1.0 Complete Product      | Integrated, tested and deployment-ready product                                                             |

These are target milestones, not released versions.

## Development and testing

Read AGENTS.md and the relevant documentation before editing. Obtain
authorization for a specific task ID, inspect existing code and Git
status, implement within scope, verify the result, update the tracker
and report evidence. Do not automatically start the next task. Preserve
unrelated changes and do not overwrite existing documentation without
review.

Standard Flutter checks, when supported by the repository:

``` bash
flutter analyze
flutter test
```

Run relevant integration and Firebase rules tests when those suites
exist. For Practical 2, verify related data models, centralized database
access, all four CRUD operations through the interface, persistence
after restart, and a repository-backed FutureBuilder with all four UI
states. P4-07 has an early Practical 2 evidence checkpoint covering the
eight rubric criteria. Its full regression review and the V0.1 exit gate
remain separate. Record actual commands, results and limitations.

## Privacy and security

Enforce class-scoped permissions and ownership on the backend. Restrict
student records, assessments and engagement predictions to authorized
users. Use synthetic or approved de-identified data in demos and tests.
Do not expose secrets or private records in screenshots, logs or Git
history. Educator review is not a product safety certification.

## Academic context and governance

This project builds on PMD Practical 1 and targets Practical 2 database
functionality as an intermediate milestone. The Machine Learning
academic demonstration remains separate until application integration is
validated. The product owner approves scope changes and task completion.
License, contributor details and production availability remain to be
confirmed. The public demonstration is a separate release.
