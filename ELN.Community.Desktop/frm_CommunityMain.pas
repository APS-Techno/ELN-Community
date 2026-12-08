unit frm_CommunityMain;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  System.Generics.Collections, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Menus, Vcl.Dialogs, RzCommon, RzPanel, RzSplit, RzStatus,
  frame_ProjectsPanel, frame_ItemTree, frame_ContentViewer, frame_Dashboard,
  frm_HypothesesWindow, frm_SeriesWindow,
  unit_ELNThumbnailList, unit_PreviewMessages, unit_LocalNotebook,
  unit_NotebookSettings, unit_ELNPluginCore, unit_SearchPassages,
  unit_SemanticSearchApi, unit_SemanticSearchService;

type
  TWorkingFile = record
    Path: string;
  end;

  TfrmCommunityMain = class(TForm)
    MainMenu: TMainMenu;
    miFile: TMenuItem;
    miNew: TMenuItem;
    miOpen: TMenuItem;
    miRecent: TMenuItem;
    miRecent1: TMenuItem;
    miRecent2: TMenuItem;
    miRecent3: TMenuItem;
    miRecent4: TMenuItem;
    miRecent5: TMenuItem;
    miRecent6: TMenuItem;
    miRecent7: TMenuItem;
    miRecent8: TMenuItem;
    miRecentSeparator: TMenuItem;
    miClearRecent: TMenuItem;
    miCloseNotebook: TMenuItem;
    miImport: TMenuItem;
    miExport: TMenuItem;
    miReport: TMenuItem;
    miExit: TMenuItem;
    miProject: TMenuItem;
    miNewProject: TMenuItem;
    miNewGroup: TMenuItem;
    miNewFolder: TMenuItem;
    miTopicWiki: TMenuItem;
    miEditProject: TMenuItem;
    miArchive: TMenuItem;
    miHypotheses: TMenuItem;
    miSeries: TMenuItem;
    miDeleteProject: TMenuItem;
    miRefreshProjects: TMenuItem;
    miArchived: TMenuItem;
    miItem: TMenuItem;
    miProcedure: TMenuItem;
    miSpecimen: TMenuItem;
    miAction: TMenuItem;
    miFromTemplate: TMenuItem;
    miAddFile: TMenuItem;
    miAddNote: TMenuItem;
    miAddProtocol: TMenuItem;
    miAddValue: TMenuItem;
    miEditItem: TMenuItem;
    miDuplicate: TMenuItem;
    miLinks: TMenuItem;
    miDeleteItem: TMenuItem;
    miRefreshItems: TMenuItem;
    miData: TMenuItem;
    miFileTypes: TMenuItem;
    miEquipmentTypes: TMenuItem;
    miEquipment: TMenuItem;
    miActionTypes: TMenuItem;
    miValueTypes: TMenuItem;
    miLinkTypes: TMenuItem;
    miTemplates: TMenuItem;
    miExperimentTemplates: TMenuItem;
    miTags: TMenuItem;
    miNavigate: TMenuItem;
    miSearch: TMenuItem;
    miGoTo: TMenuItem;
    miGoToValue: TMenuItem;
    miNavigateSep: TMenuItem;
    miDashboard: TMenuItem;
    miTools: TMenuItem;
    miAnalysis: TMenuItem;
    miUnits: TMenuItem;
    miReview: TMenuItem;
    miAudit: TMenuItem;
    miAuditRules: TMenuItem;
    miCompleteness: TMenuItem;
    miRecycle: TMenuItem;
    miSaveDraft: TMenuItem;
    miReloadDraft: TMenuItem;
    miPreferences: TMenuItem;
    miSemanticSearch: TMenuItem;
    miHelp: TMenuItem;
    miContents: TMenuItem;
    miShortcuts: TMenuItem;
    miAbout: TMenuItem;
    StatusBar: TRzStatusBar;
    StatusNotebook: TRzStatusPane;
    StatusFile: TRzStatusPane;
    StatusVersion: TRzStatusPane;
    StatusTextbook: TRzGlyphStatus;
    spMain: TRzSplitter;
    spCenter: TRzSplitter;
    spRight: TRzSplitter;
    frmProjects: TframeProjectTree;
    frmItems: TframeItemTree;
    frmContentViewer: TframeContentViewer;
    frmDashboard: TframeDashboard;
    FileThumbnailList: TELNThumbnailList;
    pnlWelcome: TRzPanel;
    lblWelcome: TLabel;
    btnNew: TButton;
    btnOpen: TButton;
    OpenNotebookDialog: TOpenDialog;
    NewNotebookDialog: TSaveDialog;
    StorageDialog: TFileOpenDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormAfterMonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
    procedure NewNotebookClick(Sender: TObject);
    procedure OpenNotebookClick(Sender: TObject);
    procedure RecentNotebookClick(Sender: TObject);
    procedure ClearRecentClick(Sender: TObject);
    procedure CloseNotebookClick(Sender: TObject);
    procedure ExitClick(Sender: TObject);
    procedure CommandClick(Sender: TObject);
    procedure PreferencesClick(Sender: TObject);
    procedure SemanticSearchClick(Sender: TObject);
    procedure StatusTextbookClick(Sender: TObject);
    procedure pnlWelcomeResize(Sender: TObject);
  private
    FNotebook: TLocalNotebook;
    FSettings: TNotebookSettings;
    FWorkingRoot: string;
    FDatabasePath: string;
    FStorageRoot: string;
    FStartupNotebook: string;
    FStartupStorage: string;
    FPluginsPath: string;
    FFiles: TDictionary<Int64, TWorkingFile>;
    FRecentNotebooks: TStringList;
    FCurrentFileId: Int64;
    FStarted: Boolean;
    FClosing: Boolean;
    FEditorCloseEvent: TCloseEvent;
    FEditorCloseAccepted: Boolean;
    FEditorCloseFree: Boolean;
    FSemanticSearch: TSemanticSearchService;
    FLocalSearch: ISemanticSearch;
    FSearchSource: ISearchDocumentSource;
    FSearchReader: IFileContentReader;
    FSearchSetupError: string;
    FHypothesesWindow: TfrmHypothesesWindow;
    FSeriesWindow: TfrmSeriesWindow;
    procedure StartSemanticSearch;
    procedure ReleaseSemanticSearch;
    procedure OpenSearch;
    function SemanticIndexText: string;
    procedure EditorClosing(Sender: TObject; var Action: TCloseAction);
    procedure SetNotebookUI(Opened: Boolean);
    procedure WireCommands;
    procedure BindNotebook(Notebook: TLocalNotebook; const DatabasePath: string;
      Fresh: Boolean);
    procedure ReleaseNotebook;
    procedure SwitchNotebook(const DatabasePath: string);
    procedure LoadRecentNotebooks;
    procedure SaveRecentNotebooks;
    procedure AddRecentNotebook(const DatabasePath: string);
    procedure UpdateRecentMenu;
    function OpenNotebookWithUpgrade(const DatabasePath,
      StorageRoot: string): TLocalNotebook;
    function OpenNotebookChoosingStorage(const DatabasePath: string): TLocalNotebook;
    function PrepareFile(FileId: Int64): string;
    procedure DisplayFile(FileId: Int64);
    procedure OpenFile(FileId: Int64);
    function SaveDraft(FileId: Int64): Boolean;
    function FinishEditorsAndDrafts: Boolean;
    procedure ReloadDraft(FileId: Int64);
    function RefreshChangedFile(FileId: Int64; ExplicitReload: Boolean): Boolean;
    procedure InitializeCatalogs(Fresh: Boolean);
    procedure ApplyAppearance;
    procedure NavigateItem(Sender: TObject; ProjectId, FolderId, ItemId: Integer);
    procedure WindowNavigateItem(Sender: TObject; ProjectId, FolderId, ItemId: Integer);
    procedure OpenHypotheses(Sender: TObject; ProjectId, HypothesisId: Integer);
    procedure OpenSeries(Sender: TObject; ProjectId, SeriesId: Integer);
    procedure RunsChanged(Sender: TObject);
    procedure SeriesItemsChanged(Sender: TObject);
    procedure DecisionsChanged(Sender: TObject);
    procedure ImportPackage;
    procedure WMImageClick(var Msg: TMessage); message WM_ELN_IMAGECLICK;
    procedure WMImageDblClick(var Msg: TMessage); message WM_ELN_IMAGEDBLCLICK;
    procedure WMImageContext(var Msg: TMessage); message WM_ELN_IMAGECONTEXT;
    procedure WMFileSelected(var Msg: TMessage); message WM_ELN_FILESELECTED;
    procedure WMFileChanged(var Msg: TMessage); message WM_ELN_FILECHANGED;
  public
    procedure RefreshSemanticIndex;
    property SemanticSearch: TSemanticSearchService read FSemanticSearch;
  end;

