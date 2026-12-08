unit test_SeriesTaguchi;

interface

uses
  System.SysUtils, DUnitX.TestFramework,
  unit_SeriesTable, unit_SeriesTaguchi;

type
  [TestFixture]
  TSeriesTaguchiTests = class
  private
    function Levels(const ACounts: array of Integer): TArray<TArray<Double>>;
    procedure CheckOrthogonal(const APoints: TArray<TSeriesPoint>);
  public
    [Test] procedure AllArraysAreBalancedAndOrthogonal;
    [Test] procedure SelectsExpectedArrayForLevelCounts;
    [Test] procedure L18MapsSingleTwoLevelFactorAtAnyIndex;
    [Test] procedure RefusesUnsupportedLevelCombinations;
    [Test] procedure GridRefusesMoreThanThreeFactorsOr27Points;
    [Test] procedure BuildSeriesPointsTaguchiSkipsExistingAndSummarizes;
    [Test] procedure EffectsComputeMeansSpreadDeltaAndRank;
    [Test] procedure EffectsGroupByPlannedSlotLevelWhenWithinTolerance;
    [Test] procedure EffectsExcludeDeviatedFactorRowAndCountIt;
    [Test] procedure EffectsIgnoreUnconfirmedPlannedHits;
  end;

implementation

uses
  System.Generics.Collections,
  unit_ItemTypes, unit_SeriesColumn, unit_SeriesPlanInput;

const
  VT_A = 1;
  VT_B = 2;
  VT_Y = 3;
  TAGUCHI_TEXT = 'Taguchi arrays support 2 to 7 factors with 2 levels (L4, L8), ' +
    '3 levels (L9, L27), 4 levels for up to 5 factors (L16), or one 2-level factor ' +
    'with 1 to 7 three-level factors (L18).';

function Hit(AValue: Double; APlanned: Boolean = False; ATol: Double = 0): TSeriesHit;
begin
  Result := Default(TSeriesHit);
  Result.Value := AValue;
  Result.Tol := ATol;
  Result.Planned := APlanned;
end;

function Cell(const AHit: TSeriesHit; ADeviation: Boolean = False): TSeriesCell;
begin
  Result := Default(TSeriesCell);
  Result.Hits := [AHit];
  Result.Deviation := ADeviation;
end;

function Column(ARecType: TRecType; AValueTypeId: Integer): TSeriesTableColumn;
begin
  Result := Default(TSeriesTableColumn);
  Result.RecType := ARecType;
  Result.ValueTypeId := AValueTypeId;
  Result.Role := scrShown;
end;

function Row(ASlotId: Integer; AState: TSeriesRowState;
  const ACells: array of TSeriesCell): TSeriesTableRow;
var
  I: Integer;
begin
  Result := Default(TSeriesTableRow);
  Result.SlotId := ASlotId;
  Result.ItemId := 100 + ASlotId;
  Result.State := AState;
  SetLength(Result.Cells, Length(ACells));
  for I := 0 to High(ACells) do
    Result.Cells[I] := ACells[I];
end;

function Slot(ASlotId: Integer; const ALevels: array of Double): TSeriesSlotInfo;
var
  I: Integer;
begin
  Result := Default(TSeriesSlotInfo);
  Result.SlotId := ASlotId;
  SetLength(Result.Levels, Length(ALevels));
  for I := 0 to High(ALevels) do
    Result.Levels[I] := ALevels[I];
end;

function Factors(const AIds: array of Integer): TArray<TSeriesFactorSpec>;
var
  I: Integer;
begin
  SetLength(Result, Length(AIds));
  for I := 0 to High(AIds) do
  begin
    Result[I] := Default(TSeriesFactorSpec);
    Result[I].ValueTypeId := AIds[I];
  end;
end;

function OneFactorTable(const ARows: array of TSeriesTableRow): TSeriesTable;
var
  I: Integer;
begin
  Result := Default(TSeriesTable);
  Result.Columns := [Column(TRecType.EXP_CONDITION, VT_A),
    Column(TRecType.TEST_RESULT, VT_Y)];
  SetLength(Result.Rows, Length(ARows));
  for I := 0 to High(ARows) do
    Result.Rows[I] := ARows[I];
end;

function TSeriesTaguchiTests.Levels(const ACounts: array of Integer): TArray<TArray<Double>>;
var
  I, J: Integer;
begin
  SetLength(Result, Length(ACounts));
  for I := 0 to High(ACounts) do
  begin
    SetLength(Result[I], ACounts[I]);
    for J := 0 to ACounts[I] - 1 do
      Result[I][J] := J + 1;
  end;
end;

