# CurseForge

- Project: **ShadowCoach**, id `1836473`, WoW Forever addon.
- License: MIT; third-party distribution allowed.
- Files: **1.3.5** uploaded (Under Review); 1.2.3, 1.2.1, 1.2.0, 1.1.1, 1.1.0 and 1.0.1 permanently deleted. Live description rewritten for 1.3.5 (kill zone, fight log, TTD caveat). The live description text is the source of truth (edit it in place; `curseforge/description.html` is an older draft). Description updated for 1.2.0 (SW:D KILL badge, Void Tendrils, diag copy box). The live project description was not changed for 1.1.1 (it does not mention the Shadowform badge yet; optional edit). (status "Under Review" at last check, game version 1.60.1). The old 1.0.1 file was archived then permanently deleted at the owner's request.
- Logo: `assets/shadowcoach-logo.png` (violet spiral with gold target arrow). Description and changelog source text: `curseforge/description.html` and `curseforge/changelog-1.1.0.html`.

## Browser automation quirks (author console)
- Description and changelog editors are TinyMCE: set content with `tinymce.get(id).setContent(html)` via JavaScript.
- Uploading a file: the browser upload tool only accepts files under `/home/claude` (copy the zip there). The file input is hidden; capture it with a JavaScript trick that exposes the input, then upload; the Add File button stays disabled until the input has the file.
- Game version dropdown toggles: clicking an already-selected version turns it off. Verify it is ticked before submitting.
- The Files list hides archived files by default; use the Status filter.
- Permanent delete: archive first, then tick the checkbox and confirm "Yes, delete file".
- Always ask the owner before any publishing action.

## Updating for a new version
1. Bump `## Version` in the TOC, update `docs/CHANGELOG.md`, rebuild zip.
2. Ask the owner for a yes.
3. Upload file, set release type, game version, changelog, then update the description if features changed.

## Upload notes learned on 1.1.1
- "Add File" copies game version and release type from the previous file; the changelog is empty and must be typed (click the editor and type; a JavaScript tinymce call was blocked/flaky this time).
- Click "Choose File" after installing a click hook for file inputs to expose the input, then `find` the file input and use the upload tool on it.

## Upload notes learned on 1.2.0
- The page also contains the editor's hidden IMAGE file input (`accept=image/*`). Uploading the zip into that one silently does nothing. The real zip input only exists after clicking Choose File, so the click hook must keep a reference AND `document.body.appendChild(input)` it; then `read_page` shows a second `type="file"` button (the last one), and `file_upload` to that ref attaches the zip (Display name fills in, Add File turns orange).
- Changelog: click inside the editor and type; works.
- The live description is richer than `curseforge/description.html`: edit it surgically with `tinymce.activeEditor.getContent()` / `setContent()` then click Save (bottom right).
