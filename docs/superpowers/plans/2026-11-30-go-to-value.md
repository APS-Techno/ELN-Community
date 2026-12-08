# Go to Value Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Open a stored value from its ID or an `eln://value/N` link in the item edit dialog, Values tab, with the value selected; give MCP value objects a `url`; give Item-level records a real Values tab.

**Architecture:** `unit_ElnLinkHandler` learns the `value` link kind and calls a second host callback. The host navigates to the owner item, and `TframeItemTree.EditItemAtValue` opens the edit dialog preselected on the value, or shows the value with the reason the dialog cannot open. The Values tab moves into one frame (`TframeItemValues`) backed by one view model (`TItemValuesVM`), used by `dlg_Action` and `dlg_Item`. MCP adds `url` next to each stored value ID.

**Tech Stack:** Delphi 13 VCL, TMS Aurelius, DUnitX (desktop tests), procedural `RunTest` suites (MCP tests), SQLite synthetic notebooks.

**Spec:** `docs/superpowers/specs/2026-11-30-go-to-value-design.md` (approved 2026-11-30). Read it with this plan.

## Global Constraints

- Load the `delphi-development` skill before Delphi edits. Controls in DFM only; no runtime-created controls. `AlignWithMargins := True` with `Align`. Pair `Create` with `try/finally/Free`.
- Comments are not allowed by default. A comment must explain a non-obvious constraint or prevent a specific mistake; accuracy and relevance alone are not enough. Pass this rule verbatim to subagents.
- Commercial must compile with no change after a later pin bump. Keep these public APIs with their current signatures and behavior: `InstallElnLinkHandler(const ANavigate: TItemNavigationProc)`, `TdlgGoToItem.Execute` (callable with no arguments), `ShowItemDialog(const Mode: TDlgMode; var Item: TItem): Boolean`, both current `ShowActionDialog` overloads, and the public members of `TActionDialogVM` (`AddValue`, `DeleteValue`, `ValueEdited`, `ValueRows`, `ValuesDisplay`, `Item`, `IsEditMode`, `TValueFields`, `TValueRow`). Commercial uses them at `APS-ELN-Commercial/ELN.Desktop/Forms/frm_Main.pas:884,2112` and `APS-ELN-Commercial/ELN.Tests/test_ActionDialogVM.pas`.
- New units go in folders that are already on every search path: `ELN.Model/ViewModels/` and `ELN.Desktop/Dialogs/Items/`.
- Link text: bare value input becomes `eln://value/<input>`. Error text in the dialog: `Value not found.` History key: `GoToValueHistory`, 10 entries.
- Menu: **Navigate > Go to Value...** directly below **Go to Item...**, `Tag = 32`, `ShortCut = 24647` (Ctrl+Shift+G).
- MCP `url` value: `eln://value/<id>`.
- No commit, push or pin bump without the owner's approval for that step. The commit steps below are "ask the owner".
- Tests use synthetic SQLite notebooks only. Keep CRLF line endings.
- Verification commands run from `D:\APS\ELN\APS-ELN-Community`: `pwsh -NoProfile -File tools/build-community.ps1 -Target <T> [-RunTests]`.

## Review Focus

1. A value whose owner item is in the recycle bin, or whose project the user cannot read, must give "Value not found." and no navigation. Tests: Task 1 `TestValueOfDeletedItemIsRefused`, `TestValueOfUnreadableProjectIsRefused`.
2. Bad input in Go to Value (`abc`, `0`, `-5`, `99999999999`, empty after `eln://value/`) must fail cleanly with no exception. Test: Task 1 `TestBadValueReferencesAreRefused`.
3. A value link that arrives before login (command line, `WM_COPYDATA`) must still reach the value callback through `DispatchPendingElnUrl`. Test: Task 1 `TestPendingValueUrlReachesValueCallback`.
4. Values added to a new Item-level record in its dialog must be saved with the new record (today `dlg_Item` callers never call `SaveNewItemValues`). Test: Task 2 `TestNewModeValuesMoveToTarget`; wiring in Task 4.
5. A hypothesis evidence row that cites an item or file (null `value_id`) must not get a value `url`. Test: Task 5 `TestEvidenceWithoutValueHasNoValueUrl`.

