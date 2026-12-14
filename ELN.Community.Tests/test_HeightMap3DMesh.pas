unit test_HeightMap3DMesh;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Math, Winapi.Windows, Vcl.Graphics,
  unit_HeightMap3DMesh;

type
  [TestFixture]
  THeightMap3DMeshTests = class
  private
    function MakeRampPalette: TArray<TColor>;
  public
    [Test] procedure EmptyOrTinyGridReturnsEmptyMesh;
    [Test] procedure FlatSurfaceHasZeroZUnitUpNormalsAndMidPaletteColor;
    [Test] procedure NaNCellsAreSkippedAndNeighborNormalsStayFinite;
    [Test] procedure LargeGridDownsamplesToCapAndPreservesEndpoints;
    [Test] procedure ZeroPhysicalSizeFallsBackToPixelAspect;
    [Test] procedure OutOfRangeSpikesAreClampedToDisplayBounds;
    [Test] procedure SlopedPlaneProducesExpectedUpwardTiltedNormals;
    [Test] procedure BoxAveragedDownsamplingReducesHighFrequencyNoise;
  end;

implementation

function THeightMap3DMeshTests.MakeRampPalette: TArray<TColor>;
var
  I: Integer;
begin
  SetLength(Result, 256);
  for I := 0 to 255 do
    Result[I] := RGB(I, 0, 255 - I);
end;

procedure THeightMap3DMeshTests.EmptyOrTinyGridReturnsEmptyMesh;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
begin
  Pal := MakeRampPalette;

  SetLength(Heights, 0);
  Mesh := BuildHeightMap3DMesh(Heights, 0, 0, 10, 10, 0, 1, Pal);
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Vertices));
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Indices));

  SetLength(Heights, 4);
  Mesh := BuildHeightMap3DMesh(Heights, 1, 4, 10, 10, 0, 1, Pal);
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Vertices));
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Indices));

  SetLength(Heights, 5);
  Mesh := BuildHeightMap3DMesh(Heights, 3, 3, 10, 10, 0, 1, Pal);
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Vertices));
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Indices));
end;

procedure THeightMap3DMeshTests.FlatSurfaceHasZeroZUnitUpNormalsAndMidPaletteColor;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  I: Integer;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, 16);
  for I := 0 to 15 do
    Heights[I] := 5.0;

  Mesh := BuildHeightMap3DMesh(Heights, 4, 4, 100, 100, 5.0, 5.0, Pal);
  Assert.AreEqual(4, Mesh.GridW);
  Assert.AreEqual(4, Mesh.GridH);
  Assert.AreEqual<NativeInt>(16, Length(Mesh.Vertices));
  Assert.AreEqual<NativeInt>(54, Length(Mesh.Indices));

  for I := 0 to High(Mesh.Vertices) do
  begin
    Assert.AreEqual(0.0, Mesh.Vertices[I].Z, 1E-5);
    Assert.AreEqual(0.0, Mesh.Normals[I].X, 1E-5);
    Assert.AreEqual(0.0, Mesh.Normals[I].Y, 1E-5);
    Assert.AreEqual(1.0, Mesh.Normals[I].Z, 1E-5);
    Assert.AreEqual(Byte(128), Mesh.Colors[I].R);
    Assert.AreEqual(Byte(0), Mesh.Colors[I].G);
    Assert.AreEqual(Byte(127), Mesh.Colors[I].B);
  end;
end;

procedure THeightMap3DMeshTests.NaNCellsAreSkippedAndNeighborNormalsStayFinite;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  I: Integer;
  Len: Single;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, 16);
  for I := 0 to 15 do
    Heights[I] := (I mod 4) * 0.25;
  Heights[1 * 4 + 1] := NaN;

  Mesh := BuildHeightMap3DMesh(Heights, 4, 4, 10, 10, 0.0, 0.75, Pal);
  Assert.AreEqual<NativeInt>(16, Length(Mesh.Vertices));
  Assert.AreEqual<NativeInt>(36, Length(Mesh.Indices));

  for I := 0 to High(Mesh.Normals) do
  begin
    Assert.IsFalse(IsNan(Mesh.Normals[I].X) or IsNan(Mesh.Normals[I].Y) or IsNan(Mesh.Normals[I].Z));
    Len := Sqrt(Sqr(Mesh.Normals[I].X) + Sqr(Mesh.Normals[I].Y) + Sqr(Mesh.Normals[I].Z));
    Assert.AreEqual(1.0, Len, 1E-4);
    Assert.IsTrue(Mesh.Normals[I].Z > 0.0);
  end;

  for I := 0 to 15 do
    Heights[I] := NaN;
  Mesh := BuildHeightMap3DMesh(Heights, 4, 4, 10, 10, 0.0, 1.0, Pal);
  Assert.AreEqual<NativeInt>(0, Length(Mesh.Indices));
