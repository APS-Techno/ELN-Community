unit test_GoToValue;

interface

uses
  System.Generics.Collections, DUnitX.TestFramework,
  Aurelius.Engine.ObjectManager, Aurelius.Criteria.Base,
  unit_LocalNotebook, unit_Item, unit_Project, unit_User, unit_Hypothesis,
  unit_ProjectAccessPolicy, unit_ItemValuesVM, unit_ItemTreeVM;

type
  TReadSwitchPolicy = class(TInterfacedObject, IProjectAccessPolicy)
  private
    FInner: IProjectAccessPolicy;
  public
    DenyReadProjectId: Integer;
    DenyWrite: Boolean;
    DenyCreateProjects: Boolean;
    constructor Create(const AInner: IProjectAccessPolicy);
    function CheckWrite(AManager: TObjectManager; AUser: TUser;
      AProjectId: Integer): TProjectWriteVerdict;
    function CanWrite(AManager: TObjectManager; AUser: TUser;
      AProjectId: Integer): Boolean;
    function CanRead(AManager: TObjectManager; AUser: TUser;
      AProjectId: Integer): Boolean;
    function RemoveProject(AManager: TObjectManager; AUser: TUser;
      AProject: TProject): Boolean;
    function CanPassGate(AManager: TObjectManager; AUser: TUser;
      AHypothesis: THypothesis; AGate: THypothesisGate;
      out AReason: string): Boolean;
    function CreateGateEligibility(AManager: TObjectManager;
      AUser: TUser): TGateEligibility;
    function ProjectList(AManager: TObjectManager; AUser: TUser): TList<TProject>;
    function GetProjectAccess(AManager: TObjectManager; AUser: TUser;
      AProjectId: Integer): TProjectAccess;
    function ProjectDataSetCriteria(AManager: TObjectManager;
      AUser: TUser): TCriteria<TProject>;
    function VisibleProjectIds(AManager: TObjectManager;
      AUser: TUser): TDictionary<Integer, Boolean>;
    function CanReviewProtocol(AManager: TObjectManager; AUser: TUser;
      AProjectId, AAuthorId: Integer): Boolean;
    function CanBrowseAllProjects(AManager: TObjectManager; AUser: TUser): Boolean;
    function CanCreateProjects(AManager: TObjectManager; AUser: TUser): Boolean;
    function CanCreateTags(AManager: TObjectManager; AUser: TUser): Boolean;
    function CanEditReferenceData(AManager: TObjectManager; AUser: TUser): Boolean;
  end;

  TNavCall = record
    Count: Integer;
    ProjectId: Integer;
    FolderId: Integer;
    ItemId: Integer;
    ValueId: Integer;
  end;

  TGoToValueFixture = class
  protected
    FRoot: string;
    FNotebook: TLocalNotebook;
    FPolicy: TReadSwitchPolicy;
    FPolicyRef: IProjectAccessPolicy;
    FProject: TProject;
    FItem: TItem;
    FValueId: Integer;
    function AddStoredValue(AItem: TItem; AValue, ATol: Double): Integer;
  public
    procedure Setup; virtual;
    procedure TearDown; virtual;
  end;

  [TestFixture]
  TGoToValueLinkTests = class(TGoToValueFixture)
  private
    FItemCalls: TNavCall;
    FValueCalls: TNavCall;
    procedure InstallBoth;
    procedure InstallItemOnly;
  public
    [Setup] procedure Setup; override;
    [TearDown] procedure TearDown; override;
    [Test] procedure TestBuildGoToUrl;
    [Test] procedure TestValueLinkCallsValueCallback;
    [Test] procedure TestValueLinkWithoutValueCallbackNavigatesToOwner;
    [Test] procedure TestValueOfDeletedItemIsRefused;
    [Test] procedure TestValueOfUnreadableProjectIsRefused;
    [Test] procedure TestBadValueReferencesAreRefused;
    [Test] procedure TestItemLinksKeepCurrentRule;
    [Test] procedure TestPendingValueUrlReachesValueCallback;
  end;

  [TestFixture]
  TItemValuesVMTests = class(TGoToValueFixture)
  private
    FVM: TItemValuesVM;
    FTreeVM: TItemTreeVM;
  public
    [Setup] procedure Setup; override;
    [TearDown] procedure TearDown; override;
    [Test] procedure TestIndexOfValue;
    [Test] procedure TestNewModeValuesMoveToTarget;
    [Test] procedure TestValueSummaryShowsTolerance;
    [Test] procedure TestEditBlockAllowsWritableItem;
    [Test] procedure TestEditBlockNoWrite;
    [Test] procedure TestEditBlockReadOnly;
    [Test] procedure TestEditBlockSigned;
    [Test] procedure TestValueAddedElsewhereIsStaleUntilEvicted;
  end;

