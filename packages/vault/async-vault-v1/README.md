# Async Vault V1

Ready-to-use templates for an asynchronous vault, which takes deposit and
redemption requests and settles them in batches, at one price per batch. The
templates store the records of `openzeppelin-async-vault-types-v1` and
delegate their choice bodies to `openzeppelin-async-vault-utils`, which a
consumer who owns their own templates reuses directly.

| Field | Value |
|---|---|
| Package | `openzeppelin-async-vault-v1` |
| Public module | `OpenZeppelin.AsyncVaultV1` |
| Depends on | `openzeppelin-async-vault-types-v1`, `openzeppelin-async-vault-utils`, `openzeppelin-api-async-vault-v1` |
| Version | `0.1.0` |
| Status | Pre-release; unaudited |

The templates call registries through the Token Standard V2 interface DARs
under [`dars/vendor/`](../../../dars/vendor/).

## What it provides

- `Vault`: the vault's rules, which are its identity, the registries its
  requests are made on, and an optional deposit gate. Requesters open deposit
  and redemption requests on it.
- `VaultLedger`: what the vault records, which is its reserves, its shares
  outstanding, the price of the last batch, and the batch number, together
  with the price band and the batch size the operator is held to. Batches
  settle on it. When the admin has it track the pool, it also names the
  custodian's holdings behind the reserves.
- `DepositRequest` and `RedeemRequest`: a pending request, whose funds are
  escrowed in an allocation of the Token Standard.
- `VaultLedger_SettleBatchResult`: the ledger after a batch and what each
  request received.
- `Vault_RequestDepositResult` and `Vault_RequestRedeemResult`: the request
  that was opened and the requester's holdings the escrow left.
- `DepositRequest_CancelResult` and `RedeemRequest_CancelResult`: the
  requester's holdings a cancelled request released.
- `ledgerSignatories`: the parties that sign a vault's ledger.

Every choice body is a function of `openzeppelin-async-vault-utils` applied to
these templates. The templates add signatories, observers, controllers,
`ensure` clauses, the price band, and the batch size. The package defines no
Daml interfaces or exceptions.

