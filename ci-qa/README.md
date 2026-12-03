# Isolated real-NSIS v140 upgrade proof — prepared, not executed

These five QA files are local review material, not an activated workflow. Root
must separately approve publication and one hosted dispatch after the
actual v140 candidate draft exists. Never invoke this harness on a developer/user PC.

The schema keeps the historical role names for compatibility:

| Role | Exact installer | Release state during QA |
| --- | --- | --- |
| `legacy119` | v2.0.15.119 / 2.0.15119 | original retained draft |
| `public122` | v2.0.15.139 / 2.0.15139 | current public latest |
| `candidate123` | v2.0.15.140 / 2.0.15140 | newly built draft |

Every role requires its exact release ID, asset ID, name, size, installer SHA256,
installed EXE SHA256, ASAR SHA256, internal version and Authenticode result.
No guessed IDs, automatic latest selection, or v133 success copied as v140 proof.
The v133 predecessor pins come only from the historical v133 acceptance,
actual six-case installer proof and completed publication evidence; Root's
explicit collection later rechecks those exact pins against GitHub.

## Activation and isolation

Only the five reviewed existing QA paths may be replaced. The manifest is a
separate one-file commit. Dispatch requires both that exact immutable commit and
manifest SHA256. The manual workflow retains the original pinned checkout and
upload actions, `windows-2025`, 30-minute limit and non-cancelling concurrency.
Global permissions remain read; the isolated job requires contents:write only
to read draft release assets. Its harness makes GET-only GitHub requests and
removes workflow tokens from each installer child environment.

Before any installation, the harness requires GitHub-hosted Windows/X64,
runneradmin, exact repository/manual event/commit/manifest, and a fresh namespace:
the application GUID must not exist in either HKCU/HKLM registry view; known
profile, shortcuts, default installation and product processes must be absent.
The fixture root is a unique owned `RUNNER_TEMP` child. A local `/D=temp` install
is not equivalent isolation and is forbidden.

## Six mandatory real cases, no skips

1. Install retained119, then upgrade to candidate140; verify exact EXE, ASAR,
   registry version/path and synthetic profile sentinel.
2. Uninstall140; verify installation/registry removal and unchanged sentinel.
3. Reinstall119. Copy its real uninstaller outside the install root, hold its
   ASAR with delete sharing denied, invoke the original update/preserve-data
   arguments, require exit2 and byte-identical old relative-file manifests.
4. Release that synthetic file lock, retry140; require exit0, exact new bytes
   and unchanged sentinel.
5. Uninstall the final candidate; preserve synthetic profile data.
6. Install actual public139, upgrade to actual candidate140, verify both pinned
   versions/bytes and sentinel, then uninstall and verify cleanup.

The lock case calls the actual old uninstaller, not an automated click through
the parent installer error dialog. That dialog/launcher handoff is not claimed.

## Honest proof boundary

Exactly six passed, zero failed, zero skipped cases are required. The sixth case
must yield `actual_previous_upgrade_from=2.0.15.139` and
`actual_previous_upgrade_verified=true`. Actual hosted NSIS install/uninstall is
required; downloading a predecessor is not upgrade proof.

The application is never launched: `application_launch_exercised=false` and
`actual_main_executed=false` remain mandatory. This is not the separate source,
stage or ASAR DomainService startup proof and does not claim actual full-main,
OAuth, live chat, audio, server readiness or user-profile recovery.

The Unicode/spaces path `OneDrive/바탕 화면/SpoonMate LITE v2.0.15.32` is retained
under the unique fixture root. It tests a directory-name shape only, not real
OneDrive synchronization. Cleanup touches only validated fixture-owned processes
and paths. No user profile is opened and no product-name-wide process kill is
permitted. Only three bounded sanitized JSON proof files are uploaded: summary,
locked-before and locked-after; no EXE, ASAR, raw profile, token or environment.

Local review may parse PowerShell syntax and run the preparation JS tests. Do not
invoke PowerShell harness execution locally. All actual publication/dispatch and
artifact retrieval remain separate explicit Root actions.
