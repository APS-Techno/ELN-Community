unit test_HeightMapRecovery;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Math,
  unit_HeightMapRecovery;

type
  [TestFixture]
  THeightMapRecoveryTests = class
  public
    [Test] procedure CleanSurfaceIsPreservedWithoutFalseFringeDetection;
    [Test] procedure FringeShiftedPatchesAreUnwrappedToOriginalSurface;
    [Test] procedure IsolatedSpikesAndTinyIslandsAreRemoved;
    [Test] procedure NaNVoidsAreSmoothlyInterpolatedAlongTiltedPlane;
    [Test] procedure TwoPlateauStepNearFringeWavelengthIsNotFlattened;
    [Test] procedure AllNaNOrTinyGridDoesNotCrash;
    [Test] procedure SmoothHeightMapZeroPassesReturnsExactCopy;
    [Test] procedure SmoothHeightMapReducesCheckerboardNoiseMonotonically;
    [Test] procedure SmoothHeightMapPreservesNaNHolesWithoutBleed;
  end;

implementation

procedure THeightMapRecoveryTests.CleanSurfaceIsPreservedWithoutFalseFringeDetection;
const
  W = 64;
  H = 64;
var
  Heights: TArray<Single>;
  X, Y: Integer;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      Heights[Y * W + X] := 10.0 + 0.01 * X - 0.005 * Y + 0.02 * Sin(X * 0.2);

  Res := RecoverHeightMap(Heights, W, H);
  Assert.IsFalse(Res.FringeDetected);
  Assert.AreEqual(0, Res.ShiftedComponents);
  Assert.AreEqual(0, Res.FilledVoids);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      Assert.AreEqual(Heights[Y * W + X], Res.Heights[Y * W + X], 1E-5);
end;

procedure THeightMapRecoveryTests.FringeShiftedPatchesAreUnwrappedToOriginalSurface;
const
  W = 120;
  H = 80;
  FRINGE = 0.290;
