unit RhemAliceFood.Domain.People.StaffRole;

// Função da equipe na empresa (garçom, cozinheiro, caixa...). Diz o que a pessoa é no restaurante; o perfil
// continua dizendo o que ela pode fazer. Comissão em pontos-base (1000 = 10%) só vale quando comissionada.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TStaffRoleData = record
    Code, Name: string;
    Commissioned: Boolean;
    CommissionBps: Integer;
  end;

  TStaffRole = class(TRecordEntity<TStaffRoleData>)
  strict protected
    procedure Validate(const AData: TStaffRoleData); override;
  end;

  // Função de cada usuário: uma só por pessoa (pequenos estabelecimentos podem ampliar isso depois).
  TStaffAssignmentData = record
    UserId, StaffRoleId: string;
  end;

  TStaffAssignment = class(TRecordEntity<TStaffAssignmentData>)
  strict protected
    procedure Validate(const AData: TStaffAssignmentData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Validation;

procedure TStaffRole.Validate(const AData: TStaffRoleData);
begin
  CheckCode(AData.Code, 'code', True, 20);
  CheckText(AData.Name, 'name', True, 80);
  CheckRange(AData.CommissionBps, 'commission_bps', 0, 10000);
  if (not AData.Commissioned) and (AData.CommissionBps <> 0) then
    raise EDomainValidation.Create('invalid_field:commission_bps');
end;

procedure TStaffAssignment.Validate(const AData: TStaffAssignmentData);
begin
  CheckReference(AData.UserId, 'user_id', True);
  CheckReference(AData.StaffRoleId, 'staff_role_id', True);
end;

end.