---

### Task 1: `eln://value/N` link kind and URL building

**Files:**
- Modify: `ELN.Desktop/Units/unit_ElnLinkHandler.pas`
- Create: `ELN.Community.Tests/test_GoToValue.pas`
- Modify: `ELN.Community.Tests/DesktopRegressionTests.dpr` (uses clause), `ELN.Community.Tests/CommunityStorageTests.dproj` (`DCCReference`)

**Interfaces:**
- Produces (interface section of `unit_ElnLinkHandler`):
  - `type TGoToTarget = (gtItem, gtValue);`
  - `type TValueNavigationProc = reference to procedure(ProjectID, FolderID, ItemID, ValueID: Integer);`
  - `function BuildGoToUrl(ATarget: TGoToTarget; const RawInput: string): string;` — trims; `''` for empty input; input that starts with `eln://` (case-insensitive) is returned trimmed and unchanged; else `eln://item/<input>` or `eln://value/<input>`.
  - `function FindReadableValue(AManager: TObjectManager; AUser: TUser; const AAccess: IProjectAccessPolicy; AValueId: Integer): TValue;` — nil when `AValueId <= 0`, the value is missing, its `Item` is nil or `IsDeleted`, or `AAccess.CanRead(AManager, AUser, Item.ProjectID)` is False.
  - `constructor TElnLinkHandler.Create(const ANavigate: TItemNavigationProc; const ANavigateValue: TValueNavigationProc = nil);`
  - `procedure InstallElnLinkHandler(const ANavigate: TItemNavigationProc); overload;` (unchanged behavior)
  - `procedure InstallElnLinkHandler(const ANavigate: TItemNavigationProc; const ANavigateValue: TValueNavigationProc); overload;`
- `HandleLink` for kind `value`: `TryStrToInt(Ref, ID)`, then `FindReadableValue(Model.Manager, Model.User, Model.Access, ID)`; nil → False. Found → if a value callback is installed call it with `(Item.ProjectID, Item.FolderID, Item.Id, Value.Id)`, else call the item callback with the owner item. Return True.
- `dlg_GoToItem` replaces its private `BuildUrl` with `BuildGoToUrl` in Task 3.

- [ ] **Step 1: Write the failing tests** in `test_GoToValue.pas`, DUnitX fixture `TGoToValueLinkTests`, setup/teardown as in `test_ValueSourceDesktop.pas:120-152` (temp folder, `TLocalNotebook.CreateNew`, global `Model := TDataModel.Create(...)`, one project, one Proc item, one stored value added with `Model.Items.AddValue(..., TValueSourceInfo.Manual)`). Install the handler in setup with capturing callbacks (`FItemCalls`, `FValueCalls` records of the last arguments and a call count); `UninstallElnLinkHandler` in teardown. Declare a test-local policy double `TReadSwitchPolicy = class(TInterfacedObject, IProjectAccessPolicy)` that delegates to the notebook policy (pattern: `TSupervisorPolicy`, `test_DesktopLoadStatements.pas:175`) and returns False from `CanRead` for one configurable project id and from `CanWrite`/`CanCreateProjects` when configured (Task 2 uses the last two).
  Build the fixture's `Model` with `FPolicy := TReadSwitchPolicy.Create(FNotebook.AccessPolicy)` (keep an interface reference) so each test flips `FPolicy.DenyReadProjectId`, `FPolicy.DenyWrite` or `FPolicy.DenyCreateProjects` without rebuilding the model. Task 2 reuses the same fixture base.

