# Gas and storage notes

The contract keeps two 256-bit words per address. A fresh permission grant writes one word when the target bit is already present in the other mask, and two words otherwise. Revocation follows the same pattern.

## Cost model

- `allow` and `deny` update both masks and emit one event.
- `allowRead`, `allowWrite`, `revokeRead`, and `revokeWrite` update one mask and read the other for the event payload.
- Batch helpers amortize calldata and event overhead but do not reduce the number of storage writes per distinct account and bit.

## Storage layout

| Slot group | Value |
| --- | --- |
| 0 | admin |
| 1 | pending admin |
| 2.. | read masks |
| ... | write masks |

Solidity does not guarantee mapping slot ordering for external consumers. Treat the layout as internal.

## Practical limits

A transaction that touches many accounts can exceed the block gas limit. Keep batch sizes bounded by the caller and prefer several smaller transactions over one large update.