var
  Truth, Corrupted: TArray<Single>;
  X, Y, Idx: Integer;
  Z, MaxErr: Double;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Truth, W * H);
  SetLength(Corrupted, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      Z := 41.0 + 0.002 * X - 0.001 * Y;
      if (X >= 45) and (X <= 75) then
        Z := Z - 0.45 * Exp(-Sqr((X - 60.0) / 10.0));
      Truth[Y * W + X] := Z;
      Corrupted[Y * W + X] := Z;
    end;

  // Touching patches shifted by -1 and -2 fringe orders.
  for Y := 15 to 45 do
    for X := 12 to 32 do
      Corrupted[Y * W + X] := Corrupted[Y * W + X] - 1.0 * FRINGE;
  for Y := 22 to 38 do
    for X := 17 to 27 do
      Corrupted[Y * W + X] := Corrupted[Y * W + X] - 1.0 * FRINGE;

  // Disconnected patch separated by a NaN moat, shifted by +1 fringe order.
  for Y := 15 to 50 do
    for X := 82 to 108 do
    begin
      Idx := Y * W + X;
      if (Y = 15) or (Y = 50) or (X = 82) or (X = 108) then
        Corrupted[Idx] := NaN
      else
        Corrupted[Idx] := Corrupted[Idx] + 1.0 * FRINGE;
    end;

  Res := RecoverHeightMap(Corrupted, W, H);
  Assert.IsTrue(Res.FringeDetected);
  Assert.AreEqual(FRINGE, Res.FringeStepUm, 0.015);
  Assert.IsTrue(Res.ShiftedComponents >= 2);

  MaxErr := 0.0;
  for Y := 5 to H - 6 do
    for X := 5 to W - 6 do
      MaxErr := Max(MaxErr, Abs(Res.Heights[Y * W + X] - Truth[Y * W + X]));
  Assert.IsTrue(MaxErr < 0.08, Format('MaxErr too large: %.4f', [MaxErr]));
end;

procedure THeightMapRecoveryTests.IsolatedSpikesAndTinyIslandsAreRemoved;
const
  W = 64;
  H = 64;
var
  Heights: TArray<Single>;
  X, Y: Integer;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      Heights[Y * W + X] := 5.0;

  // Single-pixel spike and a 3x3 island separated by NaN moat.
  Heights[20 * W + 20] := 12.0;
  for Y := 39 to 43 do
    for X := 39 to 43 do
      if (Y = 39) or (Y = 43) or (X = 39) or (X = 43) then
        Heights[Y * W + X] := NaN
      else
        Heights[Y * W + X] := 9.0;

  Res := RecoverHeightMap(Heights, W, H);
  Assert.IsTrue(Res.RemovedSpecks >= 10);
  Assert.AreEqual(5.0, Res.Heights[20 * W + 20], 0.02);
  Assert.AreEqual(5.0, Res.Heights[41 * W + 41], 0.02);
end;

procedure THeightMapRecoveryTests.NaNVoidsAreSmoothlyInterpolatedAlongTiltedPlane;
const
  W = 64;
  H = 64;
var
  Heights: TArray<Single>;
  X, Y: Integer;
  Expected: Double;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if (X >= 22) and (X <= 42) and (Y >= 22) and (Y <= 42) then
        Heights[Y * W + X] := NaN
      else
        Heights[Y * W + X] := 10.0 + 0.03 * X - 0.02 * Y;

  Res := RecoverHeightMap(Heights, W, H);
  Assert.AreEqual(21 * 21, Res.FilledVoids);
  for Y := 22 to 42 do
    for X := 22 to 42 do
    begin
      Expected := 10.0 + 0.03 * X - 0.02 * Y;
      Assert.AreEqual(Expected, Res.Heights[Y * W + X], 0.02);
    end;
end;

procedure THeightMapRecoveryTests.TwoPlateauStepNearFringeWavelengthIsNotFlattened;
const
  W = 80;
  H = 60;
var
  Heights: TArray<Single>;
  X, Y: Integer;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if X < 40 then
        Heights[Y * W + X] := 1.0
      else
        Heights[Y * W + X] := 1.29;

  Res := RecoverHeightMap(Heights, W, H);
  Assert.IsFalse(Res.FringeDetected);
  Assert.AreEqual(0, Res.ShiftedComponents);
  Assert.AreEqual(1.0, Res.Heights[30 * W + 10], 1E-5);
  Assert.AreEqual(1.29, Res.Heights[30 * W + 70], 1E-5);
end;

procedure THeightMapRecoveryTests.AllNaNOrTinyGridDoesNotCrash;
var
  Heights: TArray<Single>;
  I: Integer;
  Res: THeightMapRecoveryResult;
begin
  SetLength(Heights, 16);
  for I := 0 to 15 do
    Heights[I] := NaN;
  Res := RecoverHeightMap(Heights, 4, 4);
  Assert.AreEqual<NativeInt>(16, Length(Res.Heights));

  SetLength(Heights, 1);
  Heights[0] := 3.0;
  Res := RecoverHeightMap(Heights, 1, 1);
  Assert.AreEqual<NativeInt>(1, Length(Res.Heights));
  Assert.AreEqual(3.0, Res.Heights[0], 1E-5);
end;

procedure THeightMapRecoveryTests.SmoothHeightMapZeroPassesReturnsExactCopy;
var
  Heights, OutArr: TArray<Single>;
begin
  Heights := [1.0, 2.0, 3.0, 4.0];
  OutArr := SmoothHeightMap(Heights, 2, 2, 0);
  Assert.AreEqual<NativeInt>(4, Length(OutArr));
  Assert.AreEqual(1.0, OutArr[0], 1E-6);
  Assert.AreEqual(4.0, OutArr[3], 1E-6);
end;

procedure THeightMapRecoveryTests.SmoothHeightMapReducesCheckerboardNoiseMonotonically;
const
  W = 32;
  H = 32;
var
  Heights, S1, S5: TArray<Single>;
  X, Y: Integer;
  Dev0, Dev1, Dev5: Double;
begin
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if Odd((X div 2) + (Y div 2)) then
        Heights[Y * W + X] := 1.0
      else
        Heights[Y * W + X] := -1.0;

  S1 := SmoothHeightMap(Heights, W, H, 1);
  S5 := SmoothHeightMap(Heights, W, H, 5);
  Dev0 := Abs(Heights[16 * W + 16]);
  Dev1 := Abs(S1[16 * W + 16]);
  Dev5 := Abs(S5[16 * W + 16]);
  Assert.IsTrue(Dev1 < Dev0);
  Assert.IsTrue(Dev5 < Dev1);
  Assert.IsTrue(Dev5 < 0.25);
end;

procedure THeightMapRecoveryTests.SmoothHeightMapPreservesNaNHolesWithoutBleed;
const
  W = 16;
  H = 16;
var
  Heights, OutArr: TArray<Single>;
  I: Integer;
begin
  SetLength(Heights, W * H);
  for I := 0 to High(Heights) do
    Heights[I] := 5.0;
  Heights[8 * W + 8] := NaN;

  OutArr := SmoothHeightMap(Heights, W, H, 4);
  Assert.IsTrue(IsNan(OutArr[8 * W + 8]));
  Assert.AreEqual(5.0, OutArr[8 * W + 7], 1E-5);
  Assert.AreEqual(5.0, OutArr[7 * W + 8], 1E-5);
end;

initialization
  TDUnitX.RegisterTestFixture(THeightMapRecoveryTests);

end.
