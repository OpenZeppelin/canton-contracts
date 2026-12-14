# Architecture

## Product boundary

`canton-contracts` contains reusable, on-ledger Daml components and focused
integration examples showing how to use them. Broader application implementations,
research prototypes, interoperability experiments, and local lookalikes of
upstream Canton standards belong in their own repositories.

Code moves into this repository only after its research question and upstream
dependency choices are settled. Promotion gives the component a final package
name, module namespace, compatibility policy, test package, documentation, and
release path.

## Package boundaries

The DAR is the unit consumers build against and operators upload. The Daml
package is the unit of package identity, SCU compatibility, dependency retention,
and vetting. Consequently:

1. One independently released unit is one Daml package and one DAR.
2. Unrelated components are never bundled into an umbrella package.
3. Test packages are separate and never released or uploaded.
4. Categories such as `access/` and `security/` organize the source tree only.

Scoped Authorization Grant and Pausable have separate package boundaries.
Combining them would force every consumer and operator to accept the whole
dependency, audit, upgrade, and vetting surface.

## Interfaces and implementations

Daml interfaces and exceptions are not SCU-upgradeable. A package that defines
them beside templates prevents those templates from benefiting from SCU.

When a component defines an interface, use two production packages:

```text
openzeppelin-api-<component>-v1    Frozen interfaces, exceptions, API types
openzeppelin-<component>-v1        Templates implementing the API
openzeppelin-<component>-utils     Functions implementing the API; nothing
                                   serializable
openzeppelin-<component>-*-test    Daml Script tests; never released
```

API packages may depend only on other API packages. A template-only component
ships one implementation package; empty API packages add ceremony without an
upgrade or interoperability benefit.

