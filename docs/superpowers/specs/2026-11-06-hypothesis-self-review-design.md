# Design: Hypotheses without approval gates in Community, and clear hypothesis UX

_Date: 2026-11-06. Status: DRAFT, waiting for owner approval._

## 1. Intent

A hypothesis records what the scientist expects before the work, links the runs and the evidence, and seals the conclusion. This is useful for a single researcher.

The approval gates are not useful in Community. `TLocalGateEligibility.CanPassGate` (`ELN.Community/unit_LocalProjectAccessPolicy.pas:288-296`) lets the author pass every gate. Approve, Reject, Accept and Return are therefore extra clicks, not a review. Most of the friction in the current UI comes from these gates: three names for one status, rules that apply only "after approval", self-approval that the UI does not state, and a "returned" state that shows as "Not started".

The owner chose: keep hypotheses in Community, remove the gates there (self-review mode), and fix the rest of the friction list in the same work. Commercial keeps its gates and gets the shared fixes.

## 2. Goals

1. Community flow: **Draft → Open → Closed**, plus Discarded and Abandoned. No approver words anywhere in Community.
2. One name for each status in each product, used in every place that shows a status.
3. Each disabled or refused hypothesis action shows its reason before the click.
4. The rules (references only in a draft, runs and evidence only when open, runs in the same project, follow-up instead of edit after close) show where they apply.
5. From an item, the user sees which hypotheses use it and opens them.
6. Defects fixed in both products: Planned values as evidence, the key-value scope, the model-side evidence rule, the `HYP` badge on closed hypotheses, the Accept gate that does not check stored facts, the late same-project refusal.

## 3. Non-goals

- Changes to Commercial approval rules, roles or the Commercial Web UI.
- Schema changes. Statuses, outcomes and history rows stay as they are. No notebook format change.
- New MCP tools, and changes to MCP field names or status names in JSON.
- The series–hypothesis link (series phase 3).
- The Mastering ELN textbook. Its "testing hypotheses" chapter is in a separate repository and needs a separate update after this work.

## 4. Anti-goals (failure even if it works)

- MCP can start, close, discard or seal a hypothesis, directly or through another tool.
- An existing seal changes, or a sealed hypothesis no longer verifies.
- A Community user sees "approve", "approver", "waiting for you" or "your decision" for their own hypothesis.
- Commercial loses a gate, or a Commercial user passes a gate that the team policy refuses.
- Existing hypotheses in a Community notebook (including InReview and returned ones) become unreachable or stuck.

## 5. Approaches considered

|Approach|Summary|Result|
|---|---|---|
|A. Remove hypotheses from Community|Hide the view, the menu and the MCP tools.|Rejected. Breaks the textbook, existing notebook data and the assistant workflow.|
|B. Keep hypotheses, no gates in Community|Self-review mode in the shared model. Draft → Open → Closed. Commercial unchanged except shared fixes.|**Chosen** by the owner.|
|C. Keep all steps, fix only wording|Same Approve/Accept steps with clearer text.|Rejected. The extra steps stay, and they are the main source of friction.|

## 6. Self-review mode (model)

### 6.1 The switch

- Add `function SelfReview: Boolean; virtual;` to `TGateEligibility` (`ELN.Model/unit_ProjectAccessPolicy.pas:20-32`). The base returns `False`.
- `TLocalGateEligibility` overrides it and returns `True`.
- The method is virtual, not abstract. Commercial `TTeamGateEligibility` therefore needs no change at the next pin bump and keeps `False`.
- `IProjectAccessPolicy` does not change. Code that needs the mode creates the eligibility through `CreateGateEligibility`, as `THypothesesVM` does now for `PolicyInvalid` (`unit_HypothesesVM.pas:467`).
- No product or edition flag is added. The mode comes only from the injected policy.
- `TLocalGateEligibility.CanPassGate` does not change. Only the active local principal passes a gate, and only for their own hypothesis in a writable project (`unit_LocalProjectAccessPolicy.pas:292-295`). For any other hypothesis, Start, Discard, Close and Edit conclusion are disabled and show the existing reason text.