```pascal
procedure TestBuildGoToUrl;
  Assert.AreEqual('eln://value/42', BuildGoToUrl(gtValue, ' 42 '));
  Assert.AreEqual('eln://item/42', BuildGoToUrl(gtItem, '42'));
  Assert.AreEqual('eln://value/7', BuildGoToUrl(gtItem, 'eln://value/7'));
  Assert.AreEqual('ELN://item/3', BuildGoToUrl(gtValue, 'ELN://item/3'));
  Assert.AreEqual('', BuildGoToUrl(gtValue, '   '));

procedure TestValueLinkCallsValueCallback;
  Assert.IsTrue(ElnLinkHandler.HandleLink('eln://value/' + IntToStr(FValueId)));
  Assert.AreEqual(1, FValueCalls.Count); Assert.AreEqual(FValueId, FValueCalls.ValueId);
  Assert.AreEqual(FItem.Id, FValueCalls.ItemId); Assert.AreEqual(FItem.ProjectID, FValueCalls.ProjectId);
  Assert.AreEqual(0, FItemCalls.Count);

procedure TestValueLinkWithoutValueCallbackNavigatesToOwner;
  // reinstall with the one-argument InstallElnLinkHandler
  Assert.IsTrue(ElnLinkHandler.HandleLink('eln://value/' + IntToStr(FValueId)));
  Assert.AreEqual(FItem.Id, FItemCalls.ItemId);

procedure TestValueOfDeletedItemIsRefused;
  // FItem.IsDeleted := True; Model.Manager.Flush
  Assert.IsFalse(ElnLinkHandler.HandleLink('eln://value/' + IntToStr(FValueId)));
  Assert.AreEqual(0, FValueCalls.Count + FItemCalls.Count);

procedure TestValueOfUnreadableProjectIsRefused;
  // FPolicy.DenyReadProjectId := FProject.Id
  Assert.IsNull(FindReadableValue(Model.Manager, Model.User, Model.Access, FValueId));
  Assert.IsFalse(ElnLinkHandler.HandleLink('eln://value/' + IntToStr(FValueId)));

procedure TestBadValueReferencesAreRefused;
  for S in ['eln://value/abc', 'eln://value/0', 'eln://value/-5',
            'eln://value/99999999999', 'eln://value/', 'eln://value/' + IntToStr(FValueId + 1000)] do
    Assert.IsFalse(ElnLinkHandler.HandleLink(S), S);

procedure TestItemLinksKeepCurrentRule;
  // TReadSwitchPolicy denies CanRead for FProject.Id; the item link still navigates
  Assert.IsTrue(ElnLinkHandler.HandleLink('eln://item/' + IntToStr(FItem.Id)));

procedure TestPendingValueUrlReachesValueCallback;
  PendingElnUrl := 'eln://value/' + IntToStr(FValueId);
  DispatchPendingElnUrl;
  Assert.AreEqual(FValueId, FValueCalls.ValueId); Assert.AreEqual('', PendingElnUrl);
```

- [ ] **Step 2: Run to verify failure.** `pwsh -NoProfile -File tools/build-community.ps1 -Target DesktopRegressionTests` → compile errors for `TGoToTarget`, `BuildGoToUrl`, `FindReadableValue`, `TValueNavigationProc`.
- [ ] **Step 3: Implement the Interfaces block** in `unit_ElnLinkHandler.pas`. Add `unit_ProjectAccessPolicy`, `unit_User` and `Aurelius.Engine.ObjectManager` to the interface uses as needed for the new signatures.
- [ ] **Step 4: Run** `pwsh -NoProfile -File tools/build-community.ps1 -Target DesktopRegressionTests -RunTests` → `TGoToValueLinkTests` all pass, suite exit code 0.
- [ ] **Step 5: Ask the owner before committing** `unit_ElnLinkHandler.pas`, `test_GoToValue.pas`, `DesktopRegressionTests.dpr`, `CommunityStorageTests.dproj`.