implementation

uses
  System.SysUtils, System.IOUtils,
  unit_ItemTypes, unit_ValueType, unit_ValueSource, unit_DataModel,
  unit_ELNPluginCore, unit_ElnLinkHandler;

const
  Password = 'Synthetic-Go-To-Value-Only!';

constructor TReadSwitchPolicy.Create(const AInner: IProjectAccessPolicy);
begin
  inherited Create;
  FInner := AInner;
end;

function TReadSwitchPolicy.CheckWrite(AManager: TObjectManager; AUser: TUser;
  AProjectId: Integer): TProjectWriteVerdict;
begin
  Result := FInner.CheckWrite(AManager, AUser, AProjectId);
end;

function TReadSwitchPolicy.CanWrite(AManager: TObjectManager; AUser: TUser;
  AProjectId: Integer): Boolean;
begin
  Result := not DenyWrite and FInner.CanWrite(AManager, AUser, AProjectId);
end;

function TReadSwitchPolicy.CanRead(AManager: TObjectManager; AUser: TUser;
  AProjectId: Integer): Boolean;
begin
  Result := (AProjectId <> DenyReadProjectId) and
    FInner.CanRead(AManager, AUser, AProjectId);
end;

function TReadSwitchPolicy.RemoveProject(AManager: TObjectManager; AUser: TUser;
  AProject: TProject): Boolean;
begin
  Result := FInner.RemoveProject(AManager, AUser, AProject);
end;

function TReadSwitchPolicy.CanPassGate(AManager: TObjectManager; AUser: TUser;
  AHypothesis: THypothesis; AGate: THypothesisGate; out AReason: string): Boolean;
begin
  Result := FInner.CanPassGate(AManager, AUser, AHypothesis, AGate, AReason);
end;

function TReadSwitchPolicy.CreateGateEligibility(AManager: TObjectManager;
  AUser: TUser): TGateEligibility;
begin
  Result := FInner.CreateGateEligibility(AManager, AUser);
end;

function TReadSwitchPolicy.ProjectList(AManager: TObjectManager;
  AUser: TUser): TList<TProject>;
begin
  Result := FInner.ProjectList(AManager, AUser);
end;

function TReadSwitchPolicy.GetProjectAccess(AManager: TObjectManager;
  AUser: TUser; AProjectId: Integer): TProjectAccess;
begin
  Result := FInner.GetProjectAccess(AManager, AUser, AProjectId);
end;

function TReadSwitchPolicy.ProjectDataSetCriteria(AManager: TObjectManager;
  AUser: TUser): TCriteria<TProject>;
begin
  Result := FInner.ProjectDataSetCriteria(AManager, AUser);
end;

function TReadSwitchPolicy.VisibleProjectIds(AManager: TObjectManager;
  AUser: TUser): TDictionary<Integer, Boolean>;
begin
  Result := FInner.VisibleProjectIds(AManager, AUser);
end;

function TReadSwitchPolicy.CanReviewProtocol(AManager: TObjectManager;
  AUser: TUser; AProjectId, AAuthorId: Integer): Boolean;
begin
  Result := FInner.CanReviewProtocol(AManager, AUser, AProjectId, AAuthorId);
end;

function TReadSwitchPolicy.CanBrowseAllProjects(AManager: TObjectManager;
  AUser: TUser): Boolean;
begin
  Result := FInner.CanBrowseAllProjects(AManager, AUser);
end;

function TReadSwitchPolicy.CanCreateProjects(AManager: TObjectManager;
  AUser: TUser): Boolean;
begin
  Result := not DenyCreateProjects and FInner.CanCreateProjects(AManager, AUser);
end;

function TReadSwitchPolicy.CanCreateTags(AManager: TObjectManager;
  AUser: TUser): Boolean;
begin
  Result := FInner.CanCreateTags(AManager, AUser);
end;

function TReadSwitchPolicy.CanEditReferenceData(AManager: TObjectManager;
  AUser: TUser): Boolean;
begin
  Result := FInner.CanEditReferenceData(AManager, AUser);
end;

