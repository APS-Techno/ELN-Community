unit unit_HeightMapRecovery;

interface

uses
  System.SysUtils, System.Math, System.Generics.Collections, System.Generics.Defaults;

type
  THeightMapRecoveryResult = record
    Heights: TArray<Single>;
    FringeDetected: Boolean;
    FringeStepUm: Single;
    ShiftedComponents: Integer;
    RemovedSpecks: Integer;
    FilledVoids: Integer;
  end;

function RecoverHeightMap(const Heights: TArray<Single>;
  PixW, PixH: Integer): THeightMapRecoveryResult;

function SmoothHeightMap(const Heights: TArray<Single>;
  PixW, PixH, Passes: Integer): TArray<Single>;

implementation

function IsFiniteVal(V: Double): Boolean; inline;
begin
  Result := not (IsNan(V) or IsInfinite(V));
end;

function MedianOfArray(var Vals: TArray<Double>; Count: Integer): Double;
begin
  if Count <= 0 then
    Exit(0.0);
  if Count = 1 then
    Exit(Vals[0]);
  TArray.Sort<Double>(Vals, TComparer<Double>.Default, 0, Count);
  if Odd(Count) then
    Result := Vals[Count div 2]
  else
    Result := 0.5 * (Vals[(Count div 2) - 1] + Vals[Count div 2]);
end;

procedure SolvePlane3x3(const SX, SY, SZ: TArray<Double>;
  const Mask: TArray<Boolean>; Count: Integer; out A, B, C: Double);
var
  I, N: Integer;
  SumX, SumY, SumZ, SumXX, SumXY, SumYY, SumXZ, SumYZ: Double;
  M00, M01, M02, M11, M12, M22: Double;
  C00, C01, C02, C11, C12, C22, Det: Double;
begin
  SumX := 0; SumY := 0; SumZ := 0;
  SumXX := 0; SumXY := 0; SumYY := 0;
  SumXZ := 0; SumYZ := 0;
  N := 0;
  for I := 0 to Count - 1 do
    if Mask[I] then
    begin
      Inc(N);
      SumX := SumX + SX[I];
      SumY := SumY + SY[I];
      SumZ := SumZ + SZ[I];
      SumXX := SumXX + SX[I] * SX[I];
      SumXY := SumXY + SX[I] * SY[I];
      SumYY := SumYY + SY[I] * SY[I];
      SumXZ := SumXZ + SX[I] * SZ[I];
      SumYZ := SumYZ + SY[I] * SZ[I];
    end;

  if N < 3 then
  begin
    A := 0.0;
    B := 0.0;
    if N > 0 then
      C := SumZ / N
    else
      C := 0.0;
    Exit;
  end;

  M00 := SumXX; M01 := SumXY; M02 := SumX;
  M11 := SumYY; M12 := SumY;  M22 := N;
  C00 := M11 * M22 - M12 * M12;
  C01 := -(M01 * M22 - M12 * M02);
  C02 := M01 * M12 - M11 * M02;
  C11 := M00 * M22 - M02 * M02;
  C12 := -(M00 * M12 - M01 * M02);
  C22 := M00 * M11 - M01 * M01;
  Det := M00 * C00 + M01 * C01 + M02 * C02;

  if Abs(Det) < 1E-12 then
  begin
    A := 0.0;
    B := 0.0;
    C := SumZ / N;
    Exit;
  end;

  A := (C00 * SumXZ + C01 * SumYZ + C02 * SumZ) / Det;
  B := (C01 * SumXZ + C11 * SumYZ + C12 * SumZ) / Det;
  C := (C02 * SumXZ + C12 * SumYZ + C22 * SumZ) / Det;
end;

procedure FitRobustBorderPlane(const Z: TArray<Double>; W, H: Integer;
  out PA, PB, PC: Double);
