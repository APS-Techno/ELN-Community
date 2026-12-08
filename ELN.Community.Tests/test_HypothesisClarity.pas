unit test_HypothesisClarity;

interface

uses
  System.SysUtils, System.Generics.Collections, System.IOUtils,
  DUnitX.TestFramework, unit_Hypothesis, unit_HypothesisRules,
  unit_HypothesisModel, unit_LocalNotebook, unit_ValueType, unit_HypothesesVM,
  unit_User, unit_ItemTypes;

type
  [TestFixture]
  TTestHypothesisRules = class
  public
    [Test] procedure SelfReviewMakesRejectCommentOptional;
    [Test] procedure SelfReviewMakesReturnCommentOptional;
    [Test] procedure AbandonStillNeedsComment;
    [Test] procedure ConclusionFactsOrder;
    [Test] procedure NewRefusalNames;
  end;

  [TestFixture]
  TTestHypothesisQueries = class
  private
    FRoot: string;
    FNotebook: TLocalNotebook;
    FModel: THypothesisModel;
    FProjectId: Integer;
    FThickness: TValueType;
    procedure SetFolderLevel(AItemId: Integer);
    function NewProject(const ATitle: string): Integer;
    function NewItem(AProjectId, AParent: Integer; const ATitle: string): Integer;
    procedure SetDeleted(AItemId: Integer);
    function NewHypothesis(AProjectId: Integer; AStatus: THypothesisStatus;
      AAuthor, AKeyType: Integer): Integer;
    procedure Attach(AHypId, AItemId: Integer; ARole: THypothesisRunRole);
    procedure AddValue(AItemId: Integer; AValue: Double; APlanned: Boolean);
    function KeyValueOf(AHypId: Integer): TKeyValueSummary;
    function ForeignUserId: Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure RunItemIdsSkipsFinalHypotheses;
    [Test] procedure BadgeCountSkipsFinalHypotheses;
    [Test] procedure KeyValueReadsRunSubtree;
    [Test] procedure KeyValueSkipsPlannedAndDeleted;
    [Test] procedure KeyValueIgnoresReferences;
    [Test] procedure KeyValueCountsSharedDescendantOnce;
    [Test] procedure KeyValueWalksThroughFolderLevel;
    [Test] procedure KeyValueDeletedIntermediateHidesGrandchild;
    [Test] procedure KeyValueCrossesInChunkBoundary;
    [Test] procedure RunItemIdsCrossesInChunkBoundary;
    [Test] procedure GateReasonForForeignAuthor;
  end;

  [TestFixture]
  TTestHypothesisLabels = class
  public
    [Test] procedure CommunityAndCommercialLabels;
    [Test] procedure StatusCaptionSuffixes;
    [Test] procedure GateWordsInSelfReview;
    [Test] procedure WaitingTextPerMode;
    [Test] procedure FinalTextPerStatus;
  end;

  [TestFixture]
  TTestHypothesesVMClarity = class
  private
    FRoot: string;
    FNotebook: TLocalNotebook;
    FModel: THypothesisModel;
    FVM: THypothesesVM;
    FProjectId: Integer;
    FValueType: TValueType;
    function NewProject(const ATitle: string; AOwner: TUser): Integer;
    function NewItem(AProjectId, AParent: Integer; const ATitle: string): Integer;
    function NewHypothesis(AProjectId: Integer; AStatus: THypothesisStatus;
      AAuthor: Integer; const ATitle: string): Integer;
    procedure Attach(AHypId, AItemId: Integer; ARole: THypothesisRunRole);
    function AddValue(AItemId: Integer; AValue: Double;
      AKind: TValueSourceKind): Integer;
    function ForeignUser: TUser;
    function OpenVM(AProjectId, ASelectId: Integer): THypothesesVM;
    function ApprovedWithEvidence(const ATitle: string): Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure ConclusionMissingLists;
    [Test] procedure VMCloseSeals;
    [Test] procedure RunsHintPerState;
    [Test] procedure ForeignAuthorGetsReason;
    [Test] procedure ForeignApprovedGetsCloseReason;
    [Test] procedure ConclusionMissingEmptyOffApproved;
    [Test] procedure FinalHintsPerStatus;
    [Test] procedure ReturnedNoticeWording;
    [Test] procedure EvidencePickerAgreesWithModel;
    [Test] procedure EvidenceChoicesSkipPlanned;
    [Test] procedure ItemLinksLines;
    [Test] procedure MakeRunAtChangesRow;
    [Test] procedure RunEvidenceCountAndUnder;
    [Test] procedure KeyValueTextWithoutRunValues;
  end;

implementation

uses
  Aurelius.Engine.ObjectManager, unit_Item,
  unit_HypothesisRun, unit_HypothesisQueries, unit_ProjectModel,
  unit_ProjectAccessPolicy, unit_HypothesisLabels, Aurelius.Types.Nullable;

procedure TTestHypothesisRules.SelfReviewMakesRejectCommentOptional;
begin
  Assert.AreEqual(Ord(hrOk), Ord(CheckTransition(hsProposed, hsRejected,
    [haProposalApprover], THypFacts.Make(False, False, False, 0, True))));
  Assert.AreEqual(Ord(hrNeedsComment), Ord(CheckTransition(hsProposed, hsRejected,
    [haProposalApprover], THypFacts.Make(False, False, False, 0, False))));
end;

