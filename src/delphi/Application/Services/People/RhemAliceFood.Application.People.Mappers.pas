unit RhemAliceFood.Application.People.Mappers;

// Conversão explícita entre entidades do contexto Pessoas e DTOs. As entidades pertencem ao
// contexto de persistência; os DTOs saem do serviço por valor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.Customer, RhemAliceFood.Domain.People.Supplier,
  RhemAliceFood.Domain.People.Account, RhemAliceFood.Application.People.Dtos;

type
  TPeopleMapper = class
  public
    class function CustomerData(const AInput: TCustomerInput): TCustomerData; static;
    class function ToDto(const ACustomer: TCustomer): TCustomerDto; overload; static;
    class function ToDto(const AItems: TListResult<TCustomer>): TListResult<TCustomerDto>; overload; static;
    class function AddressData(const AInput: TCustomerAddressInput): TCustomerAddressData; static;
    class function ToDto(const AAddress: TCustomerAddress): TCustomerAddressDto; overload; static;
    class function ToDto(const AItems: TListResult<TCustomerAddress>): TListResult<TCustomerAddressDto>; overload; static;
    class function SupplierData(const AInput: TSupplierInput): TSupplierData; static;
    class function ToDto(const ASupplier: TSupplier): TSupplierDto; overload; static;
    class function ToDto(const AItems: TListResult<TSupplier>): TListResult<TSupplierDto>; overload; static;
    class function ToDto(const ACustomer: TCustomerAccountInfo;
      const AEntries: TArray<TLedgerEntry>): TCustomerAccountDto; overload; static;
    class function ToBalances(const ACustomers: TArray<TCustomerAccountInfo>): TCustomerBalancesDto; static;
  end;

implementation

class function TPeopleMapper.CustomerData(const AInput: TCustomerInput): TCustomerData;
begin
  Result.Name := AInput.Name;
  Result.Phone := AInput.Phone;
  Result.Phone2 := AInput.Phone2;
  Result.Document := AInput.Document;
  Result.Email := AInput.Email;
  Result.Note := AInput.Note;
  Result.CreditLimitCents := AInput.CreditLimitCents;
end;

class function TPeopleMapper.ToDto(const ACustomer: TCustomer): TCustomerDto;
begin
  Result.Id := ACustomer.Id;
  Result.CompanyId := ACustomer.CompanyId;
  Result.Name := ACustomer.Data.Name;
  Result.Phone := ACustomer.Data.Phone;
  Result.Phone2 := ACustomer.Data.Phone2;
  Result.Document := ACustomer.Data.Document;
  Result.Email := ACustomer.Data.Email;
  Result.Note := ACustomer.Data.Note;
  Result.CreditLimitCents := ACustomer.Data.CreditLimitCents;
  Result.Active := ACustomer.Active;
  Result.Version := ACustomer.Version;
  Result.CreatedAt := ACustomer.CreatedAt;
  Result.UpdatedAt := ACustomer.UpdatedAt;
end;

class function TPeopleMapper.ToDto(const AItems: TListResult<TCustomer>): TListResult<TCustomerDto>;
var
  I: Integer;
begin
  Result.Total := AItems.Total;
  SetLength(Result.Items, Length(AItems.Items));
  for I := 0 to High(AItems.Items) do
    Result.Items[I] := ToDto(AItems.Items[I]);
end;

class function TPeopleMapper.AddressData(const AInput: TCustomerAddressInput): TCustomerAddressData;
begin
  Result.CustomerId := AInput.CustomerId;
  Result.ZipCode := AInput.ZipCode;
  Result.Street := AInput.Street;
  Result.Number := AInput.Number;
  Result.Complement := AInput.Complement;
  Result.District := AInput.District;
  Result.City := AInput.City;
  Result.State := AInput.State;
  Result.Reference := AInput.Reference;
  Result.IsPrimary := AInput.IsPrimary;
end;

class function TPeopleMapper.ToDto(const AAddress: TCustomerAddress): TCustomerAddressDto;
begin
  Result.Id := AAddress.Id;
  Result.CompanyId := AAddress.CompanyId;
  Result.CustomerId := AAddress.Data.CustomerId;
  Result.ZipCode := AAddress.Data.ZipCode;
  Result.Street := AAddress.Data.Street;
  Result.Number := AAddress.Data.Number;
  Result.Complement := AAddress.Data.Complement;
  Result.District := AAddress.Data.District;
  Result.City := AAddress.Data.City;
  Result.State := AAddress.Data.State;
  Result.Reference := AAddress.Data.Reference;
  Result.IsPrimary := AAddress.Data.IsPrimary;
  Result.Active := AAddress.Active;
  Result.Version := AAddress.Version;
  Result.CreatedAt := AAddress.CreatedAt;
  Result.UpdatedAt := AAddress.UpdatedAt;
end;

class function TPeopleMapper.ToDto(const AItems: TListResult<TCustomerAddress>): TListResult<TCustomerAddressDto>;
var
  I: Integer;
