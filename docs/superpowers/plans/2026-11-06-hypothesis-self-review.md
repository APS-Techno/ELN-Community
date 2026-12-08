# Hypotheses Without Approval Gates in Community, Clear Hypothesis UX: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In Community, a hypothesis goes Draft → Open → Closed without approval steps. In both products, each status has one name, disabled actions give their reason, rules show where they apply, items show their hypotheses, and six defects are fixed.

**Architecture:** A virtual `TGateEligibility.SelfReview` (False by default, True in `TLocalGateEligibility`) is the only switch. The model gets optional comments in self-review mode, a one-transaction `THypothesisGateModel.Close`, stored-fact and Planned checks at Accept, a citable-item rule, `MakeRun`, and new refusal codes. The queries drop final hypotheses from the `HYP` badge and the project count. The key value reads run subtrees without Planned values. A new pure label unit and the VM give products their own words. The frames show reasons, hints and item-side links.

**Tech Stack:** Delphi 13 VCL, TMS Aurelius (SQLite in Community), VirtualTreeView, DUnitX, console `LocalGateTests`.

**Spec:** `docs/superpowers/specs/2026-11-06-hypothesis-self-review-design.md`. Read it before any task.

## Global Constraints

- Work in the main checkout `D:/APS/ELN/APS-ELN-Community` on `master`. Do not touch `APS-ELN-Commercial` or any `Community/` submodule.
- Commits: local, path-limited (`git add <exact paths>`), only after the owner allowed commits for this run. No `.res` files, no unintended `.dproj` churn. NEVER push.
- No schema change, no notebook format change. Enum ordinals of stored enums do not change. `THypRefusal` is not stored; append new members at the end and extend `HypRefusalNames` in the same order.
- `THypothesisGateModel` stays unreachable from MCP units. No new MCP tool. MCP JSON field and status names do not change.
- Seal: `ComputeHypothesisHash` and its inputs do not change. Every seal written by `Close` must give `SealStateOf = hssIntact`.
- Shared code must keep Commercial behaviour when `SelfReview = False`. Do not edit Commercial; record Commercial follow-ups in Task 8.
- Delphi rules: controls in DFM; `try/finally` for every owned object; published RTTI for DFM handlers. `TMenuItem` objects for the item-hypotheses popup may be created at run time (not a control).
- Encoding and line endings: `frame_ItemTree.pas` has a UTF-8 BOM, keep it. `frame_Hypotheses.pas` has no BOM. New `.pas`/`.dfm`: UTF-8 without BOM, CRLF. After each task no CRLF file may contain LF-only lines.
- Comments are not allowed by default; a comment must prove its right to exist (a non-obvious constraint only). It is strictly PROHIBITED to post comments based on the principle that "a comment is useful if the information is accurate and relevant."
- Test runners (`pwsh -NoProfile -File tools/build-community.ps1 -Target <T> -RunTests` from the repo root): model and gate tests → `GateTests` (`ELN.Community.Tests/LocalGateTests.dpr`, console `RunTest('name', Proc)`); pure rules, queries, labels and VM tests → `DesktopRegressionTests` (new DUnitX unit `ELN.Community.Tests/test_HypothesisClarity.pas`); MCP tool tests → `AuthorizationTests` (`test_ValueSourceTools.pas`, hypothesis section near `:2683-2814`).
- Product build rule: before building `CommunityDesktop` or `CommunityMCP`, increase the build number by 1 (next: 84). Test-target builds do not bump.

## Review Focus

1. **A Community notebook that already holds an InReview hypothesis** (MCP `submit_conclusion`, or a pre-change notebook). Expect Close (the Accept transition) to work with an empty comment and seal; Edit conclusion to work with an empty comment. Test: Task 3 `TestSelfReviewClosesSubmittedConclusion`.
2. **A stale version during Close** (an MCP client cites evidence while the desktop shows the node). Expect `EHypothesisConflict`, no history row, no audit row, status unchanged. Test: Task 3 `TestCloseStaleVersionWritesNothing`.
3. **A Planned value cited before this change.** Expect Accept and Close to refuse with `hrPlannedValue`; after `TItemModel.ConfirmPlannedValues` the same Accept works. Test: Task 3 `TestAcceptRefusesPlannedUntilConfirmed`.
4. **Evidence from outside the attached subtrees, or under a deleted parent** (MCP or a stale picker). Expect `hrNotCitable`, no evidence row. Test: Task 2 `TestCiteRefusesOutsideAttachedSubtree`, `TestCiteRefusesUnderDeletedParent`; MCP: Task 7 `CiteEvidenceRefusesNotCitable`.
5. **A hypothesis by another principal in Community** (imported data). Expect Close refused with `EHypothesisNotApprover` and the VM to give the local reason text for the disabled actions. Test: Task 3 `TestCloseRefusesForeignAuthor`, Task 5 `ForeignAuthorGetsReason`.

---

### Task 1: Self-review switch and rules

