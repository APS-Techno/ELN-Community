unit unit_SeriesTaguchi;

interface

uses
  unit_SeriesTable;

const
  MAX_SERIES_FACTORS = 7;
  MAX_GRID_FACTORS = 3;
  MAX_GRID_POINTS = 27;
  GRID_LIMIT_ERROR = 'Full grid is limited to 3 factors and at most 27 points. ' +
    'Choose Taguchi orthogonal array.';
  TAGUCHI_REFUSAL = 'Taguchi arrays support 2 to 7 factors with 2 levels (L4, L8), ' +
    '3 levels (L9, L27), 4 levels for up to 5 factors (L16), or one 2-level factor ' +
    'with 1 to 7 three-level factors (L18).';

type
  TSeriesPointDesign = (spdGrid, spdTaguchi, spdNone);
  TTaguchiArrayKind = (takL4, takL8, takL9, takL16, takL18, takL27);

  TSeriesLevelMean = record
    Level, Mean, Spread: Double;
    Count: Integer;
  end;

  TSeriesFactorEffect = record
    FactorColumn: Integer;
    Levels: TArray<TSeriesLevelMean>;
    Delta: Double;
    Rank: Integer;
  end;

function SameSeriesLevel(A, B: Double): Boolean;
function SameSeriesPoint(const A, B: TSeriesPoint): Boolean;
function TaguchiArrayName(AKind: TTaguchiArrayKind): string;
function TaguchiRunCount(AKind: TTaguchiArrayKind): Integer;
function SelectTaguchiArray(const ALevelCounts: array of Integer;
  out AKind: TTaguchiArrayKind; out AError: string): Boolean;
function BuildTaguchiPoints(const ALevels: TArray<TArray<Double>>;
  out AKind: TTaguchiArrayKind; out APoints: TArray<TSeriesPoint>;
  out AError: string): Boolean;
function BuildGridPoints(const ALevels: TArray<TArray<Double>>;
  out APoints: TArray<TSeriesPoint>; out AError: string): Boolean;
function ComputeFactorEffects(const ATable: TSeriesTable;
  const AFactors: TArray<TSeriesFactorSpec>;
  const ASlots: TArray<TSeriesSlotInfo>; AYColumn: Integer;
  out ADeviatedCount: Integer): TArray<TSeriesFactorEffect>;

implementation

uses
  System.SysUtils, System.Math, System.Generics.Collections,
  System.Generics.Defaults,
  unit_ItemTypes;

const
  REL_EPS = 1e-9;

  L4: array[0..3, 0..2] of Byte = (
    (1, 1, 1), (1, 2, 2), (2, 1, 2), (2, 2, 1));

  L8: array[0..7, 0..6] of Byte = (
    (1, 1, 1, 1, 1, 1, 1), (1, 1, 1, 2, 2, 2, 2),
    (1, 2, 2, 1, 1, 2, 2), (1, 2, 2, 2, 2, 1, 1),
    (2, 1, 2, 1, 2, 1, 2), (2, 1, 2, 2, 1, 2, 1),
    (2, 2, 1, 1, 2, 2, 1), (2, 2, 1, 2, 1, 1, 2));

  L9: array[0..8, 0..3] of Byte = (
    (1, 1, 1, 1), (1, 2, 2, 2), (1, 3, 3, 3),
    (2, 1, 2, 3), (2, 2, 3, 1), (2, 3, 1, 2),
    (3, 1, 3, 2), (3, 2, 1, 3), (3, 3, 2, 1));

  L18: array[0..17, 0..7] of Byte = (
    (1, 1, 1, 1, 1, 1, 1, 1), (1, 1, 2, 2, 2, 2, 2, 2), (1, 1, 3, 3, 3, 3, 3, 3),
    (1, 2, 1, 1, 2, 2, 3, 3), (1, 2, 2, 2, 3, 3, 1, 1), (1, 2, 3, 3, 1, 1, 2, 2),
    (1, 3, 1, 2, 1, 3, 2, 3), (1, 3, 2, 3, 2, 1, 3, 1), (1, 3, 3, 1, 3, 2, 1, 2),
    (2, 1, 1, 3, 3, 2, 2, 1), (2, 1, 2, 1, 1, 3, 3, 2), (2, 1, 3, 2, 2, 1, 1, 3),
    (2, 2, 1, 2, 3, 1, 3, 2), (2, 2, 2, 3, 1, 2, 1, 3), (2, 2, 3, 1, 2, 3, 2, 1),
    (2, 3, 1, 3, 2, 3, 1, 2), (2, 3, 2, 1, 3, 1, 2, 3), (2, 3, 3, 2, 1, 2, 3, 1));

  GF4_ALPHA: array[0..3] of Byte = (0, 2, 3, 1);
  GF4_ALPHA2: array[0..3] of Byte = (0, 3, 1, 2);

