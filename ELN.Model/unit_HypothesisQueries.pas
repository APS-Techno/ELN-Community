unit unit_HypothesisQueries;

{ Eligibility reads must remain independent of human gate execution.
  SummaryNeedsDecision is shared by desktop and web so their needs_me rules
  agree. Query only requested run IDs, chunked to respect SQL limits. }

interface

uses
  System.Generics.Collections,
  Aurelius.Engine.ObjectManager,
  unit_User,
  unit_Hypothesis,
  unit_HypothesisModel,
  unit_ProjectAccessPolicy;

/// Shared needs_me rule for desktop and web; eligibility never executes a gate.
function SummaryNeedsDecision(AGates: TGateEligibility;
  const S: THypothesisSummary): Boolean;

/// Proposed hypotheses AUser may approve, and InReview ones AUser may
/// accept, across every project AUser can read. Oldest first, by
/// (ModifiedDate, else CreatedDate), then Id.
function NeedsMyApproval(AManager: TObjectManager;
  AUser: TUser; const AAccess: IProjectAccessPolicy): TArray<THypothesisSummary>;

/// Of AItemIds, those attached as Run to at least one hypothesis that is not
/// final. Caller frees. Queries only the requested ids (chunked IN), never
/// the whole table.
function RunItemIds(AManager: TObjectManager;
  const AItemIds: TArray<Integer>): TDictionary<Integer, Boolean>;

type
  THypothesisLinkKind = (hlkRun, hlkReference, hlkEvidence);

  THypothesisItemLink = record
    ItemId, HypothesisId: Integer;
    Kind: THypothesisLinkKind;
    EvidenceId: Integer;
    FileId: Int64;
    ValueId: Integer;
  end;

  THypothesisHead = record
    Id, ProjectId: Integer;
    Title: string;
    Status: THypothesisStatus;
    HasOutcome: Boolean;
    Outcome: THypothesisOutcome;
  end;

const
  HypothesisLinkKindNames: array[THypothesisLinkKind] of string =
    ('Run', 'Reference', 'Evidence');

/// Every stored run, reference and evidence row of AItemIds, ordered by item,
/// hypothesis, kind and evidence id. EvidenceId, FileId and ValueId are 0 when
/// absent. No access filtering: the caller decides what may be shown.
function LinksForItems(AManager: TObjectManager;
  const AItemIds: TArray<Integer>): TArray<THypothesisItemLink>;

/// The listed hypotheses that exist, keyed by id. Caller frees.
function HypothesisHeads(AManager: TObjectManager;
  const AIds: TArray<Integer>): TDictionary<Integer, THypothesisHead>;

type
  THypProjectBadge = record
    Count: Integer;
    Waiting: Integer;
  end;

/// Per project id: how many of its hypotheses are not final and how many of
/// them wait on AUser (NeedsMyApproval; always 0 for a self-review user).
/// Projects without such hypotheses are absent. Counts cover every
/// project; the caller only shows them on project nodes AUser can already
/// see. Caller frees.
function HypothesisBadges(AManager: TObjectManager;
  AUser: TUser; const AAccess: IProjectAccessPolicy): TDictionary<Integer, THypProjectBadge>;

implementation

uses
  System.Variants,
  System.Generics.Defaults,
  Aurelius.Criteria.Base,
  Aurelius.Criteria.Linq,
  Aurelius.Criteria.Projections,
  unit_HypothesisRules,
  unit_HypothesisRun,
  unit_HypothesisEvidence;

const
  // Ids per IN (...) list; same limit and reasoning as
  // unit_HypothesisModel.IN_CHUNK.
  IN_CHUNK = 500;

function IdChunks(const AIds: TArray<Integer>): TArray<TArray<Variant>>;
var
  L: TList<TArray<Variant>>;
  C: TArray<Variant>;
  I, N, K: Integer;
begin
  L := TList<TArray<Variant>>.Create;
  try
    I := 0;
    while I < Length(AIds) do
    begin
      N := Length(AIds) - I;
      if N > IN_CHUNK then
        N := IN_CHUNK;
      C := nil;
      SetLength(C, N);
      for K := 0 to N - 1 do
        C[K] := AIds[I + K];
      L.Add(C);
      Inc(I, N);
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function SummaryNeedsDecision(AGates: TGateEligibility;
  const S: THypothesisSummary): Boolean;
var
  Reason: string;