procedure TGoToValueFixture.Setup;
var
  Id: TGUID;
  Detached: TItem;
begin
  Assert.IsNull(Model, 'Fixture must not replace a live desktop model');
  CreateGUID(Id);
  FRoot := TPath.Combine(TPath.GetTempPath, 'ELN-GoToValue-' + GUIDToString(Id));
  ForceDirectories(FRoot);
  FNotebook := TLocalNotebook.CreateNew(TPath.Combine(FRoot, 'notebook.sqlite'),
    TPath.Combine(FRoot, 'files'), 'Synthetic', 'Scientist', Password);
  FPolicy := TReadSwitchPolicy.Create(FNotebook.AccessPolicy);
  FPolicyRef := FPolicy;
  Model := TDataModel.Create(FNotebook.Connection, FNotebook.Principal.Id,
    FPolicyRef, FNotebook.Storage);
  FProject := Model.Projects.AddProject('Synthetic project', '', Model.User);
  Model.Items.AssignProject(FProject.Id, 0);
  Detached := Model.Items.AddItem(TItemType.Other, 'Synthetic procedure',
    TItemLevel.Proc, 0, '', nil, nil, Model.User.Id);
  FItem := Model.Manager.Find<TItem>(Detached.Id);
  Detached.Free;
  FValueId := AddStoredValue(FItem, 5e-9, 0);
end;

procedure TGoToValueFixture.TearDown;
begin
  FreeAndNil(Model);
  FPolicyRef := nil;
  FNotebook.Free;
  if (FRoot <> '') and TDirectory.Exists(FRoot) then
    TDirectory.Delete(FRoot, True);
end;

function TGoToValueFixture.AddStoredValue(AItem: TItem; AValue, ATol: Double): Integer;
var
  VT: TValueType;
begin
  VT := Model.ValueTypes.FindByTitleUnits('Synthetic thickness', 'm');
  if VT = nil then
  begin
    Model.ValueTypes.AddType('d', 'Synthetic thickness', 'm', 0);
    VT := Model.ValueTypes.FindByTitleUnits('Synthetic thickness', 'm');
  end;
  Model.Items.AddValue(VT, EXP_CONDITION, AValue, Model.User.Id, AItem, ATol,
    'synthetic', TValueSourceInfo.Manual);
  Result := AItem.Values[AItem.Values.Count - 1].Id;
end;

procedure TGoToValueLinkTests.Setup;
begin
  inherited;
  FItemCalls := Default(TNavCall);
  FValueCalls := Default(TNavCall);
  InstallBoth;
end;

procedure TGoToValueLinkTests.TearDown;
begin
  UninstallElnLinkHandler;
  PendingElnUrl := '';
  inherited;
end;

procedure TGoToValueLinkTests.InstallBoth;
begin
  InstallElnLinkHandler(
    procedure(ProjectId, FolderId, ItemId: Integer)
    begin
      Inc(FItemCalls.Count);
      FItemCalls.ProjectId := ProjectId;
      FItemCalls.FolderId := FolderId;
      FItemCalls.ItemId := ItemId;
    end,
    procedure(ProjectId, FolderId, ItemId, ValueId: Integer)
    begin
      Inc(FValueCalls.Count);
      FValueCalls.ProjectId := ProjectId;
      FValueCalls.FolderId := FolderId;
      FValueCalls.ItemId := ItemId;
      FValueCalls.ValueId := ValueId;
    end);
end;

procedure TGoToValueLinkTests.InstallItemOnly;
begin
  InstallElnLinkHandler(
    procedure(ProjectId, FolderId, ItemId: Integer)
    begin
      Inc(FItemCalls.Count);
      FItemCalls.ProjectId := ProjectId;
      FItemCalls.FolderId := FolderId;
      FItemCalls.ItemId := ItemId;
    end);
end;

function ValueUrl(AValueId: Integer): string;
begin
  Result := 'eln://value/' + IntToStr(AValueId);
end;

procedure TGoToValueLinkTests.TestBuildGoToUrl;
begin
  Assert.AreEqual('eln://value/42', BuildGoToUrl(gtValue, ' 42 '));
  Assert.AreEqual('eln://item/42', BuildGoToUrl(gtItem, '42'));
  Assert.AreEqual('eln://value/7', BuildGoToUrl(gtItem, 'eln://value/7'));
  Assert.AreEqual('ELN://item/3', BuildGoToUrl(gtValue, 'ELN://item/3'));
  Assert.AreEqual('', BuildGoToUrl(gtValue, '   '));