**Files:**
- Modify: `ELN.Model/unit_ProjectAccessPolicy.pas:20-32,64-71`, `ELN.Community/unit_LocalProjectAccessPolicy.pas:62-73,288-307`, `ELN.Model/unit_HypothesisRules.pas`
- Create: `ELN.Community.Tests/test_HypothesisClarity.pas`; register it in `ELN.Community.Tests/DesktopRegressionTests.dpr` and `.dproj`
- Test: `ELN.Community.Tests/LocalGateTests.dpr`, `test_HypothesisClarity.pas`

**Interfaces (produces):**
- `function TGateEligibility.SelfReview: Boolean; virtual;` base returns `False`. `TLocalGateEligibility.SelfReview` returns `True`.
- `THypFacts.SelfReview: Boolean`; `class function THypFacts.Make(AHasComment, AHasConclusion, AHasOutcome: Boolean; AEvidenceCount: Integer; ASelfReview: Boolean = False): THypFacts; static;`
- `CheckTransition`: Proposed → Rejected and InReview → Approved need a comment only when `not AFacts.SelfReview`. All other branches unchanged.
- `function CheckConclusionFacts(const AFacts: THypFacts): THypRefusal;` returns `hrNeedsConclusion`, `hrNeedsOutcome`, `hrNeedsEvidence` or `hrOk`, in that order. The Approved → InReview branch calls it after the actor check.
- `THypRefusal` appends `hrPlannedValue, hrNotCitable, hrRunOtherProject`; `HypRefusalNames` appends `'planned_value', 'not_citable', 'run_other_project'`. `RefusalText`:
  - `hrPlannedValue` → `'This value is planned and not confirmed yet. Confirm it on its item first.'`
  - `hrNotCitable` → `'Evidence must come from an attached item or an item under it.'`
  - `hrRunOtherProject` → `'A Run item must belong to the hypothesis''s project; attach it as a Reference instead.'`

- [ ] **Step 1: Write the failing tests.**
  - DUnitX `TTestHypothesisRules`: `SelfReviewMakesRejectCommentOptional` (`CheckTransition(hsProposed, hsRejected, [haProposalApprover], Make(False, False, False, 0, True)) = hrOk`; same with `ASelfReview = False` → `hrNeedsComment`); `SelfReviewMakesReturnCommentOptional` (InReview → Approved, same pair); `AbandonStillNeedsComment` (Approved → Abandoned, `[haAuthor]`, SelfReview True, no comment → `hrNeedsComment`); `ConclusionFactsOrder` (all missing → `hrNeedsConclusion`; conclusion only → `hrNeedsOutcome`; conclusion + outcome, 0 evidence → `hrNeedsEvidence`; all → `hrOk`); `NewRefusalNames` (`HypRefusalNames[hrPlannedValue] = 'planned_value'`, `[hrNotCitable] = 'not_citable'`, `[hrRunOtherProject] = 'run_other_project'`).
  - LocalGateTests: `TestLocalEligibilityIsSelfReview` (`Notebook.AccessPolicy.CreateGateEligibility(...).SelfReview = True`, freed in `finally`).
- [ ] **Step 2: Run** `GateTests` and `DesktopRegressionTests`. Expected: compile failure.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run** both suites. Expected: new tests pass. `TestRejectAndReturnRequireComments` still passes, because `DoGate` does not pass `SelfReview` yet (Task 3 changes it).
- [ ] **Step 5: Commit** `feat(hypotheses): self-review switch, optional comments rule, new refusal codes` with the design doc `docs/superpowers/specs/2026-11-06-hypothesis-self-review-design.md` and this plan.

### Task 2: Citable items, Planned refusal at cite, Make run

**Files:**
- Modify: `ELN.Model/unit_HypothesisModel.pas` (`CiteEvidence` :799-871, `AttachRun` :713-716, new methods)
- Test: `ELN.Community.Tests/LocalGateTests.dpr`

**Interfaces (produces):**
- `function THypothesisModel.AttachedRootOf(AId, AItemId: Integer): Integer;` → the item id of the Run or Reference row of hypothesis `AId` that is `AItemId` itself or its nearest ancestor; `0` when none, when any item on the path from `AItemId` up to that root is soft-deleted, or when `AItemId` is gone. Reads `ParentID` and `IsDeleted` with projections (the same freshness reason as `TLiveRows`), one query per level, stops at `ParentID = 0`, guards against a cycle with a visited set.
- `function THypothesisModel.IsPlannedValue(AValueId: Integer): Boolean;` → True when the stored `TValue` row has the Planned source kind. Use the same null rule as `TValue.EffectiveSourceKind` (`ELN.Domain/unit_Item.pas:591`); read with a projection, not `Find<TValue>`.
- `CiteEvidence`: after `RequireRead`, `AttachedRootOf(AId, AItemId) = 0` → `EHypothesisError(hrNotCitable)`; a value citation with `IsPlannedValue` → `EHypothesisError(hrPlannedValue)`. Both before any write.
- `AttachRun`: the other-project refusal raises `hrRunOtherProject` (same text).
- `procedure THypothesisModel.MakeRun(AUser: TUser; AId, AItemId: Integer);` in one transaction: `RequireWrite`; `CanChangeRunsOrEvidence` else `hrLocked` with the existing text; the row of `AItemId` must exist with `Role = hrrReference` else `EHypothesisNotFound`; item project must equal `H.ProjectId` else `hrRunOtherProject`; set `Role := hrrRun`; `H.MarkModified`; `Flush`; audit `Format('Changed item %d from Reference to Run', [AItemId])`. Same except-block pattern as `AttachRun`.