var
  frmCommunityMain: TfrmCommunityMain;

implementation

{$R *.dfm}

uses
  System.IOUtils, System.UITypes, Winapi.ShellAPI, Vcl.Themes, Vcl.ActnList,
  IdHashMessageDigest, unit_DataModel, unit_Item, unit_User, unit_ValueTypeCategories,
  unit_LocalElnFileService, unit_ElnFileEnumerator, unit_ElnAnalysisSettings, unit_ElnLinkHandler,
  dm_TreeImages, unit_TreeAppearance, unit_TreeLook, unit_ELNThemeHelper,
  unit_ServiceImport, unit_FileTypeIconSeeder, unit_PackageImport, unit_ConflictHandler, dlg_Conflict,
  frm_LocalProfile, frm_CommunityPreferences,
  editor_FileTypes, editor_EquipmentTypes, editor_Equipment, editor_ActionTypes,
  editor_ValueTypes, editor_LinkTypes, editor_ProtocolTemplates,
  dlg_PackageImport, dlg_ProtocolReview, dlg_AuditLog, dlg_AuditRuleEditor,
  dlg_AuditReport, dlg_ExperimentTemplate, dlg_RecycleBin, dlg_TagManager,
  dlg_Search, dlg_GoToItem, dlg_UnitConverter, dlg_HelpViewer, dlg_About,
  dlg_SearchSetup, unit_TextEmbedder, unit_SearchArtifacts, unit_SearchDocumentProvider,
  unit_PdfiumApi, unit_CrossEncoder, unit_MainThreadSearchSource,
  unit_LocalSemanticSearch, unit_SemanticSearchFilter, frm_Analysis;

const
  RecentNotebookLimit = 8;
  TextbookUrl = 'https://oleksiypenkov.github.io/MasteringELN/';

function GetExeVersion: string;
var
  Size, Handle: DWORD;
  Buffer: TBytes;
  FixedInfo: PVSFixedFileInfo;
  InfoLen: UINT;
begin
  Result := '';
  Size := GetFileVersionInfoSize(PChar(Application.ExeName), Handle);
  if Size = 0 then Exit;
  SetLength(Buffer, Size);
  if not GetFileVersionInfo(PChar(Application.ExeName), Handle, Size, @Buffer[0]) then Exit;
  if VerQueryValue(@Buffer[0], '\', Pointer(FixedInfo), InfoLen) then
    Result := Format('%d.%d.%d.%d', [
      HiWord(FixedInfo.dwFileVersionMS), LoWord(FixedInfo.dwFileVersionMS),
      HiWord(FixedInfo.dwFileVersionLS), LoWord(FixedInfo.dwFileVersionLS)]);
end;

function WorkingHash(const Path: string): string;
var
  Stream: TFileStream;
  Hash: TIdHashMessageDigest5;
begin
  Stream := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    Hash := TIdHashMessageDigest5.Create;
    try
      Result := Hash.HashStreamAsHex(Stream);
    finally
      Hash.Free;
    end;
  finally
    Stream.Free;
  end;
end;

procedure TfrmCommunityMain.FormCreate(Sender: TObject);
var
  ConfigPath: string;
  I: Integer;
  Key, Value: string;
begin
  StatusVersion.Caption := GetExeVersion;
  StatusTextbook.Hint := TextbookUrl;
  FFiles := TDictionary<Int64, TWorkingFile>.Create;
  FRecentNotebooks := TStringList.Create;
  ConfigPath := TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'),
    'ELN Community\desktop.ini');
  I := 1;
  while I <= ParamCount do
  begin
    Key := ParamStr(I);
    if not ((Key = '--notebook') or (Key = '--storage') or
      (Key = '--config') or (Key = '--plugins')) then
      raise EArgumentException.Create('Unknown Community argument: ' + Key);
    Inc(I);
    if (I > ParamCount) or (Copy(ParamStr(I), 1, 2) = '--') then
      raise EArgumentException.Create('Missing value for ' + Key);
    Value := TPath.GetFullPath(ParamStr(I));
    if Key = '--notebook' then FStartupNotebook := Value
    else if Key = '--storage' then FStartupStorage := Value
    else if Key = '--config' then ConfigPath := Value
    else FPluginsPath := Value;
    Inc(I);
  end;
  if (FStartupStorage <> '') and (FStartupNotebook = '') then
    raise EArgumentException.Create('--storage requires --notebook');
  ForceDirectories(ExtractFilePath(ConfigPath));
  TNotebookSettings.SetConfigFile(ConfigPath);
  FSettings := TNotebookSettings.Create(ConfigPath);
  LoadRecentNotebooks;
  if FPluginsPath = '' then FPluginsPath := FSettings.PluginsDir;
  if FPluginsPath = '' then FPluginsPath := ExtractFilePath(Application.ExeName) + 'Plugins';
  ThemePluginsEnabled := FSettings.DarkCharts;
  Appearance.Load(FSettings);
  dmTreeImages.ApplyThemeIcons;
  dmTreeImages.LoadGlyph(frmItems.btnClearSearch.Glyph, 'Clear', 24);
  dmTreeImages.LoadGlyph(frmProjects.btnClearSearch.Glyph, 'Clear', 24);
  dmTreeImages.LoadGlyph(frmDashboard.btnRefresh.Glyph, 'Refresh', 32);
  frmContentViewer.Init(FPluginsPath);
  frmContentViewer.SetDashboard(frmDashboard);
  frmDashboard.Visible := True;
  frmDashboard.OnNavigateItem := NavigateItem;
  frmDashboard.OnOpenHypothesis := OpenHypotheses;
  frmProjects.OnAuditNavigate := NavigateItem;
  frmProjects.OnOpenHypotheses := OpenHypotheses;
  frmProjects.OnOpenSeries := OpenSeries;
  frmItems.OnNavigateItem := NavigateItem;
  frmItems.OnOpenHypotheses := OpenHypotheses;
  frmItems.OnOpenSeries := OpenSeries;
  frmItems.OnPrepareFile := PrepareFile;
  frmItems.OnHypothesisDecisionsChanged := DecisionsChanged;
  FHypothesesWindow := TfrmHypothesesWindow.Create(Self);
  FHypothesesWindow.View.OnNavigateItem := WindowNavigateItem;
  FHypothesesWindow.View.OnRunsChanged := RunsChanged;
  FHypothesesWindow.View.OnDecisionsChanged := RunsChanged;
  FHypothesesWindow.View.OnGetSelectedItemId := frmItems.SelectedItemId;
  FSeriesWindow := TfrmSeriesWindow.Create(Self);
  FSeriesWindow.View.OnNavigateItem := WindowNavigateItem;
  FSeriesWindow.View.OnItemsChanged := SeriesItemsChanged;
  TConflictHandler.OnConflict := function(const Text: string): TConflictResolution
    begin Result := ShowConflictDialog(Text); end;
  spMain.Percent := FSettings.LoadUIValue('CommunityMain', 'ProjectsPercent', spMain.Percent);
  spCenter.Percent := FSettings.LoadUIValue('CommunityMain', 'ItemsPercent', spCenter.Percent);
  spRight.Percent := FSettings.LoadUIValue('CommunityMain', 'ViewerPercent', spRight.Percent);
  SetNotebookUI(False);
  ApplyAppearance;
  pnlWelcomeResize(pnlWelcome);
