# access-bitmap-matrix

AccessBitmapMatrix stores read and write permission bits for each address in two 256-bit masks. The primary API is allow(account, bit) and can(account, bit). Read-only and write-only helpers provide finer control, and batch helpers apply the same rule across arrays.

Permissions are indexed from 0 to 255. Granting a bit sets the corresponding position in both masks; revoking clears it. The source has no imports and compiles standalone with solc 0.8.20 or newer.

solc --bin --abi AccessBitmapMatrix.sol

The contract emits one permission event per changed bit and one batch event per array update.
