# Dependency rules

Normative ([ADR-0026](../adr/0026-feature-first-architecture.md), revisto para o servidor pelo
[ADR-0028](../adr/0028-business-contexts.md)). A unit's position is read from its name
`RhemAliceFood.<Ring>.<Feature|Core>.<Role>`, which must match its folder: `src/delphi/<ring>/<Feature|Core>/`
(legado) ou `src/delphi/<ring>/<kind>/<Context>/` (ADR-0028: domain `Entities/` e `Repositories/`;
application `Services/` e `UseCases/`; infrastructure `Repositories/`; api `Controllers/`, plano, sem
subpasta por contexto).

## 1. Ring direction

| From ↓ may use → | domain | application | infrastructure | api | desktop |
|---|:-:|:-:|:-:|:-:|:-:|
| **domain** | ✔ | ✘ | ✘ | ✘ | ✘ |
| **application** | ✔ | ✔ | ✘ | ✘ | ✘ |
| **infrastructure** | ✔ | ✘ | ✔ | ✘ | ✘ |
| **api** | ✔ | ✔ | composition only¹ | ✔ | ✘ |
| **desktop** | ✘ | ✘ | ✘ | ✘ | ✔ |

¹ Only registration points (`RhemAliceFood.Api.Server.dpr`,
`RhemAliceFood.Api.Modules`, `RhemAliceFood.Api.<Feature>.Module`, e os pontos de composição
`RhemAliceFood.Bootstrap.Services` e `RhemAliceFood.Bootstrap.DependencyInjection`) may name
infrastructure classes. Controllers, contracts and middleware may not.

The desktop reaches the server **only over HTTP**. It must not reference any
`RhemAliceFood.Domain.*`, `RhemAliceFood.Application.*`, `RhemAliceFood.Infrastructure.*`
or `RhemAliceFood.Api.*` unit, not even for "pure" validation rules.

## 2. Core versus features

| From | May use | Must not use |
|---|---|---|
| `<Ring>.Core.*` | `Core` of the same ring or an inner ring | any `<Feature>` unit, in any ring |
| `<Ring>.<Feature>.*` | `Core` of its ring and inner rings; the same feature in inner rings | another feature, unless listed in §4 |
| `Desktop.Shell.*` | `Desktop.Core.*` | any `Desktop.<Feature>.*` (only `Desktop.Modules` knows the features) |
| Registration points | everything they compose | — |

**Single-feature rule.** A unit that is not a registration point may reference
units of at most one feature. A unit referencing two or more features is an
aggregator, whatever its name.

**Genericity rule.** A `Core` type never has a member named after an entity
(`ShowCustomers`, `ListUsers`, `TRoleRow`). The shared behavior becomes a
generic type, and the feature supplies the specialization.

## 3. Third-party libraries per ring

| Ring | Allowed | Forbidden |
|---|---|---|
| domain, application | RTL (`System.*`) | VCL, Winapi, FireDAC, `Data.DB`, Trysil, Horse, Dext, Rhema VCL, `System.JSON` in business logic |
| infrastructure | RTL, FireDAC, Trysil, Winapi (security) | VCL, Horse, Dext, Rhema VCL |
| api | RTL, Horse, `System.JSON` (transport) | VCL, FireDAC, Trysil |
| desktop | RTL, VCL, Rhema VCL, `System.Net.HttpClient`, `System.JSON` (gateways and grid mappers only) | Dext, FireDAC, Trysil, `Data.DB` connections |

## 4. Allowed cross-feature dependencies

Only `Identity` (authorization) and login -> `Users`. Any other need is a port declared by the consumer and wired by composition. The list lives in `scripts/architecture_rules.py`.

## 5. Interface versus implementation `uses`

- Put a unit in the `interface` section only when its types appear in the
  public declarations; everything else goes in `implementation`.
- Never list the same unit in both sections (`E2004`).
- The direction rules apply to both sections. A forbidden dependency stays
  forbidden when it is hidden in `implementation`.

## Enforcement

`python scripts/check_architecture.py`. Legacy debt is ratcheted: no rule count may exceed `scripts/architecture-baseline.json`. After reducing debt run it with `--update-baseline`. A rule becomes `enforce` when its count reaches zero.
