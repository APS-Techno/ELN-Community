unit unit_HeightMap3DMesh;

interface

uses
  System.SysUtils, System.Math, Winapi.Windows, Vcl.Graphics;

const
  HEIGHTMAP3D_DEFAULT_MAX_DIM = 256;
  HEIGHTMAP3D_BASE_RELIEF = 0.30;

type
  TVec3f = packed record
    X, Y, Z: Single;
  end;

  TRGBByte = packed record
    R, G, B: Byte;
  end;

  THeightMap3DMesh = record
    GridW: Integer;
    GridH: Integer;
    HalfX: Single;
    HalfY: Single;
    HalfZ: Single;
    Vertices: TArray<TVec3f>;
    Normals: TArray<TVec3f>;
    Colors: TArray<TRGBByte>;
    Indices: TArray<Cardinal>;
    procedure Clear;
  end;

function BuildHeightMap3DMesh(const Heights: TArray<Single>;
  PixW, PixH: Integer; PhysW, PhysH, MinH, MaxH: Single;
  const Palette: array of TColor;
  MaxGridDim: Integer = HEIGHTMAP3D_DEFAULT_MAX_DIM): THeightMap3DMesh;

function FormatAxisSpanUm(ValueUm: Double): string;

implementation

procedure THeightMap3DMesh.Clear;
begin
  GridW := 0;
  GridH := 0;
  HalfX := 0;
  HalfY := 0;
  HalfZ := 0;
  SetLength(Vertices, 0);
  SetLength(Normals, 0);
  SetLength(Colors, 0);
  SetLength(Indices, 0);
end;