procedure TTestHypothesisRules.SelfReviewMakesReturnCommentOptional;
begin
  Assert.AreEqual(Ord(hrOk), Ord(CheckTransition(hsInReview, hsApproved,
    [haConclusionApprover], THypFacts.Make(False, False, False, 0, True))));
  Assert.AreEqual(Ord(hrNeedsComment), Ord(CheckTransition(hsInReview, hsApproved,
    [haConclusionApprover], THypFacts.Make(False, False, False, 0, False))));
end;

procedure TTestHypothesisRules.AbandonStillNeedsComment;
begin
  Assert.AreEqual(Ord(hrNeedsComment), Ord(CheckTransition(hsApproved, hsAbandoned,
    [haAuthor], THypFacts.Make(False, False, False, 0, True))));
end;

procedure TTestHypothesisRules.ConclusionFactsOrder;
begin
  Assert.AreEqual(Ord(hrNeedsConclusion),
    Ord(CheckConclusionFacts(THypFacts.Make(False, False, False, 0))));
  Assert.AreEqual(Ord(hrNeedsOutcome),
    Ord(CheckConclusionFacts(THypFacts.Make(False, True, False, 0))));
  Assert.AreEqual(Ord(hrNeedsEvidence),
    Ord(CheckConclusionFacts(THypFacts.Make(False, True, True, 0))));
  Assert.AreEqual(Ord(hrOk),
    Ord(CheckConclusionFacts(THypFacts.Make(False, True, True, 1))));
end;

procedure TTestHypothesisRules.NewRefusalNames;
begin
  Assert.AreEqual('planned_value', HypRefusalNames[hrPlannedValue]);
  Assert.AreEqual('not_citable', HypRefusalNames[hrNotCitable]);
  Assert.AreEqual('run_other_project', HypRefusalNames[hrRunOtherProject]);
end;

const
  Password = 'Synthetic-Hypothesis-Queries-Only!';

procedure TTestHypothesisQueries.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath,
    'ELN-HypQueries-' + TGUID.NewGuid.ToString);
  FNotebook := TLocalNotebook.CreateNew(TPath.Combine(FRoot, 'notebook.sqlite'),
    TPath.Combine(FRoot, 'files'), 'Synthetic', 'Scientist', Password);
  FModel := THypothesisModel.Create(FNotebook.Manager, FNotebook.AccessPolicy);
  FProjectId := NewProject('Hypothesis queries');
  FThickness := TValueType.Create;
  FThickness.Symbol := 'TH';
  FThickness.Title := 'Thickness';
  FThickness.Units := 'nm';
  FThickness.CreatedDate := Now;
  FNotebook.Manager.Save(FThickness);
  FNotebook.Manager.Flush;
end;

procedure TTestHypothesisQueries.TearDown;
begin
  FreeAndNil(FModel);
  FreeAndNil(FNotebook);
  if TDirectory.Exists(FRoot) then
    TDirectory.Delete(FRoot, True);
end;

function TTestHypothesisQueries.NewProject(const ATitle: string): Integer;
var
  Projects: TProjectsModel;
begin
  Projects := TProjectsModel.Create(FNotebook.Manager, FNotebook.AccessPolicy);
  try
    Projects.AssignUser(FNotebook.Principal);
    Result := Projects.AddProject(ATitle, '', FNotebook.Principal).Id;
  finally
    Projects.Free;
  end;
end;

function TTestHypothesisQueries.NewItem(AProjectId, AParent: Integer;
  const ATitle: string): Integer;
var
  Item: TItem;
begin
  Item := TItem.Create;
  Item.Title := ATitle;
  Item.ProjectID := AProjectId;
  Item.Parent := AParent;
  Item.Type_ := TItemType.Measurement;
  Item.Level := TItemLevel.Item;
  Item.CreatedBy := FNotebook.Principal.Id;
  Item.CreatedDate := Now;
  FNotebook.Manager.Save(Item);
  FNotebook.Manager.Flush;
  Result := Item.Id;
end;

procedure TTestHypothesisQueries.SetDeleted(AItemId: Integer);
var
  Item: TItem;
begin
  Item := FNotebook.Manager.Find<TItem>(AItemId);
  Item.IsDeleted := True;
  Item.DeletedDate := Now;
  FNotebook.Manager.Flush;
end;

function TTestHypothesisQueries.NewHypothesis(AProjectId: Integer;
  AStatus: THypothesisStatus; AAuthor, AKeyType: Integer): Integer;
var
  H: THypothesis;
begin
  H := THypothesis.Create;
  H.ProjectId := AProjectId;
  H.Title := 'Synthetic';
  H.Status := AStatus;
  H.CreatedBy := AAuthor;
  H.CreatedDate := Now;
  if AKeyType <> 0 then
    H.KeyValueTypeId := AKeyType;
  FNotebook.Manager.Save(H);
  FNotebook.Manager.Flush;
  Result := H.Id;
end;

procedure TTestHypothesisQueries.Attach(AHypId, AItemId: Integer;
  ARole: THypothesisRunRole);
var
  R: THypothesisRun;
begin
  R := THypothesisRun.Create;
  R.HypothesisId := AHypId;
  R.ItemId := AItemId;
  R.Role := ARole;
  R.AddedBy := FNotebook.Principal.Id;
  R.AddedDate := Now;
  FNotebook.Manager.Save(R);
  FNotebook.Manager.Flush;
end;

procedure TTestHypothesisQueries.AddValue(AItemId: Integer; AValue: Double;
  APlanned: Boolean);
var
  V: unit_Item.TValue;