procedure TSeriesTaguchiTests.CheckOrthogonal(const APoints: TArray<TSeriesPoint>);
var
  N, K, C1, C2, M1, M2, R: Integer;
  Counts: TDictionary<string, Integer>;
  Pair: TPair<string, Integer>;

  procedure Bump(const AKey: string);
  var
    Count: Integer;
  begin
    if not Counts.TryGetValue(AKey, Count) then
      Count := 0;
    Counts.AddOrSetValue(AKey, Count + 1);
  end;

  function LevelCount(ACol: Integer): Integer;
  var
    Seen: TList<Double>;
    P: TSeriesPoint;
  begin
    Seen := TList<Double>.Create;
    try
      for P in APoints do
        if not Seen.Contains(P[ACol]) then
          Seen.Add(P[ACol]);
      Result := Seen.Count;
    finally
      Seen.Free;
    end;
  end;

begin
  N := Length(APoints);
  K := Length(APoints[0]);
  Counts := TDictionary<string, Integer>.Create;
  try
    for C1 := 0 to K - 1 do
    begin
      M1 := LevelCount(C1);
      Counts.Clear;
      for R := 0 to N - 1 do
        Bump(FloatToStr(APoints[R][C1]));
      for Pair in Counts do
        Assert.AreEqual(N div M1, Pair.Value, Format('column %d is balanced', [C1]));
      for C2 := C1 + 1 to K - 1 do
      begin
        M2 := LevelCount(C2);
        Counts.Clear;
        for R := 0 to N - 1 do
          Bump(FloatToStr(APoints[R][C1]) + '|' + FloatToStr(APoints[R][C2]));
        Assert.AreEqual(M1 * M2, Integer(Counts.Count),
          Format('columns %d and %d meet every pair', [C1, C2]));
        for Pair in Counts do
          Assert.AreEqual(N div (M1 * M2), Pair.Value,
            Format('columns %d and %d are orthogonal', [C1, C2]));
      end;
    end;
  finally
    Counts.Free;
  end;
end;

procedure TSeriesTaguchiTests.AllArraysAreBalancedAndOrthogonal;
const
  KINDS: array[0..5] of TTaguchiArrayKind = (takL4, takL8, takL9, takL16, takL18, takL27);
var
  Specs: array[0..5] of TArray<Integer>;
  I: Integer;
  Kind: TTaguchiArrayKind;
  Points: TArray<TSeriesPoint>;
  E: string;
begin
  Specs[0] := [2, 2, 2];
  Specs[1] := [2, 2, 2, 2, 2, 2, 2];
  Specs[2] := [3, 3, 3, 3];
  Specs[3] := [4, 4, 4, 4, 4];
  Specs[4] := [2, 3, 3, 3, 3, 3, 3];
  Specs[5] := [3, 3, 3, 3, 3, 3, 3];
  for I := 0 to High(Specs) do
  begin
    Assert.IsTrue(BuildTaguchiPoints(Levels(Specs[I]), Kind, Points, E), E);
    Assert.AreEqual(Ord(KINDS[I]), Ord(Kind), TaguchiArrayName(KINDS[I]));
    Assert.AreEqual(TaguchiRunCount(Kind), Integer(Length(Points)), TaguchiArrayName(Kind));
    CheckOrthogonal(Points);
  end;
end;

procedure TSeriesTaguchiTests.SelectsExpectedArrayForLevelCounts;

  procedure Expect(const ACounts: array of Integer; AKind: TTaguchiArrayKind);
  var
    Kind: TTaguchiArrayKind;
    E: string;
  begin
    Assert.IsTrue(SelectTaguchiArray(ACounts, Kind, E), E);
    Assert.AreEqual(TaguchiArrayName(AKind), TaguchiArrayName(Kind));
  end;

begin
  Expect([2, 2, 2], takL4);
  Expect([2, 2, 2, 2], takL8);
  Expect([3, 3, 3, 3], takL9);
  Expect([4, 4, 4, 4, 4], takL16);
  Expect([2, 3, 3, 3], takL18);
  Expect([3, 3, 3, 3, 3], takL27);
end;

procedure TSeriesTaguchiTests.L18MapsSingleTwoLevelFactorAtAnyIndex;
var
  Kind: TTaguchiArrayKind;
  Points: TArray<TSeriesPoint>;
  P: TSeriesPoint;
  E: string;
  Lists: TArray<TArray<Double>>;
