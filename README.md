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