begin
  V := unit_Item.TValue.Create;
  V.Item := FNotebook.Manager.Find<TItem>(AItemId);
  V.ValueType := FThickness;
  V.RecType := TEST_RESULT;
  V.Value := AValue;
  V.CreatedDate := Now;
  if APlanned then
    V.SourceKind := vskPlanned;
  FNotebook.Manager.Save(V);
  FNotebook.Manager.Flush;
end;

function TTestHypothesisQueries.KeyValueOf(AHypId: Integer): TKeyValueSummary;
begin
  Result := FModel.Get(FNotebook.Principal, AHypId).Summary.KeyValue;
end;

function TTestHypothesisQueries.ForeignUserId: Integer;
var
  U: TUser;
begin
  U := TUser.Create;
  U.Username := 'synthetic-foreign';
  U.Password := Password;
  U.FirstName := 'Foreign';
  U.LastName := 'Scientist';
  U.Role := dbAdmin;
  U.CreatedDate := Now;
  FNotebook.Manager.Save(U);
  FNotebook.Manager.Flush;
  Result := U.Id;
end;

procedure TTestHypothesisQueries.RunItemIdsSkipsFinalHypotheses;
var
  Live, Accepted, Abandoned, Both: Integer;
  Found: TDictionary<Integer, Boolean>;
begin
  Live := NewItem(FProjectId, 0, 'Live');
  Accepted := NewItem(FProjectId, 0, 'Accepted');
  Abandoned := NewItem(FProjectId, 0, 'Abandoned');
  Both := NewItem(FProjectId, 0, 'Both');
  Attach(NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 0), Live, hrrRun);
  Attach(NewHypothesis(FProjectId, hsAccepted, FNotebook.Principal.Id, 0), Accepted, hrrRun);
  Attach(NewHypothesis(FProjectId, hsAbandoned, FNotebook.Principal.Id, 0), Abandoned, hrrRun);
  Attach(NewHypothesis(FProjectId, hsAccepted, FNotebook.Principal.Id, 0), Both, hrrRun);
  Attach(NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 0), Both, hrrRun);
  Found := RunItemIds(FNotebook.Manager, [Live, Accepted, Abandoned, Both]);
  try
    Assert.IsTrue(Found.ContainsKey(Live), 'approved run');
    Assert.IsFalse(Found.ContainsKey(Accepted), 'accepted run');
    Assert.IsFalse(Found.ContainsKey(Abandoned), 'abandoned run');
    Assert.IsTrue(Found.ContainsKey(Both), 'one live run row is enough');
  finally
    Found.Free;
  end;
end;

procedure TTestHypothesisQueries.BadgeCountSkipsFinalHypotheses;
var
  Other: Integer;
  Badges: TDictionary<Integer, THypProjectBadge>;
  B: THypProjectBadge;
begin
  Other := NewProject('Only accepted');
  NewHypothesis(FProjectId, hsProposed, FNotebook.Principal.Id, 0);
  NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 0);
  NewHypothesis(FProjectId, hsAccepted, FNotebook.Principal.Id, 0);
  NewHypothesis(FProjectId, hsRejected, FNotebook.Principal.Id, 0);
  NewHypothesis(Other, hsAccepted, FNotebook.Principal.Id, 0);
  Badges := HypothesisBadges(FNotebook.Manager, FNotebook.Principal,
    FNotebook.AccessPolicy);
  try
    Assert.IsTrue(Badges.TryGetValue(FProjectId, B));
    Assert.AreEqual(2, B.Count);
    Assert.IsFalse(Badges.ContainsKey(Other), 'only final hypotheses: no badge');
  finally
    Badges.Free;
  end;
end;

procedure TTestHypothesisQueries.KeyValueReadsRunSubtree;
var
  Run, Child, Grand: Integer;
  Hyp: Integer;
  K: TKeyValueSummary;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Child := NewItem(FProjectId, Run, 'Child');
  Grand := NewItem(FProjectId, Child, 'Grandchild');
  AddValue(Child, 10, False);
  AddValue(Grand, 20, False);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrRun);
  K := KeyValueOf(Hyp);
  Assert.AreEqual(2, K.N);
  Assert.AreEqual(15.0, K.Mean, 1e-9);
end;

procedure TTestHypothesisQueries.KeyValueSkipsPlannedAndDeleted;
var
  Run, Child, Gone: Integer;
  Hyp: Integer;
  K: TKeyValueSummary;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Child := NewItem(FProjectId, Run, 'Child');
  Gone := NewItem(FProjectId, Run, 'Gone');
  AddValue(Child, 10, False);
  AddValue(Child, 20, False);
  AddValue(Child, 100, True);
  AddValue(Gone, 50, False);
  SetDeleted(Gone);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrRun);
  K := KeyValueOf(Hyp);
  Assert.AreEqual(2, K.N);
  Assert.AreEqual(15.0, K.Mean, 1e-9);
end;

procedure TTestHypothesisQueries.KeyValueIgnoresReferences;
var
  Run, Child, Hyp: Integer;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Child := NewItem(FProjectId, Run, 'Child');
  AddValue(Child, 10, False);
  AddValue(Child, 20, False);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrReference);
  Assert.AreEqual(0, KeyValueOf(Hyp).N);
end;

procedure TTestHypothesisQueries.SetFolderLevel(AItemId: Integer);
begin
  FNotebook.Manager.Find<TItem>(AItemId).Level := TItemLevel.Folder;
  FNotebook.Manager.Flush;
end;

procedure TTestHypothesisQueries.KeyValueCountsSharedDescendantOnce;
var
  Parent, Child, Hyp, Other: Integer;
  K: TKeyValueSummary;