function SameSeriesLevel(A, B: Double): Boolean;
begin
  Result := Abs(A - B) <= REL_EPS * Max(1.0, Max(Abs(A), Abs(B)));
end;

function SameSeriesPoint(const A, B: TSeriesPoint): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if not SameSeriesLevel(A[I], B[I]) then
        Exit(False);
end;

function TaguchiArrayName(AKind: TTaguchiArrayKind): string;
begin
  Result := 'L' + IntToStr(TaguchiRunCount(AKind));
end;

function TaguchiRunCount(AKind: TTaguchiArrayKind): Integer;
begin
  case AKind of
    takL4: Result := 4;
    takL8: Result := 8;
    takL9: Result := 9;
    takL16: Result := 16;
    takL18: Result := 18;
  else
    Result := 27;
  end;
end;

function TaguchiLevel(AKind: TTaguchiArrayKind; ARow, ACol: Integer): Integer;
var
  A, B, C: Integer;
begin
  case AKind of
    takL4: Result := L4[ARow, ACol];
    takL8: Result := L8[ARow, ACol];
    takL9: Result := L9[ARow, ACol];
    takL18: Result := L18[ARow, ACol];
    takL16:
      begin
        A := ARow div 4;
        B := ARow mod 4;
        case ACol of
          0: Result := A + 1;
          1: Result := B + 1;
          2: Result := (A xor B) + 1;
          3: Result := (A xor GF4_ALPHA[B]) + 1;
        else
          Result := (A xor GF4_ALPHA2[B]) + 1;
        end;
      end;
  else
    begin
      A := ARow div 9;
      B := (ARow div 3) mod 3;
      C := ARow mod 3;
      case ACol of
        0: Result := A + 1;
        1: Result := B + 1;
        2: Result := (A + B) mod 3 + 1;
        3: Result := (A + 2 * B) mod 3 + 1;
        4: Result := C + 1;
        5: Result := (A + C) mod 3 + 1;
      else
        Result := (A + 2 * C) mod 3 + 1;
      end;
    end;
  end;
end;

function SelectTaguchiArray(const ALevelCounts: array of Integer;
  out AKind: TTaguchiArrayKind; out AError: string): Boolean;
var
  K, Twos, Threes, Fours, M: Integer;
begin
  AKind := takL4;
  AError := '';
  K := Length(ALevelCounts);
  Twos := 0;
  Threes := 0;
  Fours := 0;
  for M in ALevelCounts do
    case M of
      2: Inc(Twos);
      3: Inc(Threes);
      4: Inc(Fours);
    end;
  Result := True;
  if (K < 2) or (K > MAX_SERIES_FACTORS) then
    Result := False
  else if Twos = K then
  begin
    if K <= 3 then
      AKind := takL4
    else
      AKind := takL8;
  end
  else if Threes = K then
  begin
    if K <= 4 then
      AKind := takL9
    else
      AKind := takL27;
  end
  else if (Fours = K) and (K <= 5) then
    AKind := takL16
  else if (Twos = 1) and (Threes = K - 1) then
    AKind := takL18
  else
    Result := False;
  if not Result then
    AError := TAGUCHI_REFUSAL;
end;

procedure AddUniquePoint(var APoints: TArray<TSeriesPoint>; const APoint: TSeriesPoint);
var
  Known: TSeriesPoint;
begin
  for Known in APoints do
    if SameSeriesPoint(Known, APoint) then
      Exit;
  APoints := APoints + [APoint];
end;

