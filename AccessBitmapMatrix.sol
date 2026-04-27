// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AccessBitmapMatrix
/// @notice Stores read and write permission bits for up to 256 permission bits per address.
/// @dev Each account has two 256-bit masks. A set bit in the read mask grants read access.
/// @dev A set bit in the write mask grants write access. The combined can helper requires both.
contract AccessBitmapMatrix {
    /// @notice Number of permission bits supported by each mask.
    uint256 public constant BIT_COUNT = 256;

    /// @notice Highest valid permission bit index.
    uint256 public constant MAX_BIT = 255;

    /// @notice Suggested bit index for read-only resources.
    uint256 public constant READ_BIT = 0;

    /// @notice Suggested bit index for write resources.
    uint256 public constant WRITE_BIT = 1;

    /// @notice Administrator allowed to grant and revoke permissions.
    address public admin;

    /// @notice Pending administrator for the two-step transfer flow.
    address private _pendingAdmin;

    /// @notice Read permission mask for each account.
    mapping(address => uint256) private _readMask;

    /// @notice Write permission mask for each account.
    mapping(address => uint256) private _writeMask;

    /// @notice Emitted when one permission bit changes for an account.
    event PermissionSet(
        address indexed account,
        uint256 indexed bit,
        bool readAllowed,
        bool writeAllowed,
        address indexed operator
    );

    /// @notice Emitted after a batch permission update.
    event PermissionBatch(address indexed operator, uint256 count);

    /// @notice Emitted when the administrator changes.
    event AdminChanged(address indexed previousAdmin, address indexed newAdmin);

    /// @notice Emitted when an administrator transfer starts.
    event AdminTransferStarted(address indexed currentAdmin, address indexed pendingAdmin);

    /// @notice Emitted when an administrator transfer is accepted.
    event AdminTransferAccepted(address indexed previousAdmin, address indexed newAdmin);

    /// @notice Caller is not the current administrator.
    error NotAdmin(address caller);

    /// @notice Account or administrator address is zero.
    error ZeroAddress();

    /// @notice Permission bit is above MAX_BIT.
    error BitOutOfRange(uint256 bit);

    /// @notice Batch input arrays have different lengths.
    error ArrayLengthMismatch(uint256 accountsLength, uint256 bitsLength);

    /// @notice No administrator transfer is pending.
    error PendingAdminNotSet();

    /// @notice Caller is not the pending administrator.
    error NotPendingAdmin(address caller);

    /// @notice Restricts a function to the current administrator.
    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin(msg.sender);
        _;
    }

    /// @notice Sets the deployer as the initial administrator.
    constructor() {
        admin = msg.sender;
        emit AdminChanged(address(0), msg.sender);
    }

    /// @notice Grants read and write permission for one bit.
    /// @param account Account receiving the permission.
    /// @param bit Permission bit index in the range 0..255.
    function allow(address account, uint256 bit) external onlyAdmin {
        _setPermission(account, bit, true, true);
    }

    /// @notice Revokes read and write permission for one bit.
    /// @param account Account losing the permission.
    /// @param bit Permission bit index in the range 0..255.
    function deny(address account, uint256 bit) external onlyAdmin {
        _setPermission(account, bit, false, false);
    }

    /// @notice Grants read permission for one bit without changing write permission.
    /// @param account Account receiving read permission.
    /// @param bit Permission bit index in the range 0..255.
    function allowRead(address account, uint256 bit) external onlyAdmin {
        _setRead(account, bit, true);
    }

    /// @notice Grants write permission for one bit without changing read permission.
    /// @param account Account receiving write permission.
    /// @param bit Permission bit index in the range 0..255.
    function allowWrite(address account, uint256 bit) external onlyAdmin {
        _setWrite(account, bit, true);
    }

    /// @notice Revokes read permission for one bit without changing write permission.
    /// @param account Account losing read permission.
    /// @param bit Permission bit index in the range 0..255.
    function revokeRead(address account, uint256 bit) external onlyAdmin {
        _setRead(account, bit, false);
    }

    /// @notice Revokes write permission for one bit without changing read permission.
    /// @param account Account losing write permission.
    /// @param bit Permission bit index in the range 0..255.
    function revokeWrite(address account, uint256 bit) external onlyAdmin {
        _setWrite(account, bit, false);
    }

    /// @notice Applies allow to matching account and bit entries.
    /// @param accounts Accounts receiving permissions.
    /// @param bits Permission bit indexes.
    function allowMany(address[] calldata accounts, uint256[] calldata bits) external onlyAdmin {
        if (accounts.length != bits.length) {
            revert ArrayLengthMismatch(accounts.length, bits.length);
        }
        for (uint256 i = 0; i < accounts.length; i++) {
            _setPermission(accounts[i], bits[i], true, true);
        }
        emit PermissionBatch(msg.sender, accounts.length);
    }

    /// @notice Applies deny to matching account and bit entries.
    /// @param accounts Accounts losing permissions.
    /// @param bits Permission bit indexes.
    function denyMany(address[] calldata accounts, uint256[] calldata bits) external onlyAdmin {
        if (accounts.length != bits.length) {
            revert ArrayLengthMismatch(accounts.length, bits.length);
        }
        for (uint256 i = 0; i < accounts.length; i++) {
            _setPermission(accounts[i], bits[i], false, false);
        }
        emit PermissionBatch(msg.sender, accounts.length);
    }

    /// @notice Returns true when the account has both read and write permission for a bit.
    /// @param account Account to inspect.
    /// @param bit Permission bit index in the range 0..255.
    /// @return allowed True when both masks contain the bit.
    function can(address account, uint256 bit) public view returns (bool allowed) {
        uint256 mask = _bitMask(bit);
        return (_readMask[account] & mask) != 0 && (_writeMask[account] & mask) != 0;
    }

    /// @notice Returns true when the account has read permission for a bit.
    /// @param account Account to inspect.
    /// @param bit Permission bit index in the range 0..255.
    /// @return allowed True when the read mask contains the bit.
    function canRead(address account, uint256 bit) public view returns (bool allowed) {
        uint256 mask = _bitMask(bit);
        return (_readMask[account] & mask) != 0;
    }

    /// @notice Returns true when the account has write permission for a bit.
    /// @param account Account to inspect.
    /// @param bit Permission bit index in the range 0..255.
    /// @return allowed True when the write mask contains the bit.
    function canWrite(address account, uint256 bit) public view returns (bool allowed) {
        uint256 mask = _bitMask(bit);
        return (_writeMask[account] & mask) != 0;
    }

    /// @notice Returns combined permission results for one account and several bits.
    /// @param account Account to inspect.
    /// @param bits Permission bit indexes.
    /// @return results Combined can results in input order.
    function canMany(address account, uint256[] calldata bits) external view returns (bool[] memory results) {
        results = new bool[](bits.length);
        for (uint256 i = 0; i < bits.length; i++) {
            results[i] = can(account, bits[i]);
        }
    }

    /// @notice Returns both permission masks for an account.
    /// @param account Account to inspect.
    /// @return readMask Current read permission mask.
    /// @return writeMask Current write permission mask.
    function permissionsOf(address account) external view returns (uint256 readMask, uint256 writeMask) {
        return (_readMask[account], _writeMask[account]);
    }

    /// @notice Starts a two-step administrator transfer.
    /// @param newAdmin Address that may accept the administrator role.
    function transferAdmin(address newAdmin) external onlyAdmin {
        if (newAdmin == address(0)) revert ZeroAddress();
        _pendingAdmin = newAdmin;
        emit AdminTransferStarted(admin, newAdmin);
    }

    /// @notice Accepts a pending administrator transfer.
    function acceptAdmin() external {
        if (_pendingAdmin == address(0)) revert PendingAdminNotSet();
        if (msg.sender != _pendingAdmin) revert NotPendingAdmin(msg.sender);
        address previousAdmin = admin;
        admin = msg.sender;
        _pendingAdmin = address(0);
        emit AdminTransferAccepted(previousAdmin, msg.sender);
        emit AdminChanged(previousAdmin, msg.sender);
    }

    /// @notice Returns the pending administrator address.
    /// @return pendingAdmin Address that may accept the administrator role.
    function pendingAdmin() external view returns (address pendingAdmin) {
        return _pendingAdmin;
    }

    /// @notice Sets or clears read and write permission for one bit.
    function _setPermission(address account, uint256 bit, bool readAllowed, bool writeAllowed) private {
        if (account == address(0)) revert ZeroAddress();
        uint256 mask = _bitMask(bit);
        if (readAllowed) {
            _readMask[account] |= mask;
        } else {
            _readMask[account] &= ~mask;
        }
        if (writeAllowed) {
            _writeMask[account] |= mask;
        } else {
            _writeMask[account] &= ~mask;
        }
        emit PermissionSet(account, bit, readAllowed, writeAllowed, msg.sender);
    }

    /// @notice Sets or clears read permission for one bit.
    function _setRead(address account, uint256 bit, bool allowed) private {
        if (account == address(0)) revert ZeroAddress();
        uint256 mask = _bitMask(bit);
        if (allowed) {
            _readMask[account] |= mask;
        } else {
            _readMask[account] &= ~mask;
        }
        emit PermissionSet(account, bit, allowed, (_writeMask[account] & mask) != 0, msg.sender);
    }

    /// @notice Sets or clears write permission for one bit.
    function _setWrite(address account, uint256 bit, bool allowed) private {
        if (account == address(0)) revert ZeroAddress();
        uint256 mask = _bitMask(bit);
        if (allowed) {
            _writeMask[account] |= mask;
        } else {
            _writeMask[account] &= ~mask;
        }
        emit PermissionSet(account, bit, (_readMask[account] & mask) != 0, allowed, msg.sender);
    }

    /// @notice Converts a bit index into a one-bit mask.
    function _bitMask(uint256 bit) private pure returns (uint256 mask) {
        if (bit > MAX_BIT) revert BitOutOfRange(bit);
        return uint256(1) << bit;
    }
}