### 6.2 Status mapping

Stored statuses do not change. In self-review mode:

|Stored status|Community label|Meaning|
|---|---|---|
|Proposed|Draft|You can edit it and attach references.|
|Approved|Open|You attach runs, cite evidence and write the conclusion.|
|InReview|Open · conclusion ready|An assistant submitted a conclusion through MCP, or an older notebook has one waiting. You close it or edit it.|
|Accepted|Closed · Supported / Refuted / Inconclusive|Sealed.|
|Rejected|Discarded|A draft that you dropped.|
|Abandoned|Abandoned|Open work that you stopped, with a reason.|

### 6.3 Actions in self-review mode

|Action|From|Model call|Comment|
|---|---|---|---|
|Start|Draft|existing gate `Transition(… hsApproved …)`|none|
|Discard|Draft|existing gate `Transition(… hsRejected …)`|optional (today required)|
|Close with conclusion|Open|new `THypothesisGateModel.Close` (6.4)|none|
|Close|Open · conclusion ready|existing gate `Transition(… hsAccepted …)` (Accept)|none|
|Edit conclusion|Open · conclusion ready|existing gate `Transition(… hsApproved …)` (return)|optional (today required)|
|Abandon|Open|existing `Abandon`|required (unchanged)|

`CheckTransition` (`ELN.Model/unit_HypothesisRules.pas:95-144`) gets the self-review fact through `THypFacts`. With self-review, the comment is optional for Proposed → Rejected and InReview → Approved. Every other rule stays.

### 6.4 `Close`

New public method on `THypothesisGateModel`:

`procedure Close(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer; const AConclusion: string; AOutcome: THypothesisOutcome);`

- Refused unless the eligibility reports `SelfReview` and `CanPassGate(hgAcceptConclusions)` passes.
- Only from Approved. A hypothesis in InReview closes through the existing Accept transition (6.3).
- In one transaction: check the version (`CheckVersion`), run `CheckTransition` for Approved → InReview with the given conclusion and outcome and the stored evidence count, and with the actors from `ActorsFor` (`unit_HypothesisModel.pas:405-410`). Then store conclusion and outcome, write the history row Approved → InReview, run `CheckTransition` for InReview → Accepted with the same actors, set Accepted, compute the seal with `ComputeHypothesisHash` exactly as `DoGate` does, write the history row InReview → Accepted, and record the audit. In self-review the author has all actor roles, so no rule is bypassed. Two history rows keep the stored data the same as in Commercial.
- The seal input and order must be the same as for the separate Submit and Accept path. A test compares the two hashes.
- `THypothesisGateModel` is not reachable from MCP today. Keep it so. Do not add an MCP tool for `Close`.

### 6.5 What MCP sees

- No change to tool names, fields or JSON status names. `submit_conclusion` in Community still moves a hypothesis to InReview, which the desktop shows as "Open · conclusion ready".
- `APPROVAL_HINT` (`ELN.MCPServer/unit_ToolsHypotheses.pas:15-16`) gets neutral words that are true in both products. Example: "Starting work on a proposal and accepting a conclusion are human steps in the ELN desktop or web app; no MCP tool can do either."
- `MCP.html` and `Hypotheses.html` give the Community label for each JSON status name.

## 7. Status names (both products)

- Labels come from one VM function that takes the self-review mode. Every place uses it: list status column, detail status line, attach dialog (`dlg_HypothesisPick.pas:83-84`), tree colour settings (`unit_TreeAppearance.pas:61-66`), dashboard, help.
- Commercial labels are the plain status names: Proposed, Approved, In review, Accepted, Rejected, Abandoned. The "who acts next" text stays in the waiting line (`WaitingText`), not in the status name.
- The progress suffix for an open hypothesis stays ("· no evidence yet", "· evidence in"), after the new base label.
- An Approved hypothesis after a return shows "· returned" in the status line in Commercial, in addition to the existing notice. In Community the return is "Edit conclusion", so no extra suffix.
- Model exceptions and MCP keep the enum names. These are API text, not UI labels.

