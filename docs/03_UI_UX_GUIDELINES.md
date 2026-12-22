# Upcycle Project Tracker & Education — Unified Design System & UI/UX Guidelines

**Version:** 1.0 | **Status:** Foundation approved 2026-12-13; implementation pending | **Language:** English

Companion documents: `01_PRODUCT_REQUIREMENTS.md`, `02_SYSTEM_ARCHITECTURE.md`, `07_DECISION_LOG.md`. DEC-008, OPEN-005 and OPEN-006 approve the unified foundation and workspace contexts. Current prototype behavior is recorded in the Phase 1 audit evidence.

## 1. Design principles

Use one modern eco-friendly visual language across Community and Education. Community emphasizes visual discovery and creativity; Student emphasizes tasks and learning progress; Educator emphasizes management and evidence-based analytics. Do not introduce separate brand palettes for each role. Prioritize clear hierarchy, accessible interactions, real data, predictable navigation and reusable components over decorative effects. Preserve functional prototype screens and assets where appropriate; audit before replacing them.

## 2. Design tokens

| Token | Value | Intended use |
|---|---|---|
| Forest Green | `#245C43` | Primary actions, selected navigation, key headings |
| Sage Green | `#6D9B75` | Secondary accents, decorative progress fills |
| Mint | `#DDEBDD` | Selected surfaces, subtle highlights |
| Off-white | `#F7F7F0` | Main background |
| Warm Orange | `#E8A95B` | Accent and attention surfaces, not error semantics |
| Surface | `#FFFFFF` | Cards and forms |
| On-surface | `#202B25` | Primary text |
| Muted text | `#53645A` | Supporting text |
| Error | `#B3261E` | Errors and destructive actions |

Map tokens to Material 3 ColorScheme and ThemeExtensions where necessary. Use dark text on mint, sage and orange; white on forest green. Verify contrast for every actual foreground/background pair (4.5:1 for normal text, 3:1 for large text and essential non-text controls). Never encode state by color alone. Light mode first; dark mode is deferred, not a requirement to implement immediately.

### Typography and geometry

Use the locally bundled Plus Jakarta Sans variable font and platform fallback. Keep its SIL OFL 1.1 text with the asset. Avoid remote font loading. Use display 32/40, page title 24/32, section title 20/28, card title 16/24, body 14/20 or 16/24, supporting 12/18 (font size/line height in logical pixels). Use weights 400, 500, 600 and 700 sparingly. Respect system text scaling and keep essential text legible.

Use spacing tokens 4, 8, 12, 16, 24, 32, 48. Page padding 16 compact / 24 wider; card padding 16; card radius 16; input radius 12; dialogs 24; pill radius fully rounded. Use subtle elevation only to communicate hierarchy. Minimum interactive target 48 x 48 logical pixels. Use consistent rounded outline icons with labels for unfamiliar actions.

## 3. Navigation and workspace context

| Context | Primary destinations |
|---|---|
| Community | Home, Explore, Projects, Profile |
| Education — Learning (student) | Home, Classes, Tasks, Profile |
| Education — Teaching (educator) | Home, Classes, Analytics, Profile |

Retain compact floating pill navigation. Respect safe areas and reserve content padding so the last item is never obscured. Show selected icon, label and indicator; do not rely on color. Preserve tab state when practical. On detail, editing and full-screen tasks, hide the primary bar if it conflicts with the task. Back returns to the originating context; deep links must validate authorization. Use a shared profile, settings and notification experience. Make workspace switching discoverable in home header and profile. Education can reach the shared gallery without creating a duplicate gallery.

Community is the default for new accounts. Education activation uses a Class Join Code, an Individual Invitation or educator verification. Users eligible for both can switch between Learning and Teaching inside Education with the same account. Display verification status without exposing reviewer data. Restore only an authorized workspace and context. Class-specific authority derives from backend-validated membership and role independently of navigation.

## 4. Shared components