- [ ] **Step 1: Write the failing tests** (LocalGateTests; approved hypothesis with a run item `Run`, its child `Child`, grandchild `Grand`, and an unrelated item `Other`):
  - `TestCiteAcceptsRunSubtree`: cite `Grand` (whole item) succeeds; `AttachedRootOf(H, Grand) = Run.Id`.
  - `TestCiteRefusesOutsideAttachedSubtree`: cite `Other` → `hrNotCitable`; evidence count unchanged; no audit row added.
  - `TestCiteRefusesUnderDeletedParent`: set `Child.IsDeleted := True`, flush; cite `Grand` → `hrNotCitable`.
  - `TestCiteRefusesPlannedValue`: a value on `Child` with Planned source → `hrPlannedValue`; a Manual value on `Child` → succeeds.
  - `TestAttachRunOtherProjectCode`: Run from another owned project → `hrRunOtherProject`.
  - `TestMakeRunChangesRole`: attach `Ref` (same project) as Reference, `MakeRun` → role Run, one more audit row with `'Changed item %d from Reference to Run'`; `MakeRun` on a Draft → `hrLocked`; on a Reference from another project → `hrRunOtherProject`.
- [ ] **Step 2: Run** `GateTests`. Expected: failures.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `GateTests` and `AuthorizationTests`. Expected: all pass. If an existing MCP test cites an item outside the run subtree, fix the fixture (attach the item first), not the rule; list each such change in the report.
- [ ] **Step 5: Commit** `feat(hypotheses): citable-item rule, planned refusal, make run`.

### Task 3: Gate model: self-review comments, stored facts at Accept, `Close`

**Files:**
- Modify: `ELN.Model/unit_HypothesisGateModel.pas`
- Test: `ELN.Community.Tests/LocalGateTests.dpr`

**Interfaces (consumes):** Task 1 `SelfReview`, `CheckConclusionFacts`, `THypFacts.Make(..., ASelfReview)`; Task 2 `IsPlannedValue`.

**Interfaces (produces):**
- `DoGate` reads `SelfReview` from `FAccess.CreateGateEligibility(FManager, AUser)` (freed in `finally`) and passes it in the facts.
- `DoGate` with `ATo = hsAccepted`: facts from the stored row (`Trim(H.Conclusion) <> ''`, `H.Outcome.HasValue`, `Length(EvidenceOf)`); `CheckConclusionFacts` must be `hrOk`; any cited value with `IsPlannedValue` → `EHypothesisError(hrPlannedValue)`. Both checks before the transaction.
- Private `procedure WriteStatusRow(H: THypothesis; AUser: TUser; ADeviceId: Integer; AOld, ANew: THypothesisStatus; const AComment: string; out AChange: THypothesisStatusChange);` extracted from `DoGate` (create, fill, `Save`, `Flush`); `DoGate` uses it.
- `procedure Close(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer; const AConclusion: string; AOutcome: THypothesisOutcome);`
  - Comment length rule does not apply (no comment).
  - `Load`, `CheckVersion`; status must be `hsApproved` else `EHypothesisError(hrNotAllowed, 'Only an open hypothesis can be closed with a conclusion.')`.
  - Eligibility `SelfReview` must be True else `EHypothesisNotApprover('Close is available only in self-review mode.')`; `CanPassGate(hgAcceptConclusions)` must pass else `EHypothesisNotApprover(Reason)`.
  - Actors from a `THypothesisModel` instance on the same manager and access (`ActorsFor`). `CheckTransition(hsApproved, hsInReview, Actors, Make(False, Trim(AConclusion) <> '', True, Length(EvidenceOf), True))`, then `CheckTransition(hsInReview, hsAccepted, Actors, ...)`; any refusal raises before the transaction. Planned cited values → `hrPlannedValue`.
  - One transaction: set `Conclusion`, `Outcome`, `Status := hsInReview`, `MarkModified`, `Flush`, `WriteStatusRow(Approved → InReview, 'Conclusion submitted')`; set `Status := hsAccepted`, `ContentHash := ComputeHypothesisHash(H, RunsOf, EvidenceOf)`, `MarkModified`, `Flush`, `WriteStatusRow(InReview → Accepted, '')`; audit `'Closed with conclusion (' + HypothesisOutcomeNames[AOutcome] + ')'`; commit. On error: discard both change rows, `UnwindFailedWrite`, re-raise.

