program DesktopRegressionTests;

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  DUnitX.TestFramework,
  DUnitX.Loggers.Console,
  unit_NotebookSettings,
  test_SharedDesktopMutations in 'test_SharedDesktopMutations.pas',
  test_ItemTreeBatch in 'test_ItemTreeBatch.pas',
  test_AddFileSourceFolder in 'test_AddFileSourceFolder.pas',
  test_SharedDesktopViewer in 'test_SharedDesktopViewer.pas',
  test_TemplateDialogLifetime in 'test_TemplateDialogLifetime.pas',
  test_ValueDialogValidation in 'test_ValueDialogValidation.pas',
  test_ValueSourceDesktop in 'test_ValueSourceDesktop.pas',
  test_ReaderValueMapping in 'test_ReaderValueMapping.pas',
  test_ReaderValueStatistics in 'test_ReaderValueStatistics.pas',
  test_DerivedValues in 'test_DerivedValues.pas',
  unit_DepositionData in '..\ViewerPlugins\Viewer.Deposition\unit_DepositionData.pas',
  test_FileIdentity in 'test_FileIdentity.pas',
  test_MCPFileDiscovery in 'test_MCPFileDiscovery.pas',
  test_MCPCountTools in 'test_MCPCountTools.pas',
  test_MCPParamParsing in 'test_MCPParamParsing.pas',
  test_ReadTruncation in 'test_ReadTruncation.pas',
  unit_ReadToolAllowlist in 'unit_ReadToolAllowlist.pas',
  test_ToolAccess in 'test_ToolAccess.pas',
  test_ReadOnlySweep in 'test_ReadOnlySweep.pas',
  test_MCPTransportHooks in 'test_MCPTransportHooks.pas',
  test_DesktopLoadStatements in 'test_DesktopLoadStatements.pas',
  test_LazyCollections in 'test_LazyCollections.pas',
  test_SearchDoubles in 'test_SearchDoubles.pas',
  test_SemanticSearchTool in 'test_SemanticSearchTool.pas',
  test_SemanticSearchDialog in 'test_SemanticSearchDialog.pas',
  test_SearchDateFilter in 'test_SearchDateFilter.pas',
  unit_SearchStatusText in '..\ELN.Desktop\Dialogs\Search\unit_SearchStatusText.pas',
  test_SearchStatusText in 'test_SearchStatusText.pas',
  test_ProjectTreeIdentity in 'test_ProjectTreeIdentity.pas',
  test_ViewerParsers in 'test_ViewerParsers.pas',
  test_ViewerValues in 'test_ViewerValues.pas',
  test_LAMMPSParser in 'test_LAMMPSParser.pas',
  test_XRCProject in 'test_XRCProject.pas',
  unit_ZRWData in '..\ViewerPlugins\Viewer.ZRWViewer\unit_ZRWData.pas',
  unit_ZRWPlateau in '..\ViewerPlugins\Viewer.ZRWViewer\unit_ZRWPlateau.pas',
  test_ZRWData in 'test_ZRWData.pas',
  test_ZRWPlateau in 'test_ZRWPlateau.pas',
  test_AnalysisSettings in 'test_AnalysisSettings.pas',
  unit_ZRWAnalysis in '..\ViewerPlugins\Viewer.ZRWViewer\unit_ZRWAnalysis.pas',
  test_ZRWExtraction in 'test_ZRWExtraction.pas',
  test_ZRWViewerSelection in 'test_ZRWViewerSelection.pas',
  unit_ZRWForce in '..\ViewerPlugins\Viewer.ZRWViewer\unit_ZRWForce.pas',
  unit_ZRWPackage in '..\ViewerPlugins\Viewer.ZRWViewer\unit_ZRWPackage.pas',
  test_ZRWPackage in 'test_ZRWPackage.pas',
  unit_MitFileParser in '..\ViewerPlugins\Viewer.MitFile\unit_MitFileParser.pas',
  unit_MitAnalysis in '..\ViewerPlugins\Viewer.MitFile\unit_MitAnalysis.pas',
  test_MitReader in 'test_MitReader.pas',
  test_MitMcp in 'test_MitMcp.pas',
  test_ElnAnalysisSettings in 'test_ElnAnalysisSettings.pas',
  test_SeriesModel in 'test_SeriesModel.pas',
  test_SeriesTable in 'test_SeriesTable.pas',
  test_SeriesExport in 'test_SeriesExport.pas',
  test_SeriesVM in 'test_SeriesVM.pas',
  test_SeriesTaguchi in 'test_SeriesTaguchi.pas',
  unit_HypothesisLabels in '..\ELN.Desktop\ViewModels\unit_HypothesisLabels.pas',
  unit_HypothesesVM in '..\ELN.Desktop\ViewModels\unit_HypothesesVM.pas',
  test_HypothesisClarity in 'test_HypothesisClarity.pas',
  test_SeriesLinkVM in 'test_SeriesLinkVM.pas',
  test_SeriesDialogs in 'test_SeriesDialogs.pas',
  test_SharedViewerRegressions in '..\ViewerPlugins\Viewer.ColumnarData\test\test_SharedViewerRegressions.pas',
  test_ProtocolExtractionRegressions in '..\ViewerPlugins\Core.Protocol\test_ProtocolExtractionRegressions.pas',
  test_MarkdownContextRegressions in '..\ViewerPlugins\Viewer.Markdown\test\test_MarkdownContextRegressions.pas',
  test_GoToValue in 'test_GoToValue.pas';

var
  Runner: ITestRunner;
  Results: IRunResults;
  SettingsRoot: string;
begin
  try
    SettingsRoot := TPath.Combine(TPath.GetTempPath,
      'ELN_DesktopRegression_' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(SettingsRoot);
    try
      TNotebookSettings.SetConfigFile(TPath.Combine(SettingsRoot, 'settings.ini'));
      Application.Initialize;
      TDUnitX.CheckCommandLine;
      Runner := TDUnitX.CreateRunner;
      Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
      Runner.FailsOnNoAsserts := True;
      Results := Runner.Execute;
      if not Results.AllPassed then System.ExitCode := 1;
    finally
      TDirectory.Delete(SettingsRoot, True);
    end;
  except
    on E: Exception do
    begin
      System.Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode := 1;
    end;
  end;
end.
