program CommunityScientificTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  test_ReportBuilder in 'test_ReportBuilder.pas',
  test_ItemDurability in 'test_ItemDurability.pas',
  test_ScientificIntegrity in 'test_ScientificIntegrity.pas',
  test_XRCProject in 'test_XRCProject.pas',
  test_FIBPSStepRegions in 'test_FIBPSStepRegions.pas',
  test_FIBPSWearTrack in 'test_FIBPSWearTrack.pas',
  test_HeightMap3DMesh in 'test_HeightMap3DMesh.pas',
  test_HeightMapRecovery in 'test_HeightMapRecovery.pas',
  unit_FIBPSData in '..\ViewerPlugins\Viewer.FIBPS\unit_FIBPSData.pas',
  unit_HeightMap3DMesh in '..\ViewerPlugins\Viewer.FIBPS\unit_HeightMap3DMesh.pas',
  unit_HeightMapRecovery in '..\ViewerPlugins\Viewer.FIBPS\unit_HeightMapRecovery.pas',
  unit_ELNPluginTypes in '..\ViewerPlugins\Core\unit_ELNPluginTypes.pas',
  unit_XRCProject in '..\ViewerPlugins\Viewer.XRayCalc\unit_XRCProject.pas',
  unit_XRCProjectOutput in '..\ViewerPlugins\Viewer.XRayCalc\unit_XRCProjectOutput.pas',
  unit_LayerSequence in '..\ViewerPlugins\Viewer.XRayCalc\unit_LayerSequence.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
begin
  try
    TDUnitX.CheckCommandLine;
    Runner := TDUnitX.CreateRunner;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Runner.FailsOnNoAsserts := True;
    Results := Runner.Execute;
    if not Results.AllPassed then System.ExitCode := 1;
  except
    on E: Exception do
    begin
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := 1;
    end;
  end;
end.