| Component | Contract |
|---|---|
| App shell / header | Title, contextual workspace control, notification entry, safe-area handling |
| Primary navigation | Four labeled destinations; selected state; keyboard and screen-reader support |
| Buttons | Filled primary, outlined secondary, text tertiary; disabled/loading states; prevent duplicate submission |
| Form fields | Persistent label, helper text, inline validation, focus order, appropriate keyboard and autofill |
| Project card | Cover or fallback, title, category, difficulty, attribution where relevant; progress only in private context |
| Status chip | Text plus optional icon; semantic state independent of brand color |
| Progress indicator | Completed/total and percentage when defined; accessible value; no fabricated progress |
| Media picker | Preview, replace/remove, upload progress, retry and validation; permission denial guidance |
| Async content | Loading, error with retry, empty with useful action, data; distinguish stale cache |
| Confirmation dialog | Explicit action and consequence; cancel available; destructive confirmation where appropriate |
| Feedback | Snackbar for confirmed lightweight success; persistent inline error for unresolved failure |
| Analytics card | Metric name, scope, observation period, data coverage and accessible text equivalent |

Keep shared components under the architecture's shared/widgets and shared/layouts conventions; feature-specific components stay within their feature. Centralize theme tokens rather than scattering hex values and dimensions. Avoid a single oversized generic widget with unrelated feature logic.

## 5. Screen inventory and behavior

The following groups are planning units, not mandatory independent Dart files. Use shared screens, sections, dialogs and bottom sheets where appropriate.

### 5.1 Authentication and account (ACC-01–08)

Splash: initialize session and show recoverable initialization failure. Onboarding: three consistent pages using the existing supplied illustrations and a shared template, with individual page content; provide Skip, Next and Get Started, page indicator and accessible image treatment. Use the approved copy below in the shared template with the existing illustrations. Reconcile the audited prototype copy mismatch during P2-02:

| Page | Asset filename | Title | Description |
|---|---|---|---|
| 1 | onboarding_1_discover_upcycling.png | Discover Creative Ideas | Explore everyday materials and find inspiring upcycling projects. |
| 2 | onboarding_2_create_share.png | Create and Share Together | Turn reusable materials into something useful and share your creations with the community. |
| 3 | onboarding_3_track_progress.png | Track Your Progress | Follow your projects from start to finish and celebrate every sustainable creation. |

Retain `assets/images/onboarding/` assets and validate their declarations during implementation. Use Image.asset with BoxFit.contain, flexible height and no distorted aspect ratio. Keep page actions reachable on short screens and large text. Do not redraw supplied illustrations using Flutter shapes.

Use clear labels, masked password fields, validation, progress and recovery links for sign-in and registration. In verification and recovery, explain the next action and resend availability. Recovery feedback avoids confirming account existence. In Profile, Edit Profile, Account Management and Settings, distinguish public and private information, provide save and cancel actions, and explain the consequences of deletion. Workspace Activation and Educator Verification show eligibility and request status. Group notifications by authorized event with valid destinations and read state.

For [B8-01](evidence/b8-01/README.md), the shared Notifications screen
opens the originating group. Offer only accessible groups. Explain
denial without displaying class data. Mark read separately or open the
authorized assignment. Keep scores, feedback, names and predictions out
of Education notices. Link Notifications and privacy from Profile and
the inbox. Save explicitly, allow cancel and require a reload after a
stale save. Explain future delivery separately from existing previews,
version-specific consent and retained records.

In B3-02, Account details exposes the private display name and bio for
editing and shows the Firebase sign-in email as read-only. The signed-in
password reset action requires the current password. Account deletion
shows its pending policy state. The workspace picker offers Community
to every signed-in user and enables Learning and Teaching independently.
Education access explains the two student activation methods and the
educator review requirement. For B6-01 synthetic accounts, Education
access accepts a masked code or invitation and shows a learner reference
for private sharing. Educator applications remain closed. Home and
Classes separate enrolled classes from classes taught. Show totals
for the current page, status, institution, period and bundled cover.
Learning Tasks opens assignments by class. Teaching Analytics lists classes
and opens the descriptive view for an active class. Keep account, workspace
switch, Community notifications and gallery reachable.