var
  EW, EH, X, Y, Idx, Total, Step, SampleCap, N, Iter, InCnt, I: Integer;
  UseBorder: Boolean;
  BorderPts, AllPts: TList<Integer>;
  SrcPts: TList<Integer>;
  SX, SY, SZ, Res, InlierRes: TArray<Double>;
  Mask: TArray<Boolean>;
  Med, Mad, Mult: Double;
begin
  EW := Max(4, W div 7);
  EH := Max(4, H div 7);
  BorderPts := TList<Integer>.Create;
  AllPts := TList<Integer>.Create;
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        Idx := Y * W + X;
        if IsFiniteVal(Z[Idx]) then
        begin
          AllPts.Add(Idx);
          if (X < EW) or (X >= W - EW) or (Y < EH) or (Y >= H - EH) then
            BorderPts.Add(Idx);
        end;
      end;

    UseBorder := BorderPts.Count >= 100;
    if UseBorder then
      SrcPts := BorderPts
    else
      SrcPts := AllPts;

    Total := SrcPts.Count;
    if Total = 0 then
    begin
      PA := 0; PB := 0; PC := 0;
      Exit;
    end;

    SampleCap := 20000;
    Step := Max(1, Total div SampleCap);
    N := (Total + Step - 1) div Step;
    SetLength(SX, N);
    SetLength(SY, N);
    SetLength(SZ, N);
    SetLength(Res, N);
    SetLength(InlierRes, N);
    SetLength(Mask, N);

    I := 0;
    Idx := 0;
    while (Idx < Total) and (I < N) do
    begin
      SX[I] := SrcPts[Idx] mod W;
      SY[I] := SrcPts[Idx] div W;
      SZ[I] := Z[SrcPts[Idx]];
      Mask[I] := True;
      Inc(I);
      Inc(Idx, Step);
    end;
    N := I;

    PA := 0; PB := 0;
    PC := MedianOfArray(SZ, N);
    // Re-populate SZ in original order after MedianOfArray sorted it.
    I := 0;
    Idx := 0;
    while (Idx < Total) and (I < N) do
    begin
      SZ[I] := Z[SrcPts[Idx]];
      Inc(I);
      Inc(Idx, Step);
    end;

    for Iter := 0 to 4 do
    begin
      SolvePlane3x3(SX, SY, SZ, Mask, N, PA, PB, PC);
      InCnt := 0;
      for I := 0 to N - 1 do
      begin
        Res[I] := SZ[I] - (PA * SX[I] + PB * SY[I] + PC);
        if Mask[I] then
        begin
          InlierRes[InCnt] := Res[I];
          Inc(InCnt);
        end;
      end;
      if InCnt < 10 then
        Break;
      Med := MedianOfArray(InlierRes, InCnt);
      for I := 0 to InCnt - 1 do
        InlierRes[I] := Abs(InlierRes[I] - Med);
      Mad := MedianOfArray(InlierRes, InCnt) + 1E-5;
      if Iter < 2 then
        Mult := 2.0
      else
        Mult := 1.5;
      InCnt := 0;
      for I := 0 to N - 1 do
      begin
        Mask[I] := Abs(Res[I] - Med) < Mult * 1.4826 * Mad;
        if Mask[I] then
          Inc(InCnt);
      end;
      if InCnt < 10 then
        Break;
    end;
  finally
    BorderPts.Free;
    AllPts.Free;
  end;
end;

procedure MultigridInpaint(var Arr: TArray<Double>; W, H, Iters: Integer;
  Omega: Double);
type
  TLevel = record
    Data: TArray<Double>;
    Mask: TArray<Boolean>;
    LW, LH: Integer;
  end;
var
  Levels: TArray<TLevel>;
  LvlCount, Lvl, CurW, CurH, NW, NH, X, Y, X2, Y2, X0, X1, Y0, Y1, Cnt: Integer;
  Sum, FillVal: Double;
  FinVals: TArray<Double>;
  FinCnt, It, Color, XM, XP, YM, YP: Integer;
  HasMask: Boolean;
  Avg, SX, SY, FX, FY, V00, V10, V01, V11: Double;
  IX0, IX1, IY0, IY1: Integer;