### Task 2: Shared values view model and edit-block rule

**Files:**
- Create: `ELN.Model/ViewModels/unit_ItemValuesVM.pas`
- Modify: `ELN.Model/ViewModels/unit_ActionDialogVM.pas`
- Modify: `ELN.Model/ViewModels/unit_ItemTreeVM.pas`
- Test: `ELN.Community.Tests/test_GoToValue.pas` (new fixture `TItemValuesVMTests`)

**Interfaces:**
- Produces in `unit_ItemValuesVM`:
  - `TValueFields` and `TValueRow` move here unchanged. `unit_ActionDialogVM` adds `unit_ItemValuesVM` to its interface uses, so `TValueFields`/`TValueRow` stay visible to every unit that uses `unit_ActionDialogVM`.
  - `TItemValuesVM = class` with protected fields `FItemModel: TItemModel; FUserId: Integer; FItem: TItem; FOwnItem: Boolean; FIsEditMode: Boolean; FOnChanged: TNotifyEvent` and `procedure DoChanged;` (moved from `TActionDialogVM`).
  - `constructor Create(AItemModel: TItemModel; AUserId: Integer);` / `destructor Destroy; override;` (frees an owned item)
  - `procedure BeginNew;` — creates and owns an empty `TItem`, `FIsEditMode := False`.
  - `procedure BeginEdit(AItem: TItem);` — `FItem := AItem`, `FIsEditMode := True`, refresh rows.
  - `procedure AddValue(AValueType: TValueType; ARecType: TRecType; AValue, ATol: Double; const ADesc: string);`
  - `procedure DeleteValue(Index: Integer);`
  - `procedure ValueEdited(Value: TValue; const Before: TValueFields);`
  - `procedure MoveNewValuesTo(Target: TItem);` — the value-moving loop now at the end of `TActionDialogVM.ApplyTo`; no-op in edit mode.
  - `function IndexOfValue(AValueId: Integer): Integer;` — index in `Item.Values`, -1 when absent.
  - `class function ValueSummary(V: TValue): string; static;` — `'<Quantity> = <Value>'`, then `' ± ' + FormatSIValue(Tol, Units)` when `Tol > 0`, then `' [<Kind>]'`; Quantity/Value/Kind as `BuildValueRow`.
  - properties `Item`, `IsEditMode`, `ValueRows`, `ValuesDisplay`, `OnChanged`.
- `TActionDialogVM = class(TItemValuesVM)`; its constructor keeps its four-argument signature and calls `inherited Create(AItemModel, AUserId)`. `LoadForNew` calls `BeginNew`; `LoadForEdit` calls `BeginEdit(Item)` in place of its own assignments; `ApplyTo` calls `MoveNewValuesTo(Item)`. Remove the moved members from `TActionDialogVM`.
- Produces in `unit_ItemTreeVM`:
  - `type TItemEditBlock = (iebNone, iebReadOnly, iebNoWrite, iebSigned);`
  - `function TItemTreeVM.EditBlock(AItem: TItem): TItemEditBlock;` — in this order: `IsReadOnly` → `iebReadOnly`; not `FAccess.CanWrite(Manager, CurrentUser, AItem.ProjectID)` → `iebNoWrite`; `IsItemSignedCheck(Manager, AItem.Id)` (`unit_SignatureModel`) → `iebSigned`; else `iebNone`. Uses the item's own project, not the current location.

- [ ] **Step 1: Write the failing tests** (`TItemValuesVMTests`, same notebook setup as Task 1):