The templates give each [hook](../async-vault-utils/README.md#hooks) of the
utils package its rule:

| Hook | Rule of these templates | How the rule changes |
|---|---|---|
| `authorizeDeposit` | A `Vault` that names a `depositGate` asks that contract, and a `Vault` that names none accepts every request | The admin archives the `Vault` and creates another that names the gate it wants |
| `checkPrice` | A batch settles at a price up to `maxDeviation` above or below the `referencePrice` of the `VaultLedger` | The admin exercises `VaultLedger_SetPriceBand` |
| `checkFills` | The rule accepts every batch, so a batch settles with the fills its price gives | A vault with a rule on its fills builds the policy in templates of its own, as [`examples/vault/async-vault-custom`](../../../examples/vault/async-vault-custom/) does |

## Authority and lifecycle

| Party | What it does |
|---|---|
| Admin | Signs the rules, every request, and the ledger. Sets the price band and the batch size. One of the two executors of the vault's settlement. |
| Operator | Settles batches at a price it chooses within the band, records the reserves, rejects requests, and drops expired ones. The other executor. |
| Share instrument's admin | Signs the ledger, so a batch can issue and burn shares. |
| Custodian's account parties | Sign the ledger, so a batch can move the pool. |
| Requester | Opens its own requests and cancels them. |

One party can hold several of these roles. When the vault's admin is also the
share instrument's admin and the custodian, the ledger has one signatory.

- **Request.** A requester exercises `Vault_RequestDeposit` or
  `Vault_RequestRedeem` alone, with the `Vault` and the registries' allocation
  factories disclosed to it. The choice escrows the funds in the requester's
  own holdings and creates the request. It returns the request with the
  requester's holdings the escrow left, which are the inputs it did not use
  and the change it made. Both choices are nonconsuming and read no price,
  so requests contend neither with each other nor with a batch. A request
  spends only the requester's own holdings: the custodian's
  holdings are spent by `VaultLedger_SettleBatch` alone, so no requester
  contends on the pool.
- **Decide who may deposit.** A `Vault` with a `depositGate` asks that
  contract before it opens a deposit request, and the gate refuses by
  failing. The gate is a contract that implements the `DepositGate`
  interface of
  [`openzeppelin-api-async-vault-v1`](../api-async-vault-v1/) and has the
  vault's admin as a signatory or an observer. The requester receives it by
  explicit disclosure. The request's `vault` extra arguments reach the gate,
  so that is where a requester shows a credential.
  [`openzeppelin-async-vault-permits-v1`](../async-vault-permits-v1/) is a
  gate that admits the parties a validator enabled. Redemption requests ask
  no gate.
- **Settle.** The operator exercises `VaultLedger_SettleBatch` alone, with
  one price, the requests it settles, and the custodian's holdings that fund
  the payouts. In one transaction every request is filled at that price, the
  tokens of both instruments move, every request is consumed with its fill,
  and the ledger is replaced by one that records the price and counts the
  batch. A batch that cannot settle whole settles nothing. The next batch
  settles at its own price within the band.
- **End a request without settling it.** The requester cancels with
  `DepositRequest_Cancel` or `RedeemRequest_Cancel`, and the operator rejects
  with `DepositRequest_Reject` or `RedeemRequest_Reject`. Either releases the
  escrow to the requester in the same transaction, and a cancel returns the
  released holdings. From a request's deadline
  on, the operator drops it with `DepositRequest_Expire` or
  `RedeemRequest_Expire`, which releases nothing: the requester withdraws the
  allocations on their registries.
- **Record the reserves.** The operator exercises
  `VaultLedger_RecordReserves` with the custodian's holdings, and the ledger
  records their sum.
- **Track the pool.** The admin exercises `VaultLedger_TrackPool` with the
  custodian's holdings. The ledger records their sum as the reserves and
  names them as its pool. From then on a batch names no pool holdings: the
  tracked ones fund it, and the ledger it leaves names the holdings the pool
  is left with, which amount to exactly the recorded reserves.
  `VaultLedger_RecordReserves` then also replaces the tracked pool with the
  holdings it is given, which is how a holding the custodian received
  outside a batch joins the pool. The admin stops the tracking with
  `VaultLedger_UntrackPool`.
- **Hold the operator to a band.** The admin exercises
  `VaultLedger_SetPriceBand` and `VaultLedger_SetMaxBatchSize`. A batch
  settles at a price up to `maxDeviation` above or below `referencePrice`.
  The band stays where the admin put it, whatever prices batches settle at.
  With a `maxDeviation` of zero the operator settles at the reference price
  only, and the admin decides every price by moving the reference.
- **Follow a registry.** When a registry replaces a factory contract, all the
  ledger's signatories together exercise `VaultLedger_SetRegistries` with the
  new contract ids, and the ledger keeps everything else it records. The
  admin archives the `Vault` and creates another that names the same
  registries. Requests already open settle on the ledger afterwards.

Every choice that changes the ledger consumes it and creates its successor,
so the ledger has one writer at a time. A batch built on a ledger that has
since been replaced fails and is submitted again.

Visibility:

- A requester sees its own requests and what each was filled with. It sees
  no other requester's request contract and not the ledger. Each registry
  decides what it sees of the other requests of its batch: a registry whose
  `settlementFactory_settleBatchExtraObservers` returns the legs' account
  parties shows every requester the account, the label, and the amount of
  every request in the batch. A registry that returns no extra observers,
  as `TokenRules` of `openzeppelin-token-cip112-v1` does, shows a requester
  nothing of the others.
- The operator observes the rules, every request, and the ledger. To settle
  a batch it receives by explicit disclosure both registries' factories, the
  custodian's holdings that fund the batch, and the contracts each registry
  reads to settle an escrow. To reject a request it receives the contracts
  the registry reads to cancel the escrow, and to record the reserves it
  receives the custodian's holdings. For `TokenRules` of
  `openzeppelin-token-cip112-v1`, the contracts a registry reads are the
  locked holdings behind each escrow.
- A wallet that shows the vault's reserves or its last price receives the
  `VaultLedger` by explicit disclosure from one of its signatories.
- The admin signs the `Vault`, so it witnesses everything a request choice
  does. That includes the holdings that fund the escrow and the change the
  registry returns to the requester. A requester that funds a request with
  holdings of the exact amount shows the admin nothing more of its balance.

## Security caveats

- A `Vault` without a `depositGate` is open to every depositor. With one,
  who may deposit is whatever that contract decides. The vault exercises the
  gate with its admin's authority alone, so the gate's code cannot act for
  the requester, and it refuses a gate whose view does not name its admin.
  The admin lends the gate its own authority, so it names only a gate whose
  template it trusts.
- A gate that its signatories archive blocks every deposit request until the
  admin replaces the `Vault` with one that names another gate.
- The operator chooses the price of every batch within the band. A wide band
  is wide discretion: with a `maxDeviation` of one, a batch settles at any
  price from nothing to twice the reference. Each requester bounds its own
  fill with the minimum in its terms, and holders who are not in a batch rely
  on the band alone.
- The operator also chooses when a request settles, up to the request's
  deadline, and so which batch's price it is filled at. A gain or a loss the
  custodian has had outside a batch is in no price until the operator's
  price counts it. A requester chooses no price and settles nothing; it
  bounds its fill with its minimum and its deadline, and cancels at any
  time.
- A request's deadline is checked against ledger time. By the synchronizer's
  record time, a batch can settle a request up to one ledger-time tolerance
  after its deadline. A requester therefore cancels a request before it
  opens another in its place.
- A redemption is paid only when the operator settles the batch that names
  it, and a request is opened only on a `Vault` the admin keeps active.
  Nothing on the ledger makes the operator settle a request or the admin
  keep the rules, so a holder relies on both for an exit. A pending request
  depends on neither: its requester cancels it alone, with no contract
  disclosed, and has the escrow back in the same transaction.
- The ledger's signatories can archive it and create another that records any
  reserves, any share total, and any price. What the ledger records is what
  they state, and its history is the sequence of choices exercised on it.
- No contract is the one `Vault` or the one `VaultLedger` of a vault id. The
  admin can create several of either, so a requester or a wallet takes the
  contracts to use from the admin.
- `Vault` and `VaultLedger` each name the registries by the contract ids of
  their factories. A ledger whose registries are not the ones the requests
  were made on settles no batch. A registry that replaces a factory contract
  stops the vault. No request opens and no batch settles until the admin
  replaces the `Vault` and the ledger's signatories exercise
  `VaultLedger_SetRegistries`. Requests already open keep their allocations.
- `VaultLedger_SetRegistries` takes all the ledger's signatories in one
  submission, because a batch exercises the registries with their authority.
  Nothing in the package collects their authority when no single participant
  can submit for all of them.
- A request is opened with the requester's authority on the allocation
  factories the `Vault` names. A requester checks that they are the ones the
  instruments' registries publish before submitting.
- The admin and the operator together can consume a request through
  `DepositRequest_Fill` or `RedeemRequest_Fill` outside a batch. That moves
  nothing, and the escrow stays the requester's to withdraw on its registry.
  As the two executors of the settlement they can also settle an escrow to
  the custodian without issuing shares, as the
  [utils `README.md`](../async-vault-utils/README.md) describes.
- A request records the whole configuration of the vault it was opened for:
  the admin, the operator, the id, both instruments, and the custodian. A
  ledger settles only requests that record its own configuration, so a
  deposit is filled with the share instrument it was opened for and with no
  other. A request carries the admin's signature, so one that passes was
  opened through a `Vault` of that admin or created by the admin directly.
- Nothing on the ledger keeps an admin from using one vault id for two
  vaults. A deposit gate is told a vault's id and nothing else of the vault,
  so two vaults of one admin under one id share a gate's decisions. An admin
  gives each of its vaults its own id.
- Nothing tells the pool apart from other funds in the custodian's account.
  Any unlocked holding of the underlying there can be recorded as reserves
  and spent by a batch, so a vault is given an account that holds nothing
  else. A ledger that tracks its pool is funded from the holdings it names
  and from no other.
- The recorded reserves are a lower bound of what the custodian held when
  they were last recorded, and follow only batches since. The
  [utils `README.md`](../async-vault-utils/README.md) states what counts as a
  holding and what the record does not prove.
- A ledger that tracks the pool records reserves that are exactly what the
  tracked holdings hold, checked on the ledger at every batch. It says
  nothing of what the custodian holds outside the pool. A tracked holding
  that the custodian spends outside a batch fails every batch until the
  operator records the reserves again. A `trackedPool` the signatories give
  a new ledger is not checked until that ledger's first batch.

## What it does not solve

- The package has no fee, no partial fill, and no valuation of the vault's
  assets. A price is correct as far as the operator who supplies it and the
  band that admits it make it so.
- The rules cannot be changed in place, the gate included. The admin
  archives the `Vault` and creates another. Requests already open are
  unaffected when the new `Vault` has the same configuration, as it does
  when only the gate changes. A request opened under another configuration
  settles on no ledger of the new one: its requester cancels it and opens it
  again.
- A request that its requester cancels, or the operator rejects, while a
  batch that names it is on its way fails that batch.
- The requester's account parties sign a request and its allocations, so
  their participant confirms the batch that settles it. While that
  participant does not confirm, every batch that names the request fails,
  and so do `DepositRequest_Reject`, `DepositRequest_Expire`,
  `DepositRequest_Fill`, and their redemption counterparts. The operator
  leaves the request out of its batches until the participant confirms
  again.
- Nothing bounds how many requests a party has open, how often it opens
  one, or how small a request is. A gate can refuse a deposit by its amount;
  no gate is asked about redemptions.

## Build

From the repository root:

```sh
DAML_PACKAGE=packages/vault/async-vault-v1 dpm build
```

## Consume a local build

```yaml
data-dependencies:
  - ../canton-contracts/packages/vault/api-async-vault-v1/.daml/dist/openzeppelin-api-async-vault-v1-0.1.0.dar
  - ../canton-contracts/packages/vault/async-vault-types-v1/.daml/dist/openzeppelin-async-vault-types-v1-0.1.0.dar
  - ../canton-contracts/packages/vault/async-vault-utils/.daml/dist/openzeppelin-async-vault-utils-0.1.0.dar
  - ../canton-contracts/packages/vault/async-vault-v1/.daml/dist/openzeppelin-async-vault-v1-0.1.0.dar
```

```daml
import OpenZeppelin.AsyncVault.TypesV1
import OpenZeppelin.AsyncVaultV1
```

[`examples/vault/async-vault-fund-test`](../../../examples/vault/async-vault-fund-test/)
runs these templates end to end with a deposit gate and the
`openzeppelin-token-cip112-v1` registry for both instruments.