## 8. Reasons and visible rules

### 8.1 Disabled actions

- Every hypothesis button that can be disabled (Start, Discard, Close, Submit, Cite, Attach, Detach, Edit, Abandon, gate buttons) shows its reason in a hint and in the hint label of its tab (`lblRunsHint`, `lblEvidenceHint`, a new hint on the Conclusion tab, the toolbar hint for Edit and Abandon).
- The reason text comes from the model rules (`RefusalText`) where a code exists. New codes are added for rules that today raise free text (for example the same-project rule).
- Submit / Close with conclusion: the button stays disabled until conclusion, outcome and at least one evidence are present. The Conclusion tab lists what is missing ("Needs: outcome, 1 evidence").
- Commercial gate panel: when the user cannot pass the gate, show the reason from `CanPassGate`. Today `AllowedGateTargetsFor` drops it (`unit_HypothesisModel.pas:431-437`).

### 8.2 Rules shown where they apply

|Rule|Where it shows|
|---|---|
|Draft: references only|Runs tab hint and Evidence tab hint on a draft: "Runs and evidence come after Start." (Commercial: "after approval".)|
|Run must be in the hypothesis's project|Attach dialog: the Run choice is disabled for an item in another project, with the reason, before the click. The Hypotheses view "Attach selected" does the same.|
|Closed: no edits|Status line: "Closed. To continue, propose a follow-up." next to the existing New child button.|
|Self-review (Community)|Help only: "In Community you are the only reviewer." The UI shows no gate panel, so it needs no line about self-approval.|

## 9. Runs, references and evidence

- Model rule for evidence (`CiteEvidence`, `unit_HypothesisModel.pas:799-850`): the item must be in the set the evidence picker offers today (`EvidenceSources`, `unit_HypothesesVM.pas:942-1081`: the attached items of the Runs tab and their live, readable descendants). Move this set into one model function that the VM picker and `CiteEvidence` both use. MCP `cite_evidence` then gets the same rule. The rule applies only when a citation is made. Existing citations are not checked again, are not migrated and do not block Accept.
- A Planned value (`TValue.EffectiveSourceKind = vskPlanned`) cannot be cited. The picker does not list it (`EvidenceChoicesFor`), and `CiteEvidence` refuses it with its own refusal code.
- Accept and Close refuse while a cited value is still Planned at that time. Accept also checks the stored conclusion, outcome and evidence count, not the hard-coded facts in `DoGate` (`THypFacts.Make(…, True, True, 1)`). An InReview hypothesis that fails these checks is not stuck: Return (Commercial) or Edit conclusion (Community) takes it back to Approved, where the user fixes it. Hypotheses that are already Accepted are final; nothing is checked again and their seals do not change.
- Evidence tab: a new column names the run that the evidence item belongs to (the item itself or its nearest attached ancestor).
- Runs tab: each row shows its evidence count.
- A Reference row on an Open hypothesis gets "Make run" when the item is in the same project. A new model method changes the role in one transaction, with the same checks as `AttachRun` (Approved, same project, writer) and the same audit as an attach. This removes the dead end of "New hypothesis from this item", which attaches the item as a Reference (`ProposeFromItem`, `unit_HypothesesVM.pas:1395-1420`).

## 10. Item side

