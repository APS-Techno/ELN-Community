unit test_FIBPSWearTrack;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Math, System.Types,
  System.Generics.Collections, unit_FIBPSData;

type
  [TestFixture]
  TFIBPSWearTrackTests = class
  private
    function MakeGrooveSurface(W, H: Integer; PhysW, PhysH, LoFrac, HiFrac,
      DepthUm, TiltX, TiltY, OffsetZ, TopPileUp, BotPileUp: Double;
      Horizontal, WallNaNs, OuterSpikes: Boolean): TFIBPSData;
    function MakeStepSurface(W, H: Integer; PhysW, PhysH, PosFrac,
      StepUm: Double; Horizontal: Boolean): TFIBPSData;
    function MakeBowlSurface(W, H: Integer; PhysW, PhysH, SagUm: Double;
      Horizontal: Boolean): TFIBPSData;
  public
    [Test] procedure HorizontalWideWearTrackDetected;
    [Test] procedure HorizontalWideWearTrackWithPileUpDetected;
    [Test] procedure VerticalWideWearTrackDetected;
    [Test] procedure HorizontalWearTrackInvariantToTilt;
    [Test] procedure StepsAtMultiplePositionsAreRejected;
    [Test] procedure BowedStepWithLipIsRejected;
    [Test] procedure ConcaveAndConvexBowlsWithoutGrooveAreRejected;
    [Test] procedure SpikesInOuterBandDoNotBreakResidualEstimate;
    [Test] procedure SparseWearTrackWithTallPileUpDetected;
    [Test] procedure ShallowWearTrackWithSymmetricPileUpTallerThanDepthDetected;
    [Test] procedure OuterDelaminationFlakeIgnoredByEdgeTracking;
    [Test] procedure ClippedGrooveBottomWithMissingColumnsIsRejected;
    [Test] procedure SeverelySparseMapBelowFloorIsRejected;
    [Test] procedure OuterBandFringeJumpsDoNotSuppressWearDetection;
    [Test] procedure SparseBorderNaNsDoNotLiftFlatProfileBaseline;
  end;

implementation

function TFIBPSWearTrackTests.MakeGrooveSurface(W, H: Integer; PhysW, PhysH,
  LoFrac, HiFrac, DepthUm, TiltX, TiltY, OffsetZ, TopPileUp, BotPileUp: Double;
  Horizontal, WallNaNs, OuterSpikes: Boolean): TFIBPSData;
var
  X, Y, N: Integer;
  U, V, Mid, HalfW, T, Z: Double;
begin
  Result := TFIBPSData.Create;
  Result.PixW := W;
  Result.PixH := H;
  Result.PhysW := PhysW;
  Result.PhysH := PhysH;
  SetLength(Result.Heights, W * H);
  Mid := 0.5 * (LoFrac + HiFrac);
  HalfW := 0.5 * (HiFrac - LoFrac);
  if Horizontal then
    N := H
  else
    N := W;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      if Horizontal then
      begin
        U := Y / N;
        V := X;
      end
      else
      begin
        U := X / N;
        V := Y;
      end;
      Z := OffsetZ + TiltX * X + TiltY * Y +
        0.010 * Sin(0.5 * X) * Cos(0.7 * Y);
      if (U >= LoFrac) and (U <= HiFrac) then
      begin
        T := (U - Mid) / HalfW;
        if WallNaNs and ((Abs(T) > 0.88) and (Abs(T) < 0.96)) and ((Trunc(V) mod 3) = 0) then
        begin
          Result.Heights[Y * W + X] := NaN;
          Continue;
        end;
        Z := Z - DepthUm * Max(0.0, 1.0 - T * T);
      end
      else if (TopPileUp > 0) and (U < LoFrac) then
        Z := Z + TopPileUp * Exp(-(LoFrac - U) / 0.05)
      else if (BotPileUp > 0) and (U > HiFrac) then
        Z := Z + BotPileUp * Exp(-(U - HiFrac) / 0.07);

      if OuterSpikes and (U < 0.5 * LoFrac) and (((X + Y) mod 4) = 0) then
        Z := Z + 4.0;

      Result.Heights[Y * W + X] := Z;
    end;
end;

function TFIBPSWearTrackTests.MakeStepSurface(W, H: Integer; PhysW, PhysH,
  PosFrac, StepUm: Double; Horizontal: Boolean): TFIBPSData;
var
  X, Y: Integer;
  U, Z: Double;