end;

procedure THeightMap3DMeshTests.LargeGridDownsamplesToCapAndPreservesEndpoints;
const
  W = 400;
  H = 300;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  X, Y: Integer;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      Heights[Y * W + X] := X / (W - 1);

  Mesh := BuildHeightMap3DMesh(Heights, W, H, 200.0, 100.0, 0.0, 1.0, Pal, 64);
  Assert.AreEqual(64, Mesh.GridW);
  Assert.AreEqual(64, Mesh.GridH);
  Assert.AreEqual(0.5, Mesh.HalfX, 1E-5);
  Assert.AreEqual(0.25, Mesh.HalfY, 1E-5);
  Assert.AreEqual(-Mesh.HalfZ, Mesh.Vertices[0].Z, 1E-5);
  Assert.AreEqual(Mesh.HalfZ, Mesh.Vertices[64 * 64 - 1].Z, 1E-5);
end;

procedure THeightMap3DMeshTests.ZeroPhysicalSizeFallsBackToPixelAspect;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  I: Integer;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, 40 * 20);
  for I := 0 to High(Heights) do
    Heights[I] := 0.0;

  Mesh := BuildHeightMap3DMesh(Heights, 40, 20, 0.0, 0.0, 0.0, 1.0, Pal);
  Assert.AreEqual(0.5, Mesh.HalfX, 1E-5);
  Assert.AreEqual(0.25, Mesh.HalfY, 1E-5);
end;

procedure THeightMap3DMeshTests.OutOfRangeSpikesAreClampedToDisplayBounds;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
begin
  Pal := MakeRampPalette;
  Heights := [-100.0, 0.0, 1.0, 500.0];

  Mesh := BuildHeightMap3DMesh(Heights, 2, 2, 10, 10, 0.0, 1.0, Pal);
  Assert.AreEqual(-Mesh.HalfZ, Mesh.Vertices[0].Z, 1E-5);
  Assert.AreEqual(Byte(0), Mesh.Colors[0].R);
  Assert.AreEqual(Byte(255), Mesh.Colors[0].B);

  Assert.AreEqual(Mesh.HalfZ, Mesh.Vertices[3].Z, 1E-5);
  Assert.AreEqual(Byte(255), Mesh.Colors[3].R);
  Assert.AreEqual(Byte(0), Mesh.Colors[3].B);
end;

procedure THeightMap3DMeshTests.SlopedPlaneProducesExpectedUpwardTiltedNormals;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  X, Y, Idx: Integer;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, 25);
  for Y := 0 to 4 do
    for X := 0 to 4 do
      Heights[Y * 5 + X] := X / 4.0;

  Mesh := BuildHeightMap3DMesh(Heights, 5, 5, 10, 10, 0.0, 1.0, Pal);
  Idx := 2 * 5 + 2;
  Assert.IsTrue(Mesh.Normals[Idx].X < -0.1);
  Assert.AreEqual(0.0, Mesh.Normals[Idx].Y, 1E-4);
  Assert.IsTrue(Mesh.Normals[Idx].Z > 0.5);
end;

procedure THeightMap3DMeshTests.BoxAveragedDownsamplingReducesHighFrequencyNoise;
const
  W = 200;
  H = 200;
var
  Heights: TArray<Single>;
  Pal: TArray<TColor>;
  Mesh: THeightMap3DMesh;
  X, Y: Integer;
begin
  Pal := MakeRampPalette;
  SetLength(Heights, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if Odd(X + Y) then
        Heights[Y * W + X] := 1.0
      else
        Heights[Y * W + X] := 0.0;

  Mesh := BuildHeightMap3DMesh(Heights, W, H, 100.0, 100.0, 0.0, 1.0, Pal, 50);
  Assert.AreEqual(50, Mesh.GridW);
  Assert.AreEqual(50, Mesh.GridH);
  Assert.IsTrue(Abs(Mesh.Vertices[25 * 50 + 25].Z) < 0.05);
end;

initialization
  TDUnitX.RegisterTestFixture(THeightMap3DMeshTests);

end.
