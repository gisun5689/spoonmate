# v143 real stock-Main installer handoff QA — proposal only

Do not invoke this harness locally. It is restricted to one Root-approved
GitHub-hosted `windows-2025` fresh VM, exact repository/manual event/commit and
exact approved manifest SHA. Current source and parser tests are preparation
evidence only: no stock Main, installer, native guard or firewall has run.

The original six v142-harness install/uninstall/locked-file assertions remain
byte-exact after version-only inversion. Roles are retained119, public142 and
candidate143. A fourth exact `actual141` artifact role is the archived original
v141 installer. Installed EXE and ASAR hashes are checked before real Main starts;
the stock bytes, protected fuses and original Main are never patched or replaced.

Root must extend schema, manifest and verifier for:

- `no_application_launch: false` (honest global result).
- `no_installer_auto_launch: true` (all NSIS invocations still omit force-run).
- `artifacts.actual141`: original141 release/asset/size/installer/EXE/ASAR pins.
- `actual_main_fixture`: `{ enabled: true, stock_baseline: "actual141",
  fresh_hosted_vm_only: true, os_outbound_block_required: true, guard_sha256 }`.
- Fourth bounded sanitized uploaded proof: `actual-main-summary.json`.

The current143 candidate must install `resources/installer/SpoonMateUpdateGuard.exe`
matching `guard_sha256`. The harness saves an exact copy before uninstalling143,
then uses that real guard against the original141 installation.

Seven additional mandatory cases are separate from the original six:

1. Exact original141 stock EXE performs real `createServices`, creates the real
   main renderer and is visibly running, with `packaged=true` and verified
   synthetic default AppData.
2. A three-second actual guard observation holds a visibly running Main without
   killing it or changing its old payload.
3. The owned stock Main's OS windows are hidden with PID-checked Win32 calls;
   visible HWND count is zero and MainWindowHandle is zero, while the real
   process remains alive. This does **not** claim zero BrowserWindow objects or
   reproduce an absent tray icon.
4. The real candidate installer times out/holds while hidden141 deliberately
   remains alive and no quit was requested. Exact old payload/registry/data are
   preserved. This does not fabricate a user rejecting a quit dialog.
5. The original renderer `window.electronAPI.closeWindow()` IPC requests the real
   stock Main `before-quit` path. Only actual process/helper exit allows upgrade.
6. A real installer waits with original141 still running; original IPC quit then
   allows it to continue after real exit. A renderer acknowledgement is not exit.
7. An independent delete-sharing-denied ASAR lock causes a real guard hold. An
   owned outside-install process named General is left alive. After releasing
   that lock, the guard becomes ready and installation succeeds without touching
   the outside control.

Before any app launch, all known SpoonMate profiles/registry/processes must be
absent in the fresh VM. Only then is a synthetic default AppData profile created:
no real login, connector credentials, broadcast or user ledger is copied. The
synthetic keep remains one item of quantity7 and the original sentinel survives.

A per-program Windows Firewall outbound Block/Any rule must be active **before**
the original EXE starts. Worker/utility child executable paths must match the
blocked program; observed external established TCP must be zero. Rule lookup or
enforcement prerequisites failing are hard failures, not fake/offline success.
Local CDP is bound to the original Main's loopback listener/PID and the exact
main-document URL; its only two actions are a fixed readiness probe and original
quit IPC. Workflow credentials and NODE_OPTIONS are removed from app children.

Cleanup may terminate only exact fixture-owned process/path/creation identities.
This is fixture cleanup, never a successful graceful handoff. Firewall rules are
removed only after the blocked program has no surviving process. No process-name
kill, user-PC action, ASAR patch, force-run, OAuth, audio or live broadcast occurs.

An actual hosted run can prove these installer/lifecycle boundaries for a fresh
synthetic VM. It cannot prove the user's live data, cookies, desktop, existing
queue or exact historical hang is repaired. A failed original141 graceful quit
must remain a failed observation; it cannot be converted to PASS by fixture kill.