```pascal
procedure TestIndexOfValue;
  VM.BeginEdit(FItem);   // FItem has two stored values
  Assert.AreEqual(1, VM.IndexOfValue(FItem.Values[1].Id));
  Assert.AreEqual(-1, VM.IndexOfValue(-3));

procedure TestNewModeValuesMoveToTarget;
  VM.BeginNew; VM.AddValue(VT, EXP_CONDITION, 300, 0, 'draft');
  Target := TItem.Create; VM.MoveNewValuesTo(Target);
  Assert.AreEqual(1, Target.Values.Count); Assert.AreEqual(0, VM.Item.Values.Count);
  Assert.AreSame(Target, Target.Values[0].Item);

procedure TestValueSummaryShowsTolerance;
  // value 5 nm, tol 0.5, condition
  Assert.Contains(TItemValuesVM.ValueSummary(V), '±');
  Assert.Contains(TItemValuesVM.ValueSummary(V), '[Condition]');

procedure TestEditBlock;
  Assert.AreEqual(iebNone, TreeVM.EditBlock(FItem));
  // TReadSwitchPolicy denies CanWrite for FProject.Id
  Assert.AreEqual(iebNoWrite, TreeVM.EditBlock(FItem));
  // TReadSwitchPolicy denies CanCreateProjects
  Assert.AreEqual(iebReadOnly, TreeVM.EditBlock(FItem));
```
  The existing `TActionDialogVM` tests (`test_SharedDesktopMutations.pas:307-330`, `test_ValueSourceDesktop.pas:188-215`) must pass unchanged; they prove the inherited API.
- [ ] **Step 2: Run** `-Target DesktopRegressionTests` → compile errors for `unit_ItemValuesVM`, `TItemEditBlock`.
- [ ] **Step 3: Implement** the Interfaces block. Move code; do not copy it.
- [ ] **Step 4: Run** `-Target DesktopRegressionTests -RunTests` → all pass.
- [ ] **Step 5: Ask the owner before committing.**

### Task 3: Values frame, both dialogs, Go to Value dialog mode

**Files:**
- Create: `ELN.Desktop/Dialogs/Items/frame_ItemValues.pas`, `frame_ItemValues.dfm`
- Modify: `ELN.Desktop/Dialogs/Items/dlg_Action.pas/.dfm`, `ELN.Desktop/Dialogs/Items/dlg_Item.pas/.dfm`
- Modify: `ELN.Desktop/Dialogs/dlg_GoToItem.pas/.dfm`, `ELN.Desktop/Units/unit_NotebookSettings.pas`