begin
  Result.Total := AItems.Total;
  SetLength(Result.Items, Length(AItems.Items));
  for I := 0 to High(AItems.Items) do
    Result.Items[I] := ToDto(AItems.Items[I]);
end;

class function TPeopleMapper.SupplierData(const AInput: TSupplierInput): TSupplierData;
begin
  Result.Name := AInput.Name;
  Result.Document := AInput.Document;
  Result.Email := AInput.Email;
  Result.Phone := AInput.Phone;
  Result.ContactName := AInput.ContactName;
  Result.Notes := AInput.Notes;
  Result.ZipCode := AInput.ZipCode;
  Result.Street := AInput.Street;
  Result.Number := AInput.Number;
  Result.Complement := AInput.Complement;
  Result.District := AInput.District;
  Result.City := AInput.City;
  Result.State := AInput.State;
end;

class function TPeopleMapper.ToDto(const ASupplier: TSupplier): TSupplierDto;
begin
  Result.Id := ASupplier.Id;
  Result.CompanyId := ASupplier.CompanyId;
  Result.Name := ASupplier.Data.Name;
  Result.Document := ASupplier.Data.Document;
  Result.Email := ASupplier.Data.Email;
  Result.Phone := ASupplier.Data.Phone;
  Result.ContactName := ASupplier.Data.ContactName;
  Result.Notes := ASupplier.Data.Notes;
  Result.ZipCode := ASupplier.Data.ZipCode;
  Result.Street := ASupplier.Data.Street;
  Result.Number := ASupplier.Data.Number;
  Result.Complement := ASupplier.Data.Complement;
  Result.District := ASupplier.Data.District;
  Result.City := ASupplier.Data.City;
  Result.State := ASupplier.Data.State;
  Result.Active := ASupplier.Active;
  Result.Version := ASupplier.Version;
  Result.CreatedAt := ASupplier.CreatedAt;
  Result.UpdatedAt := ASupplier.UpdatedAt;
end;

class function TPeopleMapper.ToDto(const AItems: TListResult<TSupplier>): TListResult<TSupplierDto>;
var
  I: Integer;
begin
  Result.Total := AItems.Total;
  SetLength(Result.Items, Length(AItems.Items));
  for I := 0 to High(AItems.Items) do
    Result.Items[I] := ToDto(AItems.Items[I]);
end;

class function TPeopleMapper.ToBalances(const ACustomers: TArray<TCustomerAccountInfo>): TCustomerBalancesDto;
var
  I: Integer;
begin
  Result.TotalBalanceCents := 0;
  SetLength(Result.Data, Length(ACustomers));
  for I := 0 to High(ACustomers) do
  begin
    Result.Data[I].CustomerId := ACustomers[I].Id;
    Result.Data[I].Name := ACustomers[I].Name;
    Result.Data[I].Phone := ACustomers[I].Phone;
    Result.Data[I].Active := ACustomers[I].Active;
    Result.Data[I].CreditLimitCents := ACustomers[I].CreditLimitCents;
    Result.Data[I].BalanceCents := ACustomers[I].BalanceCents;
    Result.Data[I].AvailableCents := TCustomerRules.Available(ACustomers[I].BalanceCents,
      ACustomers[I].CreditLimitCents);
    Inc(Result.TotalBalanceCents, ACustomers[I].BalanceCents);
  end;
end;

class function TPeopleMapper.ToDto(const ACustomer: TCustomerAccountInfo;
  const AEntries: TArray<TLedgerEntry>): TCustomerAccountDto;
var
  I: Integer;
begin
  Result.CustomerId := ACustomer.Id;
  Result.Name := ACustomer.Name;
  Result.Active := ACustomer.Active;
  Result.CreditLimitCents := ACustomer.CreditLimitCents;
  Result.BalanceCents := ACustomer.BalanceCents;
  Result.AvailableCents := TCustomerRules.Available(ACustomer.BalanceCents, ACustomer.CreditLimitCents);
  SetLength(Result.Entries, Length(AEntries));
  for I := 0 to High(AEntries) do
  begin
    Result.Entries[I].Id := AEntries[I].Id;
    Result.Entries[I].Kind := TCustomerRules.KindText(AEntries[I].Kind);
    Result.Entries[I].AmountCents := AEntries[I].AmountCents;
    Result.Entries[I].BalanceCents := AEntries[I].BalanceCents;
    Result.Entries[I].EstablishmentId := AEntries[I].EstablishmentId;
    Result.Entries[I].OrderId := AEntries[I].OrderId;
    Result.Entries[I].PaymentId := AEntries[I].PaymentId;
    Result.Entries[I].PaymentMethodId := AEntries[I].PaymentMethodId;
    Result.Entries[I].MethodCode := AEntries[I].MethodCode;
    Result.Entries[I].CashSessionId := AEntries[I].CashSessionId;
    Result.Entries[I].Note := AEntries[I].Note;
    Result.Entries[I].CreatedBy := AEntries[I].CreatedBy;
    Result.Entries[I].CreatedAt := AEntries[I].CreatedAt;
  end;
end;

end.