- [ ] **Step 1: Write the failing tests** (LocalGateTests):
  - `TestSelfReviewDiscardAndReturnWithoutComment`: `Gates.Reject(..., '')` on a draft → `hsRejected`; on an InReview node `Gates.ReturnForRework(..., '')` → `hsApproved`.
  - Replace `TestRejectAndReturnRequireComments` with the test above and remove its `RunTest` line (that behaviour stays only for `SelfReview = False`, covered by Task 1 rules tests).
  - `TestCloseSealsInOneStep`: approved node with a run and one evidence; `Gates.Close(..., 'Found it', hoSupported)` → `hsAccepted`, `Conclusion = 'Found it'`, `Outcome = hoSupported`, last two history rows Approved → InReview and InReview → Accepted, `Gates.VerifySeal = True`, `SealStateOf = hssIntact`, audit count +1.
  - `TestCloseRefusesMissingFacts`: no evidence → `hrNeedsEvidence`; empty conclusion → `hrNeedsConclusion`; status, history and audit unchanged.
  - `TestCloseStaleVersionWritesNothing`: a second manager cites evidence (bumps version); `Close` with the old version → `EHypothesisConflict`; history and audit unchanged; status `hsApproved`.
  - `TestCloseRefusesForeignAuthor`: node with `CreatedBy` = foreign user (fixture `AddForeignUser`, set and flush) → `EHypothesisNotApprover`.
  - `TestSelfReviewClosesSubmittedConclusion`: `Model.SubmitConclusion` then `Gates.Accept(..., '')` → `hsAccepted`, seal intact.
  - `TestAcceptChecksStoredFacts`: InReview node whose evidence row was deleted with SQL (fixture only) → `Gates.Accept` → `hrNeedsEvidence`.
  - `TestAcceptRefusesPlannedUntilConfirmed`: cite a Manual value, then set its source to Planned through SQL (simulates a pre-change citation), submit; `Accept` → `hrPlannedValue`; `TItemModel.ConfirmPlannedValues(Principal.Id, ItemId)`; `Accept` → `hsAccepted`.
- [ ] **Step 2: Run** `GateTests`. Expected: failures.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `GateTests`, `AuthorizationTests`, `DesktopRegressionTests`. Expected: all pass.
- [ ] **Step 5: Commit** `feat(hypotheses): close in one step, accept checks stored facts and planned values`.

### Task 4: Queries and key value

**Files:**
- Modify: `ELN.Model/unit_HypothesisQueries.pas` (`RunItemIds` :205-235, `HypothesisBadges` :371-426), `ELN.Model/unit_HypothesisModel.pas` (`THypListFacts.LoadKeyValues` :1260-1345, `KeyValueOver` :1363-1399, `AllowedGateTargetsFor` :425-443)
- Test: `ELN.Community.Tests/test_HypothesisClarity.pas`

**Interfaces (produces):**
- `RunItemIds`: also projects `HypothesisId`; drops rows whose hypothesis status is in `FinalStatuses` (status read by a projection on `Hypotheses` per IN chunk, as in `HypothesisHeads`). Still attaches no entity.
- `HypothesisBadges.Count`: hypotheses whose status is not in `FinalStatuses`. A project with only final hypotheses is absent. `Waiting` unchanged.
- `LoadKeyValues`: for each Run item, all live (not soft-deleted) descendants count too, found level by level with `ParentID IN chunk` (folder-level items are walked through and their values count). Values whose stored source kind is Planned are excluded. `FValues` stays keyed by `(run item id, type id)`: a descendant's value is added under its run item. A descendant of two run items of the same hypothesis counts once per hypothesis.
- `class function THypothesisModel.GateReasonFor(AGates: TGateEligibility; H: THypothesis): string; static;` → '' when the node has no pending gate or the user can pass it; else the `AReason` of `CanPassGate` for the pending gate (Proposed → `hgApproveProposals`, InReview → `hgAcceptConclusions`).

- [ ] **Step 1: Write the failing tests** (`TTestHypothesisQueries`, synthetic `TLocalNotebook.CreateNew` fixture as in `test_SeriesModel.pas:126-163`):
  - `RunItemIdsSkipsFinalHypotheses`: item run of an Approved node → present; item run only of an Accepted node → absent; only of an Abandoned node → absent.
  - `BadgeCountSkipsFinalHypotheses`: project with Proposed, Approved, Accepted, Rejected → `Count = 2`; project with only Accepted → no entry.
  - `KeyValueReadsRunSubtree`: run item without values, child measurement with thickness 10 and 20 → summary `N = 2`, `Mean = 15`.
  - `KeyValueSkipsPlannedAndDeleted`: add a Planned value 100 on the child and a value 50 on a soft-deleted child → still `N = 2`, `Mean = 15`.
  - `KeyValueIgnoresReferences`: same subtree attached as Reference → `N = 0`.
  - `GateReasonForForeignAuthor`: Proposed node by a foreign user → reason = `'Only the active local scientist can review their own hypothesis in an active owned project.'`; own Proposed node → `''`.