An interface choice body calls a method of the implementing template, and the
template implements that method with a call to a function in the
implementation package. In Timelock, `Timelock_Apply` calls `applyImpl`, and
the consumer implements `applyImpl` with one call to `applyOperation`. The
Splice token standard interfaces use the same pattern (e.g., see
[`TransferFactory_Transfer`](https://github.com/hyperledger-labs/splice/blob/69b43eb761e38695052c983715aa855c8cb207fc/token-standard/splice-api-token-transfer-instruction-v1/daml/Splice/Api/Token/TransferInstructionV1.daml#L175-L198)). A fix to
a check in the function is a new version of the implementation package, and the
consumer picks it up through an SCU of its own package. A check in a frozen choice body cannot
be fixed: SCU cannot remove an interface instance, so the faulty choice stays
callable on every implementing contract. The cost is that the interface does not
enforce the checks. They run because the consumer's method calls the function.

### Components without templates

Some components ship no template of their own. `Pausable` is the model: the
`pause` flag is a field of the consumer's template, because a guard that reads
the contract being exercised is sound and a guard that fetches a separate
switch contract is not, since a caller can substitute or omit a contract it
supplies. The implementing templates live in consuming packages.

The component is still two packages. `openzeppelin-api-pausable-v1` holds the
interface and its view and nothing else, because that is the one part Daml
cannot upgrade. `openzeppelin-pausable-utils` holds the guards and the failure
statuses. A bug fix in `whenNotPaused` is a new version of the function
package, and the frozen interface package does not move. The Splice token
standard follows the same split, keeping its helper functions in
`splice-token-standard-utils` beside its frozen interface packages.

Timelock ships no template for a different reason. A scheduled operation is a
contract of the consumer's own template, typed by its fields, because a Daml
choice applies typed contract data rather than forwarding an encoded call.
Its function package is `openzeppelin-timelock-utils`: it defines nothing
serializable, which is what lets a consumer rebuild against any version, so
it takes the utils name and the repository check that enforces the property.

The API package follows the `openzeppelin-api-<component>-vN` freeze rule: no
templates, no SCU, and a breaking change ships as a sibling `-v2` package. The
function package depends on the API package alone, and a consumer data-depends
on both DARs. The consumer's implementing template upgrades through SCU
independently, because the interface instance is declared on the template and
the API package does not move. SCU can only add an interface instance to that
template, never remove one, and adding one needs the `damlc` option
`-Wno-template-has-new-interface-instance`. So adopting an API `-v2` package
means the template implements both interfaces for life; dropping the `-v1`
instance needs a new template version outside SCU and an offline contract
migration that copies the contract state.

### Utilities, types, and templates

A component whose choice bodies consumers want to reuse with templates of
their own ships three production packages:

```text
<component>-types-v1   The serializable records its templates store; no
                       templates, no interfaces
<component>-utils      Choice bodies as functions, parameterised over the
                       templates through constructor and policy operations;
                       nothing serializable
<component>-v1         Ready-to-use templates delegating to the utils
```

The CIP-0112 token and the async vault both have this shape. The async vault
also defines one interface, the deposit gate a vault asks before it accepts a
deposit request, so it adds the frozen `openzeppelin-api-async-vault-v1`
package. Its ready-made gate, `openzeppelin-async-vault-permits-v1`, is a
package of its own: a vault that names another gate, or none, does not depend
on it. The vault takes requests and settles them in batches so that users
never contend: a request locks only the requester's own holdings and reads no
price, and one batch choice, which the operator exercises, spends the
custodian's holdings and fixes one price for every request in it.

The vault's policy operations are its hooks, the points where a function runs
a rule of the consumer's: `authorizeDeposit` when a deposit request opens,
and `checkPrice` and `checkFills` when a batch settles. A rule written as a
function is compiled into the consumer's package. The deposit gate moves the
rule of `authorizeDeposit` into the template of a contract the vault names,
so an admin replaces the rule by naming another contract. The vault exercises
the gate through a choice its admin controls, so the gate's code runs with
the admin's authority and never with the requester's.

Nothing executable is stored on the ledger: a pending contract holds records
only and rebuilds its operations when its choice runs. A consumer who owns
their templates depends on the types and utils packages and keeps their own
upgrade lineage. SCU ignores the utils package because it defines nothing
serializable, so the consumer may move to any later utils version, switch to
a fork, or drop it; no contract references its functions. Storing the types
package's records binds a template to that package's lineage, so those
records only ever gain `Optional` fields; a consumer who stores the fields
separately and builds the record per call avoids even that.

A utils package carries no `vN` suffix and versions by semver alone. When an
API or types `-v2` package ships, one utils lineage carries helpers for both
generations, and the generation shows in qualified imports rather than in
the package name. `splice-token-standard-utils` 2.0.0 follows the same
model: it depends on the `-v1` and `-v2` token standard API packages and
bridges them in functions. The cost is that a consumer who takes a utils
release adding `-v2` support also depends on and vets the `-v2` package; a
fix needed by a `-v1`-only consumer is backported on a `1.x` branch.

## Token account authority

A CIP-0112 account names an owner and an optional provider, and the
standard
[leaves the split of authority between them to the implementation](https://github.com/canton-network/splice/blob/8460154135f39019b8bb370c9c1321ff13c9bb10/token-standard/splice-api-token-holding-v2/daml/Splice/Api/Token/HoldingV2.daml#L34-L41).
The token packages treat the owner and a provider distinct from it as one
joint authority: both sign every holding of the account, and both are
controllers of every choice the owner takes for the account. A provider
that operates accounts for others, such as a custodian, then authorizes
every movement the owner requests.

The cost is that the owner cannot act without the provider, even on funds
that other parties return to the account. The security caveats in
`packages/token/token-cip112-v1/README.md` list the affected choices, the
release paths, and what a deployment needs from the provider.

## Dependency policy

- Implementation packages do not depend on other implementation packages,
  except a component's templates package on its own types package.
  Compose through stable interfaces or in a consuming application instead.
- Shared pure helpers belong in an `openzeppelin-<component>-utils` package
  that defines no templates, interfaces, exceptions, or serializable types.
  A component's templates package may depend on its own utils package.
- `openzeppelin-async-vault-permits-v1` depends on
  `openzeppelin-scoped-authorization-grant-v1`, another component's
  implementation package. A validator's permission to enable depositors is an
  `AuthorizationGrant`, which the permit rules create and check, and the grant
  component defines no interface to compose through. The dependency stays for
  the life of the permits lineage. No other vault package depends on the grant
  package: a vault reaches the permits only through the `DepositGate`
  interface.
- Adding a production dependency requires explicit architecture review because
  an SCU lineage cannot later drop or downgrade a dependency other than a
  utility package.
- Third-party DARs are pinned by source, version, package IDs, SHA-256, and
  license in `dars/manifest.yaml`; binaries live in `dars/vendor/` when
  vendoring is needed.
- Upstream interfaces retain their upstream package identity and namespace.

## Naming and public modules

Production package names use an organization prefix and, except for utils
packages, an explicit contract-model generation:

```text
openzeppelin-scoped-authorization-grant-v1
openzeppelin-api-rbac-v1
openzeppelin-rbac-v1
openzeppelin-token-cip112-utils
```

Public modules use matching major-version namespaces, and a utils package
places its modules under `.Utils`:

```daml
OpenZeppelin.ScopedAuthorizationGrantV1
OpenZeppelin.RbacV1
OpenZeppelin.RbacV1.Internal
OpenZeppelin.Api.RbacV1
OpenZeppelin.Token.Cip112.Utils
```

A component that implements a named standard carries the standard as a second
segment of its component name and module namespace: the CIP-0112 token is
`openzeppelin-token-cip112-v1` under `OpenZeppelin.Token.Cip112.V1`. The
`-vN` suffix counts this package's own breaking changes, not the standard's
generation; naming the standard keeps the two numbers apart.
A sibling implementation of another token standard shares the
`token` category and the `OpenZeppelin.Token` namespace without renaming
either.

An API package places its modules under `OpenZeppelin.Api`, the same way the
Splice token standard places its interface modules under `Splice.Api`. The
namespace tells a consumer that the module holds only frozen interface and
exception definitions.

Compatible SCU releases keep the same package name and increment the package
version. A breaking change creates a sibling `-v2` package and a `V2` module
suffix so both generations can coexist while consumers migrate. A utils
package keeps its name across breaking changes and signals them with a new
semver major version. Template names remain stable component terms such as
`AuthorizationGrant` and `RoleGrant`.

`exposed-modules` is not used as an API boundary: export information is not
preserved when a consumer imports a compiled DAR through `data-dependencies`.
`.Internal` is a clear convention, not ledger-enforced access control.

## Release and vetting surface

Every supported release records the production DAR, source commit, package name
and version, main and dependency package IDs, SDK and LF versions, SHA-256,
signature/provenance, license information, changelog, and audit status.

Supported releases must distribute DARs through GitHub Releases and retain them
under `dars/released/` as immutable compatibility baselines. `dars/manifest.yaml`
records package IDs and provenance. Any SCU compatibility claim requires CI
verification against the previous released DAR. The current CI has no released
baseline or upgrade-compatibility check; the release process is tracked in
[RELEASING.md](RELEASING.md).

Participant vetting behavior varies by Canton version and topology. Publishing
the exact package closure lets each operator review and vet the package IDs its
deployment requires. Fine-grained component packages minimize that closure.

## Maturity

```text
research prototype (outside this repository)
  -> library candidate
  -> unaudited release candidate
  -> audited supported release
  -> deprecated with migration and support window
```

Merging a package does not make it stable. Only a tagged release manifest defines
a supported artifact.