begin
  if (W <= 0) or (H <= 0) or (Length(Arr) < W * H) then
    Exit;

  HasMask := False;
  SetLength(Levels, 1);
  Levels[0].LW := W;
  Levels[0].LH := H;
  Levels[0].Data := Copy(Arr, 0, W * H);
  SetLength(Levels[0].Mask, W * H);
  for Y := 0 to W * H - 1 do
  begin
    Levels[0].Mask[Y] := not IsFiniteVal(Levels[0].Data[Y]);
    if Levels[0].Mask[Y] then
      HasMask := True;
  end;
  if not HasMask then
    Exit;

  LvlCount := 1;
  CurW := W;
  CurH := H;
  while Min(CurW, CurH) > 8 do
  begin
    NW := (CurW + 1) div 2;
    NH := (CurH + 1) div 2;
    SetLength(Levels, LvlCount + 1);
    Levels[LvlCount].LW := NW;
    Levels[LvlCount].LH := NH;
    SetLength(Levels[LvlCount].Data, NW * NH);
    SetLength(Levels[LvlCount].Mask, NW * NH);

    HasMask := False;
    for Y2 := 0 to NH - 1 do
    begin
      Y0 := Y2 * 2;
      Y1 := Min(CurH - 1, Y0 + 1);
      for X2 := 0 to NW - 1 do
      begin
        X0 := X2 * 2;
        X1 := Min(CurW - 1, X0 + 1);
        Sum := 0;
        Cnt := 0;
        for Y := Y0 to Y1 do
          for X := X0 to X1 do
            if not Levels[LvlCount - 1].Mask[Y * CurW + X] then
            begin
              Sum := Sum + Levels[LvlCount - 1].Data[Y * CurW + X];
              Inc(Cnt);
            end;
        if Cnt > 0 then
        begin
          Levels[LvlCount].Data[Y2 * NW + X2] := Sum / Cnt;
          Levels[LvlCount].Mask[Y2 * NW + X2] := False;
        end
        else
        begin
          Levels[LvlCount].Data[Y2 * NW + X2] := NaN;
          Levels[LvlCount].Mask[Y2 * NW + X2] := True;
          HasMask := True;
        end;
      end;
    end;

    CurW := NW;
    CurH := NH;
    Inc(LvlCount);
    if not HasMask then
      Break;
  end;

  // Initialize coarsest level masked cells to median of finite cells.
  Lvl := LvlCount - 1;
  CurW := Levels[Lvl].LW;
  CurH := Levels[Lvl].LH;
  SetLength(FinVals, CurW * CurH);
  FinCnt := 0;
  for Y := 0 to CurW * CurH - 1 do
    if not Levels[Lvl].Mask[Y] then
    begin
      FinVals[FinCnt] := Levels[Lvl].Data[Y];
      Inc(FinCnt);
    end;
  if FinCnt > 0 then
    FillVal := MedianOfArray(FinVals, FinCnt)
  else
    FillVal := 0.0;
  for Y := 0 to CurW * CurH - 1 do
    if Levels[Lvl].Mask[Y] then
      Levels[Lvl].Data[Y] := FillVal;

  for Lvl := LvlCount - 1 downto 0 do
  begin
    CurW := Levels[Lvl].LW;
    CurH := Levels[Lvl].LH;
    if Lvl < LvlCount - 1 then
    begin
      NW := Levels[Lvl + 1].LW;
      NH := Levels[Lvl + 1].LH;
      for Y := 0 to CurH - 1 do
      begin
        SY := EnsureRange(Y * 0.5, 0.0, NH - 1);
        IY0 := Trunc(SY);
        IY1 := Min(IY0 + 1, NH - 1);
        FY := SY - IY0;
        for X := 0 to CurW - 1 do
        begin
          if not Levels[Lvl].Mask[Y * CurW + X] then
            Continue;
          SX := EnsureRange(X * 0.5, 0.0, NW - 1);
          IX0 := Trunc(SX);
          IX1 := Min(IX0 + 1, NW - 1);
          FX := SX - IX0;
          V00 := Levels[Lvl + 1].Data[IY0 * NW + IX0];
          V10 := Levels[Lvl + 1].Data[IY0 * NW + IX1];
          V01 := Levels[Lvl + 1].Data[IY1 * NW + IX0];
          V11 := Levels[Lvl + 1].Data[IY1 * NW + IX1];
          Levels[Lvl].Data[Y * CurW + X] :=
            V00 * (1 - FX) * (1 - FY) + V10 * FX * (1 - FY) +
            V01 * (1 - FX) * FY + V11 * FX * FY;
        end;
      end;
    end;

    for It := 1 to Iters do
      for Color := 0 to 1 do
        for Y := 0 to CurH - 1 do
        begin
          YM := Max(0, Y - 1);
          YP := Min(CurH - 1, Y + 1);
          for X := 0 to CurW - 1 do
          begin
            if ((X + Y) and 1) <> Color then
              Continue;
            if not Levels[Lvl].Mask[Y * CurW + X] then
              Continue;
            XM := Max(0, X - 1);
            XP := Min(CurW - 1, X + 1);
            Avg := 0.25 * (
              Levels[Lvl].Data[YM * CurW + X] +
              Levels[Lvl].Data[YP * CurW + X] +
              Levels[Lvl].Data[Y * CurW + XM] +
              Levels[Lvl].Data[Y * CurW + XP]);
            Levels[Lvl].Data[Y * CurW + X] :=
              Levels[Lvl].Data[Y * CurW + X] + Omega * (Avg - Levels[Lvl].Data[Y * CurW + X]);
          end;
        end;
  end;

  Move(Levels[0].Data[0], Arr[0], W * H * SizeOf(Double));
