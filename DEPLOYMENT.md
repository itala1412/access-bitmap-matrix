# Deployment checklist

1. Compile with solc 0.8.20 or newer and confirm the ABI contains allow, can, allowMany, denyMany, and permissionsOf.
2. Deploy AccessBitmapMatrix from the administrator account.
3. Record the deployed address and the constructor transaction hash.
4. Verify that admin() returns the deployer and pendingAdmin() returns the zero address.
5. Grant the first operational bits with allow or allowMany.
6. Confirm can and canRead return expected values for a sample account.
7. Start an administrator transfer with transferAdmin and complete it from the new account with acceptAdmin.
8. Keep the compiler version and optimization settings in the release record.