begin
  Result := TFIBPSData.Create;
  Result.PixW := W;
  Result.PixH := H;
  Result.PhysW := PhysW;
  Result.PhysH := PhysH;
  SetLength(Result.Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      if Horizontal then
        U := Y / H
      else
        U := X / W;
      Z := 0.002 * X - 0.001 * Y + 0.001 * Sin(0.5 * X) * Cos(0.7 * Y);
      if U < PosFrac then
        Z := Z + StepUm;
      Result.Heights[Y * W + X] := Z;
    end;
end;

function TFIBPSWearTrackTests.MakeBowlSurface(W, H: Integer; PhysW, PhysH,
  SagUm: Double; Horizontal: Boolean): TFIBPSData;
var
  X, Y: Integer;
  U: Double;
begin
  Result := TFIBPSData.Create;
  Result.PixW := W;
  Result.PixH := H;
  Result.PhysW := PhysW;
  Result.PhysH := PhysH;
  SetLength(Result.Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      if Horizontal then
        U := (Y / H - 0.5) * 2.0
      else
        U := (X / W - 0.5) * 2.0;
      Result.Heights[Y * W + X] := SagUm * U * U;
    end;
end;

procedure TFIBPSWearTrackTests.HorizontalWideWearTrackDetected;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.16;
  HiFrac = 0.80;
  DepthUm = 3.5;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.003, -0.002, 1.0, 0.0, 0.0, True, True, False);
  try
    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    Assert.AreEqual(0, Res.Edge1Start.X);
    Assert.AreEqual(W - 1, Res.Edge1End.X);
    Assert.AreEqual(0, Res.Edge2Start.X);
    Assert.AreEqual(W - 1, Res.Edge2End.X);
    Assert.IsTrue(Abs(Res.Edge1Start.Y - LoFrac * H) < 0.05 * H);
    Assert.IsTrue(Abs(Res.Edge2Start.Y - HiFrac * H) < 0.05 * H);
    Assert.IsTrue(Res.RowCount > 0);
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysH;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.10 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.HorizontalWideWearTrackWithPileUpDetected;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.15;
  HiFrac = 0.82;
  DepthUm = 2.2;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.002, 0.001, 0.5, 0.15, 0.35, True, False, False);
  try
    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    Assert.AreEqual(0, Res.Edge1Start.X);
    Assert.AreEqual(W - 1, Res.Edge1End.X);
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysH;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.15 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.VerticalWideWearTrackDetected;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.15;
  HiFrac = 0.83;
  DepthUm = 4.0;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.002, -0.001, 0.0, 0.0, 0.0, False, False, False);
  try
    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    Assert.AreEqual(0, Res.Edge1Start.Y);
    Assert.AreEqual(H - 1, Res.Edge1End.Y);
    Assert.AreEqual(0, Res.Edge2Start.Y);
    Assert.AreEqual(H - 1, Res.Edge2End.Y);
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.10 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.HorizontalWearTrackInvariantToTilt;
var
  Flat, Tilted: TFIBPSData;
  ResFlat, ResTilted: TFIBPSWearResult;
begin
  Flat := MakeGrooveSurface(280, 240, 966.81, 841.39, 0.16, 0.80, 3.0,
    0.0, 0.0, 0.0, 0.0, 0.0, True, False, False);
  Tilted := MakeGrooveSurface(280, 240, 966.81, 841.39, 0.16, 0.80, 3.0,
    0.02, -0.015, 5.0, 0.0, 0.0, True, False, False);
  try
    Assert.IsTrue(Flat.TryCalcWearTrackEx(ResFlat));
    Assert.IsTrue(Tilted.TryCalcWearTrackEx(ResTilted));
    Assert.AreEqual(ResFlat.WearArea, ResTilted.WearArea, 0.01 * ResFlat.WearArea);
  finally
    Tilted.Free;
    Flat.Free;
  end;
end;

procedure TFIBPSWearTrackTests.StepsAtMultiplePositionsAreRejected;
const
  Positions: array[0..2] of Double = (0.20, 0.50, 0.80);
  Heights: array[0..1] of Double = (0.04, 2.0);
var
  Pos, StepH: Double;
  Horiz: Boolean;
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
begin
  for Pos in Positions do
    for StepH in Heights do
      for Horiz := False to True do
      begin
        Data := MakeStepSurface(160, 120, 960.0, 840.0, Pos, StepH, Horiz);
        try
          Assert.IsFalse(Data.TryCalcWearTrackEx(Res),
            Format('Step at %.2f (%.2f um, horiz=%s) must not be detected as wear',
            [Pos, StepH, BoolToStr(Horiz, True)]));
        finally
          Data.Free;
        end;
      end;