begin
  case S.Status of
    hsProposed: Result := AGates.CanPassGate(S.ProjectId, S.CreatedBy,
      hgApproveProposals, Reason);
    hsInReview: Result := AGates.CanPassGate(S.ProjectId, S.CreatedBy,
      hgAcceptConclusions, Reason);
  else
    Result := False;
  end;
end;

// Ascending: oldest first. ModifiedDate = 0 means never modified, so
// CreatedDate stands in for it - the same fallback SummaryToJson uses for
// the wire's modified_at.
function OldestFirst(const A, B: THypothesisSummary): Integer;
var
  AKey, BKey: TDateTime;
begin
  AKey := A.ModifiedDate;
  if AKey = 0 then
    AKey := A.CreatedDate;
  BKey := B.ModifiedDate;
  if BKey = 0 then
    BKey := B.CreatedDate;
  if AKey < BKey then
    Result := -1
  else if AKey > BKey then
    Result := 1
  else
    Result := A.Id - B.Id;
end;

function NeedsMyApprovalIn(AManager: TObjectManager; AUser: TUser;
  const AProjectIds: TArray<Integer>; const AAccess: IProjectAccessPolicy): TArray<THypothesisSummary>;
var
  Model: THypothesisModel;
  Gates: TGateEligibility;
  Flt: THypothesisFilter;
  All: TArray<THypothesisSummary>;
  S: THypothesisSummary;
  L: TList<THypothesisSummary>;
begin
  Result := nil;
  if AUser = nil then
    Exit;
  Model := THypothesisModel.Create(AManager, AAccess);
  Gates := AAccess.CreateGateEligibility(AManager, AUser);
  L := TList<THypothesisSummary>.Create;
  try
    Flt := THypothesisFilter.All;
    Flt.Statuses := [hsProposed, hsInReview];
    Flt.ProjectIds := AProjectIds;
    All := Model.List(AUser, Flt);
    for S in All do
      if SummaryNeedsDecision(Gates, S) then
        L.Add(S);
    L.Sort(TComparer<THypothesisSummary>.Construct(
      function(const A, B: THypothesisSummary): Integer
      begin
        Result := OldestFirst(A, B);
      end));
    Result := L.ToArray;
  finally
    L.Free;
    Gates.Free;
    Model.Free;
  end;
end;

function NeedsMyApproval(AManager: TObjectManager;
  AUser: TUser; const AAccess: IProjectAccessPolicy): TArray<THypothesisSummary>;
begin
  Result := NeedsMyApprovalIn(AManager, AUser, nil, AAccess);
end;

function HypothesisStatuses(AManager: TObjectManager;
  const AIds: TArray<Integer>): TDictionary<Integer, THypothesisStatus>;
var
  Chunk: TArray<Variant>;
  Rows: TObjectList<TCriteriaResult>;
  Row: TCriteriaResult;
begin
  Result := TDictionary<Integer, THypothesisStatus>.Create;
  try
    for Chunk in IdChunks(AIds) do
    begin
      Rows := AManager.Find<THypothesis>
        .Select(TProjections.ProjectionList
          .Add(TProjections.Prop('Id').As_('Id'))
          .Add(TProjections.Prop('Status').As_('Status')))
        .Where(Linq['Id']._In(Chunk))
        .ListValues;
      try
        for Row in Rows do
          Result.AddOrSetValue(Integer(Row.Values['Id']),
            THypothesisStatus(Integer(Row.Values['Status'])));
      finally
        Rows.Free;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// Projections of ItemId and HypothesisId, with the Run-role filter in the
// query: no THypothesisRun entity is hydrated or attached to AManager's
// identity map (the item tree calls this on the shared desktop manager on
// every fill), and a projection is fresh by construction, so no .Refreshing
// is needed. The status of each hypothesis is read the same way.
function RunItemIds(AManager: TObjectManager;
  const AItemIds: TArray<Integer>): TDictionary<Integer, Boolean>;
var
  Chunk: TArray<Variant>;
  Rows: TObjectList<TCriteriaResult>;
  Row: TCriteriaResult;
  Pairs: TList<TPair<Integer, Integer>>;
  HypIds: TDictionary<Integer, Boolean>;
  Statuses: TDictionary<Integer, THypothesisStatus>;
  Pair: TPair<Integer, Integer>;
  Status: THypothesisStatus;
