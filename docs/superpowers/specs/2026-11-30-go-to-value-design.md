# Go to Value: design

Date: 2026-11-30. Repository: APS-ELN-Community. Status: draft, waits for owner approval.

## Intent

MCP answers give value IDs (`value_id`). The owner must open such a value in the desktop in one step. The target view is the item edit dialog, **Values** tab, with that value selected. The value number, source and Go to file button are visible there, and the owner can edit the value.

## Goals

1. A **Navigate > Go to Value...** command next to **Go to Item...**. It accepts a value ID (`123`) or a value link (`eln://value/123`).
2. A new link kind `eln://value/N`. It works everywhere an `eln://` link works now: Go to Value, Go to Item (a pasted link), Markdown links, the command line and `WM_COPYDATA`.
3. MCP answers give `"url": "eln://value/N"` for each stored value, next to the value ID.
4. Item-level records get a real **Values** tab in their edit dialog, with the same functions as the tab in the Proc/Action dialog. `dlg_Item` offers the types Specimen, Model, Wiki and Other and always saves `Level := TItemLevel.Item` (`dlg_Item.pas:105,137`); `TreeDblClick` sends every Item-level record to `ShowItemDialog` (`frame_ItemTree.pas:3130`).

## Non-goals

- No `[[value:N]]` wiki syntax. A Markdown link to `eln://value/N` is sufficient.
- No change to the inline value text in the item details panel.
- No Commercial change in this work. Commercial pins Community; Commercial wiring needs a separate, authorized pin bump (see Constraints).
- No new MCP tool. Only a new `url` field in existing answers.

## Anti-goals

- A plain number in **Go to Item** must stay an item ID. Go to Item must not guess that a number is a value ID.
- A value link must not open a value that the user cannot read. The value link refuses a missing value, a value whose owner item is missing or deleted (same check as `FindItemById`), and a value whose owner item is in a project for which `Model.Access.CanRead(Model.Manager, Model.User, ProjectId)` is False (`IProjectAccessPolicy.CanRead`, `ELN.Model/unit_ProjectAccessPolicy.pas:41`). All three give "Value not found.". Owner decision (2026-11-30, option A): item and specimen links keep their current rule (no project check); do not change them in this work.
- The navigation must not open an edit dialog that the user cannot use (signed item, read-only notebook, no edit right).

## Current state

- `ELN.Desktop/Units/unit_ElnLinkHandler.pas` parses `eln://<kind>/<ref>` and knows `item` and `specimen`. It calls `TItemNavigationProc(ProjectID, FolderID, ItemID)`, which the host installs with `InstallElnLinkHandler` (`ELN.Community.Desktop/frm_CommunityMain.pas:492`).
- `ELN.Desktop/Dialogs/dlg_GoToItem.pas/.dfm` changes a bare input to `eln://item/<input>`, calls `ElnLinkHandler.HandleLink`, shows "Item not found." on failure and keeps a 10-entry history in `TNotebookSettings.GoToItemHistory`. Menu command tag 21, shortcut Ctrl+G (`frm_CommunityMain.dfm:483-487`).
- Only `ELN.Desktop/Dialogs/Items/dlg_Action.pas` (Proc and Action levels) has a **Values** tab (`tsValues`, `lvValues`, Add/Edit/Delete, source label, Go to file). Its logic is in `ELN.Model/ViewModels/unit_ActionDialogVM.pas` (`AddValue`, `DeleteValue`, `ValueEdited`, `ValueRows`). In edit mode, value changes are saved at once through `TItemModel`, not on dialog Save. In new mode they stay on the unsaved item and `TframeItemTree.SaveNewItemValues` saves them.
- `ELN.Desktop/Dialogs/Items/dlg_Item.pas` (Item level) has title, type, description and properties only. MCP `add_value` accepts items of every level, so Item-level records can already hold values that the desktop cannot edit.
- `TframeItemTree.TreeDblClick` (`frame_ItemTree.pas:3093`) opens the edit dialog. It stops for a read-only notebook and for no edit right, and it shows the signature view for a signed item.
- MCP makes item links with `MakeElnItemUrl` (`ELN.MCPServer/unit_ToolHelpers.pas:64`). Value rows are written in several tool units (`unit_ToolHelpers`, `unit_ToolsValues`, `unit_ToolsValueEdit`, `unit_ToolsValueChecks`, `unit_ToolsNavigation`, `unit_ToolsSeries`, `unit_ToolsWrite`, `unit_ToolsFiles`) and in hypothesis evidence.

## Approaches

1. **Separate Go to Value command, plus link kind, plus MCP links. Chosen by the owner.** A plain value ID from an MCP answer works without editing, and an agent answer can give a link that opens the value directly.
2. One box for both (Go to Item accepts value links). Rejected: a plain `123` stays an item ID, so a pasted `value_id` goes to the wrong record.
3. Separate command and link kind without MCP links. Rejected by the owner: the IDs come mostly from MCP answers, so a link in the answer removes the copy step.

## Design

### Link kind `eln://value/N`