end;

procedure TFIBPSWearTrackTests.BowedStepWithLipIsRejected;
const
  W = 240;
  H = 200;
var
  Horiz: Boolean;
  X, Y, U, V, Span: Integer;
  Z: Double;
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
begin
  for Horiz := False to True do
  begin
    Data := TFIBPSData.Create;
    try
      Data.PixW := W;
      Data.PixH := H;
      Data.PhysW := 960.0;
      Data.PhysH := 840.0;
      SetLength(Data.Heights, W * H);
      if Horiz then
        Span := H
      else
        Span := W;
      for Y := 0 to H - 1 do
        for X := 0 to W - 1 do
        begin
          if Horiz then
          begin
            U := Y;
            V := X;
          end
          else
          begin
            U := X;
            V := Y;
          end;
          Z := 0.030 * Sqr((U - 0.3 * Span) / (0.7 * Span)) + 0.00003 * V +
            0.0005 * Sin(0.7 * U) * Cos(0.9 * V);
          if U < Span div 2 then
            Z := Z + 0.040 + 0.020 * Exp(-((Span div 2) - U) / 4.0);
          Data.Heights[Y * W + X] := Z;
        end;
      Assert.IsFalse(Data.TryCalcWearTrackEx(Res));
    finally
      Data.Free;
    end;
  end;
end;

procedure TFIBPSWearTrackTests.ConcaveAndConvexBowlsWithoutGrooveAreRejected;
const
  Sags: array[0..2] of Double = (0.2, 1.0, -0.5);
var
  Sag: Double;
  Horiz: Boolean;
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
begin
  for Sag in Sags do
    for Horiz := False to True do
    begin
      Data := MakeBowlSurface(160, 120, 960.0, 840.0, Sag, Horiz);
      try
        Assert.IsFalse(Data.TryCalcWearTrackEx(Res),
          Format('Bowl sag=%.2f horiz=%s must not be detected as wear',
          [Sag, BoolToStr(Horiz, True)]));
      finally
        Data.Free;
      end;
    end;
end;

procedure TFIBPSWearTrackTests.SpikesInOuterBandDoNotBreakResidualEstimate;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.16;
  HiFrac = 0.80;
  DepthUm = 3.5;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.003, -0.002, 1.0, 0.0, 0.0, True, False, True);
  try
    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysH;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.10 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.SparseWearTrackWithTallPileUpDetected;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.34;
  HiFrac = 0.65;
  DepthUm = 5.0;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y, Bucket: Integer;
  Keep: Boolean;
  ExpectedArea, MaxPileUp: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    -0.001, -0.0005, 44.0, 3.8, 4.0, False, False, False);
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        Bucket := ((X * 73 + Y * 139 + X * Y * 17) mod 100 + 100) mod 100;
        if X < Round(0.20 * W) then
          Keep := Bucket < 8
        else if X > Round(0.80 * W) then
          Keep := Bucket < 32
        else
          Keep := Bucket < 42;
        if not Keep then
          Data.Heights[Y * W + X] := NaN;
      end;

    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    Assert.IsTrue(Abs(Res.Edge1Start.X - LoFrac * W) < 0.04 * W);
    Assert.IsTrue(Abs(Res.Edge2Start.X - HiFrac * W) < 0.04 * W);
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.10 * ExpectedArea);

    MaxPileUp := 0;
    for X := 0 to W - 1 do
      if (X < Round(LoFrac * W)) or (X > Round(HiFrac * W)) then
        if (not IsNan(Res.ProfileMean[X])) and (Res.ProfileMean[X] > MaxPileUp) then
          MaxPileUp := Res.ProfileMean[X];
    Assert.IsTrue(MaxPileUp > 1.5);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.ShallowWearTrackWithSymmetricPileUpTallerThanDepthDetected;
const
  W = 280;
  H = 240;
  PhysW = 392.39;
  PhysH = 341.48;
  LoFrac = 0.36;
  HiFrac = 0.64;
  DepthUm = 0.40;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.0015, -0.0004, 43.0, 0.45, 0.50, False, False, False);
  try
    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.12 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.OuterDelaminationFlakeIgnoredByEdgeTracking;