begin
  SetLength(Lists, 3);
  Lists[0] := [10.0, 20.0, 30.0];
  Lists[1] := [1.0, 2.0];
  Lists[2] := [100.0, 200.0, 300.0];
  Assert.IsTrue(BuildTaguchiPoints(Lists, Kind, Points, E), E);
  Assert.AreEqual('L18', TaguchiArrayName(Kind));
  Assert.AreEqual<NativeInt>(18, Length(Points));
  for P in Points do
  begin
    Assert.IsTrue((P[1] = 1) or (P[1] = 2), 'the 2-level factor keeps its own levels');
    Assert.IsTrue((P[0] = 10) or (P[0] = 20) or (P[0] = 30));
    Assert.IsTrue((P[2] = 100) or (P[2] = 200) or (P[2] = 300));
  end;
  CheckOrthogonal(Points);
end;

procedure TSeriesTaguchiTests.RefusesUnsupportedLevelCombinations;

  procedure Refused(const ACounts: array of Integer);
  var
    Kind: TTaguchiArrayKind;
    E: string;
  begin
    Assert.IsFalse(SelectTaguchiArray(ACounts, Kind, E));
    Assert.AreEqual(TAGUCHI_TEXT, E);
  end;

begin
  Refused([2, 3, 4]);
  Refused([5, 5, 5]);
  Refused([2]);
  Refused([2, 2, 2, 2, 2, 2, 2, 2]);
end;

procedure TSeriesTaguchiTests.GridRefusesMoreThanThreeFactorsOr27Points;
const
  LIMIT = 'Full grid is limited to 3 factors and at most 27 points. ' +
    'Choose Taguchi orthogonal array.';
var
  P: TArray<TSeriesPoint>;
  S, E: string;
begin
  Assert.IsFalse(BuildSeriesPoints(spdGrid, '1; 2|1; 2|1; 2|1; 2', ['', '', '', ''], nil,
    TFormatSettings.Invariant, P, S, E));
  Assert.AreEqual(LIMIT, E);
  Assert.IsFalse(BuildSeriesPoints(spdGrid, '1; 2; 3; 4|1; 2; 3; 4|1; 2; 3; 4',
    ['', '', ''], nil, TFormatSettings.Invariant, P, S, E));
  Assert.AreEqual(LIMIT, E);
  Assert.IsTrue(BuildSeriesPoints(spdGrid, '1; 2; 3|1; 2; 3|1; 2; 3', ['', '', ''], nil,
    TFormatSettings.Invariant, P, S, E), E);
  Assert.AreEqual<NativeInt>(27, Length(P));
  Assert.AreEqual('Full grid: 27 points.', S);
end;

procedure TSeriesTaguchiTests.BuildSeriesPointsTaguchiSkipsExistingAndSummarizes;
var
  P: TArray<TSeriesPoint>;
  Known: TArray<TSeriesPoint>;
  S, E: string;
begin
  SetLength(Known, 1);
  Known[0] := [100.0, 1.0, 10.0, 5.0];
  Assert.IsTrue(BuildSeriesPoints(spdTaguchi, '100; 200; 300|1; 2; 3|10; 20; 30|5; 6; 7',
    ['', '', '', ''], Known, TFormatSettings.Invariant, P, S, E), E);
  Assert.AreEqual<NativeInt>(8, Length(P));
  Assert.AreEqual('Taguchi L9: 9 points (1 already in plan).', S);
end;

procedure TSeriesTaguchiTests.EffectsComputeMeansSpreadDeltaAndRank;
const
  A: array[0..2] of Double = (100, 200, 300);
  B: array[0..2] of Double = (1, 2, 3);
  Y: array[0..2, 0..2] of Double = ((9, 10, 11), (18, 20, 22), (27, 30, 33));
var
  T: TSeriesTable;
  Slots: TArray<TSeriesSlotInfo>;
  Effects: TArray<TSeriesFactorEffect>;
  I, J, Deviated: Integer;
begin
  T := Default(TSeriesTable);
  T.Columns := [Column(TRecType.EXP_CONDITION, VT_A), Column(TRecType.EXP_CONDITION, VT_B),
    Column(TRecType.TEST_RESULT, VT_Y)];
  for I := 0 to 2 do
    for J := 0 to 2 do
    begin
      T.Rows := T.Rows + [Row(I * 3 + J + 1, srsMeasured,
        [Cell(Hit(A[I])), Cell(Hit(B[J])), Cell(Hit(Y[I, J]))])];
      Slots := Slots + [Slot(I * 3 + J + 1, [A[I], B[J]])];
    end;
  Effects := ComputeFactorEffects(T, Factors([VT_A, VT_B]), Slots, 2, Deviated);
  Assert.AreEqual<NativeInt>(2, Length(Effects));
  Assert.AreEqual(0, Effects[0].FactorColumn);
  Assert.AreEqual<NativeInt>(3, Length(Effects[0].Levels));
  Assert.AreEqual(100.0, Effects[0].Levels[0].Level, 0.0);
  Assert.AreEqual(10.0, Effects[0].Levels[0].Mean, 1e-9);
  Assert.AreEqual(1.0, Effects[0].Levels[0].Spread, 1e-9);
  Assert.AreEqual(3, Effects[0].Levels[0].Count);
  Assert.AreEqual(30.0, Effects[0].Levels[2].Mean, 1e-9);
  Assert.AreEqual(20.0, Effects[0].Delta, 1e-9);
  Assert.AreEqual(1, Effects[0].Rank);
  Assert.AreEqual(18.0, Effects[1].Levels[0].Mean, 1e-9);
  Assert.AreEqual(22.0, Effects[1].Levels[2].Mean, 1e-9);
  Assert.AreEqual(4.0, Effects[1].Delta, 1e-9);
  Assert.AreEqual(2, Effects[1].Rank);
  Assert.AreEqual(0, Deviated);