end;

procedure DetectFringeStep(const Z: TArray<Double>; W, H: Integer;
  out FringeDetected: Boolean; out FringeStepUm, MedGrad: Double);
const
  BAND_MIN = 0.18;
  BAND_MAX = 0.42;
  BIN_COUNT = 48;
  BIN_W = (BAND_MAX - BAND_MIN) / BIN_COUNT;
var
  X, Y, Idx, EdgeCount, SampleStep, SampleCap, GradCnt, Bin, Pk, PkCnt: Integer;
  D, Lo, Hi: Double;
  Hist: array[0..BIN_COUNT - 1] of Integer;
  GradSample, BandVals, PeakVals: TArray<Double>;
  BandCnt, PeakCnt, I: Integer;

  procedure ConsiderEdge(A, B: Double);
  begin
    if not (IsFiniteVal(A) and IsFiniteVal(B)) then
      Exit;
    D := Abs(A - B);
    if (EdgeCount mod SampleStep = 0) and (GradCnt < SampleCap) then
    begin
      GradSample[GradCnt] := D;
      Inc(GradCnt);
    end;
    Inc(EdgeCount);
    if (D >= BAND_MIN) and (D <= BAND_MAX) then
    begin
      Bin := EnsureRange(Trunc((D - BAND_MIN) / BIN_W), 0, BIN_COUNT - 1);
      Inc(Hist[Bin]);
      if BandCnt = Length(BandVals) then
        SetLength(BandVals, Max(64, Length(BandVals) * 2));
      BandVals[BandCnt] := D;
      Inc(BandCnt);
    end;
  end;