const
  W = 280;
  H = 240;
  PhysW = 392.39;
  PhysH = 341.48;
  LoFrac = 0.36;
  HiFrac = 0.62;
  DepthUm = 0.45;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y: Integer;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.001, 0.0, 43.0, 0.35, 0.25, False, False, False);
  try
    for Y := 0 to H - 1 do
      if (Y < 100) or (Y > 180) then
        for X := Round(0.72 * W) to Round(0.80 * W) do
          Data.Heights[Y * W + X] := Data.Heights[Y * W + X] - 0.50;

    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    Assert.IsTrue(Res.Edge2Start.X < Round(0.67 * W));
    Assert.IsTrue(Res.Edge2End.X < Round(0.67 * W));
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.15 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.ClippedGrooveBottomWithMissingColumnsIsRejected;
const
  W = 280;
  H = 240;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y: Integer;
begin
  Data := MakeGrooveSurface(W, H, 966.81, 841.39, 0.35, 0.65, 5.0,
    0.0, 0.0, 44.0, 0.0, 0.0, False, False, False);
  try
    for Y := 0 to H - 1 do
      for X := Round(0.42 * W) to Round(0.58 * W) do
        Data.Heights[Y * W + X] := NaN;
    Assert.IsFalse(Data.TryCalcWearTrackEx(Res));
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.SeverelySparseMapBelowFloorIsRejected;
const
  W = 280;
  H = 240;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y, Bucket: Integer;
begin
  Data := MakeGrooveSurface(W, H, 966.81, 841.39, 0.35, 0.65, 5.0,
    0.0, 0.0, 44.0, 0.0, 0.0, False, False, False);
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        Bucket := ((X * 73 + Y * 139 + X * Y * 17) mod 100 + 100) mod 100;
        if Bucket >= 7 then
          Data.Heights[Y * W + X] := NaN;
      end;
    Assert.IsFalse(Data.TryCalcWearTrackEx(Res));
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.OuterBandFringeJumpsDoNotSuppressWearDetection;
const
  W = 280;
  H = 240;
  PhysW = 392.39;
  PhysH = 341.48;
  LoFrac = 0.36;
  HiFrac = 0.64;
  DepthUm = 0.40;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y: Integer;
  ExpectedArea: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    0.001, 0.0, 43.0, 0.35, 0.30, False, False, False);
  try
    for Y := 70 to 150 do
      for X := W - Round(0.10 * W) to W - 1 do
        Data.Heights[Y * W + X] := Data.Heights[Y * W + X] + 0.14;
    for Y := 160 to H - 1 do
      for X := 0 to Round(0.10 * W) - 1 do
        Data.Heights[Y * W + X] := Data.Heights[Y * W + X] - 0.14;

    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.15 * ExpectedArea);
  finally
    Data.Free;
  end;
end;

procedure TFIBPSWearTrackTests.SparseBorderNaNsDoNotLiftFlatProfileBaseline;
const
  W = 280;
  H = 240;
  PhysW = 966.81;
  PhysH = 841.39;
  LoFrac = 0.34;
  HiFrac = 0.65;
  DepthUm = 5.0;
var
  Data: TFIBPSData;
  Res: TFIBPSWearResult;
  X, Y, Bucket, LeftW, Cnt: Integer;
  Vals: TArray<Double>;
  ExpectedArea, LeftMed: Double;
begin
  Data := MakeGrooveSurface(W, H, PhysW, PhysH, LoFrac, HiFrac, DepthUm,
    -0.001, -0.0005, 44.0, 3.8, 4.0, False, False, False);
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        if (X < Round(0.25 * W)) and ((Y mod 5) < 2) then
        begin
          Data.Heights[Y * W + X] := NaN;
          Continue;
        end;
        Bucket := ((X * 73 + Y * 139 + X * Y * 17) mod 100 + 100) mod 100;
        if Bucket >= 35 then
          Data.Heights[Y * W + X] := NaN;
      end;

    Assert.IsTrue(Data.TryCalcWearTrackEx(Res));
    ExpectedArea := (2.0 / 3.0) * DepthUm * (HiFrac - LoFrac) * PhysW;
    Assert.AreEqual(ExpectedArea, Res.WearArea, 0.12 * ExpectedArea);

    LeftW := Round(0.10 * W);
    SetLength(Vals, LeftW);
    Cnt := 0;
    for X := 0 to LeftW - 1 do
      if not IsNan(Res.ProfileMean[X]) then
      begin
        Vals[Cnt] := Res.ProfileMean[X];
        Inc(Cnt);
      end;
    Assert.IsTrue(Cnt > 0);
    SetLength(Vals, Cnt);
    TArray.Sort<Double>(Vals);
    LeftMed := Vals[Cnt div 2];
    Assert.IsTrue(Abs(LeftMed) < 0.10);
  finally
    Data.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFIBPSWearTrackTests);

end.
