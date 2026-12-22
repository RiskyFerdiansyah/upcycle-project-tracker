# Prompt 38 · Android private project covers and CRUD

22 December 2026 · Local corrective work for [P4-05](../../06_TASK_TRACKER.md#phase-4-corrective-maintenance).
Prompt 39 accepted the tested Android workflows in this record for synthetic
local use. No new task or execution unit. P4-05 remains In Review with
remaining media checks open. Managed deletion remains blocked.
[Commands and selected results](checks.txt) · [Manual guide](../../B4-03_MANUAL_TESTING.md)

## Diagnosis and correction

The prototype editor exposed selection. The signed-in Firebase route used
`PrivateProjectForm`, where a cover could only be added after saving via
Project documentation. My Projects always drew a folder. Android already
registered image_picker. A real selection and authenticated upload succeeded
without changing the manifest, dependency versions, Firebase setup or Rules.

- New and existing drafts now show **Choose image**, the validated preview,
  replacement and removal controls. Users can undo a pending saved-cover
  removal. Cancellation or a picker error keeps text and the current preview.
  Existing JPEG/PNG, 5 MiB, 4096-pixel-per-side and decode checks apply.
- The project saves first. `saveEditorCover` reads the confirmed parent,
  checks ownership and edit eligibility, then calls the existing revision-
  checked documentation operations. A failed upload keeps the saved key
  and pending selection in the open form. **Retry image** skips creation.
  **Open saved project** lets the owner inspect a partial save.
- Account-scoped cover reads avoid fetching complete note histories for
  thumbnails. Authenticated Storage bytes supply the list and details.
  Existing ticket, attachment, retirement and cleanup checks still apply.
  No new publication path or permission grant was introduced. Documented
  drafts retain managed deletion requirements even if a cover is removed.

## Owner-assisted run

Physical Android API 36, ARM64 debug build and an ordinary synthetic
account on the local demo-upcycle suite. The owner operated native controls.
The two approved example JPEGs remain in Pictures/Upcycle-P38. The owner
selected a different image. All captured app screens stay local, outside
tracked evidence. No mixed-gallery image, user IDs or device identifiers
are included here.

| # | Requirement | Physical evidence |
|---|---|---|
| 1 | Native picker | Owner confirmed opening. Android activity events corroborated it. Owner handles the gallery screenshot privately. No copy reviewed. |
| 2 | Preview | Selected image appeared above Replace image and Remove selected image before save. |
| 3 | Saved cover | Tin Planter P38 details displayed the chosen image. |
| 4 | Cancellation | The editor retained the title and reported that the draft was unchanged. |
| 5 | Creation | My Projects showed the new draft and the creation notice. |
| 6 | Saved list | The thumbnail and server-confirmed list survived a cold app restart. The same cover appeared in details. |
| 7 | Edit | The description changed from Flowers to Flowers blue. The cover remained visible. |
| 8 | Delete confirmation | A separate image-free Delete P38 draft displayed confirmation. The test stopped before deletion. |

The local Word report includes evidence for items 2–8 and cold relaunch.
The owner can capture item 1 using only a synthetic album or a crop that
excludes all personal thumbnails. Keep the emulators running across app
restarts. For item 8 use a new eligible image-free draft and cancel the dialog.

## Limits

Interrupted upload, picker failure, cover replacement, undo/removal and
changed-account denial were exercised in automated tests. No forced phone
upload failure or process death inside the picker was tested. This is not
a full Chrome or cross-account device sign-off. Managed deletion, broader
release gates, policy decisions and operational ML restrictions are unchanged.
No deployment or production services were used.