- [ ] **Step 2: Run** `DesktopRegressionTests`. Expected: failures.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `DesktopRegressionTests`, `GateTests`, `AuthorizationTests`. Expected: all pass.
- [ ] **Step 5: Commit** `fix(hypotheses): badges skip final hypotheses, key value reads run subtrees without planned values`.

### Task 5: Labels, reasons and new VM operations

**Files:**
- Create: `ELN.Desktop/ViewModels/unit_HypothesisLabels.pas`; add it to every project that compiles `unit_HypothesesVM` (Community desktop `.dpr`/`.dproj`, `DesktopRegressionTests.dpr`/`.dproj`; check the package `.dpk`/`.dproj` if the VM is in a package)
- Modify: `ELN.Desktop/ViewModels/unit_HypothesesVM.pas`
- Test: `ELN.Community.Tests/test_HypothesisClarity.pas`

**Interfaces (produces):**
- `unit_HypothesisLabels`:
  - `function HypStatusLabel(AStatus: THypothesisStatus; ASelfReview: Boolean): string;` Community: Draft, Open, `'Open · conclusion ready'`, Closed, Discarded, Abandoned (for Proposed, Approved, InReview, Accepted, Rejected, Abandoned). Commercial: Proposed, Approved, In review, Accepted, Rejected, Abandoned. `·` is `#$00B7`.
  - `function HypSelfReview(AManager: TObjectManager; AUser: TUser; const AAccess: IProjectAccessPolicy): Boolean;` creates and frees the eligibility.
- `THypothesesVM`:
  - `property SelfReview: Boolean` (computed in `Create`).
  - `class function StatusCaption(const S: THypothesisSummary; ASelfReview: Boolean): string; overload; static;` = `HypStatusLabel` + progress suffix for Approved: `hdsToMake` → `' · no runs yet'`, `hdsWaitingForMeasurement` → `' · no evidence yet'`, `hdsReadyToConclude` → `' · evidence in'`; Accepted adds `' · ' + outcome name` in Community (`Closed · Supported`). The old one-argument `StatusCaption(S)` stays and means `ASelfReview = False`.
  - `class function WaitingText(AStatus: THypothesisStatus; ASelfReview: Boolean): string;` Community: Proposed `'Start it when the statement is ready.'`, InReview `'Close it, or edit the conclusion.'`, Approved `'Attach runs, cite evidence, then close it with a conclusion.'`. Commercial: unchanged texts. Final (both): `'Closed. To continue, propose a follow-up.'`. Replace the old signature; update callers.
  - `GateCaption(AFrom, ATo, ASelfReview)`, `GateHelp(AFrom, ATo, ASelfReview)`, `GateCommentHint(AFrom, ANeedsComment, ASelfReview)`, `CommentRequired(AFrom, ATo, ASelfReview)`, `HistorySentence(AOld, ANew, ASelfReview)`: replace the old signatures. Community captions: Proposed → Approved `'Start'`, → Rejected `'Discard'`, InReview → Accepted `'Close'`, InReview → Approved `'Edit conclusion'`. Community help: Start `'Work can start: attach runs and cite evidence.'`, Discard `'Drops the draft. A reason is optional.'`, Close `'Seals the result: it can no longer change, and cited items can''t be deleted.'`, Edit conclusion `'Opens it again so you can change the conclusion, runs or evidence.'`. Community never requires a comment for these four. Community history: started it / discarded it / wrote the conclusion / closed it / reopened the conclusion / abandoned it / proposed it. Commercial strings unchanged.
  - `function DecisionLabel: string;` Community `'Next step'`, Commercial `DECISION_LABEL`.
  - `function ConclusionMissing(const AConclusion: string; AHasOutcome: Boolean): string;` → '' or `'Needs: '` + comma list of `'a conclusion'`, `'an outcome'`, `'at least one evidence'` (uses `CheckConclusionFacts` facts; evidence count from `Detail.Summary.EvidenceCount`).
  - `function CanClose: Boolean;` = `SelfReview and CanSubmit and (haConclusionApprover in FActors)`.
  - `function Close(const AConclusion: string; AOutcome: Nullable<THypothesisOutcome>): TVMOutcome;` same shape as `Submit`, calls `FGates.Close`.
  - `function RunsHint: string; function EvidenceHint: string; function EditHint: string; function AbandonHint: string; function GateBlockedReason: string;` Texts: not a writer → `'You cannot change this project.'`; Draft (author) runs/evidence → Community `'Before Start you can attach references only. Runs and evidence come after Start.'`, Commercial `'Before approval you can attach references only. Runs and evidence come after approval.'`; InReview → Community `'Locked while the conclusion is ready. Edit the conclusion to change runs or evidence.'`, Commercial `'Locked while the conclusion is in review.'`; final → `'Closed. To continue, propose a follow-up.'`; Edit when not Draft → `'Only a draft can be edited; propose a follow-up instead.'` (Commercial: `'Only a proposal can be edited; propose a follow-up instead.'`); Edit by non-author → `'Only the author can edit it.'`; Abandon when not Open → `'Only open work can be abandoned.'`; `GateBlockedReason` = `GateReasonFor` (Task 4) when the node is Proposed or InReview and `GateTargets` is empty. Each returns '' when the action is allowed.
  - `function MakeRunAt(AIndex: Integer): TVMOutcome;` and `function CanMakeRunAt(AIndex: Integer): Boolean;` (row is a Reference, `CanChangeRuns`, item project = hypothesis project).
  - `function RunEvidenceCount(AIndex: Integer): Integer;` and `function EvidenceUnderCaption(AIndex: Integer): string;` (caption of `AttachedRootOf` for the evidence item; '' when 0 or not readable). Computed in `LoadDetail`, cached.
  - `KeyValueText`: `N = 0` → `Name + ': no values on the runs yet'`.
  - `EvidenceChoicesFor`: skips values whose `EffectiveSourceKind = vskPlanned`.
  - `THypItemLinkLine = record HypothesisId, ProjectId: Integer; Text: string; end;` and `class function ItemHypothesisLinks(AManager: TObjectManager; AUser: TUser; const AAccess: IProjectAccessPolicy; AItemId: Integer): TArray<THypItemLinkLine>; static;` One line per (hypothesis, kind) from `LinksForItems` + `HypothesisHeads`, only hypotheses whose project `AAccess.CanRead`. Text `'Run of #12 Sputter power (Open)'`, `'Reference for #…'`, `'Evidence for #…'`; status by `StatusCaption`-equivalent label with the outcome for Accepted (no progress suffix). Order: hypothesis id, then Run, Reference, Evidence.
  - `ProposeFromItem` success message stays empty; the frame shows the hint (Task 6).

