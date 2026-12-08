unit RhemAliceFood.Application.Core.Dto;

// Formas comuns de transporte dos serviços de aplicação (lidas e escritas por
// RhemAliceFood.Api.Core.Json). Os atributos só descrevem a forma; nenhuma regra de negócio.

interface

type
  // O record marcado tem os campos escritos e lidos no mesmo nível do pai (sem objeto aninhado).
  JsonInlineAttribute = class(TCustomAttribute);
  // Texto vazio não é escrito (a chave some), em vez de sair como null.
  JsonOmitEmptyAttribute = class(TCustomAttribute);

  // Número que pode não existir (null), distinto de zero.
  TNullableInt64 = record
    HasValue: Boolean;
    Value: Int64;
    class function Some(const AValue: Int64): TNullableInt64; static;
    class function None: TNullableInt64; static;
  end;

  // Cadastro devolvido por valor: identidade, escopo, dados do domínio e carimbo.
  TRecordDto<TData: record> = record
    Id, CompanyId: string;
    [JsonOmitEmpty]
    EstablishmentId: string;
    [JsonInline]
    Data: TData;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  // Corpo de inclusão/alteração de um cadastro: os dados e a situação.
  TRecordInput<TData: record> = record
    [JsonInline]
    Data: TData;
    Active: Boolean;
  end;

implementation

class function TNullableInt64.Some(const AValue: Int64): TNullableInt64;
begin
  Result.HasValue := True;
  Result.Value := AValue;
end;

class function TNullableInt64.None: TNullableInt64;
begin
  Result.HasValue := False;
  Result.Value := 0;
end;

end.