function BuildTaguchiPoints(const ALevels: TArray<TArray<Double>>;
  out AKind: TTaguchiArrayKind; out APoints: TArray<TSeriesPoint>;
  out AError: string): Boolean;
var
  Counts, Columns: TArray<Integer>;
  Pt: TSeriesPoint;
  I, R, Next: Integer;
begin
  APoints := nil;
  SetLength(Counts, Length(ALevels));
  for I := 0 to High(ALevels) do
    Counts[I] := Length(ALevels[I]);
  Result := SelectTaguchiArray(Counts, AKind, AError);
  if not Result then
    Exit;
  SetLength(Columns, Length(ALevels));
  if AKind = takL18 then
  begin
    Next := 1;
    for I := 0 to High(ALevels) do
      if Counts[I] = 2 then
        Columns[I] := 0
      else
      begin
        Columns[I] := Next;
        Inc(Next);
      end;
  end
  else
    for I := 0 to High(ALevels) do
      Columns[I] := I;
  for R := 0 to TaguchiRunCount(AKind) - 1 do
  begin
    Pt := nil;
    SetLength(Pt, Length(ALevels));
    for I := 0 to High(ALevels) do
      Pt[I] := ALevels[I][TaguchiLevel(AKind, R, Columns[I]) - 1];
    AddUniquePoint(APoints, Pt);
  end;
end;

function BuildGridPoints(const ALevels: TArray<TArray<Double>>;
  out APoints: TArray<TSeriesPoint>; out AError: string): Boolean;
var
  Counter: TArray<Integer>;
  Pt: TSeriesPoint;
  K, Total: Integer;
  Carry: Boolean;
begin
  APoints := nil;
  AError := '';
  Total := 1;
  for K := 0 to High(ALevels) do
    Total := Total * Length(ALevels[K]);
  if (Length(ALevels) > MAX_GRID_FACTORS) or
    ((Length(ALevels) > 1) and (Total > MAX_GRID_POINTS)) then
  begin
    AError := GRID_LIMIT_ERROR;
    Exit(False);
  end;
  Result := True;
  if (Length(ALevels) = 0) or (Total = 0) then
    Exit;
  SetLength(Counter, Length(ALevels));
  while Length(APoints) < Total do
  begin
    Pt := nil;
    SetLength(Pt, Length(ALevels));
    for K := 0 to High(ALevels) do
      Pt[K] := ALevels[K][Counter[K]];
    APoints := APoints + [Pt];
    K := High(ALevels);
    Carry := True;
    while Carry and (K >= 0) do
    begin
      Inc(Counter[K]);
      if Counter[K] >= Length(ALevels[K]) then
      begin
        Counter[K] := 0;
        Dec(K);
      end
      else
        Carry := False;
    end;
  end;
end;

function SingleDataHit(const ACell: TSeriesCell; out AHit: TSeriesHit): Boolean;
var
  H: TSeriesHit;
  Count: Integer;
begin
  Count := 0;
  AHit := Default(TSeriesHit);
  for H in ACell.Hits do
    if not H.Planned then
    begin
      AHit := H;
      Inc(Count);
    end;
  Result := Count = 1;
end;

function FactorColumnOf(const ATable: TSeriesTable; AValueTypeId: Integer): Integer;
begin
  Result := ATable.ColumnIndex(TRecType.EXP_CONDITION, AValueTypeId, '');
  if Result < 0 then
    Result := ATable.ColumnIndex(TRecType.EXP_CONDITION, AValueTypeId, SERIES_ROOT_KEY);
end;

function PlannedLevel(const ASlots: TArray<TSeriesSlotInfo>; ASlotId,
  AFactor: Integer; out ALevel: Double): Boolean;
var
  S: TSeriesSlotInfo;
begin
  ALevel := 0;
  if ASlotId <= 0 then
    Exit(False);
  for S in ASlots do
    if (S.SlotId = ASlotId) and (AFactor <= High(S.Levels)) then
    begin
      ALevel := S.Levels[AFactor];
      Exit(True);
    end;
  Result := False;
end;

function SummarizeLevels(const ALevels: TArray<Double>;
  const AValues: TArray<TArray<Double>>; const ATols: TArray<Double>): TArray<TSeriesLevelMean>;