- [ ] **Step 1: Write the failing tests** (`TTestHypothesisLabels`, `TTestHypothesesVMClarity`):
  - `CommunityAndCommercialLabels`: all six statuses for both modes, exact strings above.
  - `StatusCaptionSuffixes`: Approved with each derived state in both modes; Accepted with `hoRefuted` in Community → `'Closed · Refuted'`.
  - `GateWordsInSelfReview`: the four captions, `CommentRequired(...) = False` for all four in Community; Commercial `CommentRequired(hsProposed, hsRejected, False) = True`.
  - `ConclusionMissingLists`: no text, no outcome, 0 evidence → `'Needs: a conclusion, an outcome, at least one evidence'`; all present → `''`.
  - `VMCloseSeals`: VM on a synthetic notebook; approved node with run and evidence; `VM.Close('x', hoSupported).Ok`; node `hsAccepted`; `VM.SelfReview = True`; `VM.CanClose = False` after.
  - `RunsHintPerState`: draft → Community draft text; open → `''`; accepted → final text.
  - `ForeignAuthorGetsReason`: foreign-author Proposed node → `GateTargets` empty and `GateBlockedReason` = the local reason text.
  - `EvidencePickerAgreesWithModel`: every item in `VM.EvidenceSources` passes `AttachedRootOf <> 0`; an unrelated item gives 0.
  - `EvidenceChoicesSkipPlanned`: item with a Manual and a Planned value → only the Manual value is a choice.
  - `ItemLinksLines`: item that is a Run of an Open node and Evidence of an Accepted (Supported) node in Community → two lines `'Run of #<a> <title> (Open)'`, `'Evidence for #<b> <title> (Closed · Supported)'`; a hypothesis in a foreign project → no line.
  - `MakeRunAtChangesRow`: Reference row → `CanMakeRunAt = True`; after `MakeRunAt` the row role is Run.
  - `RunEvidenceCountAndUnder`: evidence on a run's grandchild → `RunEvidenceCount(0) = 1`, `EvidenceUnderCaption(0)` = run item title.
- [ ] **Step 2: Run** `DesktopRegressionTests`. Expected: compile failure.
- [ ] **Step 3: Implement.** Update every caller of a replaced signature (`frame_Hypotheses.pas`, `dlg_HypothesisPick.pas`, `frame_Dashboard.pas` if it uses them); grep for each name.
- [ ] **Step 4: Run** `DesktopRegressionTests` and `GateTests`. Expected: all pass.
- [ ] **Step 5: Commit** `feat(hypotheses): product labels, reasons, close and make-run in the VM`.

### Task 6: Desktop surface