begin
  FringeDetected := False;
  FringeStepUm := 0.0;
  MedGrad := 0.0;
  EdgeCount := 0;
  SampleCap := 30000;
  SampleStep := Max(1, (2 * W * H) div SampleCap);
  SetLength(GradSample, SampleCap);
  GradCnt := 0;
  BandCnt := 0;
  FillChar(Hist, SizeOf(Hist), 0);

  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      Idx := Y * W + X;
      if X + 1 < W then
        ConsiderEdge(Z[Idx], Z[Idx + 1]);
      if Y + 1 < H then
        ConsiderEdge(Z[Idx], Z[Idx + W]);
    end;

  if GradCnt > 0 then
    MedGrad := MedianOfArray(GradSample, GradCnt);

  if BandCnt = 0 then
    Exit;

  Pk := 0;
  PkCnt := Hist[0];
  for I := 1 to BIN_COUNT - 1 do
    if Hist[I] > PkCnt then
    begin
      PkCnt := Hist[I];
      Pk := I;
    end;

  Lo := BAND_MIN + Max(0, Pk - 2) * BIN_W;
  Hi := BAND_MIN + Min(BIN_COUNT, Pk + 3) * BIN_W;
  SetLength(PeakVals, BandCnt);
  PeakCnt := 0;
  for I := 0 to BandCnt - 1 do
    if (BandVals[I] >= Lo) and (BandVals[I] <= Hi) then
    begin
      PeakVals[PeakCnt] := BandVals[I];
      Inc(PeakCnt);
    end;

  FringeDetected := (PeakCnt >= Max(30, EdgeCount div 2000)) and
                    (PeakCnt * 100 >= 55 * BandCnt);
  if FringeDetected then
    FringeStepUm := MedianOfArray(PeakVals, PeakCnt);
end;

function RecoverHeightMap(const Heights: TArray<Single>;
  PixW, PixH: Integer): THeightMapRecoveryResult;
var
  W, H, Total, I, X, Y, Idx, ValidCount, MinComp, Cid, C, K: Integer;
  QHead, QTail, Cur, CX, CY, Nbr, NX, NY: Integer;
  SmoothThr, FringeStep, MedGrad, PA, PB, PC, MedRes, MedDiff, SpikeThr, SeamThr: Double;
  Z, Plane, RefSmall, Res: TArray<Double>;
  Comp, Queue, Order: TArray<Integer>;
  CompSizes: TList<Integer>;
  CompPixels: TArray<TList<Integer>>;
  Anchored: TArray<Boolean>;
  KillMask: TArray<Boolean>;
  NbrVals: TArray<Double>;
  NbrCnt, Scale, RW, RH, RX, RY, BIdx, AnchorLimit: Integer;
  BlockVals, DiffVals: TArray<Double>;
  BlockCnt: Integer;
  HasFringe: Boolean;