end;

procedure TGoToValueLinkTests.TestValueLinkCallsValueCallback;
begin
  Assert.IsTrue(ElnLinkHandler.HandleLink(ValueUrl(FValueId)));
  Assert.AreEqual(1, FValueCalls.Count);
  Assert.AreEqual(FValueId, FValueCalls.ValueId);
  Assert.AreEqual(FItem.Id, FValueCalls.ItemId);
  Assert.AreEqual(FItem.ProjectID, FValueCalls.ProjectId);
  Assert.AreEqual(FItem.FolderID, FValueCalls.FolderId);
  Assert.AreEqual(0, FItemCalls.Count);
end;

procedure TGoToValueLinkTests.TestValueLinkWithoutValueCallbackNavigatesToOwner;
begin
  InstallItemOnly;
  Assert.IsTrue(ElnLinkHandler.HandleLink(ValueUrl(FValueId)));
  Assert.AreEqual(1, FItemCalls.Count);
  Assert.AreEqual(FItem.Id, FItemCalls.ItemId);
  Assert.AreEqual(FItem.ProjectID, FItemCalls.ProjectId);
  Assert.AreEqual(0, FValueCalls.Count);
end;

procedure TGoToValueLinkTests.TestValueOfDeletedItemIsRefused;
begin
  FItem.IsDeleted := True;
  Model.Manager.Flush;
  Assert.IsFalse(ElnLinkHandler.HandleLink(ValueUrl(FValueId)));
  Assert.AreEqual(0, FValueCalls.Count + FItemCalls.Count);
end;

procedure TGoToValueLinkTests.TestValueOfUnreadableProjectIsRefused;
begin
  FPolicy.DenyReadProjectId := FProject.Id;
  Assert.IsNull(FindReadableValue(Model.Manager, Model.User, Model.Access, FValueId));
  Assert.IsFalse(ElnLinkHandler.HandleLink(ValueUrl(FValueId)));
  Assert.AreEqual(0, FValueCalls.Count + FItemCalls.Count);
end;

procedure TGoToValueLinkTests.TestBadValueReferencesAreRefused;
var
  S: string;
begin
  for S in ['eln://value/abc', 'eln://value/0', 'eln://value/-5',
    'eln://value/99999999999', 'eln://value/', ValueUrl(FValueId + 1000)] do
    Assert.IsFalse(ElnLinkHandler.HandleLink(S), S);
  Assert.AreEqual(0, FValueCalls.Count + FItemCalls.Count);
end;

procedure TGoToValueLinkTests.TestItemLinksKeepCurrentRule;
begin
  FPolicy.DenyReadProjectId := FProject.Id;
  Assert.IsTrue(ElnLinkHandler.HandleLink('eln://item/' + IntToStr(FItem.Id)));
  Assert.AreEqual(FItem.Id, FItemCalls.ItemId);
end;

procedure TGoToValueLinkTests.TestPendingValueUrlReachesValueCallback;
begin
  PendingElnUrl := ValueUrl(FValueId);
  DispatchPendingElnUrl;
  Assert.AreEqual(1, FValueCalls.Count);
  Assert.AreEqual(FValueId, FValueCalls.ValueId);
  Assert.AreEqual('', PendingElnUrl);
end;

procedure TItemValuesVMTests.Setup;
begin
  inherited;
  FVM := TItemValuesVM.Create(Model.Items, Model.User.Id);
  FTreeVM := TItemTreeVM.Create(Model.Items, Model.Authors, Model.History,
    Model.Signatures, Model.Comments, Model.Tags, Model.ItemLinks, Model.Access);
  FTreeVM.SetLocation(FProject.Id, 0, paReadWrite);
end;

procedure TItemValuesVMTests.TearDown;
begin
  FreeAndNil(FTreeVM);
  FreeAndNil(FVM);
  inherited;
end;

procedure TItemValuesVMTests.TestIndexOfValue;
var
  SecondId: Integer;
begin
  SecondId := AddStoredValue(FItem, 7e-9, 0);
  FVM.BeginEdit(FItem);
  Assert.AreEqual(1, FVM.IndexOfValue(SecondId));
  Assert.AreEqual(0, FVM.IndexOfValue(FValueId));
  Assert.AreEqual(-1, FVM.IndexOfValue(-3));
end;