**Files:**
- Modify: `ELN.Desktop/Views/frame_Hypotheses.pas/.dfm`, `ELN.Desktop/Dialogs/Hypotheses/dlg_HypothesisPick.pas/.dfm`, `ELN.Desktop/Views/frame_ItemTree.pas/.dfm` (BOM), `ELN.Desktop/Views/frame_Dashboard.pas`, `ELN.Desktop/ViewModels/unit_ProjectTreeVM.pas` (`RefreshHypothesisBadges` :305), `ELN.Desktop/Dialogs/System/unit_AppearancePage.pas` (hypothesis colour captions)

**Interfaces (consumes):** Task 5 VM members and `HypStatusLabel`, `HypSelfReview`.

**Interfaces (produces):**
- `class function TdlgHypothesisPick.Execute(const AChoices: TArray<THypothesisSummary>; AItemProjectId: Integer; ASelfReview: Boolean; out AHypothesisId: Integer; out ARole: THypothesisRunRole; const AHint: string = ''): Boolean;` The Run choice is enabled only when the selected node is Approved and its `ProjectId = AItemProjectId`. New DFM label `lblRoleReason` under `rgRole` shows the reason: not Approved → Community `'Runs need an open hypothesis; drafts take references.'` / Commercial `'Runs need an approved hypothesis; proposals take references.'`; other project → `RefusalText(hrRunOtherProject)`. Default `lblHint`: Community `'Open hypotheses, and your drafts (as reference):'`, Commercial `'Approved hypotheses, and your proposals (as reference):'`. List text uses `StatusCaption(S, ASelfReview)`.
- `frame_Hypotheses`:
  - Status line: `StatusCaption(D.Summary, FVM.SelfReview)`, then `OutcomeCaption` only when not `FVM.SelfReview` (the Community caption already carries the outcome), then the seal; `WaitingText(…, FVM.SelfReview)` when there are no gate targets; Commercial adds `' · returned'` when `LastReturn` is True.
  - Gate panel: title `FVM.DecisionLabel`; captions, help and hints from the self-review overloads. When `GateTargets` is empty and `FVM.GateBlockedReason <> ''`, the panel shows only that reason (Commercial).
  - Conclusion tab: `btnSubmit.Caption` = `'Close with conclusion'` when `FVM.SelfReview`, else `'Submit conclusion'`; click calls `FVM.Close` or `FVM.Submit`. New DFM label `lblConclusionMissing` shows `FVM.ConclusionMissing(memConclusion.Text, cbOutcome.ItemIndex >= 0)`, refreshed in `ShowDetail`, `memConclusionChange`, `cbOutcomeChange`; the button is enabled only when that text is '' and `CanClose` (self-review) or `CanSubmit` (else).
  - Hints: `lblRunsHint.Caption := FVM.RunsHint` (keep the existing hint when '' ), `lblEvidenceHint.Caption := FVM.EvidenceHint`, `btnEdit.Hint := FVM.EditHint`, `btnAbandon.Hint := FVM.AbandonHint`, `ShowHint := True` on those buttons.
  - Runs tab: new column `Evidence` = `RunEvidenceCount(I)`; new DFM button `btnMakeRun` ('Make run') on `pnlRunButtons`, enabled by `CanMakeRunAt(Selected.Index)`, calls `MakeRunAt`, then `RunsChanged`.
  - Evidence tab: new column `Under run` = `EvidenceUnderCaption(I)`.
  - `lblKeyValue` click → `pcDetail.ActivePage := tsRuns` (cursor `crHandPoint`).
  - Attach selected: pass `Item.ProjectID` and `FVM.SelfReview` to the dialog.
- `frame_ItemTree`: new DFM label `lblHypotheses` under `lblSeries` and DFM popup `pmItemHypotheses`; `procedure UpdateHypothesesLine(AItem: TItem);` called from `DisplayItemInfo` after `UpdateSeriesLine`, same height logic as `UpdateSeriesLine` (`FHypExtra`); caption = lines of `ItemHypothesisLinks` joined by `sLineBreak`; hidden when empty; click: one distinct hypothesis → `FOnOpenHypotheses(Self, ProjectId, HypothesisId)`; more → popup with one item per line (Tag = index). `ResetDetailLinks` hides it. Attach dialog call passes `ProjectId` and `VM.SelfReview`. After `miItemNewHypothesisClick` succeeds in Community, show `'The item is attached as a Reference. After Start, use Make run on the Runs tab.'` (Commercial: `'… After approval, use Make run …'`) with `MessageDlg(mtInformation)`.
- `frame_Dashboard`: `pnlApprovals` (and its splitter) hidden when `HypSelfReview(...)`; `RefreshApprovals` does not query then.
- `TProjectTreeVM.RefreshHypothesisBadges`: when `HypSelfReview(FProjectsModel.Manager, FUsersModel.CurrentUser, FProjectsModel.Access)` set every `Waiting` to 0.
- Appearance page: rows of group `tcgHypotheses` show `HypStatusLabel(THypothesisStatus(Index - TC_HYP_FIRST), SelfReview)` instead of the const caption.