begin
  Parent := NewItem(FProjectId, 0, 'Parent');
  Child := NewItem(FProjectId, Parent, 'Child');
  AddValue(Child, 10, False);
  AddValue(Child, 20, False);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Parent, hrrRun);
  Attach(Hyp, Child, hrrRun);
  K := KeyValueOf(Hyp);
  Assert.AreEqual(2, K.N);
  Assert.AreEqual(15.0, K.Mean, 1e-9);
  Other := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Other, Parent, hrrRun);
  Assert.AreEqual(2, KeyValueOf(Other).N);
end;

procedure TTestHypothesisQueries.KeyValueWalksThroughFolderLevel;
var
  Run, Folder, Leaf, Hyp: Integer;
  K: TKeyValueSummary;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Folder := NewItem(FProjectId, Run, 'Folder');
  SetFolderLevel(Folder);
  Leaf := NewItem(FProjectId, Folder, 'Leaf');
  AddValue(Folder, 30, False);
  AddValue(Leaf, 10, False);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrRun);
  K := KeyValueOf(Hyp);
  Assert.AreEqual(2, K.N);
  Assert.AreEqual(20.0, K.Mean, 1e-9);
end;

procedure TTestHypothesisQueries.KeyValueDeletedIntermediateHidesGrandchild;
var
  Run, Mid, Leaf, Hyp: Integer;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Mid := NewItem(FProjectId, Run, 'Mid');
  Leaf := NewItem(FProjectId, Mid, 'Leaf');
  AddValue(Leaf, 10, False);
  SetDeleted(Mid);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrRun);
  Assert.AreEqual(0, KeyValueOf(Hyp).N);
end;

procedure TTestHypothesisQueries.KeyValueCrossesInChunkBoundary;
var
  Run, I, Hyp: Integer;
  K: TKeyValueSummary;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  for I := 1 to 501 do
    AddValue(NewItem(FProjectId, Run, 'Kid'), 10, False);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, FThickness.Id);
  Attach(Hyp, Run, hrrRun);
  K := KeyValueOf(Hyp);
  Assert.AreEqual(501, K.N);
  Assert.AreEqual(10.0, K.Mean, 1e-9);
end;

procedure TTestHypothesisQueries.RunItemIdsCrossesInChunkBoundary;
var
  Ids: TArray<Integer>;
  I, Hyp: Integer;
  Found: TDictionary<Integer, Boolean>;
begin
  SetLength(Ids, 501);
  Hyp := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 0);
  for I := 0 to 500 do
  begin
    Ids[I] := NewItem(FProjectId, 0, 'Item');
    Attach(Hyp, Ids[I], hrrRun);
  end;
  Found := RunItemIds(FNotebook.Manager, Ids);
  try
    Assert.IsTrue(Found.Count = 501, 'all 501 items are run items');
  finally
    Found.Free;
  end;
end;

procedure TTestHypothesisQueries.GateReasonForForeignAuthor;
var
  Gates: TGateEligibility;
  Foreign, Own: THypothesis;
begin
  Foreign := FNotebook.Manager.Find<THypothesis>(
    NewHypothesis(FProjectId, hsProposed, ForeignUserId, 0));
  Own := FNotebook.Manager.Find<THypothesis>(
    NewHypothesis(FProjectId, hsProposed, FNotebook.Principal.Id, 0));
  Gates := FNotebook.AccessPolicy.CreateGateEligibility(FNotebook.Manager,
    FNotebook.Principal);
  try
    Assert.AreEqual(
      'Only the active local scientist can review their own hypothesis in an active owned project.',
      THypothesisModel.GateReasonFor(Gates, Foreign));
    Assert.AreEqual('', THypothesisModel.GateReasonFor(Gates, Own));
  finally
    Gates.Free;
  end;
end;

const
  MIDDOT = #$00B7;

procedure TTestHypothesisLabels.CommunityAndCommercialLabels;
begin
  Assert.AreEqual('Draft', HypStatusLabel(hsProposed, True));
  Assert.AreEqual('Open', HypStatusLabel(hsApproved, True));
  Assert.AreEqual('Open ' + MIDDOT + ' conclusion ready', HypStatusLabel(hsInReview, True));
  Assert.AreEqual('Closed', HypStatusLabel(hsAccepted, True));
  Assert.AreEqual('Discarded', HypStatusLabel(hsRejected, True));
  Assert.AreEqual('Abandoned', HypStatusLabel(hsAbandoned, True));
  Assert.AreEqual('Proposed', HypStatusLabel(hsProposed, False));
  Assert.AreEqual('Approved', HypStatusLabel(hsApproved, False));
  Assert.AreEqual('In review', HypStatusLabel(hsInReview, False));
  Assert.AreEqual('Accepted', HypStatusLabel(hsAccepted, False));
  Assert.AreEqual('Rejected', HypStatusLabel(hsRejected, False));
  Assert.AreEqual('Abandoned', HypStatusLabel(hsAbandoned, False));
end;

procedure TTestHypothesisLabels.StatusCaptionSuffixes;
var
  S: THypothesisSummary;