- Item detail (`frame_ItemTree.pas` `DisplayItemInfo`, `:2313`) gets a "Hypotheses" part after the values: one line for each link from `LinksForItems` (`unit_HypothesisQueries.pas:245`), for example "Run of #12 Sputter power (Open)", "Evidence for #9 … (Closed · Supported)". Only hypotheses in projects the user can read. Each line opens the hypothesis through the existing `OnOpenHypotheses` event.
- `HYP` tree badge: only for a Run link to a hypothesis that is not final. Final means `FinalStatuses` (`unit_HypothesisRules.pas:32`: Rejected, Accepted, Abandoned). `RunItemIds` gets the status filter (`unit_HypothesisQueries.pas:205-244`).

## 11. Counts and lists

|Place|Today|After|
|---|---|---|
|Project badge `HYP n`|all hypotheses, any status|hypotheses not in `FinalStatuses`|
|Project badge colour|plum when a gate waits for the user|Commercial: unchanged. Community: always teal. The VM decides from `SelfReview`; the query layer does not change.|
|Dashboard "Waiting for You"|Proposed and InReview the user can pass|Commercial: unchanged. Community: hidden. The dashboard decides from `SelfReview`; the query layer does not change.|
|Attach dialog|Approved, plus own Proposed|Unchanged set, with a header line that says why: "Open hypotheses, and your drafts (as reference)".|

## 12. Key value

- `THypListFacts.KeyValueOver` (`unit_HypothesisModel.pas:1363-1397`) reads only values on the run item itself. Results are on measurements under specimens (Deposition → Specimen → Measurement), so the key value is often "no values yet". After the change: values on Run items and their live descendants, without Planned values.
- When there is no value, the text is "no values on the runs yet", and a click opens the Runs tab.

## 13. Constraints

- Shared code: `ELN.Model`, `ELN.Desktop` and `ELN.MCPServer` are also built by Commercial through its `Community/` pin. Every change must compile and keep behaviour for `TTeamGateEligibility` with `SelfReview = False`.
- Seals: the seal computation and its inputs do not change. Existing seals verify after the change.
- MCP never reaches `THypothesisGateModel` (AGENTS: human gates stay outside MCP reach, including indirect linkage).
- No schema change. No notebook format change.
- `frame_ItemTree.pas` has a UTF-8 BOM. `frame_Hypotheses.pas` has no BOM. Keep encodings and CRLF.
- Comments in code are not allowed by default; a comment must prove its right to exist.

## 14. Calls made by the designer (owner to check)

- `SelfReview` is virtual with a `False` default, not abstract, so Commercial needs no code at the pin bump.
- Discard and Edit conclusion take an optional comment in Community. Abandon keeps its required reason, because it records why work stopped.
- Commercial status labels become the plain status names. Community labels are Draft, Open, Open · conclusion ready, Closed · outcome, Discarded, Abandoned.
- Close writes two history rows, so the stored data matches Commercial.
- The `HYP` badge and the project count show only hypotheses that are not final.
- The evidence rule moves into the model, so MCP gets it too.
- The local gate rule stays: in Community you close only your own hypotheses. A hypothesis by another principal shows disabled buttons with the existing reason.
- The new evidence and Planned-value rules apply only to new citations and to future Accept and Close. Old citations and sealed hypotheses are not checked again.

## 15. Left to the builder

- Control layout of the new hints, the item-detail "Hypotheses" part and the Evidence column.
- New `THypRefusal` codes and their texts.
- How the frame swaps the gate panel for the Start, Discard and Close buttons in Community.
- Test placement: model and gate tests in `LocalGateTests.dpr` (`GateTests`), MCP tests where `test_ValueSourceTools.pas` covers the hypothesis tools. Required tests: `Close` from Approved and from InReview; the seal hash of `Close` equals the hash of Submit + Accept; refusal of `Close` without `SelfReview`; optional comments only in self-review; Planned value refused for cite and for Accept; evidence outside runs refused through MCP; `HYP` badge and project count without final hypotheses; key value from a run's descendants without Planned values.
- Help: `Hypotheses.html` (Community flow, labels, the JSON status names), `MCP.html`, `Items.html` (item-side links).