begin
  Result := Default(THeightMapRecoveryResult);
  Result.Heights := Copy(Heights);
  W := PixW;
  H := PixH;
  if (W < 2) or (H < 2) or (Length(Heights) < W * H) then
    Exit;

  Total := W * H;
  SetLength(Z, Total);
  ValidCount := 0;
  for I := 0 to Total - 1 do
  begin
    Z[I] := Heights[I];
    if IsFiniteVal(Z[I]) then
      Inc(ValidCount);
  end;
  if ValidCount = 0 then
    Exit;

  DetectFringeStep(Z, W, H, HasFringe, FringeStep, MedGrad);

  if HasFringe then
    SmoothThr := 0.35 * FringeStep
  else
    SmoothThr := Max(0.05, 8.0 * MedGrad);

  SetLength(Comp, Total);
  for I := 0 to Total - 1 do
    Comp[I] := -1;
  SetLength(Queue, Total);
  CompSizes := TList<Integer>.Create;
  try
    Cid := 0;
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        Idx := Y * W + X;
        if IsFiniteVal(Z[Idx]) and (Comp[Idx] = -1) then
        begin
          Comp[Idx] := Cid;
          QHead := 0;
          QTail := 1;
          Queue[0] := Idx;
          while QHead < QTail do
          begin
            Cur := Queue[QHead];
            Inc(QHead);
            CX := Cur mod W;
            CY := Cur div W;
            if CX > 0 then
            begin
              Nbr := Cur - 1;
              if IsFiniteVal(Z[Nbr]) and (Comp[Nbr] = -1) and (Abs(Z[Nbr] - Z[Cur]) < SmoothThr) then
              begin
                Comp[Nbr] := Cid;
                Queue[QTail] := Nbr;
                Inc(QTail);
              end;
            end;
            if CX + 1 < W then
            begin
              Nbr := Cur + 1;
              if IsFiniteVal(Z[Nbr]) and (Comp[Nbr] = -1) and (Abs(Z[Nbr] - Z[Cur]) < SmoothThr) then
              begin
                Comp[Nbr] := Cid;
                Queue[QTail] := Nbr;
                Inc(QTail);
              end;
            end;
            if CY > 0 then
            begin
              Nbr := Cur - W;
              if IsFiniteVal(Z[Nbr]) and (Comp[Nbr] = -1) and (Abs(Z[Nbr] - Z[Cur]) < SmoothThr) then
              begin
                Comp[Nbr] := Cid;
                Queue[QTail] := Nbr;
                Inc(QTail);
              end;
            end;
            if CY + 1 < H then
            begin
              Nbr := Cur + W;
              if IsFiniteVal(Z[Nbr]) and (Comp[Nbr] = -1) and (Abs(Z[Nbr] - Z[Cur]) < SmoothThr) then
              begin
                Comp[Nbr] := Cid;
                Queue[QTail] := Nbr;
                Inc(QTail);
              end;
            end;
          end;
          CompSizes.Add(QTail);
          Inc(Cid);
        end;
      end;

    // A clean two-plateau step scan has only 2 large components; do not unwrap it as a fringe jump.
    if HasFringe and (CompSizes.Count <= 2) then
    begin
      HasFringe := False;
      FringeStep := 0.0;
    end;

    Result.FringeDetected := HasFringe;
    Result.FringeStepUm := FringeStep;

    if ValidCount < 2000 then
      MinComp := Max(3, ValidCount div 100)
    else
      MinComp := EnsureRange(ValidCount div 5000, 20, 60);

    for I := 0 to Total - 1 do
    begin
      C := Comp[I];
      if (C >= 0) and (CompSizes[C] < MinComp) then
      begin
        Z[I] := NaN;
        Comp[I] := -1;
        Inc(Result.RemovedSpecks);
      end;
    end;

    if not HasFringe then
    begin
      SpikeThr := Max(0.05, 12.0 * MedGrad);
      SetLength(KillMask, Total);
      SetLength(NbrVals, 8);
      for Y := 0 to H - 1 do
        for X := 0 to W - 1 do
        begin
          Idx := Y * W + X;
          if not IsFiniteVal(Z[Idx]) then
            Continue;
          NbrCnt := 0;
          for NY := Max(0, Y - 1) to Min(H - 1, Y + 1) do
            for NX := Max(0, X - 1) to Min(W - 1, X + 1) do
            begin
              if (NX = X) and (NY = Y) then
                Continue;
              if IsFiniteVal(Z[NY * W + NX]) then
              begin
                NbrVals[NbrCnt] := Z[NY * W + NX];
                Inc(NbrCnt);
              end;
            end;
          if (NbrCnt >= 4) and (Abs(Z[Idx] - MedianOfArray(NbrVals, NbrCnt)) > SpikeThr) then
            KillMask[Idx] := True;
        end;
      for I := 0 to Total - 1 do
        if KillMask[I] then
        begin
          Z[I] := NaN;
          Comp[I] := -1;
          Inc(Result.RemovedSpecks);
        end;
    end;

    FitRobustBorderPlane(Z, W, H, PA, PB, PC);
    SetLength(Plane, Total);
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
        Plane[Y * W + X] := PA * X + PB * Y + PC;

    if HasFringe and (CompSizes.Count > 1) then
    begin
      SetLength(Order, CompSizes.Count);
      for I := 0 to CompSizes.Count - 1 do
        Order[I] := I;
      TArray.Sort<Integer>(Order, TComparer<Integer>.Construct(
        function(const L, R: Integer): Integer
        begin
          Result := CompSizes[R] - CompSizes[L];
        end));

      SetLength(CompPixels, CompSizes.Count);
      for I := 0 to CompSizes.Count - 1 do
        if CompSizes[I] >= MinComp then
          CompPixels[I] := TList<Integer>.Create;
      try
        for I := 0 to Total - 1 do
          if (Comp[I] >= 0) and (CompPixels[Comp[I]] <> nil) then
            CompPixels[Comp[I]].Add(I);

        SetLength(Anchored, CompSizes.Count);
        Anchored[Order[0]] := True;
        AnchorLimit := Max(MinComp, ValidCount div 200);
        for I := 1 to High(Order) do
        begin
          C := Order[I];
          if CompSizes[C] < AnchorLimit then
            Break;
          SetLength(DiffVals, CompPixels[C].Count);
          for K := 0 to CompPixels[C].Count - 1 do
            DiffVals[K] := Z[CompPixels[C][K]] - Plane[CompPixels[C][K]];
          MedRes := MedianOfArray(DiffVals, CompPixels[C].Count);
          if Abs(MedRes) < 0.55 * FringeStep then
            Anchored[C] := True;
        end;

        if Min(W, H) >= 32 then
          Scale := 4
        else
          Scale := 1;
        RW := Max(2, W div Scale);
        RH := Max(2, H div Scale);
        SetLength(RefSmall, RW * RH);
        SetLength(BlockVals, Scale * Scale);
        for RY := 0 to RH - 1 do
          for RX := 0 to RW - 1 do
          begin
            BlockCnt := 0;
            for NY := RY * Scale to Min(H - 1, (RY + 1) * Scale - 1) do
              for NX := RX * Scale to Min(W - 1, (RX + 1) * Scale - 1) do
              begin
                BIdx := NY * W + NX;
                if (Comp[BIdx] >= 0) and Anchored[Comp[BIdx]] and IsFiniteVal(Z[BIdx]) then
                begin
                  BlockVals[BlockCnt] := Z[BIdx] - Plane[BIdx];
                  Inc(BlockCnt);
                end;
              end;
            if BlockCnt > 0 then
              RefSmall[RY * RW + RX] := MedianOfArray(BlockVals, BlockCnt)
            else
              RefSmall[RY * RW + RX] := NaN;
          end;

        MultigridInpaint(RefSmall, RW, RH, 30, 1.7);

        for I := 1 to High(Order) do
        begin
          C := Order[I];
          if CompSizes[C] < MinComp then
            Break;
          if Anchored[C] or (CompPixels[C] = nil) or (CompPixels[C].Count = 0) then
            Continue;
          SetLength(DiffVals, CompPixels[C].Count);
          for K := 0 to CompPixels[C].Count - 1 do
          begin
            Idx := CompPixels[C][K];
            RX := Min((Idx mod W) div Scale, RW - 1);
            RY := Min((Idx div W) div Scale, RH - 1);
            DiffVals[K] := (Z[Idx] - Plane[Idx]) - RefSmall[RY * RW + RX];
          end;
          MedDiff := MedianOfArray(DiffVals, CompPixels[C].Count);
          K := -Round(MedDiff / FringeStep);
          if K <> 0 then
          begin
            for Idx := 0 to CompPixels[C].Count - 1 do
              Z[CompPixels[C][Idx]] := Z[CompPixels[C][Idx]] + K * FringeStep;
            Inc(Result.ShiftedComponents);
          end;
        end;
      finally
        for I := 0 to High(CompPixels) do
          CompPixels[I].Free;
      end;

      SeamThr := 0.45 * FringeStep;
      SetLength(KillMask, Total);
      for Y := 0 to H - 1 do
        for X := 0 to W - 1 do
        begin
          Idx := Y * W + X;
          if not IsFiniteVal(Z[Idx]) then
            Continue;
          if (X + 1 < W) and IsFiniteVal(Z[Idx + 1]) and (Abs(Z[Idx] - Z[Idx + 1]) > SeamThr) then
          begin
            KillMask[Idx] := True;
            KillMask[Idx + 1] := True;
          end;
          if (Y + 1 < H) and IsFiniteVal(Z[Idx + W]) and (Abs(Z[Idx] - Z[Idx + W]) > SeamThr) then
          begin
            KillMask[Idx] := True;
            KillMask[Idx + W] := True;
          end;
        end;
      for I := 0 to Total - 1 do
        if KillMask[I] then
        begin
          Z[I] := NaN;
          Inc(Result.RemovedSpecks);
        end;
    end;

    for I := 0 to Total - 1 do
      if not IsFiniteVal(Z[I]) then
        Inc(Result.FilledVoids);

    if Result.FilledVoids > 0 then
    begin
      SetLength(Res, Total);
      for I := 0 to Total - 1 do
        if IsFiniteVal(Z[I]) then
          Res[I] := Z[I] - Plane[I]
        else
          Res[I] := NaN;
      MultigridInpaint(Res, W, H, 25, 1.7);
      for I := 0 to Total - 1 do
        Z[I] := Res[I] + Plane[I];
    end;

    SetLength(Result.Heights, Total);
    for I := 0 to Total - 1 do
      Result.Heights[I] := Z[I];
  finally
    CompSizes.Free;
  end;