begin
  S := Default(THypothesisSummary);
  S.Status := hsApproved;
  S.Derived := hdsToMake;
  Assert.AreEqual('Open ' + MIDDOT + ' no runs yet', THypothesesVM.StatusCaption(S, True));
  Assert.AreEqual('Approved ' + MIDDOT + ' no runs yet', THypothesesVM.StatusCaption(S, False));
  S.Derived := hdsWaitingForMeasurement;
  Assert.AreEqual('Open ' + MIDDOT + ' no evidence yet', THypothesesVM.StatusCaption(S, True));
  Assert.AreEqual('Approved ' + MIDDOT + ' no evidence yet', THypothesesVM.StatusCaption(S, False));
  S.Derived := hdsReadyToConclude;
  Assert.AreEqual('Open ' + MIDDOT + ' evidence in', THypothesesVM.StatusCaption(S, True));
  Assert.AreEqual('Approved ' + MIDDOT + ' evidence in', THypothesesVM.StatusCaption(S, False));
  Assert.AreEqual('Approved ' + MIDDOT + ' evidence in', THypothesesVM.StatusCaption(S));
  S.Derived := hdsNone;
  Assert.AreEqual('Open', THypothesesVM.StatusCaption(S, True));
  S := Default(THypothesisSummary);
  S.Status := hsAccepted;
  S.HasOutcome := True;
  S.Outcome := hoRefuted;
  Assert.AreEqual('Closed ' + MIDDOT + ' Refuted', THypothesesVM.StatusCaption(S, True));
  Assert.AreEqual('Accepted', THypothesesVM.StatusCaption(S, False));
end;

procedure TTestHypothesisLabels.GateWordsInSelfReview;
begin
  Assert.AreEqual('Start', THypothesesVM.GateCaption(hsProposed, hsApproved, True));
  Assert.AreEqual('Discard', THypothesesVM.GateCaption(hsProposed, hsRejected, True));
  Assert.AreEqual('Close', THypothesesVM.GateCaption(hsInReview, hsAccepted, True));
  Assert.AreEqual('Edit conclusion', THypothesesVM.GateCaption(hsInReview, hsApproved, True));
  Assert.IsFalse(THypothesesVM.CommentRequired(hsProposed, hsApproved, True));
  Assert.IsFalse(THypothesesVM.CommentRequired(hsProposed, hsRejected, True));
  Assert.IsFalse(THypothesesVM.CommentRequired(hsInReview, hsAccepted, True));
  Assert.IsFalse(THypothesesVM.CommentRequired(hsInReview, hsApproved, True));
  Assert.IsTrue(THypothesesVM.CommentRequired(hsProposed, hsRejected, False));
  Assert.IsTrue(THypothesesVM.CommentRequired(hsInReview, hsApproved, False));
  Assert.AreEqual('Reject', THypothesesVM.GateCaption(hsProposed, hsRejected, False));
  Assert.AreEqual('Drops the draft. A reason is optional.',
    THypothesesVM.GateHelp(hsProposed, hsRejected, True));
  Assert.AreEqual('Closes it. A reason is required.',
    THypothesesVM.GateHelp(hsProposed, hsRejected, False));
  Assert.AreEqual('closed it', THypothesesVM.HistorySentence(hsInReview, hsAccepted, True));
  Assert.AreEqual('accepted the conclusion',
    THypothesesVM.HistorySentence(hsInReview, hsAccepted, False));
end;

procedure TTestHypothesisLabels.WaitingTextPerMode;
begin
  Assert.AreEqual('Start it when the statement is ready.',
    THypothesesVM.WaitingText(hsProposed, True));
  Assert.AreEqual('Waiting for an approver.', THypothesesVM.WaitingText(hsProposed, False));
  Assert.AreEqual('Closed. To continue, propose a follow-up.',
    THypothesesVM.WaitingText(hsAccepted, True));
  Assert.AreEqual('Closed. To continue, propose a follow-up.',
    THypothesesVM.WaitingText(hsAccepted, False));
end;

procedure TTestHypothesisLabels.FinalTextPerStatus;
begin
  Assert.AreEqual('', THypothesesVM.WaitingText(hsRejected, True));
  Assert.AreEqual('', THypothesesVM.WaitingText(hsRejected, False));
  Assert.AreEqual('', THypothesesVM.WaitingText(hsAbandoned, True));
  Assert.AreEqual('', THypothesesVM.WaitingText(hsAbandoned, False));
  Assert.AreEqual('Discarded.', THypothesesVM.FinalText(hsRejected, True));
  Assert.AreEqual('Rejected.', THypothesesVM.FinalText(hsRejected, False));
  Assert.AreEqual('Abandoned.', THypothesesVM.FinalText(hsAbandoned, True));
  Assert.AreEqual('Abandoned.', THypothesesVM.FinalText(hsAbandoned, False));
end;

procedure TTestHypothesesVMClarity.Setup;
begin
  FRoot := TPath.Combine(TPath.GetTempPath,
    'ELN-HypVMClarity-' + TGUID.NewGuid.ToString);
  FNotebook := TLocalNotebook.CreateNew(TPath.Combine(FRoot, 'notebook.sqlite'),
    TPath.Combine(FRoot, 'files'), 'Synthetic', 'Scientist', Password);
  FModel := THypothesisModel.Create(FNotebook.Manager, FNotebook.AccessPolicy);
  FProjectId := NewProject('Hypothesis VM', FNotebook.Principal);
  FValueType := TValueType.Create;
  FValueType.Symbol := 'TH';
  FValueType.Title := 'Thickness';
  FValueType.Units := 'nm';
  FValueType.CreatedDate := Now;
  FNotebook.Manager.Save(FValueType);
  FNotebook.Manager.Flush;
end;

