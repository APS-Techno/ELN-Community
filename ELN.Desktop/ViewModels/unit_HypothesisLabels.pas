unit unit_HypothesisLabels;

interface

uses
  Aurelius.Engine.ObjectManager,
  unit_User,
  unit_Hypothesis,
  unit_ProjectAccessPolicy;

function HypStatusLabel(AStatus: THypothesisStatus; ASelfReview: Boolean): string;
function HypSelfReview(AManager: TObjectManager; AUser: TUser;
  const AAccess: IProjectAccessPolicy): Boolean;

implementation

const
  MIDDOT = #$00B7;

function HypStatusLabel(AStatus: THypothesisStatus; ASelfReview: Boolean): string;
begin
  if ASelfReview then
    case AStatus of
      hsProposed: Result := 'Draft';
      hsApproved: Result := 'Open';
      hsInReview: Result := 'Open ' + MIDDOT + ' conclusion ready';
      hsAccepted: Result := 'Closed';
      hsRejected: Result := 'Discarded';
      hsAbandoned: Result := 'Abandoned';
    else
      Result := HypothesisStatusNames[AStatus];
    end
  else
    case AStatus of
      hsProposed: Result := 'Proposed';
      hsApproved: Result := 'Approved';
      hsInReview: Result := 'In review';
      hsAccepted: Result := 'Accepted';
      hsRejected: Result := 'Rejected';
      hsAbandoned: Result := 'Abandoned';
    else
      Result := HypothesisStatusNames[AStatus];
    end;
end;

function HypSelfReview(AManager: TObjectManager; AUser: TUser;
  const AAccess: IProjectAccessPolicy): Boolean;
var
  Eligibility: TGateEligibility;
begin
  Eligibility := AAccess.CreateGateEligibility(AManager, AUser);
  try
    Result := Eligibility.SelfReview;
  finally
    Eligibility.Free;
  end;
end;

end.