end;

procedure TfrmCommunityMain.FormShow(Sender: TObject);
var
  Notebook: TLocalNotebook;
begin
  if FStarted then Exit;
  FStarted := True;
  if FStartupNotebook = '' then
    FStartupNotebook := FSettings.LoadUIString('CommunityMain', 'LastNotebook', '');
  if FStartupNotebook = '' then Exit;
  try
    if FStartupStorage = '' then
      Notebook := OpenNotebookChoosingStorage(FStartupNotebook)
    else
    begin
      if not TDirectory.Exists(FStartupStorage) then
        raise ELocalNotebookError.Create('Attachment directory is unavailable: ' + FStartupStorage);
      Notebook := OpenNotebookWithUpgrade(FStartupNotebook, FStartupStorage);
    end;
    if not Assigned(Notebook) then Exit;
    try
      BindNotebook(Notebook, FStartupNotebook, False);
      Notebook := nil;
    finally
      Notebook.Free;
    end;
  except
    on E: Exception do
      MessageDlg('Could not open notebook:' + sLineBreak + FStartupNotebook +
        sLineBreak + E.Message + sLineBreak +
        'Choose File > Open Notebook to select a notebook.',
        mtError, [mbOK], 0);
  end;
end;

procedure TfrmCommunityMain.pnlWelcomeResize(Sender: TObject);
var
  Bounds: TRect;
  DeltaX, DeltaY: Integer;
begin
  // The panel can resize while the DFM is still streaming its children.
  if not Assigned(lblWelcome) or not Assigned(btnNew) or not Assigned(btnOpen) then Exit;
  Bounds := lblWelcome.BoundsRect;
  Winapi.Windows.UnionRect(Bounds, Bounds, btnNew.BoundsRect);
  Winapi.Windows.UnionRect(Bounds, Bounds, btnOpen.BoundsRect);
  DeltaX := (pnlWelcome.ClientWidth - Bounds.Width) div 2 - Bounds.Left;
  DeltaY := (pnlWelcome.ClientHeight - Bounds.Height) div 2 - Bounds.Top;
  if (DeltaX = 0) and (DeltaY = 0) then Exit;
  lblWelcome.SetBounds(lblWelcome.Left + DeltaX, lblWelcome.Top + DeltaY,
    lblWelcome.Width, lblWelcome.Height);
  btnNew.SetBounds(btnNew.Left + DeltaX, btnNew.Top + DeltaY,
    btnNew.Width, btnNew.Height);
  btnOpen.SetBounds(btnOpen.Left + DeltaX, btnOpen.Top + DeltaY,
    btnOpen.Width, btnOpen.Height);
end;

procedure TfrmCommunityMain.SetNotebookUI(Opened: Boolean);
begin
  spMain.Visible := Opened;
  pnlWelcome.Visible := not Opened;
  miCloseNotebook.Enabled := Opened;
  miImport.Enabled := Opened;
  miExport.Enabled := Opened;
  miReport.Enabled := Opened;
  miProject.Enabled := Opened;
  miItem.Enabled := Opened;
  miData.Enabled := Opened;
  miSearch.Enabled := Opened;
  miGoTo.Enabled := Opened;
  miGoToValue.Enabled := Opened;
  miDashboard.Enabled := Opened;
  miAnalysis.Enabled := Opened;
  miUnits.Enabled := Opened;
  miReview.Enabled := Opened;
  miAudit.Enabled := Opened;
  miAuditRules.Enabled := Opened;
  miCompleteness.Enabled := Opened;
  miRecycle.Enabled := Opened;
  miSaveDraft.Enabled := Opened and FFiles.ContainsKey(FCurrentFileId);
  miReloadDraft.Enabled := miSaveDraft.Enabled;
  if not Opened then
  begin
    Caption := 'ELN Community';
    StatusNotebook.Caption := 'No notebook open';
    StatusFile.Caption := '';
  end;
  UpdateRecentMenu;
end;

procedure TfrmCommunityMain.WireCommands;

  procedure WireMenu(mi: TMenuItem; act: TAction);
  var
    LImageIndex: Integer;
    LImageName: string;
  begin
    LImageIndex := mi.ImageIndex;
    LImageName := mi.ImageName;
    mi.Action := act;
    mi.ImageIndex := LImageIndex;
    mi.ImageName := LImageName;
  end;

begin
  WireMenu(miNewProject, frmProjects.actNewProject);
  WireMenu(miNewGroup, frmProjects.actNewGroup);
  WireMenu(miNewFolder, frmProjects.actNewFolder);
  WireMenu(miTopicWiki, frmProjects.actNewTopicWiki);
  WireMenu(miEditProject, frmProjects.actEdit);
  WireMenu(miArchive, frmProjects.actArchive);
  WireMenu(miHypotheses, frmProjects.actHypotheses);
  WireMenu(miSeries, frmProjects.actSeries);
  WireMenu(miDeleteProject, frmProjects.actDelete);
  WireMenu(miRefreshProjects, frmProjects.actRefresh);
  WireMenu(miArchived, frmProjects.actShowArchived);
  WireMenu(miProcedure, frmItems.actNewProc);
  WireMenu(miSpecimen, frmItems.actNewItem);
  WireMenu(miAction, frmItems.actNewAction);
  WireMenu(miFromTemplate, frmItems.actNewFromTemplate);
  WireMenu(miAddFile, frmItems.actAddFile);
  WireMenu(miAddNote, frmItems.actAddNote);
  WireMenu(miAddProtocol, frmItems.actAddProtocol);
  WireMenu(miAddValue, frmItems.actAddValue);
  WireMenu(miEditItem, frmItems.actEdit);
  WireMenu(miDuplicate, frmItems.actDuplicate);
  WireMenu(miLinks, frmItems.actLinks);
  WireMenu(miDeleteItem, frmItems.actDelete);
  WireMenu(miRefreshItems, frmItems.actRefresh);
  WireMenu(miExport, frmItems.actExport);
  WireMenu(miReport, frmItems.actReport);