procedure TTestHypothesesVMClarity.TearDown;
begin
  FreeAndNil(FVM);
  FreeAndNil(FModel);
  FreeAndNil(FNotebook);
  if TDirectory.Exists(FRoot) then
    TDirectory.Delete(FRoot, True);
end;

function TTestHypothesesVMClarity.NewProject(const ATitle: string;
  AOwner: TUser): Integer;
var
  Projects: TProjectsModel;
begin
  Projects := TProjectsModel.Create(FNotebook.Manager, FNotebook.AccessPolicy);
  try
    Projects.AssignUser(FNotebook.Principal);
    Result := Projects.AddProject(ATitle, '', AOwner).Id;
  finally
    Projects.Free;
  end;
end;

function TTestHypothesesVMClarity.NewItem(AProjectId, AParent: Integer;
  const ATitle: string): Integer;
var
  Item: TItem;
begin
  Item := TItem.Create;
  Item.Title := ATitle;
  Item.ProjectID := AProjectId;
  Item.Parent := AParent;
  Item.Type_ := TItemType.Measurement;
  Item.Level := TItemLevel.Item;
  Item.CreatedBy := FNotebook.Principal.Id;
  Item.CreatedDate := Now;
  FNotebook.Manager.Save(Item);
  FNotebook.Manager.Flush;
  Result := Item.Id;
end;

function TTestHypothesesVMClarity.NewHypothesis(AProjectId: Integer;
  AStatus: THypothesisStatus; AAuthor: Integer; const ATitle: string): Integer;
var
  H: THypothesis;
begin
  H := THypothesis.Create;
  H.ProjectId := AProjectId;
  H.Title := ATitle;
  H.Status := AStatus;
  H.CreatedBy := AAuthor;
  H.CreatedDate := Now;
  FNotebook.Manager.Save(H);
  FNotebook.Manager.Flush;
  Result := H.Id;
end;

procedure TTestHypothesesVMClarity.Attach(AHypId, AItemId: Integer;
  ARole: THypothesisRunRole);
var
  R: THypothesisRun;
begin
  R := THypothesisRun.Create;
  R.HypothesisId := AHypId;
  R.ItemId := AItemId;
  R.Role := ARole;
  R.AddedBy := FNotebook.Principal.Id;
  R.AddedDate := Now;
  FNotebook.Manager.Save(R);
  FNotebook.Manager.Flush;
end;

function TTestHypothesesVMClarity.AddValue(AItemId: Integer; AValue: Double;
  AKind: TValueSourceKind): Integer;
var
  V: unit_Item.TValue;
begin
  V := unit_Item.TValue.Create;
  V.Item := FNotebook.Manager.Find<TItem>(AItemId);
  V.ValueType := FValueType;
  V.RecType := TEST_RESULT;
  V.Value := AValue;
  V.CreatedDate := Now;
  V.SourceKind := AKind;
  FNotebook.Manager.Save(V);
  FNotebook.Manager.Flush;
  Result := V.Id;
end;

function TTestHypothesesVMClarity.ForeignUser: TUser;
begin
  Result := TUser.Create;
  Result.Username := 'synthetic-foreign';
  Result.Password := Password;
  Result.FirstName := 'Foreign';
  Result.LastName := 'Scientist';
  Result.Role := dbAdmin;
  Result.CreatedDate := Now;
  FNotebook.Manager.Save(Result);
  FNotebook.Manager.Flush;
end;

function TTestHypothesesVMClarity.OpenVM(AProjectId,
  ASelectId: Integer): THypothesesVM;
begin
  FreeAndNil(FVM);
  FVM := THypothesesVM.Create(FNotebook.Manager, FNotebook.Principal,
    FNotebook.AccessPolicy);
  FVM.OpenProject(AProjectId, ASelectId);
  Result := FVM;
end;

function TTestHypothesesVMClarity.ApprovedWithEvidence(const ATitle: string): Integer;
var
  Run, Child, ValueId: Integer;
begin
  Run := NewItem(FProjectId, 0, 'Run of ' + ATitle);
  Child := NewItem(FProjectId, Run, 'Child of ' + ATitle);
  ValueId := AddValue(Child, 10, vskManual);
  Result := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, ATitle);
  Attach(Result, Run, hrrRun);
  FModel.CiteEvidence(FNotebook.Principal, Result, Child, 0, ValueId, '');
end;

procedure TTestHypothesesVMClarity.ConclusionMissingLists;
var
  Bare, Full: Integer;
begin
  Bare := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Bare');
  Full := ApprovedWithEvidence('Full');
  OpenVM(FProjectId, Bare);
  Assert.AreEqual('Needs: a conclusion, an outcome, at least one evidence',
    FVM.ConclusionMissing('', False));
  Assert.AreEqual('Needs: an outcome, at least one evidence',
    FVM.ConclusionMissing('x', False));
  OpenVM(FProjectId, Full);
  Assert.AreEqual('', FVM.ConclusionMissing('x', True));
  Assert.AreEqual('Needs: an outcome', FVM.ConclusionMissing('x', False));
  Assert.AreEqual('Needs: a conclusion', FVM.ConclusionMissing('  ', True));
end;

procedure TTestHypothesesVMClarity.VMCloseSeals;
var
  Id: Integer;
begin
  Id := ApprovedWithEvidence('Close me');
  OpenVM(FProjectId, Id);
  Assert.IsTrue(FVM.SelfReview);
  Assert.IsTrue(FVM.CanClose);
  Assert.IsTrue(FVM.Close('x', hoSupported).Ok);
  Assert.AreEqual(Ord(hsAccepted), Ord(FModel.Get(FNotebook.Principal, Id).Summary.Status));
  Assert.AreEqual(Ord(hsAccepted), Ord(FVM.Detail.Summary.Status));
  Assert.AreEqual(Ord(hssIntact), Ord(FVM.SealState));
  Assert.IsFalse(FVM.CanClose);
