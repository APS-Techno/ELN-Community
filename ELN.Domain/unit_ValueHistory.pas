unit unit_ValueHistory;

interface

uses
  System.SysUtils,
  Aurelius.Mapping.Attributes,
  Aurelius.Types.Nullable,
  unit_ItemTypes;

type
  [Entity]
  [Table('DataValueHistory')]
  [Id('FId', TIdGenerator.IdentityOrSequence)]
  TValueHistory = class
  private
    [Column('Id', [TColumnProp.Required, TColumnProp.NoInsert, TColumnProp.NoUpdate])]
    FId: Integer;

    [Column('ValueId', [TColumnProp.Required])]
    FValueId: Integer;

    [Column('ItemId', [TColumnProp.Required])]
    FItemId: Integer;

    [Column('RevisionNo', [TColumnProp.Required])]
    FRevisionNo: Integer;

    [Column('Operation', [TColumnProp.Required], 20)]
    FOperation: string;

    [Column('ChangedDate', [TColumnProp.Required])]
    FChangedDate: TDateTime;

    [Column('ChangedBy', [])]
    FChangedBy: Nullable<Integer>;

    [Column('ClientInfo', [], 200)]
    FClientInfo: Nullable<string>;

    [Column('SessionId', [], 64)]
    FSessionId: Nullable<string>;

    [Column('OldTypeId', [TColumnProp.Required])]
    FOldTypeId: Integer;

    [Column('OldRecType', [TColumnProp.Required])]
    FOldRecType: TRecType;

    [Column('OldValue', [TColumnProp.Required])]
    FOldValue: Double;

    [Column('OldTolerance', [TColumnProp.Required])]
    FOldTolerance: Double;

    [Column('OldDescription', [], 1000)]
    FOldDescription: Nullable<string>;

    [Column('OldSourceKind', [])]
    FOldSourceKind: Nullable<TValueSourceKind>;

    [Column('OldSourceFileId', [])]
    FOldSourceFileId: Nullable<Int64>;

    [Column('OldReaderId', [], 100)]
    FOldReaderId: Nullable<string>;

    [Column('OldReaderVersion', [], 50)]
    FOldReaderVersion: Nullable<string>;

    [Column('OldKeyName', [], 255)]
    FOldKeyName: Nullable<string>;

    [Column('OldReaderUnits', [], 100)]
    FOldReaderUnits: Nullable<string>;

    [Column('OldConversionFactor', [])]
    FOldConversionFactor: Nullable<Double>;

    [Column('OldSourceNote', [], 1000)]
    FOldSourceNote: Nullable<string>;

    [Column('OldFormulaId', [], 100)]
    FOldFormulaId: Nullable<string>;

    [Column('OldFormulaVersion', [])]
    FOldFormulaVersion: Nullable<Integer>;

    [Column('OldSnapshotJson', [], 2000)]
    FOldSnapshotJson: Nullable<string>;
  public
    property Id: Integer read FId write FId;
    property ValueId: Integer read FValueId write FValueId;
    property ItemId: Integer read FItemId write FItemId;
    property RevisionNo: Integer read FRevisionNo write FRevisionNo;
    property Operation: string read FOperation write FOperation;
    property ChangedDate: TDateTime read FChangedDate write FChangedDate;
    property ChangedBy: Nullable<Integer> read FChangedBy write FChangedBy;
    property ClientInfo: Nullable<string> read FClientInfo write FClientInfo;
    property SessionId: Nullable<string> read FSessionId write FSessionId;
    property OldTypeId: Integer read FOldTypeId write FOldTypeId;
    property OldRecType: TRecType read FOldRecType write FOldRecType;
    property OldValue: Double read FOldValue write FOldValue;
    property OldTolerance: Double read FOldTolerance write FOldTolerance;
    property OldDescription: Nullable<string> read FOldDescription write FOldDescription;
    property OldSourceKind: Nullable<TValueSourceKind> read FOldSourceKind write FOldSourceKind;
    property OldSourceFileId: Nullable<Int64> read FOldSourceFileId write FOldSourceFileId;
    property OldReaderId: Nullable<string> read FOldReaderId write FOldReaderId;
    property OldReaderVersion: Nullable<string> read FOldReaderVersion write FOldReaderVersion;
    property OldKeyName: Nullable<string> read FOldKeyName write FOldKeyName;
    property OldReaderUnits: Nullable<string> read FOldReaderUnits write FOldReaderUnits;
    property OldConversionFactor: Nullable<Double> read FOldConversionFactor write FOldConversionFactor;
    property OldSourceNote: Nullable<string> read FOldSourceNote write FOldSourceNote;
    property OldFormulaId: Nullable<string> read FOldFormulaId write FOldFormulaId;
    property OldFormulaVersion: Nullable<Integer> read FOldFormulaVersion write FOldFormulaVersion;
    property OldSnapshotJson: Nullable<string> read FOldSnapshotJson write FOldSnapshotJson;
  end;

implementation

initialization
  RegisterEntity(TValueHistory);

end.