begin
  Result := TDictionary<Integer, Boolean>.Create;
  if Length(AItemIds) = 0 then
    Exit;
  Pairs := TList<TPair<Integer, Integer>>.Create;
  HypIds := TDictionary<Integer, Boolean>.Create;
  Statuses := nil;
  try
    try
      for Chunk in IdChunks(AItemIds) do
      begin
        Rows := AManager.Find<THypothesisRun>
          .Select(TProjections.ProjectionList
            .Add(TProjections.Prop('ItemId').As_('ItemId'))
            .Add(TProjections.Prop('HypothesisId').As_('HypothesisId')))
          .Where(Linq['ItemId']._In(Chunk) and (Linq['Role'] = Ord(hrrRun)))
          .ListValues;
        try
          for Row in Rows do
            if not VarIsNull(Row.Values['ItemId']) and
               not VarIsNull(Row.Values['HypothesisId']) then
            begin
              Pairs.Add(TPair<Integer, Integer>.Create(
                Integer(Row.Values['ItemId']), Integer(Row.Values['HypothesisId'])));
              HypIds.AddOrSetValue(Integer(Row.Values['HypothesisId']), True);
            end;
        finally
          Rows.Free;
        end;
      end;
      Statuses := HypothesisStatuses(AManager, HypIds.Keys.ToArray);
      for Pair in Pairs do
        if Statuses.TryGetValue(Pair.Value, Status) and
           not (Status in FinalStatuses) then
          Result.AddOrSetValue(Pair.Key, True);
    except
      Result.Free;
      raise;
    end;
  finally
    Statuses.Free;
    HypIds.Free;
    Pairs.Free;
  end;
end;

function VarInt(const V: Variant): Int64;
begin
  if VarIsNull(V) then
    Result := 0
  else
    Result := V;
end;

function LinksForItems(AManager: TObjectManager;
  const AItemIds: TArray<Integer>): TArray<THypothesisItemLink>;
var
  Chunk: TArray<Variant>;
  Rows: TObjectList<TCriteriaResult>;
  Row: TCriteriaResult;
  Links: TList<THypothesisItemLink>;
  Link: THypothesisItemLink;
begin
  Links := TList<THypothesisItemLink>.Create;
  try
    for Chunk in IdChunks(AItemIds) do
    begin
      Rows := AManager.Find<THypothesisRun>
        .Select(TProjections.ProjectionList
          .Add(TProjections.Prop('ItemId').As_('ItemId'))
          .Add(TProjections.Prop('HypothesisId').As_('HypothesisId'))
          .Add(TProjections.Prop('Role').As_('Role')))
        .Where(Linq['ItemId']._In(Chunk))
        .ListValues;
      try
        for Row in Rows do
        begin
          Link := Default(THypothesisItemLink);
          Link.ItemId := VarInt(Row.Values['ItemId']);
          Link.HypothesisId := VarInt(Row.Values['HypothesisId']);
          if VarInt(Row.Values['Role']) = Ord(hrrReference) then
            Link.Kind := hlkReference
          else
            Link.Kind := hlkRun;
          Links.Add(Link);
        end;
      finally
        Rows.Free;
      end;

      Rows := AManager.Find<THypothesisEvidence>
        .Select(TProjections.ProjectionList
          .Add(TProjections.Prop('Id').As_('Id'))
          .Add(TProjections.Prop('ItemId').As_('ItemId'))
          .Add(TProjections.Prop('HypothesisId').As_('HypothesisId'))
          .Add(TProjections.Prop('FileId').As_('FileId'))
          .Add(TProjections.Prop('ValueId').As_('ValueId')))
        .Where(Linq['ItemId']._In(Chunk))
        .ListValues;
      try
        for Row in Rows do
        begin
          Link := Default(THypothesisItemLink);
          Link.Kind := hlkEvidence;
          Link.EvidenceId := VarInt(Row.Values['Id']);
          Link.ItemId := VarInt(Row.Values['ItemId']);
          Link.HypothesisId := VarInt(Row.Values['HypothesisId']);
          Link.FileId := VarInt(Row.Values['FileId']);
          Link.ValueId := VarInt(Row.Values['ValueId']);
          Links.Add(Link);
        end;
      finally
        Rows.Free;
      end;
    end;
    Links.Sort(TComparer<THypothesisItemLink>.Construct(
      function(const A, B: THypothesisItemLink): Integer
      begin
        Result := A.ItemId - B.ItemId;
        if Result = 0 then
          Result := A.HypothesisId - B.HypothesisId;
        if Result = 0 then
          Result := Ord(A.Kind) - Ord(B.Kind);
        if Result = 0 then
          Result := A.EvidenceId - B.EvidenceId;
      end));
    Result := Links.ToArray;
  finally
    Links.Free;
  end;