end;

procedure TTestHypothesesVMClarity.RunsHintPerState;
var
  Draft, Open, Closed: Integer;
begin
  Draft := NewHypothesis(FProjectId, hsProposed, FNotebook.Principal.Id, 'Draft');
  Open := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Open');
  Closed := NewHypothesis(FProjectId, hsAccepted, FNotebook.Principal.Id, 'Closed');
  OpenVM(FProjectId, Draft);
  Assert.AreEqual('Before Start you can attach references only. Runs and evidence come after Start.',
    FVM.RunsHint);
  Assert.AreEqual('Before Start you can attach references only. Runs and evidence come after Start.',
    FVM.EvidenceHint);
  FVM.Select(Open);
  Assert.AreEqual('', FVM.RunsHint);
  Assert.AreEqual('', FVM.EvidenceHint);
  FVM.Select(Closed);
  Assert.AreEqual('Closed. To continue, propose a follow-up.', FVM.RunsHint);
  Assert.AreEqual('Only open work can be abandoned.', FVM.AbandonHint);
  Assert.AreEqual('Only a draft can be edited; propose a follow-up instead.', FVM.EditHint);
end;

procedure TTestHypothesesVMClarity.ForeignAuthorGetsReason;
var
  Foreign: TUser;
  Id: Integer;
begin
  Foreign := ForeignUser;
  Id := NewHypothesis(FProjectId, hsProposed, Foreign.Id, 'Foreign');
  OpenVM(FProjectId, Id);
  Assert.IsTrue(Length(FVM.GateTargets) = 0);
  Assert.AreEqual(
    'Only the active local scientist can review their own hypothesis in an active owned project.',
    FVM.GateBlockedReason);
end;

procedure TTestHypothesesVMClarity.ForeignApprovedGetsCloseReason;
var
  Foreign: TUser;
  Id, Own: Integer;
begin
  Foreign := ForeignUser;
  Id := NewHypothesis(FProjectId, hsApproved, Foreign.Id, 'Foreign open');
  Own := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Own open');
  OpenVM(FProjectId, Id);
  Assert.IsTrue(FVM.SelfReview);
  Assert.IsFalse(FVM.CanClose);
  Assert.AreEqual(
    'Only the active local scientist can review their own hypothesis in an active owned project.',
    FVM.CloseBlockedReason);
  Assert.AreEqual('', FVM.ConclusionMissing('', False));
  FVM.Select(Own);
  Assert.IsTrue(FVM.CanClose);
  Assert.AreEqual('', FVM.CloseBlockedReason);
end;

procedure TTestHypothesesVMClarity.ConclusionMissingEmptyOffApproved;
var
  Draft, Closed: Integer;
begin
  Draft := NewHypothesis(FProjectId, hsProposed, FNotebook.Principal.Id, 'Draft');
  Closed := NewHypothesis(FProjectId, hsAccepted, FNotebook.Principal.Id, 'Closed');
  OpenVM(FProjectId, Draft);
  Assert.AreEqual('', FVM.ConclusionMissing('', False));
  FVM.Select(Closed);
  Assert.AreEqual('', FVM.ConclusionMissing('', False));
end;

procedure TTestHypothesesVMClarity.FinalHintsPerStatus;
var
  Discarded, Abandoned: Integer;
begin
  Discarded := NewHypothesis(FProjectId, hsRejected, FNotebook.Principal.Id, 'Discarded');
  Abandoned := NewHypothesis(FProjectId, hsAbandoned, FNotebook.Principal.Id, 'Abandoned');
  OpenVM(FProjectId, Discarded);
  Assert.AreEqual('Discarded.', FVM.RunsHint);
  Assert.AreEqual('Discarded.', FVM.EvidenceHint);
  FVM.Select(Abandoned);
  Assert.AreEqual('Abandoned.', FVM.RunsHint);
  Assert.AreEqual('Abandoned.', FVM.EvidenceHint);
end;

procedure TTestHypothesesVMClarity.ReturnedNoticeWording;
var
  H: THypothesisHistoryView;
begin
  H := Default(THypothesisHistoryView);
  H.ChangedDate := Now;
  Assert.IsTrue(THypothesesVM.ReturnedNotice(H, 'Ann', Now, True)
    .StartsWith('Conclusion reopened on '));
  Assert.IsTrue(THypothesesVM.ReturnedNotice(H, 'Ann', Now, True).EndsWith(' by Ann'));
  Assert.IsTrue(THypothesesVM.ReturnedNotice(H, 'Ann', Now, False)
    .StartsWith('Returned for more work on '));
end;

procedure TTestHypothesesVMClarity.EvidencePickerAgreesWithModel;
var
  Run, Child, Ref, RefChild, Other, Id: Integer;
  Sources: TArray<TEvidenceSource>;
  S: TEvidenceSource;
