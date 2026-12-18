# Permission model

Each account owns two 256-bit masks. Bit n in the read mask grants read access for resource n. Bit n in the write mask grants write access for resource n.

`can(account, bit)` returns true only when both masks contain the bit. Use `canRead` or `canWrite` when one side is enough.

`allow` and `deny` update both masks in one call. `allowRead`, `allowWrite`, `revokeRead`, and `revokeWrite` change one mask and preserve the other.

Batch helpers mirror the single-bit rules. They revert on array length mismatch and emit one batch event after all writes.

The administrator transfer is two-step: `transferAdmin` names a pending administrator, and `acceptAdmin` must be called by that address.