end;

procedure TfrmCommunityMain.BindNotebook(Notebook: TLocalNotebook;
  const DatabasePath: string; Fresh: Boolean);
var
  Id: TGUID;
begin
  FNotebook := Notebook;
  FDatabasePath := TPath.GetFullPath(DatabasePath);
  FStorageRoot := Notebook.StorageRoot;
  try
    Model := TDataModel.Create(Notebook.Connection, Notebook.Principal.Id,
      Notebook.AccessPolicy, Notebook.Storage);
    FSettings.StorageRoot := IncludeTrailingPathDelimiter(FStorageRoot);
    InitializeCatalogs(Fresh);
    Model.History.LoadHistory(Model.User.Id);
    Model.TreeState.Load(Model.User.Id);
    CreateGUID(Id);
    FWorkingRoot := TPath.Combine(TPath.GetTempPath, 'ELNCommunity-' + GUIDToString(Id));
    ForceDirectories(FWorkingRoot);
    InstallLocalElnFileService(Model.Manager, Model.User.Id, Notebook.AccessPolicy,
      Model.Storage, FStorageRoot, FWorkingRoot);
    InstallElnFileEnumerator;
    InstallElnAnalysisSettings;
    InstallElnLinkHandler(
      procedure(ProjectId, FolderId, ItemId: Integer)
      begin
        NavigateItem(Self, ProjectId, FolderId, ItemId);
      end,
      procedure(ProjectId, FolderId, ItemId, ValueId: Integer)
      begin
        NavigateItem(Self, ProjectId, FolderId, ItemId);
        // The link may come from a WebView2 event handler; a modal dialog there is unsupported reentrancy.
        TThread.ForceQueue(nil,
          procedure
          begin
            frmItems.EditItemAtValue(ValueId);
          end);
      end);
    frmProjects.Init;
    frmItems.Init(FileThumbnailList, frmContentViewer, spRight);
    frmItems.SetShowItemIDs(FSettings.ShowItemIDs);
    WireCommands;
    frmDashboard.LoadData(Model.User.Role);
    SetNotebookUI(True);
    miData.Enabled := Model.Access.CanEditReferenceData(Model.Manager, Model.User);
    Caption := 'ELN Community - ' + ExtractFileName(FDatabasePath);
    StatusNotebook.Caption := Model.User.FirstName + ' ' + Model.User.LastName +
      ' | ' + FDatabasePath;
    ApplyAppearance;
    frmProjects.RestoreLastSelection;
    if FSettings.ShowDashboard then frmContentViewer.ShowDashboard;
    FSettings.SaveUIString('CommunityMain', 'LastNotebook', FDatabasePath);
    AddRecentNotebook(FDatabasePath);
    StartSemanticSearch;
  except
    // The caller still owns the notebook if binding fails.
    FNotebook := nil;
    ReleaseNotebook;
    raise;
  end;
end;

procedure TfrmCommunityMain.InitializeCatalogs(Fresh: Boolean);
var
  Importer: TServiceImporter;
  ImportResult: TImportResult;
  I: Integer;
  TemplatesDir, TemplatePath, Path, Warnings: string;
begin
  ResetValueTypeCategories;
  if Fresh then
  begin
    Importer := TServiceImporter.Create(Model.Manager, Model.User.Id);
    try
      ImportResult := Importer.ImportAll(ExtractFilePath(Application.ExeName) + 'CSV');
      try
        if not ImportResult.Success then
          raise Exception.Create('Scientific catalog import failed. The new notebook is retained; use the reference-data editors to inspect it.');
        for I := Low(ImportResult.Results) to High(ImportResult.Results) do
          if ImportResult.Results[I].Errors > 0 then
            raise Exception.CreateFmt('Scientific catalog %s has %d import errors. The new notebook is retained.',
              [ImportResult.Results[I].EntityName, ImportResult.Results[I].Errors]);
      finally
        for I := Low(ImportResult.Results) to High(ImportResult.Results) do
          ImportResult.Results[I].ErrorMessages.Free;
      end;
    finally
      Importer.Free;
    end;
    Model.LinkTypes.CreateDefaultData;
    TFileTypeIconSeeder.SeedIcons(Model.FileTypes);
  end;
  Model.ValueTypes.LoadCategories(Fresh);
  if Fresh then
  begin
    TemplatesDir := FSettings.TemplatesDir;
    if TemplatesDir = '' then TemplatesDir := ExtractFilePath(Application.ExeName) + 'ProtocolTemplates';
    Model.Templates.CreateDefaultTemplates(TemplatesDir, Model.User.Id);
    Model.Templates.UpdateTemplateCategories(TemplatesDir);
    Path := ExtractFilePath(Application.ExeName) + 'ExperimentTemplates';
    if TDirectory.Exists(Path) then
      for TemplatePath in TDirectory.GetFiles(Path, '*.elntemplate') do
        Model.ExperimentTemplates.ImportTemplateFromFile(TemplatePath, Model.User.Id, Warnings);
  end;
end;

procedure TfrmCommunityMain.StartSemanticSearch;
var
  Root: string;
  Reranker: TCrossEncoderFactory;
begin
  if (Model = nil) or (FSemanticSearch <> nil) or not SearchArtifactsReady then
    Exit;
  FSearchSetupError := '';
  Root := SearchArtifactRoot;
  Reranker := nil;
  if CrossEncoderInstalled(Root) then
    Reranker := CrossEncoderFactory(Root);
  try
    FSearchSource := TMainThreadSearchSource.Create(TNotebookDocumentProvider.Create(Model.Manager));
    FSearchReader := TStorageFileReader.Create(Model.Storage);
    FSemanticSearch := TSemanticSearchService.Create(
      ChangeFileExt(FDatabasePath, '') + '.search.sqlite',
      E5EmbedderFactory(Root), Reranker, FSearchSource, SearchPdfiumLibraryPath);
    FLocalSearch := TLocalSemanticSearch.Create(FSemanticSearch,
      MainThreadFilterResolver(SemanticFilterResolver(Model.Manager)),
      MainThreadLimitDescriber(ValueLimitDescriber(Model.Manager)));
    RefreshSemanticIndex;
  except
    on E: Exception do
    begin
      FSearchSetupError := E.Message;
      ReleaseSemanticSearch;
    end;
  end;
end;

procedure TfrmCommunityMain.ReleaseSemanticSearch;
begin
  TdlgSearch.ReleaseSemantic;
  FLocalSearch := nil;
  FreeAndNil(FSemanticSearch);
  ReleasePdfiumApi;
  FSearchSource := nil;
  FSearchReader := nil;
end;