- [ ] **Step 1: Implement** the surface above. Keep `.pas`/`.dfm` pairs in sync; new handlers are published.
- [ ] **Step 2: Run** `DesktopRegressionTests`. Expected: all pass (no regressions; the surface has no unit tests).
- [ ] **Step 3: Build** `CommunityDesktop` (bump the build number to 84 first, all version fields as in `AGENTS.md`). Expected: only the known hints/warnings (`unit_ItemModel.pas` H2077, `unit_LocalNotebookStorage.pas` W1002 x3).
- [ ] **Step 4: Smoke** with a new GUID-rooted synthetic notebook (`ELNCommunity.exe --config … --notebook <new> --storage <new>`): propose a hypothesis from an item, Start, Make run, attach a child, cite a value, Close with conclusion. Record what you could observe; the owner check is in Task 8.
- [ ] **Step 5: Commit** `feat(hypotheses): desktop shows self-review flow, reasons and item links`.

### Task 7: MCP text and help

**Files:**
- Modify: `ELN.MCPServer/unit_ToolsHypotheses.pas` (`APPROVAL_HINT` :15-16, descriptions at :1112, :1187), `ELN.Desktop/Assets/Runtime/Help/Hypotheses.html`, `MCP.html`, `Items.html`
- Test: `ELN.Community.Tests/test_ValueSourceTools.pas`

**Interfaces (produces):**
- `APPROVAL_HINT = 'Starting work on a proposal and accepting a conclusion are human steps in the ELN desktop or web app; no MCP tool can do either.'`
- `propose_hypothesis` description: `'... It starts as Proposed and must be approved (in Community: started) by a human before lab ...'`. `submit_conclusion`: `'The node is then locked until a human accepts it or returns it (in Community: closes it or edits the conclusion).'`
- Help `Hypotheses.html`: rewrite "Propose and review" and "Submit and accept a conclusion" for both products (Community flow Draft → Open → Closed with Start, Discard, Close with conclusion, Edit conclusion; "In Community you are the only reviewer."); a table of JSON status names → Community labels → Commercial labels; Make run; the evidence rule (attached item or under it, no Planned values). `MCP.html`: the status name table and the new refusal names `planned_value`, `not_citable`, `run_other_project`. `Items.html`: the item detail "Hypotheses" line.

- [ ] **Step 1: Write the failing tests:** `CiteEvidenceRefusesNotCitable` (MCP `cite_evidence` on an item outside the runs → error containing `not_citable`); `CiteEvidenceRefusesPlannedValue` (→ `planned_value`); `AttachRunOtherProjectName` (→ `run_other_project`). Use the existing hypothesis tool fixture pattern in the file.
- [ ] **Step 2: Run** `AuthorizationTests`. Expected: the three tests fail only if the MCP error mapping does not carry the refusal name; otherwise they pass at once (the model already refuses). If they pass at once, keep them: they pin the MCP contract for the new codes.
- [ ] **Step 3: Implement** the text and help changes.
- [ ] **Step 4: Run** `AuthorizationTests`; build `CommunityMCP` (bump the build number first). Expected: pass; only the known warnings.
- [ ] **Step 5: Commit** `docs(hypotheses): neutral MCP wording, help for the self-review flow`.

### Task 8: Final verification and handoff

**Files:**
- Modify: `README.md` (version entry for the release build, when the owner asks for a release), `D:/APS/ELN/.claude/HANDOFF.md` (outside the repo, not committed)

- [ ] **Step 1: Run** all suites: `DesktopRegressionTests`, `GateTests`, `NotebookTests`, `AuthorizationTests`, `StorageTests`, `ScientificTests`. Expected: all pass; report the counts.
- [ ] **Step 2: Build** `CommunityDesktop` and `CommunityMCP` once more if code changed after Task 7 (bump first). Verify the embedded executable version.
- [ ] **Step 3: Update HANDOFF** (`## Experiment series + Community …` section, Commercial pin-bump checklist) with these Commercial follow-ups: `test_HypothesesVM.pas` (`StatusCaption_PlainWords`, `KeyValueText_MeanAndN`, `EvidenceChoices_WholeItemFilesValues`, callers of replaced class signatures), `test_HypothesisQueries.pas` (`RunItemIds_*` with final hypotheses), `test_ProjectTreeHypBadges.pas` (`every hypothesis counts`), Commercial desktop callers of `TdlgHypothesisPick.Execute` and the replaced `THypothesesVM` class functions, and any Commercial test that relies on required Reject/Return comments through `TTeamGateEligibility` (must stay required).
- [ ] **Step 4: Owner GUI check** (owner, not agents), on a synthetic or copied notebook: Community status names in list, detail, attach dialog and Settings colours; Start, Discard without reason, Make run, cite from a measurement under a deposition, key value from the measurement, Close with conclusion, "Needs: …" line, hints on disabled buttons, item detail Hypotheses line and its click, no "Waiting for You" panel, teal project badge, no `HYP` badge on runs of closed hypotheses.
- [ ] **Step 5: Commit** any README change only after the owner asks for a release.