procedure TItemValuesVMTests.TestNewModeValuesMoveToTarget;
var
  Target: TItem;
begin
  FVM.BeginNew;
  FVM.AddValue(FItem.Values[0].ValueType, EXP_CONDITION, 300, 0, 'draft');
  Assert.AreEqual<NativeInt>(1, FVM.Item.Values.Count);
  Target := TItem.Create;
  try
    FVM.MoveNewValuesTo(Target);
    Assert.AreEqual<NativeInt>(1, Target.Values.Count);
    Assert.AreEqual<NativeInt>(0, FVM.Item.Values.Count);
    Assert.AreSame(Target, Target.Values[0].Item);
    Assert.AreEqual('draft', Target.Values[0].Description);
  finally
    Target.Free;
  end;
end;

procedure TItemValuesVMTests.TestValueSummaryShowsTolerance;
var
  V: TValue;
  Text: string;
begin
  AddStoredValue(FItem, 5e-9, 5e-10);
  V := FItem.Values[FItem.Values.Count - 1];
  Text := TItemValuesVM.ValueSummary(V);
  Assert.Contains(Text, 'd = ');
  Assert.Contains(Text, #$00B1);
  Assert.Contains(Text, '[Condition]');
  Assert.DoesNotContain(TItemValuesVM.ValueSummary(FItem.Values[0]), #$00B1);
end;

procedure TItemValuesVMTests.TestEditBlockAllowsWritableItem;
begin
  Assert.AreEqual(Ord(iebNone), Ord(FTreeVM.EditBlock(FItem)));
end;

procedure TItemValuesVMTests.TestEditBlockNoWrite;
begin
  FPolicy.DenyWrite := True;
  Assert.AreEqual(Ord(iebNoWrite), Ord(FTreeVM.EditBlock(FItem)));
end;

procedure TItemValuesVMTests.TestEditBlockReadOnly;
begin
  FPolicy.DenyCreateProjects := True;
  Assert.AreEqual(Ord(iebReadOnly), Ord(FTreeVM.EditBlock(FItem)));
end;

procedure TItemValuesVMTests.TestEditBlockSigned;
begin
  Assert.IsTrue(Model.Signatures.SignItem(FItem, Model.User, Password,
    'Approved', ''), 'The synthetic item is signed');
  Assert.AreEqual(Ord(iebSigned), Ord(FTreeVM.EditBlock(FItem)));
end;

procedure TItemValuesVMTests.TestValueAddedElsewhereIsStaleUntilEvicted;
var
  Other: TObjectManager;
  OtherItem: TItem;
  V: TValue;
  NewId: Integer;
begin
  FTreeVM.LoadItemData;
  Assert.AreEqual<NativeInt>(1, FItem.Values.Count, 'The owner list is loaded');

  Other := TObjectManager.Create(FNotebook.Connection);
  try
    OtherItem := Other.Find<TItem>(FItem.Id);
    V := TValue.Create;
    V.ValueType := Other.Find<TValueType>(FItem.Values[0].ValueType.Id);
    V.RecType := TEST_RESULT;
    V.Value := 7e-9;
    V.CreatedDate := Now;
    V.CreatedBy := Model.User.Id;
    V.Item := OtherItem;
    ApplySource(V, TValueSourceInfo.Manual);
    OtherItem.Values.Add(V);
    Other.Update(OtherItem);
    Other.Flush;
    NewId := V.Id;
  finally
    Other.Free;
  end;

  Assert.IsTrue(FTreeVM.IsValueStale(NewId),
    'A value written by another session is missing from the cached owner list');
  Assert.IsTrue(FTreeVM.ReloadStaleValue(NewId), 'A stale value asks for a tree refill');
  Assert.IsFalse(FTreeVM.IsValueStale(NewId), 'The reload refreshes the owner list');
  V := Model.Manager.Find<TValue>(NewId);
  Assert.IsTrue(V.Item.Values.IndexOf(V) >= 0, 'The value is in its owner list');
  Assert.IsFalse(FTreeVM.IsValueStale(FValueId), 'A listed value is not stale');
  Assert.IsFalse(FTreeVM.IsValueStale(-1), 'A missing value is not stale');
  Assert.IsFalse(FTreeVM.ReloadStaleValue(FValueId), 'A listed value needs no reload');
end;

initialization
  TDUnitX.RegisterTestFixture(TGoToValueLinkTests);
  TDUnitX.RegisterTestFixture(TItemValuesVMTests);

end.