end;

procedure TSeriesTaguchiTests.EffectsGroupByPlannedSlotLevelWhenWithinTolerance;
var
  T: TSeriesTable;
  Effects: TArray<TSeriesFactorEffect>;
  Deviated: Integer;
begin
  T := OneFactorTable([
    Row(1, srsMeasured, [Cell(Hit(199.95, False, 0.1)), Cell(Hit(5))]),
    Row(2, srsMeasured, [Cell(Hit(200)), Cell(Hit(7))]),
    Row(3, srsMeasured, [Cell(Hit(100)), Cell(Hit(3))])]);
  Effects := ComputeFactorEffects(T, Factors([VT_A]),
    [Slot(1, [200.0]), Slot(2, [200.0]), Slot(3, [100.0])], 1, Deviated);
  Assert.AreEqual<NativeInt>(2, Length(Effects[0].Levels), 'no singleton level at 199.95');
  Assert.AreEqual(200.0, Effects[0].Levels[1].Level, 0.0);
  Assert.AreEqual(2, Effects[0].Levels[1].Count);
  Assert.AreEqual(6.0, Effects[0].Levels[1].Mean, 1e-9);
end;

procedure TSeriesTaguchiTests.EffectsExcludeDeviatedFactorRowAndCountIt;
var
  T: TSeriesTable;
  Effects: TArray<TSeriesFactorEffect>;
  Deviated: Integer;
begin
  T := OneFactorTable([
    Row(1, srsMeasured, [Cell(Hit(185, False, 0.1), True), Cell(Hit(50))]),
    Row(2, srsMeasured, [Cell(Hit(200)), Cell(Hit(10))]),
    Row(3, srsMeasured, [Cell(Hit(100)), Cell(Hit(5))])]);
  Effects := ComputeFactorEffects(T, Factors([VT_A]),
    [Slot(1, [200.0]), Slot(2, [200.0]), Slot(3, [100.0])], 1, Deviated);
  Assert.AreEqual(1, Deviated);
  Assert.AreEqual(1, Effects[0].Levels[1].Count, 'the deviated run is left out');
  Assert.AreEqual(10.0, Effects[0].Levels[1].Mean, 1e-9);
  Assert.AreEqual(5.0, Effects[0].Delta, 1e-9);
end;

procedure TSeriesTaguchiTests.EffectsIgnoreUnconfirmedPlannedHits;
var
  T: TSeriesTable;
  Effects: TArray<TSeriesFactorEffect>;
  Deviated: Integer;
begin
  T := OneFactorTable([
    Row(1, srsDeposited, [Cell(Hit(200)), Cell(Hit(99, True))]),
    Row(2, srsDeposited, [Cell(Hit(300, True)), Cell(Hit(77))]),
    Row(3, srsMeasured, [Cell(Hit(200)), Cell(Hit(10))]),
    Row(4, srsMeasured, [Cell(Hit(100)), Cell(Hit(5))]),
    Row(5, srsPlanned, [Cell(Hit(300, True)), Cell(Hit(66, True))])]);
  Effects := ComputeFactorEffects(T, Factors([VT_A]),
    [Slot(1, [200.0]), Slot(2, [300.0]), Slot(3, [200.0]), Slot(4, [100.0]),
     Slot(5, [300.0])],
    1, Deviated);
  Assert.AreEqual<NativeInt>(2, Length(Effects[0].Levels), 'planned numbers make no level');
  Assert.AreEqual(1, Effects[0].Levels[1].Count);
  Assert.AreEqual(10.0, Effects[0].Levels[1].Mean, 1e-9);
  Assert.AreEqual(0, Deviated);
end;

initialization
  TDUnitX.RegisterTestFixture(TSeriesTaguchiTests);

end.
