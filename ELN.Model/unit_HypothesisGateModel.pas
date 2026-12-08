unit unit_HypothesisGateModel;

{ Human gate execution must remain outside MCP dependencies. Keep status,
  history and audit writes in this unit and in the same transaction. }

interface

uses
  Aurelius.Engine.ObjectManager,
  unit_User,
  unit_Hypothesis,
  unit_HypothesisEvidence,
  unit_HypothesisModel,
  unit_HypothesisStatusChange,
  unit_ProjectAccessPolicy;

type
  THypothesisGateModel = class
  private
    FManager: TObjectManager;
    FAccess: IProjectAccessPolicy;
    function IsSelfReview(AUser: TUser): Boolean;
    procedure CheckNoPlannedEvidence(AModel: THypothesisModel;
      const AEvidence: TArray<THypothesisEvidence>);
    procedure WriteStatusRow(H: THypothesis; AUser: TUser; ADeviceId: Integer;
      AOld, ANew: THypothesisStatus; const AComment: string;
      out AChange: THypothesisStatusChange);
    procedure DoGate(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      ATo: THypothesisStatus; const AComment: string);
  public
    constructor Create(AManager: TObjectManager; const AAccess: IProjectAccessPolicy);
    procedure Approve(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      const AComment: string);
    procedure Reject(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      const AComment: string);
    procedure Accept(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      const AComment: string);
    procedure ReturnForRework(AUser: TUser; ADeviceId, AId,
      AExpectedVersion: Integer; const AComment: string);
    procedure Transition(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      ATo: THypothesisStatus; const AComment: string);
    function AllowedGateTargets(AUser: TUser; AId: Integer): TArray<THypothesisStatus>;
    procedure Close(AUser: TUser; ADeviceId, AId, AExpectedVersion: Integer;
      const AConclusion: string; AOutcome: THypothesisOutcome);
    function VerifySeal(AId: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Aurelius.Drivers.Interfaces,
  unit_AuditLog,
  unit_AuditHelper,
  unit_TimeHelper,
  unit_HypothesisRules,
  unit_HypothesisHash;

constructor THypothesisGateModel.Create(AManager: TObjectManager;
  const AAccess: IProjectAccessPolicy);
begin
  inherited Create;
  if AAccess = nil then
    raise EArgumentNilException.Create('Access');
  FManager := AManager;
  FAccess := AAccess;
end;

function THypothesisGateModel.IsSelfReview(AUser: TUser): Boolean;
var
  Eligibility: TGateEligibility;
begin
  Eligibility := FAccess.CreateGateEligibility(FManager, AUser);
  try
    Result := Eligibility.SelfReview;
  finally
    Eligibility.Free;
  end;
end;

procedure THypothesisGateModel.CheckNoPlannedEvidence(AModel: THypothesisModel;
  const AEvidence: TArray<THypothesisEvidence>);
var
  E: THypothesisEvidence;
begin
  for E in AEvidence do
    if E.ValueId.HasValue and AModel.IsPlannedValue(E.ValueId.Value) then
      raise EHypothesisError.Create(hrPlannedValue, '');
end;

procedure THypothesisGateModel.WriteStatusRow(H: THypothesis; AUser: TUser;
  ADeviceId: Integer; AOld, ANew: THypothesisStatus; const AComment: string;
  out AChange: THypothesisStatusChange);
begin
  AChange := THypothesisStatusChange.Create;
  AChange.HypothesisId := H.Id;
  AChange.OldStatus := AOld;
  AChange.NewStatus := ANew;
  AChange.ChangedBy := AUser.Id;
  if ADeviceId > 0 then
    AChange.ChangedDeviceId := ADeviceId;
  AChange.ChangedDate := UTCNow;
  AChange.Comment := AComment;
  FManager.Save(AChange);
  FManager.Flush;
end;

procedure THypothesisGateModel.DoGate(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; ATo: THypothesisStatus; const AComment: string);
var
  H: THypothesis;
  Gate: THypothesisGate;
  Reason: string;
  Actors: THypActors;
  R: THypRefusal;
  C: THypothesisStatusChange;
  Trans: IDBTransaction;
  OldStatus: THypothesisStatus;
  Facts: THypFacts;
  Evidence: TArray<THypothesisEvidence>;
  Reader: THypothesisModel;
  SelfReview: Boolean;
begin
  // Refused, never cut: a truncated reject reason reads as the whole one.
  if HypCommentLength(AComment) > MAX_HYP_COMMENT then
    raise EHypothesisError.Create(hrCommentTooLong);
  H := THypothesisModel.Load(FManager, AId);
  THypothesisModel.CheckVersion(H, AExpectedVersion);
  if H.Status in FinalStatuses then
    raise EHypothesisError.Create(hrFinal, Format(
      'The hypothesis is %s; its status can no longer change.',
      [HypothesisStatusNames[H.Status]]));
  if not GateOfTransition(H.Status, ATo, Gate) then
    raise EHypothesisError.Create(hrNotAllowed, Format(
      '%s -> %s is not a gate transition.',
      [HypothesisStatusNames[H.Status], HypothesisStatusNames[ATo]]));
  if not FAccess.CanPassGate(FManager, AUser, H, Gate, Reason) then
    raise EHypothesisNotApprover.Create(Reason);

  if Gate = hgApproveProposals then
    Actors := [haProposalApprover]
  else
    Actors := [haConclusionApprover];
  SelfReview := IsSelfReview(AUser);
  if ATo = hsAccepted then
  begin
    Evidence := THypothesisModel.EvidenceOf(FManager, AId);
    Facts := THypFacts.Make(Trim(AComment) <> '', Trim(H.Conclusion) <> '',
      H.Outcome.HasValue, Length(Evidence), SelfReview);
    R := CheckConclusionFacts(Facts);
    if R <> hrOk then
      raise EHypothesisError.Create(R);
    Reader := THypothesisModel.Create(FManager, FAccess);
    try
      CheckNoPlannedEvidence(Reader, Evidence);
    finally
      Reader.Free;
    end;
  end
  else
    Facts := THypFacts.Make(Trim(AComment) <> '', True, True, 1, SelfReview);
  R := CheckTransition(H.Status, ATo, Actors, Facts);
  if R <> hrOk then
    raise EHypothesisError.Create(R);

  OldStatus := H.Status;
  C := nil;
  Trans := FManager.Connection.BeginTransaction;
  try
    H.Status := ATo;
    H.MarkModified(UTCNow);
    if ATo = hsAccepted then
      H.ContentHash := ComputeHypothesisHash(H,
        THypothesisModel.RunsOf(FManager, AId),
        THypothesisModel.EvidenceOf(FManager, AId));
    FManager.Flush;
    WriteStatusRow(H, AUser, ADeviceId, OldStatus, ATo, AComment, C);

    RecordAudit(FManager, aetHypothesis, H.Id, aoUpdate, AUser.Id, Format(
      '%s -> %s%s', [HypothesisStatusNames[OldStatus], HypothesisStatusNames[ATo],
      IfThen(Trim(AComment) <> '', ': ' + AComment, '')]));
    Trans.Commit;
  except
    on E: Exception do
    begin
      if Assigned(C) then
      begin
        try FManager.Evict(C); except end;
        C.Free;
      end;
      // Guarded rollback, then H back to the committed row (or detached when
      // the connection is gone); raises EHypothesisConflict when someone else
      // committed a change between Load and Flush.
      THypothesisModel.UnwindFailedWrite(FManager, Trans, H, E);
      raise;
    end;
  end;
end;

procedure THypothesisGateModel.Close(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; const AConclusion: string;
  AOutcome: THypothesisOutcome);
var
  H: THypothesis;
  Reason: string;
  Actors: THypActors;
  R: THypRefusal;
  C1, C2: THypothesisStatusChange;
  Trans: IDBTransaction;
  Facts: THypFacts;
  Evidence: TArray<THypothesisEvidence>;
  Reader: THypothesisModel;

  procedure Discard(var AChange: THypothesisStatusChange);
  begin
    if Assigned(AChange) then
    begin
      try FManager.Evict(AChange); except end;
      AChange.Free;
      AChange := nil;
    end;
  end;
begin
  H := THypothesisModel.Load(FManager, AId);
  THypothesisModel.CheckVersion(H, AExpectedVersion);
  if H.Status <> hsApproved then
    raise EHypothesisError.Create(hrNotAllowed,
      'Only an open hypothesis can be closed with a conclusion.');
  if not IsSelfReview(AUser) then
    raise EHypothesisNotApprover.Create('Close is available only in self-review mode.');
  if not FAccess.CanPassGate(FManager, AUser, H, hgAcceptConclusions, Reason) then
    raise EHypothesisNotApprover.Create(Reason);

  Reader := THypothesisModel.Create(FManager, FAccess);
  try
    Actors := Reader.ActorsFor(AUser, H);
    Evidence := THypothesisModel.EvidenceOf(FManager, AId);
    Facts := THypFacts.Make(False, Trim(AConclusion) <> '', True,
      Length(Evidence), True);
    R := CheckTransition(hsApproved, hsInReview, Actors, Facts);
    if R = hrOk then
      R := CheckTransition(hsInReview, hsAccepted, Actors, Facts);
    if R <> hrOk then
      raise EHypothesisError.Create(R);
    CheckNoPlannedEvidence(Reader, Evidence);
  finally
    Reader.Free;
  end;

  C1 := nil;
  C2 := nil;
  Trans := FManager.Connection.BeginTransaction;
  try
    H.Conclusion := AConclusion;
    H.Outcome := AOutcome;
    H.Status := hsInReview;
    H.MarkModified(UTCNow);
    FManager.Flush;
    WriteStatusRow(H, AUser, ADeviceId, hsApproved, hsInReview,
      'Conclusion submitted', C1);
    H.Status := hsAccepted;
    H.ContentHash := ComputeHypothesisHash(H,
      THypothesisModel.RunsOf(FManager, AId),
      THypothesisModel.EvidenceOf(FManager, AId));
    H.MarkModified(UTCNow);
    FManager.Flush;
    WriteStatusRow(H, AUser, ADeviceId, hsInReview, hsAccepted, '', C2);
    RecordAudit(FManager, aetHypothesis, H.Id, aoUpdate, AUser.Id,
      'Closed with conclusion (' + HypothesisOutcomeNames[AOutcome] + ')');
    Trans.Commit;
  except
    on E: Exception do
    begin
      Discard(C2);
      Discard(C1);
      THypothesisModel.UnwindFailedWrite(FManager, Trans, H, E);
      raise;
    end;
  end;
end;

procedure THypothesisGateModel.Approve(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; const AComment: string);
begin
  DoGate(AUser, ADeviceId, AId, AExpectedVersion, hsApproved, AComment);
end;

procedure THypothesisGateModel.Reject(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; const AComment: string);
begin
  DoGate(AUser, ADeviceId, AId, AExpectedVersion, hsRejected, AComment);
end;

procedure THypothesisGateModel.Accept(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; const AComment: string);
begin
  DoGate(AUser, ADeviceId, AId, AExpectedVersion, hsAccepted, AComment);
end;

procedure THypothesisGateModel.ReturnForRework(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; const AComment: string);
begin
  DoGate(AUser, ADeviceId, AId, AExpectedVersion, hsApproved, AComment);
end;

procedure THypothesisGateModel.Transition(AUser: TUser; ADeviceId, AId,
  AExpectedVersion: Integer; ATo: THypothesisStatus; const AComment: string);
begin
  DoGate(AUser, ADeviceId, AId, AExpectedVersion, ATo, AComment);
end;

function THypothesisGateModel.AllowedGateTargets(AUser: TUser;
  AId: Integer): TArray<THypothesisStatus>;
begin
  Result := THypothesisModel.AllowedGateTargetsFor(FManager, AUser,
    THypothesisModel.Load(FManager, AId), FAccess);
end;

function THypothesisGateModel.VerifySeal(AId: Integer): Boolean;
begin
  Result := THypothesisModel.SealStateOf(FManager,
    THypothesisModel.Load(FManager, AId)) = hssIntact;
end;

end.