function FormatAxisSpanUm(ValueUm: Double): string;
begin
  if ValueUm < 1.0 then
    Result := Format('%.2f nm', [ValueUm * 1000.0], TFormatSettings.Invariant)
  else if ValueUm >= 1000.0 then
    Result := Format('%.2f mm', [ValueUm / 1000.0], TFormatSettings.Invariant)
  else
    Result := Format('%.1f %sm', [ValueUm, #$B5], TFormatSettings.Invariant);
end;

function BuildHeightMap3DMesh(const Heights: TArray<Single>;
  PixW, PixH: Integer; PhysW, PhysH, MinH, MaxH: Single;
  const Palette: array of TColor;
  MaxGridDim: Integer): THeightMap3DMesh;
var
  GW, GH, GX, GY, Idx, VCount, TriCap, IndCount: Integer;
  MaxSpan, StepX, StepY, DzDx, DzDy, Len, T, ZVal: Double;
  H, SpanH: Single;
  Valid: TArray<Boolean>;
  ZLeft, ZRight, ZUp, ZDown: Double;
  HasLeft, HasRight, HasUp, HasDown: Boolean;
  I00, I10, I01, I11: Integer;
  PalIdx, X0, X1, Y0, Y1, BX, BY, FinCnt, CellTotal: Integer;
  BoxSum: Double;
  Downsample: Boolean;
  C: TColor;
begin
  Result.Clear;
  if (PixW < 2) or (PixH < 2) or (Length(Heights) < PixW * PixH) then
    Exit;

  GW := Min(PixW, Max(2, MaxGridDim));
  GH := Min(PixH, Max(2, MaxGridDim));
  Result.GridW := GW;
  Result.GridH := GH;

  if (PhysW > 0) and (PhysH > 0) then
  begin
    MaxSpan := Max(PhysW, PhysH);
    Result.HalfX := 0.5 * PhysW / MaxSpan;
    Result.HalfY := 0.5 * PhysH / MaxSpan;
  end
  else
  begin
    MaxSpan := Max(PixW, PixH);
    Result.HalfX := 0.5 * PixW / MaxSpan;
    Result.HalfY := 0.5 * PixH / MaxSpan;
  end;
  Result.HalfZ := 0.5 * HEIGHTMAP3D_BASE_RELIEF;

  VCount := GW * GH;
  SetLength(Result.Vertices, VCount);
  SetLength(Result.Normals, VCount);
  SetLength(Result.Colors, VCount);
  SetLength(Valid, VCount);

  SpanH := MaxH - MinH;
  Downsample := (GW < PixW) or (GH < PixH);

  for GY := 0 to GH - 1 do
  begin
    if not Downsample then
    begin
      Y0 := GY;
      Y1 := GY;
    end
    else if GY = 0 then
    begin
      Y0 := 0;
      Y1 := 0;
    end
    else if GY = GH - 1 then
    begin
      Y0 := PixH - 1;
      Y1 := PixH - 1;
    end
    else
    begin
      Y0 := EnsureRange(Floor((GY - 0.5) * (PixH - 1) / (GH - 1)), 0, PixH - 1);
      Y1 := EnsureRange(Ceil((GY + 0.5) * (PixH - 1) / (GH - 1)), 0, PixH - 1);
    end;

    for GX := 0 to GW - 1 do
    begin
      Idx := GY * GW + GX;

      Result.Vertices[Idx].X := -Result.HalfX + 2.0 * Result.HalfX * (GX / (GW - 1));
      Result.Vertices[Idx].Y := Result.HalfY - 2.0 * Result.HalfY * (GY / (GH - 1));

      if not Downsample then
        H := Heights[GY * PixW + GX]
      else
      begin
        if GX = 0 then
        begin
          X0 := 0;
          X1 := 0;
        end
        else if GX = GW - 1 then
        begin
          X0 := PixW - 1;
          X1 := PixW - 1;
        end
        else
        begin
          X0 := EnsureRange(Floor((GX - 0.5) * (PixW - 1) / (GW - 1)), 0, PixW - 1);
          X1 := EnsureRange(Ceil((GX + 0.5) * (PixW - 1) / (GW - 1)), 0, PixW - 1);
        end;

        BoxSum := 0.0;
        FinCnt := 0;
        CellTotal := (X1 - X0 + 1) * (Y1 - Y0 + 1);
        for BY := Y0 to Y1 do
          for BX := X0 to X1 do
            if not (IsNan(Heights[BY * PixW + BX]) or IsInfinite(Heights[BY * PixW + BX])) then
            begin
              BoxSum := BoxSum + Heights[BY * PixW + BX];
              Inc(FinCnt);
            end;
        if (FinCnt > 0) and (FinCnt * 2 >= CellTotal) then
          H := BoxSum / FinCnt
        else
          H := NaN;
      end;

      Valid[Idx] := not (IsNan(H) or IsInfinite(H));
      if Valid[Idx] then
      begin
        if SpanH > 0 then
        begin
          // Clamp wear-track outliers to [0, 1] so Z stays within the display box.
          T := EnsureRange((H - MinH) / SpanH, 0.0, 1.0);
          ZVal := (T - 0.5) * HEIGHTMAP3D_BASE_RELIEF;
        end
        else
        begin
          T := 0.5;
          ZVal := 0.0;
        end;
        Result.Vertices[Idx].Z := ZVal;

        if Length(Palette) > 0 then
        begin
          PalIdx := EnsureRange(Round(T * High(Palette)), 0, High(Palette));
          C := ColorToRGB(Palette[PalIdx]);
          Result.Colors[Idx].R := GetRValue(C);
          Result.Colors[Idx].G := GetGValue(C);
          Result.Colors[Idx].B := GetBValue(C);
        end
        else
        begin
          Result.Colors[Idx].R := 128;
          Result.Colors[Idx].G := 128;
          Result.Colors[Idx].B := 128;
        end;
      end
      else
      begin
        Result.Vertices[Idx].Z := 0.0;
        Result.Colors[Idx].R := 64;
        Result.Colors[Idx].G := 64;
        Result.Colors[Idx].B := 64;
      end;
    end;
  end;

  StepX := (2.0 * Result.HalfX) / (GW - 1);
  StepY := (2.0 * Result.HalfY) / (GH - 1);

  for GY := 0 to GH - 1 do
    for GX := 0 to GW - 1 do
    begin
      Idx := GY * GW + GX;
      if not Valid[Idx] then
      begin
        Result.Normals[Idx].X := 0.0;
        Result.Normals[Idx].Y := 0.0;
        Result.Normals[Idx].Z := 1.0;
        Continue;
      end;

      HasLeft := (GX > 0) and Valid[Idx - 1];
      HasRight := (GX < GW - 1) and Valid[Idx + 1];
      if HasLeft then ZLeft := Result.Vertices[Idx - 1].Z else ZLeft := Result.Vertices[Idx].Z;
      if HasRight then ZRight := Result.Vertices[Idx + 1].Z else ZRight := Result.Vertices[Idx].Z;

      if HasLeft and HasRight then
        DzDx := (ZRight - ZLeft) / (2.0 * StepX)
      else if HasRight then
        DzDx := (ZRight - Result.Vertices[Idx].Z) / StepX
      else if HasLeft then
        DzDx := (Result.Vertices[Idx].Z - ZLeft) / StepX
      else
        DzDx := 0.0;

      // GY = 0 maps to +HalfY, so GY - 1 is +StepY and GY + 1 is -StepY in world Y.
      HasUp := (GY > 0) and Valid[Idx - GW];
      HasDown := (GY < GH - 1) and Valid[Idx + GW];
      if HasUp then ZUp := Result.Vertices[Idx - GW].Z else ZUp := Result.Vertices[Idx].Z;
      if HasDown then ZDown := Result.Vertices[Idx + GW].Z else ZDown := Result.Vertices[Idx].Z;

      if HasUp and HasDown then
        DzDy := (ZUp - ZDown) / (2.0 * StepY)
      else if HasUp then
        DzDy := (ZUp - Result.Vertices[Idx].Z) / StepY
      else if HasDown then
        DzDy := (Result.Vertices[Idx].Z - ZDown) / StepY
      else
        DzDy := 0.0;

      Len := Sqrt(DzDx * DzDx + DzDy * DzDy + 1.0);
      if (Len < 1E-12) or IsNan(Len) or IsInfinite(Len) then
      begin
        Result.Normals[Idx].X := 0.0;
        Result.Normals[Idx].Y := 0.0;
        Result.Normals[Idx].Z := 1.0;
      end
      else
      begin
        Result.Normals[Idx].X := -DzDx / Len;
        Result.Normals[Idx].Y := -DzDy / Len;
        Result.Normals[Idx].Z := 1.0 / Len;
      end;
    end;

  TriCap := (GW - 1) * (GH - 1) * 6;
  SetLength(Result.Indices, TriCap);
  IndCount := 0;

  for GY := 0 to GH - 2 do
    for GX := 0 to GW - 2 do
    begin
      I00 := GY * GW + GX;
      I10 := I00 + 1;
      I01 := I00 + GW;
      I11 := I01 + 1;

      if Valid[I00] and Valid[I01] and Valid[I11] then
      begin
        Result.Indices[IndCount] := Cardinal(I00);
        Result.Indices[IndCount + 1] := Cardinal(I01);
        Result.Indices[IndCount + 2] := Cardinal(I11);
        Inc(IndCount, 3);
      end;

      if Valid[I00] and Valid[I11] and Valid[I10] then
      begin
        Result.Indices[IndCount] := Cardinal(I00);
        Result.Indices[IndCount + 1] := Cardinal(I11);
        Result.Indices[IndCount + 2] := Cardinal(I10);
        Inc(IndCount, 3);
      end;
    end;

  SetLength(Result.Indices, IndCount);
end;

end.