- `TElnLinkHandler.HandleLink` accepts kind `value` with a positive integer reference.
- Resolution: find the `TValue` by ID; refuse it under the three rules in Anti-goals. Otherwise `HandleLink` returns False.
- Add a second callback type `TValueNavigationProc = reference to procedure(ProjectID, FolderID, ItemID, ValueID: Integer)` and an overload `InstallElnLinkHandler(ANavigate, ANavigateValue)`. Keep the current one-argument `InstallElnLinkHandler` with the same behavior, so that Commercial still compiles after a pin bump. When no value callback is installed, a value link navigates to the owner item only.
- Commercial calls only the one-argument `InstallElnLinkHandler` (`APS-ELN-Commercial/ELN.Desktop/Forms/frm_Main.pas:2112`) and does not call `ShowItemDialog` or `ShowActionDialog` directly. Ctrl+Shift+G is also free in Commercial. (Checked 2026-11-30.)

### Go to Value dialog

- Reuse the `dlg_GoToItem` form with a mode (item or value). No second copy of the form.
- Value mode: caption "Go to value...", prompt "Enter a value ID or eln:// URL:", bare input becomes `eln://value/<input>`, error "Value not found.", history in a new `TNotebookSettings.GoToValueHistory` (key `GoToValueHistory`, 10 entries).
- Menu: **Navigate > Go to Value...** directly below **Go to Item...**, shortcut Ctrl+Shift+G (free now), new command tag, its own icon if the Go to Item icon set has a fitting image; else no icon.

### Landing on the value

The host's value callback does these steps in order:

1. Navigate to the owner item exactly as Go to Item does (`NavigateItem`).
2. Call a new public `TframeItemTree` method, for example `EditItemAtValue(ValueId)`. It uses the same checks as `TreeDblClick`. Extract the `ntItem` branch of `TreeDblClick` into one shared method so that both paths use the same rules; do not copy it.
3. If the dialog can open: open `ShowActionDialog` (Proc/Action) or `ShowItemDialog` (Item) in edit mode with the **Values** tab active and the row of that value selected and scrolled into view. After the dialog closes, the tree refreshes as it does after a double-click edit, and Go to file still works.
4. If the dialog cannot open (signed item, read-only notebook, no edit right): the owner item stays selected, and a message shows the value text (type, number with units, tolerance) and the reason, for example "This item is signed. Values of a signed item cannot be edited."

### Values tab for Item-level records

- Move the Values tab (list, Add/Edit/Delete, source label, Go to file) out of `dlg_Action` into one shared TFrame defined in a DFM, and use it in `dlg_Action` and `dlg_Item`. Move the value logic out of `TActionDialogVM` into one shared view model that both dialogs use. Do not keep two copies of the value code.
- `dlg_Item` gets a page control with **Values (n)** and **Properties (n)** tabs, the same layout as `dlg_Action`.
- Same behavior as `dlg_Action` in both modes: edit mode saves value changes at once; new mode keeps them on the unsaved item, and the new-item path calls `SaveNewItemValues` for Item-level records too.
- Go to file from `dlg_Item` works the same way as from `dlg_Action` (the dialog returns a file ID and the tree calls `GoToFile`).

### MCP `url` for values

- Add `MakeElnValueUrl(ValueId)` next to `MakeElnItemUrl`, result `eln://value/<id>`.
- Every MCP response object that stands for one stored value and carries its ID also gets `"url"`. This includes the read tools, the write tools (`add_value`, `add_values`, `add_derived_value`, `update_value`), value checks (drift, issues), series rows that give a value ID, and hypothesis evidence that cites a value. Extracted-but-not-stored key values (no ID) get no `url`.
- Update tool descriptions that list the fields, in the same words as the item `url` description.
- Update tests that check exact key lists (for example `ELN.Community.Tests/test_ValueSourceTools.pas` near line 3172).

### Help

Update `ELN.Desktop/Assets/Runtime/Help/Search.html` (new Go to Value steps), `Shortcuts.html` (Ctrl+Shift+G), `Wiki.html` (value links) and the MCP help page if it lists `url`. The README release entry is written only at release time.

## Constraints

- Delphi VCL: controls in DFM only, no runtime-created controls. Register new units in the `.dpk`/`.dproj` of each package that uses them.
- Shared code lives in Community `ELN.Desktop` and `ELN.MCPServer`. Commercial uses `dlg_GoToItem`, `InstallElnLinkHandler` and the MCP tool units through its pinned `Community/`. After this work, Commercial must still compile with no change; Commercial's own menu item and value callback are a later, separately authorized task.
- No commit, push or pin bump without the owner's approval for that step.
- Tests use synthetic SQLite fixtures only.

## Left to the builder

- Exact names of the new frame, view model, method and command tag.
- The exact text of the fallback messages, inside the rules above.
- How to pass the initial value ID into `ShowActionDialog` and `ShowItemDialog` (new parameter or overload), as long as current callers do not change behavior.
- Which test units get the new tests: link resolution (found, deleted owner item, missing value, bad reference), value-mode URL building, the shared values view model, and the MCP `url` field.
