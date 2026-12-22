# B8-02 · Accessibility, performance and resilience

**22 December 2026 · Verified locally under Prompt 40.** Prompt 39 verifies [B8-01](../b8-01/README.md)
including P8-01 and P8-02 for synthetic local use. The tested [Android
corrections](../p38/README.md) were accepted as maintenance with no new
roadmap items. P4-05 remains In Review. Remaining media checks and
managed deletion are open.

Historical counts at the end of Prompt 39, before owner acceptance.

| [Tracker](../../06_TASK_TRACKER.md#3-baseline-summary) | Verified or completed | In Review | Blocked | Partially accepted units | Not Started |
|---|---:|---:|---:|---:|---:|
| Tasks | 42/52 | 4 | 2 | — | 4 |
| Execution units | 24/29 | 1 | — | 2 | 2 |

## P8-03

NFR-05–07. [UI register](../../03_UI_UX_GUIDELINES.md#approved-community-improvements).
Existing route, role, palette, consent and action contracts apply.

| Audit finding | Change and check |
|---|---|
| UI-009. A flat metadata line and early result competed with the instructions. | [Tutorial and preview](../../../lib/features/community/presentation/tutorial_body.dart) surface the title, wrapping difficulty, category, step count and version. Quantities align with materials. Headings and spoken step positions retain optional flags. Compact and enlarged layouts end with the result. At 840 available pixels and above, ordinary text permits two columns. |
| UI-010. Stacked icons cost desktop height. Education used one narrow list even for multiple classes. | [Shared navigation](../../../lib/widgets/floating_pill_navigation_bar.dart) retains four destinations, safe insets, selected icon, line and keyboard focus. At expanded widths normal labels sit beside icons. Large compact labels use two rows. [Education](../../../lib/features/education/presentation/dashboard.dart) pairs cards when they fit and restores a single column for enlarged text. No rail or new route. |
| UI-011. Platform type varied across workspaces. | [Theme](../../../lib/theme/app_theme.dart) uses one local variable family and the existing approved sizes. Creator labels and class titles use theme roles. Both local packages include the font. The demo packaging allowlist includes the font and its license. |

[Plus Jakarta Sans](https://github.com/google/fonts/tree/main/ofl/plusjakartasans)
version 2.071, upright variable weight axis 200–800. The original font
was copied unchanged as [PlusJakartaSans.ttf](../../../assets/fonts/PlusJakartaSans.ttf).
The bundled [SIL OFL 1.1](../../../assets/fonts/OFL.txt) retains the copyright
and is registered with Flutter. Local fontTools inspection verified the
family, tables, axis and license record against the source metadata.
No new application package or runtime font service.

The first expanded target test measured 56 logical pixels when the longest
label wrapped. The revised bounded width passed the 48–52 check. The
44-test visual run passed before P8-04. Coverage includes 320 and 390
portrait, 568 landscape, medium and desktop screens, 599/600 and 839/840
boundaries, 200% text, reduced motion, keyboard insets, Tab and Enter,
contrast, visible focus, labelled targets and selected tab semantics.

## P8-04

NFR-04, NFR-08 and SUP-03.

- [Discovery](../../../lib/features/community/application/publication_providers.dart)
  preserves a confirmed page and its cursor on temporary failure, announces
  retry inline, deduplicates the next page and resets on refresh. Access loss
  clears the page and cursor. Photo requests time out after 20 seconds.
  A failed thumbnail retries without fetching the whole page again.
- [Private project media](../../../lib/features/projects/application/project_documentation_providers.dart)
  requests aspect-preserving decode bounds of 160 × 160 for thumbnails and
  1280 × 680 for previews without upscaling. The last view releases the
  decoded cache key. These are decode hints, not a measured heap limit or
  network byte reduction. Original validated upload bytes remain unchanged.
- The repository-backed My Projects FutureBuilder still rejects unconfirmed
  cache results. Tests cover empty, error, retry, cancel, preview, upload
  interruption without a duplicate draft, replacement, removal, account
  change and managed deletion. No change to Storage Rules or trusted grants.
- The local release check caught compiled emulator endpoint strings in the
  public demo. Explicit compile-time guards exclude the login observer and
  Education access from that build. Existing forbidden marker checks stay
  intact. The public demo uses the same synthetic visitor and local store.

## Verification

[Commands and selected output](checks.txt) keep the focused and full runs
separate. The groups overlap. All data and services were local.

| Check | Result |
|---|---|
| Analyzer and Flutter | No analyzer findings. 87 focused cases and 203 full regression cases passed, including the earlier visual cases. |
| Authorization | 54/54 isolated backend cases passed. Owner and foreign media reads, attachment and cleanup, eligible deletion, educator access, removal, notifications and social permissions were covered. |
| Education and Community | In Chrome the teacher switched between Home and Classes. Both the computed heading and selected tab changed. Teacher and learner inboxes hid protected details. Preferences and read state survived a fresh login. Removing access cleared the learner target. Community stayed available. Concurrent settings edits kept the newer revision. |
| Private image and CRUD | At 390 × 844 a signed-in synthetic user chose the bundled garden JPEG through the browser file input. The preview, list thumbnail, details and edited description appeared. A fresh Chrome profile signed in again, read local Storage and displayed the cover with “Three painted tins”. No standalone deletion action appeared for this documented project. The separate demo journey deleted an eligible draft. |
| Demo | 6/6 demo-specific Flutter checks passed. The local release package passed static exclusions and its Chrome journey, including search, empty and reset states, filters, tutorial reload, create, edit, checklist, complete, reopen, delete and blocked routes. No external requests or deployment. |
| ML foundations | 21/21 Python tests passed for synthetic features and service behavior. Flutter regressions covered summary access, missing coverage and rejection of unexpected model output. No operational model or real activity. |

The first mobile tutorial check looked for the final photo before scrolling.
The first Classes check searched only Flutter semantics wrappers. The corrected
harness scrolls to the result and checks the browser accessibility tree for
the tab change. Both journeys then passed. No product access checks changed.

### Browser captures

Original local Chrome screenshots. Compact widths emulate a mobile browser.
The visible emulator notice belongs to the isolated Firebase build.

| Scope | Evidence |
|---|---|
| Demo, 1440 × 960 | [Home](desktop-home.png) and [two-column tutorial](desktop-tutorial.png) |
| Demo, 390 × 844 | [Title and materials](mobile-tutorial.png) and [instructions and result](mobile-steps.png) |
| Education, 1040 × 900 | [Teaching Home](desktop-teaching.png) and [Classes](desktop-classes.png) |
| Education, 390 × 844 | [Learning Home](mobile-learning.png) |
| Private project, 390 × 844 | [Before save](mobile-preview.png) and [edited project after fresh sign-in](mobile-restored.png) |

One headless demo run measured 2,935 ms to accessible onboarding,
789 ms from entry to the three cards and covers, and 93 ms to scroll
the third card into view. Harness polling and local load affect these
observations. No numerical release threshold has been set.

### Phase 8 gate

The tested paths exposed no unresolved critical privacy or accessibility
issue and no repeatable core failure. Prompt 40 verified P8-03, P8-04, UI-009 through UI-011
and B8-02 and closed Phase 8 in the synthetic local scope. The resulting
progress is 44/52 verified tasks and 25/29 completed units.

There was no new physical Android or screen-reader run. The accepted
Prompt 38 native picker evidence stands separately. Remaining P4-05
media checks, P4-06 managed deletion, cross-account device checks and
earlier release gates still apply. Retain TD-002 and TD-003, OPEN-003,
OPEN-011 and OPEN-012. No FCM, production, hosted release, demo redeploy
or operational ML authority follows from these checks.