begin
  Run := NewItem(FProjectId, 0, 'Run');
  Child := NewItem(FProjectId, Run, 'Child');
  NewItem(FProjectId, Child, 'Grandchild');
  Ref := NewItem(FProjectId, 0, 'Ref');
  RefChild := NewItem(FProjectId, Ref, 'RefChild');
  Other := NewItem(FProjectId, 0, 'Unrelated');
  Id := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Picker');
  Attach(Id, Run, hrrRun);
  Attach(Id, Ref, hrrReference);
  OpenVM(FProjectId, Id);
  Sources := FVM.EvidenceSources;
  Assert.IsTrue(Length(Sources) >= 5, 'run and reference subtrees are offered');
  for S in Sources do
  begin
    Assert.AreNotEqual(0, FModel.AttachedRootOf(Id, S.ItemId), S.Caption);
    Assert.AreNotEqual(Other, S.ItemId);
  end;
  Assert.AreEqual(0, FModel.AttachedRootOf(Id, Other));
  Assert.AreEqual(Ref, FModel.AttachedRootOf(Id, RefChild));
end;

procedure TTestHypothesesVMClarity.EvidenceChoicesSkipPlanned;
var
  Item, ManualId: Integer;
  Choices: TArray<TEvidenceChoice>;
  C: TEvidenceChoice;
  Count: Integer;
begin
  Item := NewItem(FProjectId, 0, 'Measured');
  ManualId := AddValue(Item, 1, vskManual);
  AddValue(Item, 2, vskPlanned);
  OpenVM(FProjectId, 0);
  Choices := FVM.EvidenceChoicesFor(Item);
  Count := 0;
  for C in Choices do
    if C.Kind = eckValue then
    begin
      Inc(Count);
      Assert.AreEqual(ManualId, C.ValueId);
    end;
  Assert.AreEqual(1, Count);
end;

procedure TTestHypothesesVMClarity.ItemLinksLines;
var
  Run2, X, ValueId, A, B, Foreign, HF: Integer;
  H: THypothesis;
  Lines: TArray<THypItemLinkLine>;
begin
  Run2 := NewItem(FProjectId, 0, 'Run two');
  X := NewItem(FProjectId, Run2, 'Shared');
  ValueId := AddValue(X, 5, vskManual);
  A := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Alpha');
  Attach(A, X, hrrRun);
  B := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Beta');
  Attach(B, Run2, hrrRun);
  FModel.CiteEvidence(FNotebook.Principal, B, X, 0, ValueId, '');
  H := FNotebook.Manager.Find<THypothesis>(B);
  H.Status := hsAccepted;
  H.Outcome := hoSupported;
  FNotebook.Manager.Flush;
  Foreign := NewProject('Foreign project', ForeignUser);
  HF := NewHypothesis(Foreign, hsApproved, FNotebook.Principal.Id, 'Hidden');
  Attach(HF, X, hrrRun);
  Lines := THypothesesVM.ItemHypothesisLinks(FNotebook.Manager,
    FNotebook.Principal, FNotebook.AccessPolicy, X);
  Assert.IsTrue(Length(Lines) = 2);
  Assert.AreEqual(Format('Run of #%d Alpha (Open)', [A]), Lines[0].Text);
  Assert.AreEqual(A, Lines[0].HypothesisId);
  Assert.AreEqual(FProjectId, Lines[0].ProjectId);
  Assert.AreEqual(Format('Evidence for #%d Beta (Closed %s Supported)', [B, MIDDOT]),
    Lines[1].Text);
end;

procedure TTestHypothesesVMClarity.MakeRunAtChangesRow;
var
  Item, Id: Integer;
begin
  Item := NewItem(FProjectId, 0, 'Referenced');
  Id := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Make run');
  Attach(Id, Item, hrrReference);
  OpenVM(FProjectId, Id);
  Assert.IsTrue(FVM.CanMakeRunAt(0));
  Assert.IsFalse(FVM.CanMakeRunAt(1));
  Assert.IsTrue(FVM.MakeRunAt(0).Ok);
  Assert.AreEqual(Ord(hrrRun), Ord(FVM.Detail.Runs[0].Role));
  Assert.IsFalse(FVM.CanMakeRunAt(0));
end;

procedure TTestHypothesesVMClarity.RunEvidenceCountAndUnder;
var
  Run, Child, Grand, ValueId, Id: Integer;
begin
  Run := NewItem(FProjectId, 0, 'The run');
  Child := NewItem(FProjectId, Run, 'Child');
  Grand := NewItem(FProjectId, Child, 'Grandchild');
  ValueId := AddValue(Grand, 3, vskManual);
  Id := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Counts');
  Attach(Id, Run, hrrRun);
  FModel.CiteEvidence(FNotebook.Principal, Id, Grand, 0, ValueId, '');
  OpenVM(FProjectId, Id);
  Assert.AreEqual(1, FVM.RunEvidenceCount(0));
  Assert.AreEqual('The run', FVM.EvidenceUnderCaption(0));
end;

procedure TTestHypothesesVMClarity.KeyValueTextWithoutRunValues;
var
  Id: Integer;
begin
  Id := NewHypothesis(FProjectId, hsApproved, FNotebook.Principal.Id, 'Keyed');
  FNotebook.Manager.Find<THypothesis>(Id).KeyValueTypeId := FValueType.Id;
  FNotebook.Manager.Flush;
  OpenVM(FProjectId, Id);
  Assert.AreEqual('Thickness: no values on the runs yet',
    FVM.KeyValueText(FVM.Nodes[FVM.IndexOfId(Id)]));
end;

initialization
  TDUnitX.RegisterTestFixture(TTestHypothesisRules);
  TDUnitX.RegisterTestFixture(TTestHypothesisQueries);
  TDUnitX.RegisterTestFixture(TTestHypothesisLabels);
  TDUnitX.RegisterTestFixture(TTestHypothesesVMClarity);

end.