end;

function HypothesisHeads(AManager: TObjectManager;
  const AIds: TArray<Integer>): TDictionary<Integer, THypothesisHead>;
var
  Chunk: TArray<Variant>;
  Rows: TObjectList<TCriteriaResult>;
  Row: TCriteriaResult;
  Head: THypothesisHead;
begin
  Result := TDictionary<Integer, THypothesisHead>.Create;
  try
    for Chunk in IdChunks(AIds) do
    begin
      Rows := AManager.Find<THypothesis>
        .Select(TProjections.ProjectionList
          .Add(TProjections.Prop('Id').As_('Id'))
          .Add(TProjections.Prop('ProjectId').As_('ProjectId'))
          .Add(TProjections.Prop('Title').As_('Title'))
          .Add(TProjections.Prop('Status').As_('Status'))
          .Add(TProjections.Prop('Outcome').As_('Outcome')))
        .Where(Linq['Id']._In(Chunk))
        .ListValues;
      try
        for Row in Rows do
        begin
          Head := Default(THypothesisHead);
          Head.Id := VarInt(Row.Values['Id']);
          Head.ProjectId := VarInt(Row.Values['ProjectId']);
          Head.Title := VarToStr(Row.Values['Title']);
          Head.Status := THypothesisStatus(VarInt(Row.Values['Status']));
          Head.HasOutcome := not VarIsNull(Row.Values['Outcome']);
          if Head.HasOutcome then
            Head.Outcome := THypothesisOutcome(VarInt(Row.Values['Outcome']));
          Result.Add(Head.Id, Head);
        end;
      finally
        Rows.Free;
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// Counts are two grouped projections (nothing hydrated into the shared
// desktop manager). Waiting reuses the NeedsMyApproval rule, but only over
// the projects that hold a Proposed or InReview node - and not at all when
// none does - because the project tree refreshes its badges on every rebuild.
function HypothesisBadges(AManager: TObjectManager;
  AUser: TUser; const AAccess: IProjectAccessPolicy): TDictionary<Integer, THypProjectBadge>;
var
  Rows: TObjectList<TCriteriaResult>;
  Row: TCriteriaResult;
  B: THypProjectBadge;
  S: THypothesisSummary;
  Pending: TList<Integer>;
  Live: TArray<Variant>;
  St: THypothesisStatus;
begin
  Result := TDictionary<Integer, THypProjectBadge>.Create;
  try
    for St := Low(THypothesisStatus) to High(THypothesisStatus) do
      if not (St in FinalStatuses) then
      begin
        SetLength(Live, Length(Live) + 1);
        Live[High(Live)] := Ord(St);
      end;
    Rows := AManager.Find<THypothesis>
      .Select(TProjections.ProjectionList
        .Add(TProjections.Group('ProjectId').As_('ProjectId'))
        .Add(TProjections.Count('Id').As_('N')))
      .Where(Linq['Status']._In(Live))
      .ListValues;
    try
      for Row in Rows do
      begin
        B.Count := Integer(Row.Values['N']);
        B.Waiting := 0;
        Result.AddOrSetValue(Integer(Row.Values['ProjectId']), B);
      end;
    finally
      Rows.Free;
    end;

    Pending := TList<Integer>.Create;
    try
      Rows := AManager.Find<THypothesis>
        .Select(TProjections.ProjectionList
          .Add(TProjections.Group('ProjectId').As_('ProjectId')))
        .Where((Linq['Status'] = Ord(hsProposed)) or (Linq['Status'] = Ord(hsInReview)))
        .ListValues;
      try
        for Row in Rows do
          Pending.Add(Integer(Row.Values['ProjectId']));
      finally
        Rows.Free;
      end;

      if (Pending.Count > 0) and (AUser <> nil) then
        for S in NeedsMyApprovalIn(AManager, AUser, Pending.ToArray, AAccess) do
          if Result.TryGetValue(S.ProjectId, B) then
          begin
            Inc(B.Waiting);
            Result[S.ProjectId] := B;
          end;
    finally
      Pending.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