end;

function SmoothHeightMap(const Heights: TArray<Single>;
  PixW, PixH, Passes: Integer): TArray<Single>;
var
  Total, Pass, X, Y, Idx: Integer;
  Cur, Tmp: TArray<Double>;
  Sum, WSum, V: Double;
begin
  if (Passes <= 0) or (PixW < 2) or (PixH < 2) or (Length(Heights) < PixW * PixH) then
    Exit(Copy(Heights));

  Total := PixW * PixH;
  SetLength(Cur, Total);
  SetLength(Tmp, Total);
  for Idx := 0 to Total - 1 do
    Cur[Idx] := Heights[Idx];

  for Pass := 1 to Passes do
  begin
    for Y := 0 to PixH - 1 do
      for X := 0 to PixW - 1 do
      begin
        Idx := Y * PixW + X;
        V := Cur[Idx];
        if not IsFiniteVal(V) then
        begin
          Tmp[Idx] := NaN;
          Continue;
        end;
        Sum := 2.0 * V;
        WSum := 2.0;
        if (X > 0) and IsFiniteVal(Cur[Idx - 1]) then
        begin
          Sum := Sum + Cur[Idx - 1];
          WSum := WSum + 1.0;
        end;
        if (X + 1 < PixW) and IsFiniteVal(Cur[Idx + 1]) then
        begin
          Sum := Sum + Cur[Idx + 1];
          WSum := WSum + 1.0;
        end;
        Tmp[Idx] := Sum / WSum;
      end;

    for Y := 0 to PixH - 1 do
      for X := 0 to PixW - 1 do
      begin
        Idx := Y * PixW + X;
        V := Tmp[Idx];
        if not IsFiniteVal(V) then
        begin
          Cur[Idx] := NaN;
          Continue;
        end;
        Sum := 2.0 * V;
        WSum := 2.0;
        if (Y > 0) and IsFiniteVal(Tmp[Idx - PixW]) then
        begin
          Sum := Sum + Tmp[Idx - PixW];
          WSum := WSum + 1.0;
        end;
        if (Y + 1 < PixH) and IsFiniteVal(Tmp[Idx + PixW]) then
        begin
          Sum := Sum + Tmp[Idx + PixW];
          WSum := WSum + 1.0;
        end;
        Cur[Idx] := Sum / WSum;
      end;
  end;

  SetLength(Result, Total);
  for Idx := 0 to Total - 1 do
    Result[Idx] := Cur[Idx];
end;

end.