**Interfaces:**
- Consumes: `TItemValuesVM` (Task 2), `TGoToTarget`, `BuildGoToUrl` (Task 1).
- Produces:
  - `TGoToFileEvent = procedure(Sender: TObject; FileId: Int64) of object;`
  - `TframeItemValues = class(TFrame)` holding the controls now on `dlg_Action.tsValues` (`pnlValueButtons` with `btnAddValue`/`btnEditValue`/`btnDeleteValue`, `lvValues`, `pnlValueSource` with `lblValueSource`/`btnGoToFile`), same DFM properties, plus `procedure Bind(AVM: TItemValuesVM);`, `procedure Rebuild;` (body of today's `RebuildValuesList` + `UpdateValueSource`), `function SelectValue(AValueId: Integer): Boolean;` (selects and scrolls the row via `IndexOfValue`; False when absent), `function Count: Integer;`, `property OnGoToFile: TGoToFileEvent`. The Go to file click keeps today's confirmation text, then fires `OnGoToFile`. Move the handlers from `dlg_Action`; do not copy them.
  - `dlg_Action`: `tsValues` holds `frmValues: TframeItemValues` (inline, `Align = alClient`). `SyncControlsFromVM` calls `frmValues.Rebuild`; `UpdateTabCaptions` uses `frmValues.Count`; `OnGoToFile` sets `FNavigateFileId` and `ModalResult := mrOk`.
  - New overload `function ShowActionDialog(const Mode: TDlgMode; var Item: TItem; AllowedLevels: TItemLevels; AValueId: Integer; out NavigateFileId: Int64): Boolean; overload;`. The existing out-parameter overload calls it with `AValueId = 0`. When `AValueId > 0`: `pcDetails.ActivePage := tsValues` and `frmValues.SelectValue(AValueId)`.
  - `dlg_Item`: replace `lblProperties` area with `pcDetails: TPageControl` holding `tsValues` (`frmValues`) and `tsProperties` (existing `btnAddProp`, `btnRemoveProp`, `vleProps` on a `pnlPropButtons` as in `dlg_Action.dfm:300-330`). Tab captions `Values (n)` / `Properties (n)`. Default active page: `tsProperties` (keeps today's first view for specimens); `tsValues` when `AValueId > 0`. Add `FValuesVM: TItemValuesVM` and `FNavigateFileId: Int64`; create the VM in the setup closure (`BeginNew` for `dmNew`, `BeginEdit(ItemRef)` for `dmEdit`), call `MoveNewValuesTo(ItemRef)` in the apply closure, free it in `Destroy`.
  - New overload `function ShowItemDialog(const Mode: TDlgMode; var Item: TItem; AValueId: Integer; out NavigateFileId: Int64): Boolean; overload;`. The existing two-argument function calls it with `AValueId = 0`. Result and `NavigateFileId` follow `RunActionDialog` (`Result and (Nav = 0)`).
  - `TNotebookSettings.GoToValueHistory: string` (key `GoToValueHistory`), same pattern as `GoToItemHistory` (`unit_NotebookSettings.pas:402-409`).
  - `class procedure TdlgGoToItem.Execute(ATarget: TGoToTarget = gtItem);`. Value mode: caption `Go to value...`, prompt `Enter a value ID or eln:// URL:`, empty-input error `Enter a value ID or eln:// URL.`, failure error `Value not found.`, history `GoToValueHistory`. Item mode keeps today's texts. URL from `BuildGoToUrl`; delete the private `BuildUrl`.

- [ ] **Step 1: Build** `-Target CommunityDesktop` before the edits to record a clean baseline.
- [ ] **Step 2: Implement** the Interfaces block. Register `frame_ItemValues` only through the uses clauses of `dlg_Action` and `dlg_Item` (same folder, already on the search path); add it to `ELN.Community.Desktop/ELNCommunity.dpr` only if that file lists the other dialogs of `Dialogs/Items` (it does not today).
- [ ] **Step 3: Build** `-Target CommunityDesktop` → success, no new warnings in changed units. Then `-Target DesktopRegressionTests -RunTests` → all pass (catches `TActionDialogVM` regressions through `test_SharedDesktopMutations`/`test_ValueSourceDesktop`).
- [ ] **Step 4: Ask the owner before committing.**

### Task 4: Landing on the value from the main window

**Files:**
- Modify: `ELN.Desktop/Views/frame_ItemTree.pas`
- Modify: `ELN.Community.Desktop/frm_CommunityMain.pas/.dfm`

**Interfaces:**
- Consumes: `TItemEditBlock`, `EditBlock`, `ValueSummary` (Task 2); new `ShowActionDialog`/`ShowItemDialog` overloads (Task 3); `InstallElnLinkHandler` two-callback overload (Task 1); `TdlgGoToItem.Execute(gtValue)`.
- Produces:
  - `procedure TframeItemTree.EditItem(AItem: TItem; AValueId: Integer);` (private) — the `ntItem` branch of `TreeDblClick` moved here, with the gate replaced by `FVM.EditBlock(AItem)`. With `AValueId = 0`: `iebReadOnly`/`iebNoWrite` → Exit; `iebSigned` → `ShowSignatureView(AItem.Id)`; this keeps double-click behavior. With `AValueId > 0` and a block: `MessageDlg(ValueSummary + sLineBreak + Reason, mtInformation, [mbOK], 0)` with Reason `This notebook is open read-only. Values cannot be edited.` / `You cannot edit items in this project.` / `This item is signed. Values of a signed item cannot be edited.`. No block: call the dialog overload with `AValueId`, then the existing refresh / `DisplayItemInfo` / `GoToFile(NavFileId)` steps for both levels (Item level gains `GoToFile`).
  - `TreeDblClick`, `ntItem`: `EditItem(Data.Item, 0)`. Remove the old branch.
  - `procedure TframeItemTree.EditItemAtValue(AValueId: Integer);` (public) — `V := Model.Manager.Find<unit_Item.TValue>(AValueId)`; Exit when nil or `V.Item = nil`; `EditItem(V.Item, AValueId)`. It does not depend on the tree having found the node.
  - Both `ShowItemDialog(dmNew, Item)` callers (`frame_ItemTree.pas:831`, `:939`) call `SaveNewItemValues(Item, NewItem)` after `Model.Items.AddItem`, as the action callers do (`:853`).
  - `frm_CommunityMain.pas:492`: `InstallElnLinkHandler(<item proc as now>, procedure(ProjectId, FolderId, ItemId, ValueId: Integer) begin NavigateItem(Self, ProjectId, FolderId, ItemId); frmItems.EditItemAtValue(ValueId); end);`
  - `frm_CommunityMain.dfm`: `miGoToValue` after `miGoTo`: `Caption = 'Go to Value...'`, `Tag = 32`, `ShortCut = 24647`, `OnClick = CommandClick`; icon: reuse an image from the main image collection only if one names a value or number, else no `ImageIndex`/`ImageName`. `CommandClick`: `32: TdlgGoToItem.Execute(gtValue);`. `frm_CommunityMain.pas` uses `unit_ElnLinkHandler` already (line 213).

- [ ] **Step 1: Implement** the Interfaces block.
- [ ] **Step 2: Build** `-Target CommunityDesktop` → success. Run `-Target DesktopRegressionTests -RunTests` → all pass.
- [ ] **Step 3: Manual check, owner present only** (no automated GUI runs while the owner is away). On the dev notebook copy under `D:/SoftwareStorage/_ELN/Dev/`: Ctrl+Shift+G with a Proc/Action value ID → dialog on Values with the row selected; a specimen value ID → `dlg_Item` on Values with the row selected; `eln://value/<id>` pasted into Go to Item → same; a signed item's value → message with value text and the signed reason; `abc` → `Value not found.`; add a value to a new specimen → it is saved.
- [ ] **Step 4: Ask the owner before committing.**

### Task 5: MCP `url` for stored values

**Files:**
- Modify: `ELN.MCPServer/unit_ToolHelpers.pas`, `unit_ToolsValues.pas`, `unit_ToolsNavigation.pas`, `unit_ToolsValueChecks.pas`, `unit_ToolsSeries.pas`, `unit_ToolsHypotheses.pas`
- Test: `ELN.Community.Tests/test_ValueSourceTools.pas`

**Interfaces:**
- Produces: `function MakeElnValueUrl(AValueId: Integer): string;` in the interface section of `unit_ToolHelpers.pas` next to `MakeElnItemUrl` → `'eln://value/' + IntToStr(AValueId)`.
- Add `url` directly after the value id key at these sites:

|Site|Tools|Id key|
|---|---|---|
|`StoredValueJSON`, `unit_ToolHelpers.pas:378`|add_value, add_values, add_derived_value, update_value, remove_value(s)|`id`|
|`HandleGetValues` rows, `unit_ToolsValues.pas:128`|get_values|`id`|
|`HandleQueryValues` rows, `unit_ToolsValues.pas:424`|query_values|`value_id`|
|`get_item` values rows, `unit_ToolsNavigation.pas:514`|get_item|`id`|
|`DriftRowJSON`, `unit_ToolsValueChecks.pas:154`|check_value_drift|`value_id`|
|`IssueRowJSON`, `unit_ToolsValueChecks.pas:255`|report_value_issues|`value_id`|
|`CellJSON` hits, `unit_ToolsSeries.pas:122`|get_series_table|`value_id`|
|run/link rows `:452`, evidence `:634`, `cite_evidence` `:946`, `unit_ToolsHypotheses.pas`|get_hypothesis, cite_evidence|`value_id` — only when the id is not null|

- Not changed (references, not value objects, or no id): `ValueSourceJSON` `inputs[].value_id`, drift `inputs[].value_id`, `dependent_derived_value_ids`, redacted evidence (`:648`), `correlate_values` rows, extracted key values. `ValueToJSON` (`unit_ToolsValues.pas:56`) has no caller; leave it and report it to the owner as dead code.
- Tool descriptions of `get_values`, `query_values`, `get_item`, `add_value`, `add_values` get this sentence (Pascal string text): `Each stored value includes a url field - an eln://value/N link that opens the value in the desktop ELN client when clicked in a markdown-rendering chat client.`

- [ ] **Step 1: Write the failing tests** in `test_ValueSourceTools.pas` (procedural style, registered with `RunTest` in `RunValueSourceTests`):
  - Add `'url'` to `GET_VALUES_FIELDS` and `QUERY_VALUES_FIELDS` (`:3171-3175`); grow the array bounds.
  - `TestValueObjectsCarryUrl`: `Id := CallId('add_value', ...)`; assert the `add_value` response `url` = `'eln://value/' + IntToStr(Id)`; same for the matching row of `get_values`, `query_values`, `get_item` (`values[]`), and `update_value`.
  - `TestEvidenceWithoutValueHasNoValueUrl`: cite an item (no value) on an Approved hypothesis with the helpers the existing hypothesis tests in this file use; in `get_hypothesis`, that evidence row has no `url` key; cite a value → its row `url` = `eln://value/<id>`.
- [ ] **Step 2: Run** `-Target AuthorizationTests -RunTests` → the new checks fail (`keeps the field url`).
- [ ] **Step 3: Implement** the Interfaces block.
- [ ] **Step 4: Run** `-Target AuthorizationTests -RunTests` → all pass. Build `-Target CommunityMCP` → success.
- [ ] **Step 5: Ask the owner before committing.**

### Task 6: Help pages

**Files:**
- Modify: `ELN.Desktop/Assets/Runtime/Help/Search.html`, `Shortcuts.html`, `Wiki.html`

- [ ] **Step 1: Edit.** `Search.html`: after section `go-to-a-known-item` (line 48-50), add `<h2 id="go-to-a-known-value">Go to a known value</h2>` with steps: **Navigate > Go to Value...**; enter a value ID or an `eln://value/N` URL (MCP answers give both); **OK** opens the item edit dialog on the **Values** tab with the value selected; when the item is signed, the notebook is read-only or you cannot edit the project, the value and the reason are shown instead; `Value not found.` for a missing value, a value of a deleted item, or a value in a project you cannot read. Line 15: mention Go to Value next to Go to Item. `Shortcuts.html`: row `Ctrl + Shift + G` → **Navigate → Go to Value...** after the Ctrl+G row. `Wiki.html` line 30: add an item saying a Markdown link to `eln://value/N` opens that value. Use ASD-STE100 style like the existing pages.
- [ ] **Step 2: Check** the three files open in the Help viewer with no broken layout (owner present) or, when the owner is away, that each edited file is well-formed (`<li>`/`<tr>` tags balanced) by reading it.
- [ ] **Step 3: Ask the owner before committing.**

### Final verification (after Task 6)

- [ ] `-Target DesktopRegressionTests -RunTests`, `-Target AuthorizationTests -RunTests`, `-Target CommunityDesktop`, `-Target CommunityMCP`: all green.
- [ ] Report to the owner: Commercial compile is not verified (needs a pin bump); Commercial menu item and value callback are a separate task; `ValueToJSON` is dead code.
