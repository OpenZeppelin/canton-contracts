# Audits

This directory contains security audit reports indexed by package name, package
version, source commit, and DAR SHA-256. Each report records its scope, auditor,
report date, and finding-resolution status, and applies only to the exact
artifacts and scope it identifies.

## OpenZeppelin Contracts for Canton: CIP-0112 Token Audit

- Report: [`2026-11-06-openzeppelin-contracts-for-canton-cip-0112-token-audit.pdf`](2026-11-06-openzeppelin-contracts-for-canton-cip-0112-token-audit.pdf)
- Auditor: OpenZeppelin
- Audit period: 2026-11-03 to 2026-11-17
- Report date: 2026-11-06
- Audited commit: [`6a916c1`](https://github.com/OpenZeppelin/canton-contracts/tree/6a916c174db7d6163ebeea4df1049044cefc7b3c)
- Last audit fix on `main`: [`fa1a551`](https://github.com/OpenZeppelin/canton-contracts/tree/fa1a55105eec45ae189371a72b3e6f2b22c12e26)

The audit covers the `daml/` sources of these packages:

| Package | Version | DAR SHA-256 |
|---|---|---|
| `openzeppelin-token-cip112-types-v1` | `0.1.0` | TODO |
| `openzeppelin-token-cip112-utils` | `0.1.0` | TODO |
| `openzeppelin-token-cip112-v1` | `0.1.0` | TODO |

The report does not cover the other packages, the examples, or the tests in this
repository.

| Severity | Found | Resolved | Acknowledged, will resolve |
|---|---|---|---|
| Critical | 0 | 0 | 0 |
| High | 0 | 0 | 0 |
| Medium | 3 | 3 | 0 |
| Low | 17 | 17 | 0 |
| Note | 17 | 1 | 16 |