Only the owner sees student management and credential controls.
Show credentials once, then show usage, expiry and status only.
Confirm removal, revocation, unused-class deletion and archive.
Treat unavailable or wrong-role class links as restricted and never
show roster information to a learner. Preserve authorized read-only
history. Recheck state on a new session or membership change.

### 5.2 Community (COM-01–10)

| Screen group | Layout and key interaction |
|---|---|
| Home | Workspace header, project summary, create shortcut, recommended and recent published content |
| Explore / Gallery | Search, category and filter controls, image-led responsive cards, pagination, clear filters and no-results state |
| Project Details & Tutorial | Cover, creator/source attribution, materials, tools, difficulty, ordered steps, bookmark and remake actions |
| Creator Profile | Public portfolio and follow controls; exclude private and academic records |
| Saved Projects & Collections | Owner-specific saved list, collection management and unavailable-item handling |
| Community interactions | Likes, comments and report actions; show confirmed state, moderation and failure handling |
| Publish / Archive | Preview public snapshot, checklist of missing requirements, explicit confirmation and publication status |

Use real project photography when available; placeholders must be visibly generic, not fake user content. Do not expose private notes, grades, membership or educational submissions in public views. Educational review marker means educator reviewed, not official safety certification.

For B5-01, acceptance focuses on image-led dashboard discovery, gallery
cards and details, visible creator attribution, cover and result media,
clear publication controls, and search and filtering after live
published reads. Use the shared Material 3 tokens and test each
asynchronous state on compact and wide layouts. Remakes and collections
belong to B5-02. Engagement, following and moderation belong to B5-03.
Show engagement counts only when backed by verified interaction data.
[B5-01 visual criteria and original reference](B5-01_READINESS.md#visual-acceptance-for-b5-01)

The [B5-01 review gallery](B5-01_EVIDENCE.md#visual-review) uses the
original reference's greeting, private progress summary, creation
shortcut and category hierarchy. A 1.6:1 cover leads each discovery
card. Details contain the full photos, creator, version, materials,
tools and ordered steps. Cards fit one, two or three columns inside the
1080-pixel content bound. Large type falls back to one column. The
existing floating pill stays clear of the Web emulator notice.

For [B5-02](evidence/b5-02/README.md), keep the local Home greeting
and private progress summary in one compact mint panel with **Saved**.
Keep the header create action and floating navigation. Provide a labelled
bookmark button on cards, **Recreate** and **Save** on the active tutorial,
and **Organize** after saving. Confirm the copy and show creator,
original title and version in the private project. Keep unavailable
bookmarks removable without exposing archived content.

In [B5-03](evidence/b5-03/README.md), Home prioritizes people and recent
projects. Use one or two large cards per row, creator initials, a portfolio
link, confirmed actions, Following and Notifications. Explore retains its
filter and search controls and up to three cards per row. Show personal
comment controls to the author and reporting to other members. Confirm
deletion. Require a reason for reports and decisions. Reserve Review
reports for designated reviewers. Preserve the demo and floating pill.

Explore uses **Search project titles** with a first-words hint,
one category and difficulty at a time,
and Newest or Title A–Z. Prefix search temporarily uses title order.
Clear search preserves filters. Reset clears them. The demo catalog
uses its own route. Ordinary builds show publishing as unavailable.
The isolated owner flow separates private documentation from two chosen
publication photos. Confirm the saved upload, review both rendered images,
attribution and tutorial, then grant permission before publishing. Archive
warns about external copies. The horizontal category strip retains touch
scrolling and a draggable scrollbar. A chevron opens the internal tutorial.
See [ordinary-account evidence](B5-01_LIFECYCLE.md).

### 5.3 Core project management (PRJ-01–10)

My Projects: private cards/list, status filters, create action, progress and separate publishing state. Create/Edit: grouped sections for basic information, materials/quantities, tools, tutorial, images and difficulty; allow incomplete drafts; show unsaved changes and preserve input on recoverable failure. Remake: preview original attribution, create separate private copy. Project Progress Details: checklist, notes/photos, progress history and completion action. Progress Documentation: JPEG/PNG picker, preview, progress, retry, a project cover and timestamped notes with optional photos. Confirm removal and surface pending image cleanup independently from the saved entry. Publish: completed projects only, with all required public fields and applicable approval/consent. Delete: confirm consequences and apply backend eligibility; never silently delete assessed or published history.

Distinguish Not Started / In Progress / Completed from Draft / Published / Archived. The B4-02 editor groups materials, tools and tutorial steps. Step controls support accessible ordering and confirm removal. Project details show required-step counts and allow optional steps to be checked independently. Completion gives specific feedback for an empty or incomplete checklist. Completed projects can be explicitly reopened with checks preserved.

Home greets the signed-in profile by name and uses a neutral greeting when
the name is blank. The profile identifies a Community member and shows
email verification only from the current authenticated session. The editor
keeps add actions visible, reports actual counts, provides common material
units and validates a custom unit. On wide screens it places project
details beside the structure editor. On phones the sections stack, with
the save action kept within reach.

### 5.4 Student experience (EDU-01–13)

| Screen group | Layout and key interaction |
|---|---|
| Student Home | Upcoming assignments, active classes, progress and recent feedback |
| My Classes / Join Class | Membership cards, code/invitation form, invalid or expired invitation state |
| Class Details | Overview and grouped links to assignments, resources, attendance, discussion, quizzes and grades |
| Tasks / Assignment Details | Due date, instructions, objectives, rubric, requirements, status and next action |
| Educational Project Workspace | Reuse core project editor/tracker with assignment context |
| Submission / Revision | Snapshot preview, confirmation, submission receipt, version history and revision feedback |
| Learning Resources | Resource list, file metadata, access/download feedback |
| Attendance | Own attendance and session information; no unauthorized editing |
| Discussion | Class-scoped threads and replies, empty and moderation states |
| Quiz / Quiz Results | Question navigation, validation, submission confirmation and authorized results |
| Grades & Feedback | Own assessment, rubric breakdown and feedback |
| Personal Learning Analytics | Own observed activities and project progress; no Low/Medium/High classification |

Display assignment, project, submission, grade and publication states separately. Show deadline with timezone where relevant. Do not imply late submission is accepted until policy is specified. Approved educational publication remains optional and requires student consent.

### 5.5 Educator experience (EDU-01–12, ML-06–10)

In [B6-02](evidence/b6-02/README.md), show class name, type, state
and UTC deadline. Confirm publication and closure. Explain reservation
before linking. Distinguish the working revision from the permanent
copy in preview, confirmation and history. Educators can open submitted
versions without accessing private editors. Withdraw data on access loss.
Keep empty, loading, error and populated states on narrow and wide screens.

In [B6-04](evidence/b6-04/README.md), group Resources, Attendance,
Discussion and Quizzes beside Assignments. Distinguish file preview,
confirmed in-app download and optional disk save. Separate the private
student mark from the educator roster. Locked threads retain history
and removed contributions use placeholders. Show one quiz question
at a time, require all answers, confirm submission and show only the
learner's authorized result. Label the single-attempt rule as a local
trial. My progress separates account logins from class totals, explains
unavailable coverage and counts records without inferring presence.

In [B6-03](evidence/b6-03/README.md), show the rubric next to the saved
version. Confirm grade release or a feedback-only revision request.
Display the total, per-criterion points, feedback and release time to
the submitter. Approval and optional consent identify the exact version
and project revision. Use the private project for the final preview
and separate confirmation. Explain that withdrawal archives a public
copy and cannot recall screenshots. Keep withdrawal available to the
owner after loss of class access.

| Screen group | Layout and key interaction |
|---|---|
| Educator Home | Active classes, pending reviews, upcoming tasks and authorized summaries |
| My Classes / Create or Edit Class | Class cards, validated form, archive confirmation |
| Class Management / Student Management | Membership roster, invitations and authorized management actions |
| Create/Edit Assignment / Assignment Details | Type, instructions, objectives, deadline, rubric and submission requirements |
| Submission Management | Filterable review queue, student submission snapshots and version history |
| Assessment & Rubric | Rubric scoring, feedback, validation and explicit save/return action |
| Publishing Approval | Review exact submitted version, approve or decline; separate from grading |
| Resource Management | Upload, edit and remove authorized learning materials |
| Attendance Management | Session creation, roster and attendance recording |
| Discussion Management | Class-scoped discussion and moderation |
| Quiz Management | Question editor, publication and attempt/results review |
| Class Engagement Analytics | Observation period, coverage, distribution, activity breakdown and student drill-down |
| Individual Student Analytics / History | Observed metrics, eligible classification, model version, timestamp and historical results |

Use dense but readable lists and tables on wide layouts; on phones use stacked cards or scrollable tables with clear headers. Keep class context visible when managing records. Never expose another class's data through search, route or cached view.

## 6. Analytics visualization and ML safeguards

**B7-03 synthetic view.** Mark the data as synthetic. Show per-enrollment
windows and an exclusive UTC cutoff. Give class counts a per-activity
learner denominator. Show zero only with coverage. Keep gaps, source
failures, incompatibility and service failure distinct. Use text with
the bars and list learners by name. The learner view separates observed
events, private check-in prompts, current model availability and dated
saved checks. Clear private content while refreshing or on access errors.
No ranking, learner label, intervention dispatch or grade action.
See [local examples](evidence/b7-03/README.md).

Use bar charts for comparable activity counts, line charts for time trends, and labeled distributions for class engagement. Provide text/table alternatives and explicit units. Display Low, Medium and High only to authorized educators and only when a validated model produces an eligible prediction. Use neutral labels, not moral judgments or punitive red/green rankings. Show insufficient data, incompatible inputs, pending inference and service unavailable as distinct states. Do not display missing predictions as zero or Low. Separate observed activity from inferred classification. Show observation window, coverage denominator, prediction timestamp and model version; expose limitations. Demonstration data must be labeled and isolated from operational records. No automated grading or disciplinary decisions. Student views exclude classification even if a student has educator privileges in another class.

## 7. Responsive and accessible behavior

Use available width: compact below 600 logical pixels, medium from 600 to below 840, expanded at 840 and above. Use LayoutBuilder and flexible constraints, not fixed screen-height assumptions. Compact: single-column forms and appropriate gallery grid; wider: bounded forms, adaptive grids, optional navigation rail after approval. Test portrait, landscape, keyboard, safe areas, long titles, large text and narrow widths. Ensure semantic labels, logical focus order, keyboard navigation, visible focus, screen-reader announcements for errors and progress, and reduced-motion support. Avoid text embedded in illustrations. Decorative images can be excluded from semantics; meaningful images need descriptions. Do not lock orientation solely to conceal layout defects.

## 8. Data states, forms and feedback

Every asynchronous screen must handle loading, error, empty and data. Use skeletons or indicators without misleading content; errors provide actionable retry and preserve input; empty states explain what is missing; cached data is labeled when freshness matters. Show pending writes and confirmed success distinctly. Do not display success before persistence is confirmed. Disable duplicate submit while processing; keep cancellation or navigation behavior explicit. For Practical 2, retain a repository-backed FutureBuilder in project list, cache the Future outside build and refresh after successful CRUD. Riverpod or streams elsewhere must not remove that evidence. No hard-coded operational lists; seed existing sample projects through the approved database migration.

## 9. Content, privacy and media

Use concise English UI copy as a proposed default; centralize strings for future localization. Prefer action verbs and specific errors. Avoid exposing identifiers, credentials or raw backend errors. Validate file type and size using backend policy; show upload progress and retry. Use thumbnails and lazy loading for long galleries; preserve aspect ratio. Request permissions only when needed and explain denial recovery. Public previews must show exactly the public fields. Provide privacy information and explain any authorized activity collection. Real student learning activity collection remains unauthorized pending OPEN-011. Clear sensitive cached views on sign-out or authorization loss. UI hiding is not security; enforce backend rules.

## 10. Implementation and acceptance checklist

For each feature: identify PRD IDs, audit existing screens, define states and navigation, reuse theme/components, connect repository and business rules, test, and document evidence. Do not redesign unrelated features in the same task. Acceptance checks:

- Theme tokens and shared components are used consistently across all contexts.
- Four primary destinations and workspace switching behave correctly; unauthorized routes are rejected.
- Onboarding illustrations retain aspect ratio and actions remain reachable.
- Loading/error/empty/data and offline/pending states are exercised with controlled fixtures.
- Forms validate, preserve input on failure and prevent duplicate writes.
- Project completion, publication and submission states remain distinct.
- Student and public screens never reveal restricted ML or academic data.
- Contrast, 48-pixel targets, semantics, large text and responsive layout are verified.
- Widget tests cover compact/wide layouts and relevant navigation; integration tests cover real data flows; security tests verify denied access.
- Run flutter analyze and relevant tests; record actual results and screenshots. Do not claim unrun checks passed.

## 11. Traceability and open decisions

| Design area | References |
|---|---|
| Unified identity and components | DEC-008, OPEN-005, NFR-05–07 |
| Navigation and activation | DEC-002–003, OPEN-006, ACC-04–08 |
| Project and community | PRJ-01–10, COM-01–10 |
| Education | EDU-01–13 |
| Analytics and privacy | ML-03–10, NFR-01–02, NFR-10 |
| Async and persistence | NFR-03–04, NFR-09, OPEN-013 |

The [B8-02 review](evidence/b8-02/README.md) records the theme, licensed
font, desktop navigation, text scaling and tested screen sizes. Its scope
is synthetic local use. Keep other proposed design values and unresolved
policy decisions subject to the decision log. Record material changes
there and keep requirements, architecture, data contracts and tests aligned.

## Approved Community improvements

Owner schedule accepted on 2026-12-15. These entries refine existing tasks.

Prompt 39 accepted [notification and settings UI](evidence/b8-01/README.md)
under SUP-01 and SUP-02 for synthetic local use. [B8-02](evidence/b8-02/README.md)
delivered UI-009–011. Prompt 40 verified all three locally.

| ID | Improvement | Delivery |
|---|---|---|
| UI-001 | Compact Home greeting | B5-02 · Verified locally |
| UI-002 | Stronger creator identity | B5-03 · Verified locally |
| UI-003 | Differentiate Home and Explore | B5-03 · Verified locally |
| UI-004 | Improve search terminology | B5-01 lifecycle |
| UI-005 | Improve category scroll discoverability | B5-01 lifecycle |
| UI-006 | Replace misleading detail arrow | B5-01 lifecycle |
| UI-007 | Recreate and Save actions | B5-02 · Verified locally |
| UI-008 | Social interaction controls | B5-03 · Verified locally |
| UI-009 | Tutorial information hierarchy | B8-02 · Verified locally |
| UI-010 | Desktop navigation and density refinement | B8-02 · Verified locally |
| UI-011 | Final typography integration | B8-02 · Verified locally |
| UI-012 | Image loading performance investigation | B5-01 lifecycle |

- **UI-009.** Give the project and section names heading semantics. Keep
  creator and actions visible. Pair material quantities with names, label
  optional steps and announce position. On narrow or enlarged layouts
  put the result after the steps. Preserve the same fields in preview.
- **UI-010.** Use the existing four destinations. At expanded widths and
  ordinary scale, place icons beside labels in a bounded floating pill.
  Keep focus, selected indicators and safe insets. Allow two rows for large
  type on compact screens. Use paired classroom cards only when they fit.
- **UI-011.** Apply the shared type scale and [bundled family](../assets/fonts/OFL.txt)
  in Community, Education and the demo. Retain scalable text, button target
  sizes and visible focus outlines.