procedure TfrmCommunityMain.RefreshSemanticIndex;
begin
  if (FSemanticSearch = nil) or (FSemanticSearch.Status.State = ssSyncing) then
    Exit;
  FSearchSetupError := '';
  try
    FSemanticSearch.StartSync(FSearchSource.ReadSnapshot(nil), FSearchReader, nil,
      procedure(Status: TSemanticSearchStatus)
      begin
      end);
  except
    on E: Exception do
      FSearchSetupError := E.Message;
  end;
end;

function TfrmCommunityMain.SemanticIndexText: string;
var
  Status: TSemanticSearchStatus;
begin
  if FSearchSetupError <> '' then
    Exit('Failed: ' + FSearchSetupError);
  if FSemanticSearch = nil then
  begin
    if Model = nil then
      Exit('No notebook is open');
    Exit('Not active');
  end;
  Status := FSemanticSearch.Status;
  case Status.State of
    ssSyncing:
      if Status.Phase = spExtracting then
        Result := Format('Reading files%s %d/%d', [#$2026, Status.FilesDone, Status.FilesTotal])
      else
        Result := Format('Indexing %d passages pending', [Status.PendingPassages]);
    ssFailed: Result := 'Failed: ' + Status.LastError;
  else
    Result := Format('%d passages indexed', [Status.IndexedPassages]);
  end;
end;

procedure TfrmCommunityMain.SemanticSearchClick(Sender: TObject);
begin
  TdlgSearchSetup.Execute(ReleaseSemanticSearch, StartSemanticSearch, SemanticIndexText);
end;

procedure TfrmCommunityMain.StatusTextbookClick(Sender: TObject);
begin
  ShellExecute(Handle, 'open', TextbookUrl, nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmCommunityMain.OpenSearch;
var
  ProjectIds: TArray<Integer>;
begin
  RefreshSemanticIndex;
  ProjectIds := frmProjects.ShownProjectIds;
  TdlgSearch.Execute(NavigateItem, FLocalSearch, ProjectIds);
end;

procedure TfrmCommunityMain.ReleaseNotebook;
begin
  TdlgSearch.CloseInstance;
  ReleaseSemanticSearch;
  FSearchSetupError := '';
  frmContentViewer.ResetSession;
  if Assigned(FHypothesesWindow) then
    FHypothesesWindow.ResetSession;
  if Assigned(FSeriesWindow) then
    FSeriesWindow.ResetSession;
  frmDashboard.ClearEntities;
  frmItems.ResetSession;
  frmProjects.ResetSession;
  UninstallElnLinkHandler;
  UninstallElnFileEnumerator;
  UninstallElnAnalysisSettings;
  UninstallLocalElnFileService;
  FCurrentFileId := 0;
  FFiles.Clear;
  FreeAndNil(Model);
  FreeAndNil(FNotebook);
  FWorkingRoot := '';
  FDatabasePath := '';
  FStorageRoot := '';
  SetNotebookUI(False);
end;

function TfrmCommunityMain.OpenNotebookWithUpgrade(const DatabasePath,
  StorageRoot: string): TLocalNotebook;
var
  BackupPath: string;
begin
  try
    Exit(TLocalNotebook.Open(DatabasePath, StorageRoot));
  except
    on ELocalNotebookUpgradeRequired do
      if MessageDlg('The notebook' + sLineBreak + DatabasePath + sLineBreak +
        'needs an upgrade to notebook format 7, the only format this version opens.' +
        sLineBreak + sLineBreak +
        'The upgrade first copies the database beside it as a backup, then ' +
        'adds value mappings, conversion provenance, Derived value storage, ' +
        'experiment series and value revision history. Older ELN Community versions cannot open the ' +
        'upgraded notebook.' +
        sLineBreak + sLineBreak + 'Upgrade the notebook now?',
        mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then
        Exit(nil);
  end;
  BackupPath := TLocalNotebook.Upgrade(DatabasePath);
  MessageDlg('The notebook now uses format 7. The original copy is kept at:' +
    sLineBreak + BackupPath, mtInformation, [mbOK], 0);
  Result := TLocalNotebook.Open(DatabasePath, StorageRoot);
end;

function TfrmCommunityMain.OpenNotebookChoosingStorage(
  const DatabasePath: string): TLocalNotebook;
var
  Reason: string;
begin
  Reason := '';
  try
    Exit(OpenNotebookWithUpgrade(DatabasePath, ''));
  except
    on E: ELocalNotebookStorageUnavailable do
      Reason := E.Message;
    on ELocalNotebookStorageRequired do
      Reason := '';
  end;
  if Reason <> '' then
    MessageDlg(Reason + sLineBreak + 'Choose the attachment directory of' +
      sLineBreak + DatabasePath, mtWarning, [mbOK], 0);
  StorageDialog.Title := 'Choose the attachment directory of ' + ExtractFileName(DatabasePath);
  StorageDialog.DefaultFolder := ExtractFileDir(TPath.GetFullPath(DatabasePath));
  StorageDialog.FileName := '';
  if not StorageDialog.Execute then Exit(nil);
  Result := OpenNotebookWithUpgrade(DatabasePath, StorageDialog.FileName);
  if not Assigned(Result) then Exit;
  try
    if Result.CanRememberStorageRoot and (MessageDlg(
      'Remember this attachment directory in the notebook?' + sLineBreak +
      Result.StorageRoot + sLineBreak + sLineBreak +
      'The notebook then opens without asking for it, also after you move ' +
      'the notebook folder.', mtConfirmation, [mbYes, mbNo], 0) = mrYes) then
      Result.RememberStorageRoot;
  except
    Result.Free;
    raise;
  end;
end;

function TfrmCommunityMain.PrepareFile(FileId: Int64): string;
var
  Working: TWorkingFile;
begin
  Result := PrepareLocalElnFile(FileId);
  Working.Path := Result;
  FFiles.AddOrSetValue(FileId, Working);
end;

procedure TfrmCommunityMain.DisplayFile(FileId: Int64);
var
  Path: string;
begin
  if not Assigned(Model) or (FileId <= 0) then Exit;
  Path := PrepareFile(FileId);
  FCurrentFileId := FileId;
  miSaveDraft.Enabled := True;
  miReloadDraft.Enabled := True;
  frmContentViewer.DisplayFile(Path, FileId);
  StatusFile.Caption := Path;
end;

procedure TfrmCommunityMain.OpenFile(FileId: Int64);
var
  Path: string;
  Plugin: IViewerPlugin;
  Code: NativeInt;
begin
  if not Assigned(Model) or (FileId <= 0) then Exit;
  Path := PrepareFile(FileId);
  FCurrentFileId := FileId;
  miSaveDraft.Enabled := True;
  miReloadDraft.Enabled := True;
  StatusFile.Caption := Path;
  if SameText(ExtractFileExt(Path), '.md') and Assigned(MarkdownEditorLauncher) then
  begin
    MarkdownEditorLauncher.LaunchEditor(Path, Model.GetFileItemId(FileId), FileId,
      procedure(Body: string)
      begin
        if not FClosing and Assigned(Model) then DisplayFile(FileId);
      end);
    Exit;
  end;
  Plugin := frmContentViewer.FindPlugin(Path);
  if Assigned(Plugin) and Plugin.Params.IntOpen then
  begin
    DisplayFile(FileId);
    Exit;
  end;
  Code := NativeInt(ShellExecute(Handle, 'open', PChar(Path), nil, nil, SW_SHOWNORMAL));
  if Code <= 32 then
    raise Exception.Create('Windows could not open the attachment. Choose an application for ' + ExtractFileExt(Path));
end;

function TfrmCommunityMain.SaveDraft(FileId: Int64): Boolean;
var
  Working: TWorkingFile;
  ErrorText: string;
  SaveResult: TSaveResult;
  Choice: Integer;
begin
  Result := True;
  if not FFiles.TryGetValue(FileId, Working) then Exit;
  if SameText(GetLocalElnOpenHash(FileId), WorkingHash(Working.Path)) then Exit;
  SaveResult := ElnFileService.SaveLocalFile(FileId, Working.Path, ErrorText);
  if SaveResult = srConflict then
  begin
    Choice := MessageDlg('The notebook attachment changed after this draft was opened.' +
      sLineBreak + 'Yes: save this draft over the current attachment.' +
      sLineBreak + 'No: reload the current attachment and discard this draft.' +
      sLineBreak + 'Cancel: keep the draft without saving.', mtWarning, [mbYes, mbNo, mbCancel], 0);
    if Choice = mrYes then
      SaveResult := ElnFileService.SaveLocalFileForce(FileId, Working.Path, ErrorText)
    else if Choice = mrNo then
      Exit(RefreshChangedFile(FileId, True));
  end;
  Result := SaveResult = srOk;
  if Result then
  begin
    if FCurrentFileId = FileId then
      try
        DisplayFile(FileId);
      except
        on E: EReadError do
          MessageDlg('The attachment was saved, but its viewer could not reload it.' +
            sLineBreak + E.Message, mtWarning, [mbOK], 0);
      end;
  end
  else if SaveResult = srError then
    MessageDlg(ErrorText + sLineBreak + 'Draft and recovery files remain at ' + FWorkingRoot,
      mtError, [mbOK], 0);
end;

function TfrmCommunityMain.RefreshChangedFile(FileId: Int64;
  ExplicitReload: Boolean): Boolean;
var
  Working: TWorkingFile;
  Path, ErrorText: string;
  Dirty: Boolean;
  SaveResult: TSaveResult;
begin
  Result := False;
  if not Assigned(Model) or not FFiles.TryGetValue(FileId, Working) then Exit;
  try
    Dirty := not SameText(GetLocalElnOpenHash(FileId), WorkingHash(Working.Path));
    if not frmContentViewer.ConfirmFileReload(FileId, ExplicitReload or Dirty) then Exit;
    SaveResult := RefreshLocalElnFile(FileId, ExplicitReload or Dirty, Path, ErrorText);
    if SaveResult <> srOk then
    begin
      MessageDlg(ErrorText + sLineBreak + 'The draft remains at ' + Working.Path,
        mtError, [mbOK], 0);
      Exit;
    end;
    Working.Path := Path;
    FFiles.AddOrSetValue(FileId, Working);
    if frmContentViewer.IsFileDisplayed(FileId) then DisplayFile(FileId);
    Result := True;
  except
    on E: Exception do
      MessageDlg(E.Message + sLineBreak + 'Draft and recovery files remain at ' + FWorkingRoot,
        mtError, [mbOK], 0);
  end;
end;

procedure TfrmCommunityMain.ReloadDraft(FileId: Int64);
begin
  RefreshChangedFile(FileId, True);
end;

procedure TfrmCommunityMain.EditorClosing(Sender: TObject; var Action: TCloseAction);
begin
  if Assigned(FEditorCloseEvent) then FEditorCloseEvent(Sender, Action);
  FEditorCloseAccepted := Action in [caHide, caFree];
  FEditorCloseFree := Action = caFree;
  // Make release synchronous after Close returns. The plugin's original
  // handler still removes its window from its own registry first.
  if FEditorCloseFree then Action := caHide;
end;

function TfrmCommunityMain.FinishEditorsAndDrafts: Boolean;
var
  Forms: TArray<TForm>;
  Form: TForm;
  Pair: TPair<Int64, TWorkingFile>;
  Choice, I: Integer;
begin
  Result := False;
  SetLength(Forms, Screen.FormCount);
  for I := 0 to Screen.FormCount - 1 do Forms[I] := Screen.Forms[I];
  for Form in Forms do
    if (Form <> Self) and Form.Visible then
    begin
      FEditorCloseEvent := Form.OnClose;
      FEditorCloseAccepted := False;
      FEditorCloseFree := False;
      Form.OnClose := EditorClosing;
      try
        Form.Close;
      finally
        Form.OnClose := FEditorCloseEvent;
        FEditorCloseEvent := nil;
      end;
      if not FEditorCloseAccepted then Exit;
      if FEditorCloseFree then Form.Free;
    end;
  if Assigned(Model) then
    for Pair in FFiles.ToArray do
      if not SameText(GetLocalElnOpenHash(Pair.Key), WorkingHash(Pair.Value.Path)) then
      begin
        Choice := MessageDlg('Save changes from this attachment working copy?' +
          sLineBreak + Pair.Value.Path + sLineBreak +
          'If you choose No, the draft remains in the working directory.',
          mtConfirmation, [mbYes, mbNo, mbCancel], 0);
        if Choice = mrCancel then Exit;
        if (Choice = mrYes) and not SaveDraft(Pair.Key) then Exit;
      end;
  if Assigned(Model) then
  begin
    frmContentViewer.SaveCurrentState;
    Model.History.SaveHistory;
    Model.TreeState.Flush;
  end;
  Result := True;
end;

procedure TfrmCommunityMain.NewNotebookClick(Sender: TObject);
var
  Notebook: TLocalNotebook;
  FirstName, LastName, Password, StorageRoot, DefaultRoot: string;
  Manifest: TImportManifest;
  Importer: TServiceImporter;
  I: Integer;
  CreatedDefault, Created: Boolean;
begin
  if not NewNotebookDialog.Execute then Exit;
  if System.IOUtils.TFile.Exists(NewNotebookDialog.FileName) then
  begin
    MessageDlg('A notebook file already exists at:' + sLineBreak +
      NewNotebookDialog.FileName + sLineBreak +
      'To open it, choose File > Open Notebook. To create a new notebook, choose a different filename.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  DefaultRoot := TPath.Combine(ExtractFileDir(NewNotebookDialog.FileName),
    TPath.GetFileNameWithoutExtension(NewNotebookDialog.FileName) + ' files');
  CreatedDefault := not TDirectory.Exists(DefaultRoot) and
    not System.IOUtils.TFile.Exists(DefaultRoot) and ForceDirectories(DefaultRoot);
  Created := False;
  StorageRoot := '';
  try
    if TDirectory.Exists(DefaultRoot) and TDirectory.IsEmpty(DefaultRoot) then
      StorageDialog.DefaultFolder := DefaultRoot
    else
      StorageDialog.DefaultFolder := ExtractFileDir(NewNotebookDialog.FileName);
    StorageDialog.FileName := '';
    StorageDialog.Title := 'Choose a separate, empty attachment directory';
    if not StorageDialog.Execute then Exit;
    StorageRoot := StorageDialog.FileName;
    if Length(TDirectory.GetFileSystemEntries(StorageRoot)) <> 0 then
      raise EArgumentException.Create('A new notebook requires an empty attachment directory. Existing files are never deleted or reused.');
    if not TdlgLocalProfile.Execute(FirstName, LastName, Password) then Exit;
    try
      // Check required shipped catalogs before creating any notebook bytes.
      Importer := TServiceImporter.Create(nil, 0);
      try
        Manifest := Importer.ScanFolder(ExtractFilePath(Application.ExeName) + 'CSV');
        for I := Low(Manifest.Files) to High(Manifest.Files) do
          if not Manifest.Files[I].Found then
            raise EFileNotFoundException.Create('Missing scientific catalog: ' + Manifest.Files[I].FileName);
      finally
        Importer.Free;
      end;
      if not FinishEditorsAndDrafts then Exit;
      Notebook := TLocalNotebook.CreateNew(NewNotebookDialog.FileName, StorageRoot,
        FirstName, LastName, Password);
      Created := True;
      try
        ReleaseNotebook;
        BindNotebook(Notebook, NewNotebookDialog.FileName, True);
        Notebook := nil;
      finally
        Notebook.Free;
      end;
    finally
      Password := '';
    end;
  finally
    if CreatedDefault and not (Created and
      SameText(TPath.GetFullPath(StorageRoot), TPath.GetFullPath(DefaultRoot))) then
      RemoveDir(DefaultRoot);
  end;
end;

procedure TfrmCommunityMain.OpenNotebookClick(Sender: TObject);
begin
  if OpenNotebookDialog.Execute then SwitchNotebook(OpenNotebookDialog.FileName);
end;

procedure TfrmCommunityMain.SwitchNotebook(const DatabasePath: string);
var
  Notebook: TLocalNotebook;
begin
  if SameText(TPath.GetFullPath(DatabasePath), FDatabasePath) then Exit;
  // Validate the candidate before interrupting the active notebook.
  Notebook := OpenNotebookChoosingStorage(DatabasePath);
  if not Assigned(Notebook) then Exit;
  try
    if not FinishEditorsAndDrafts then Exit;
    ReleaseNotebook;
    BindNotebook(Notebook, DatabasePath, False);
    Notebook := nil;
  finally
    Notebook.Free;
  end;
end;

procedure TfrmCommunityMain.RecentNotebookClick(Sender: TObject);
var
  Index: Integer;
  Path: string;
begin
  Index := TMenuItem(Sender).Tag;
  Path := FRecentNotebooks[Index];
  if not System.IOUtils.TFile.Exists(Path) then
  begin
    if MessageDlg('The notebook is unavailable:' + sLineBreak + Path + sLineBreak +
      sLineBreak + 'Remove it from the recent notebooks list?',
      mtWarning, [mbYes, mbNo], 0) = mrYes then
    begin
      FRecentNotebooks.Delete(Index);
      SaveRecentNotebooks;
      UpdateRecentMenu;
    end;
    Exit;
  end;
  SwitchNotebook(Path);
end;

procedure TfrmCommunityMain.ClearRecentClick(Sender: TObject);
begin
  FRecentNotebooks.Clear;
  SaveRecentNotebooks;
  UpdateRecentMenu;
end;

procedure TfrmCommunityMain.LoadRecentNotebooks;
var
  I: Integer;
  Path: string;
begin
  FRecentNotebooks.Clear;
  for I := 1 to RecentNotebookLimit do
  begin
    Path := FSettings.LoadUIString('CommunityMain', 'RecentNotebook' + IntToStr(I), '');
    if (Path <> '') and (FRecentNotebooks.IndexOf(Path) < 0) then
      FRecentNotebooks.Add(Path);
  end;
end;

procedure TfrmCommunityMain.SaveRecentNotebooks;
var
  I: Integer;
  Path: string;
begin
  for I := 0 to RecentNotebookLimit - 1 do
  begin
    if I < FRecentNotebooks.Count then Path := FRecentNotebooks[I] else Path := '';
    FSettings.SaveUIString('CommunityMain', 'RecentNotebook' + IntToStr(I + 1), Path);
  end;
end;

procedure TfrmCommunityMain.AddRecentNotebook(const DatabasePath: string);
var
  Index: Integer;
begin
  Index := FRecentNotebooks.IndexOf(DatabasePath);
  if Index >= 0 then FRecentNotebooks.Delete(Index);
  FRecentNotebooks.Insert(0, DatabasePath);
  while FRecentNotebooks.Count > RecentNotebookLimit do
    FRecentNotebooks.Delete(FRecentNotebooks.Count - 1);
  SaveRecentNotebooks;
  UpdateRecentMenu;
end;

procedure TfrmCommunityMain.UpdateRecentMenu;
var
  Slots: TArray<TMenuItem>;
  I: Integer;
begin
  Slots := [miRecent1, miRecent2, miRecent3, miRecent4,
    miRecent5, miRecent6, miRecent7, miRecent8];
  for I := 0 to High(Slots) do
  begin
    Slots[I].Visible := I < FRecentNotebooks.Count;
    if not Slots[I].Visible then Continue;
    Slots[I].Caption := '&' + IntToStr(I + 1) + ' ' +
      StringReplace(FRecentNotebooks[I], '&', '&&', [rfReplaceAll]);
    Slots[I].Checked := SameText(FRecentNotebooks[I], FDatabasePath);
  end;
  miRecent.Enabled := FRecentNotebooks.Count > 0;
end;

procedure TfrmCommunityMain.CloseNotebookClick(Sender: TObject);
begin
  if FinishEditorsAndDrafts then ReleaseNotebook;
end;

procedure TfrmCommunityMain.ExitClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmCommunityMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := FinishEditorsAndDrafts;
  if CanClose then FClosing := True;
end;

procedure TfrmCommunityMain.FormDestroy(Sender: TObject);
begin
  FClosing := True;
  if Assigned(FSettings) then
  begin
    FSettings.SaveUIValue('CommunityMain', 'ProjectsPercent', spMain.Percent);
    FSettings.SaveUIValue('CommunityMain', 'ItemsPercent', spCenter.Percent);
    FSettings.SaveUIValue('CommunityMain', 'ViewerPercent', spRight.Percent);
  end;
  if Assigned(FFiles) then ReleaseNotebook;
  TConflictHandler.OnConflict := nil;
  FreeAndNil(FFiles);
  FreeAndNil(FRecentNotebooks);
  FreeAndNil(FSettings);
end;

procedure TfrmCommunityMain.NavigateItem(Sender: TObject; ProjectId, FolderId, ItemId: Integer);
begin
  if not Assigned(Model) then Exit;
  if FolderId > 0 then frmProjects.SelectFolder(FolderId)
  else frmProjects.SelectProject(ProjectId);
  if ItemId > 0 then frmItems.SelectItem(ItemId);
end;

procedure TfrmCommunityMain.WindowNavigateItem(Sender: TObject; ProjectId, FolderId, ItemId: Integer);
begin
  NavigateItem(Sender, ProjectId, FolderId, ItemId);
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  BringToFront;
end;

procedure TfrmCommunityMain.OpenHypotheses(Sender: TObject; ProjectId, HypothesisId: Integer);
begin
  FHypothesesWindow.Open(ProjectId, HypothesisId);
end;

procedure TfrmCommunityMain.OpenSeries(Sender: TObject; ProjectId, SeriesId: Integer);
begin
  FSeriesWindow.Open(ProjectId, SeriesId);
end;

procedure TfrmCommunityMain.RunsChanged(Sender: TObject);
begin
  frmItems.RefreshKeepView;
  DecisionsChanged(Sender);
end;

procedure TfrmCommunityMain.SeriesItemsChanged(Sender: TObject);
begin
  frmItems.RefreshKeepView;
end;

procedure TfrmCommunityMain.DecisionsChanged(Sender: TObject);
begin
  frmDashboard.RefreshApprovals;
  frmProjects.RefreshHypothesisBadges;
end;

procedure TfrmCommunityMain.ImportPackage;
var
  Path: string;
  Importer: TELNPackageImporter;
  ImportResult: TELNPackageImportResult;
begin
  if not TdlgPackageImport.Execute(Path) then Exit;
  Importer := TELNPackageImporter.Create(Model.Manager);
  try
    ImportResult := Importer.ImportPackage(Path, Model.LastProject, Model.LastFolder, Model.User.Id);
    if not ImportResult.Success then raise Exception.Create(ImportResult.ErrorMessage);
    frmProjects.Init;
    WireCommands;
    MessageDlg(Format('Imported %d items and %d templates.',
      [ImportResult.ItemCount, ImportResult.TemplateCount]), mtInformation, [mbOK], 0);
  finally
    Importer.Free;
  end;
end;

procedure TfrmCommunityMain.CommandClick(Sender: TObject);
var
  Command: Integer;
  HtmlPlugin: IViewerPlugin;
begin
  Command := (Sender as TMenuItem).Tag;
  HtmlPlugin := frmContentViewer.FindPlugin('.html');
  if (Command < 90) and not Assigned(Model) then Exit;
  case Command of
    1: ImportPackage;
    10: edFileTypes.Show(Model.FileTypes.Dataset);
    11: edEquipmentTypes.Show(Model.EquipmentTypes.Dataset);
    12: edEquipment.ShowEditor(Model.Equipments.Dataset, Model.EquipmentTypes.Dataset);
    13: edActionTypes.ShowEditor(Model.ActionTypes.Dataset, Model.EquipmentTypes.Dataset, Model.FileTypes.Dataset);
    14: edValueTypes.Show(Model.ValueTypes.Dataset);
    15: edLinkTypes.Show(Model.LinkTypes.Dataset);
    16: TedTemplates.ShowManager(HtmlPlugin);
    17: TdlgExperimentTemplate.ManageTemplates;
    18: if TdlgTagManager.ShowTagEditor then frmItems.btnRefreshClick(Self);
    20: OpenSearch;
    21: TdlgGoToItem.Execute;
    32: TdlgGoToItem.Execute(gtValue);
    22: begin frmDashboard.LoadData(Model.User.Role); frmContentViewer.ShowDashboard; end;
    23: begin
      if Model.LastProject <= 0 then raise Exception.Create('Select a project first');
      TfrmAnalysis.Execute(Model.LastProject, Model.LastFolder);
    end;
    24: TdlgUnitConverter.ShowConverter;
    25: TdlgProtocolReview.ShowQueue(frmContentViewer.FindPlugin('.protocol'));
    26: TdlgAuditLog.ShowLog;
    27: TdlgAuditRuleEditor.Execute;
    28: begin
      if Model.LastProject <= 0 then raise Exception.Create('Select a project first');
      TdlgAuditReport.Execute(Model.LastProject, Model.LastFolder, NavigateItem);
    end;
    29: if TdlgRecycleBin.ShowRecycleBin then begin frmProjects.Init; WireCommands; end;
    30: SaveDraft(FCurrentFileId);
    31: ReloadDraft(FCurrentFileId);
    90: TdlgHelpViewer.ShowHelp(ExtractFilePath(Application.ExeName) + 'Help\Index.html', HtmlPlugin, 'Community notebook help');
    91: TdlgHelpViewer.ShowHelp(ExtractFilePath(Application.ExeName) + 'Help\Shortcuts.html', HtmlPlugin, 'Keyboard shortcuts');
    92: TdlgAbout.ShowAbout(GetExeVersion, 2026);
  end;
end;

procedure TfrmCommunityMain.PreferencesClick(Sender: TObject);
var
  ScaleIndex: Integer;
  ScaleText: string;
begin
  if TdlgCommunityPreferences.Execute(FSettings) then
  begin
    TStyleManager.TrySetStyle(FSettings.VCLTheme);
    ThemePluginsEnabled := FSettings.DarkCharts;
    dmTreeImages.ApplyThemeIcons;
    ApplyAppearance;
    frmItems.SetShowItemIDs(FSettings.ShowItemIDs);
    ScaleText := IntToStr(FSettings.DashboardScale) + '%';
    ScaleIndex := frmDashboard.cbScale.Items.IndexOf(ScaleText);
    if ScaleIndex < 0 then ScaleIndex := frmDashboard.cbScale.Items.Add(ScaleText);
    frmDashboard.cbScale.ItemIndex := ScaleIndex;
    frmDashboard.cbScaleChange(frmDashboard.cbScale);
    if not SameText(FPluginsPath, FSettings.PluginsDir) then
      MessageDlg('The plugin-directory change takes effect on the next launch.', mtInformation, [mbOK], 0);
  end;
end;

procedure TfrmCommunityMain.ApplyAppearance;
begin
  dmTreeImages.ScaleForDPI(CurrentPPI);
  frmItems.ScaleForDPI;
  frmProjects.ScaleForDPI;
  TTreeLook.ApplyAll;
  frmItems.RefreshInfoColors;
end;

procedure TfrmCommunityMain.FormAfterMonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
begin
  ApplyAppearance;
  pnlWelcomeResize(pnlWelcome);
end;

procedure TfrmCommunityMain.WMImageClick(var Msg: TMessage);
begin
  if not Assigned(Model) then Exit;
  FileThumbnailList.Select(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
  frmItems.SelectFile(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
  DisplayFile(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
end;

procedure TfrmCommunityMain.WMImageDblClick(var Msg: TMessage);
begin
  OpenFile(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
end;

procedure TfrmCommunityMain.WMImageContext(var Msg: TMessage);
begin
  if not Assigned(Model) then Exit;
  FileThumbnailList.Select(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
  frmItems.ShowFilePopup(DecodeFileIdMessage(Msg.WParam, Msg.LParam));
end;

procedure TfrmCommunityMain.WMFileSelected(var Msg: TMessage);
begin
  FCurrentFileId := DecodeFileIdMessage(Msg.WParam, Msg.LParam);
  miSaveDraft.Enabled := Assigned(Model) and FFiles.ContainsKey(FCurrentFileId);
  miReloadDraft.Enabled := miSaveDraft.Enabled;
  if FCurrentFileId <= 0 then StatusFile.Caption := ''
  else if Assigned(Model) then StatusFile.Caption := Model.GetFileName(FCurrentFileId);
end;

procedure TfrmCommunityMain.WMFileChanged(var Msg: TMessage);
begin
  if Assigned(Model) and (DecodeFileIdMessage(Msg.WParam, Msg.LParam) > 0) then
    RefreshChangedFile(DecodeFileIdMessage(Msg.WParam, Msg.LParam), False);
end;

end.