var
  I, J, N: Integer;
  Sum, SumSq: Double;
begin
  SetLength(Result, Length(ALevels));
  for I := 0 to High(ALevels) do
  begin
    N := Length(AValues[I]);
    Sum := 0;
    for J := 0 to N - 1 do
      Sum := Sum + AValues[I][J];
    Result[I].Level := ALevels[I];
    Result[I].Count := N;
    Result[I].Mean := Sum / N;
    if N = 1 then
      Result[I].Spread := ATols[I]
    else
    begin
      SumSq := 0;
      for J := 0 to N - 1 do
        SumSq := SumSq + Sqr(AValues[I][J] - Result[I].Mean);
      Result[I].Spread := Sqrt(SumSq / (N - 1));
    end;
  end;
  TArray.Sort<TSeriesLevelMean>(Result, TComparer<TSeriesLevelMean>.Construct(
    function(const A, B: TSeriesLevelMean): Integer
    begin
      Result := CompareValue(A.Level, B.Level);
    end));
end;

function ComputeFactorEffects(const ATable: TSeriesTable;
  const AFactors: TArray<TSeriesFactorSpec>;
  const ASlots: TArray<TSeriesSlotInfo>; AYColumn: Integer;
  out ADeviatedCount: Integer): TArray<TSeriesFactorEffect>;
var
  Deviated: TArray<Boolean>;
  Levels, Tols: TArray<Double>;
  Values: TArray<TArray<Double>>;
  Effect: TSeriesFactorEffect;
  Row: TSeriesTableRow;
  XHit, YHit: TSeriesHit;
  Level, Lo, Hi: Double;
  F, Col, R, I, At: Integer;
begin
  Result := nil;
  ADeviatedCount := 0;
  if (AYColumn < 0) or (AYColumn > High(ATable.Columns)) then
    Exit;
  SetLength(Deviated, Length(ATable.Rows));
  for F := 0 to High(AFactors) do
  begin
    Col := FactorColumnOf(ATable, AFactors[F].ValueTypeId);
    if Col < 0 then
      Continue;
    Levels := nil;
    Tols := nil;
    Values := nil;
    for R := 0 to High(ATable.Rows) do
    begin
      Row := ATable.Rows[R];
      if not (Row.State in [srsDeposited, srsMeasured])
        or (Max(Col, AYColumn) > High(Row.Cells))
        or not SingleDataHit(Row.Cells[AYColumn], YHit)
        or not SingleDataHit(Row.Cells[Col], XHit) then
        Continue;
      if Row.Cells[Col].Deviation then
      begin
        Deviated[R] := True;
        Continue;
      end;
      if not PlannedLevel(ASlots, Row.SlotId, F, Level) then
        Level := XHit.Value;
      At := -1;
      for I := 0 to High(Levels) do
        if SameSeriesLevel(Levels[I], Level) then
          At := I;
      if At < 0 then
      begin
        Levels := Levels + [Level];
        Tols := Tols + [YHit.Tol];
        SetLength(Values, Length(Values) + 1);
        At := High(Levels);
      end;
      Values[At] := Values[At] + [YHit.Value];
    end;
    Effect := Default(TSeriesFactorEffect);
    Effect.FactorColumn := Col;
    Effect.Levels := SummarizeLevels(Levels, Values, Tols);
    if Length(Effect.Levels) >= 2 then
    begin
      Lo := Effect.Levels[0].Mean;
      Hi := Lo;
      for I := 1 to High(Effect.Levels) do
      begin
        Lo := Min(Lo, Effect.Levels[I].Mean);
        Hi := Max(Hi, Effect.Levels[I].Mean);
      end;
      Effect.Delta := Hi - Lo;
    end;
    Result := Result + [Effect];
  end;
  for F := 0 to High(Result) do
  begin
    Result[F].Rank := 1;
    for I := 0 to High(Result) do
      if Result[I].Delta > Result[F].Delta +
        REL_EPS * Max(1.0, Abs(Result[F].Delta)) then
        Inc(Result[F].Rank);
  end;
  for R := 0 to High(Deviated) do
    if Deviated[R] then
      Inc(ADeviatedCount);
end;

end.
