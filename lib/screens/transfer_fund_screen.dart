import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';

class TransferFundScreen extends StatefulWidget {
  const TransferFundScreen({super.key});

  @override
  State<TransferFundScreen> createState() => _TransferFundScreenState();
}

class _TransferFundScreenState extends State<TransferFundScreen> {
  // Selected values (using IDs for backend)
  int? _selectedFundId;
  int? _selectedFromAccountId;

  final _toAccountController = TextEditingController();
  final _amountController = TextEditingController();
  bool _isLoading = false;
  bool _isDataLoading = true;

  // Data from backend
  Map<String, dynamic>? _userData;
  List<dynamic> _holdings = [];
  List<dynamic> _funds = [];
  List<dynamic> _allFunds = [];
  List<dynamic> _investorAccounts = [];
  List<dynamic> _navPrices = [];

  // Display values
  String _userName = 'Loading...';
  double _availableBalance = 0;
  double _unitPrice = 0;
  String _formattedBalance = '0';
  double _enteredAmount = 0;
  double _transferFeeRate = 0.01; // 1% fee

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _toAccountController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    print('========== LOADING TRANSFER DATA ==========');
    setState(() {
      _isDataLoading = true;
    });

    try {
      // Get user data
      _userData = await ApiService.getCurrentUser();
      _userName = _userData?['fullName'] ?? _userData?['full_name'] ?? 'User';

      // Get holdings for balance
      _holdings = await ApiService.getHoldings();
      double totalBalance = 0;
      for (var holding in _holdings) {
        totalBalance += (holding['marketValue'] ?? 0).toDouble();
      }
      _availableBalance = totalBalance;
      _formattedBalance = _formatCurrency(_availableBalance);

      // Get NAV prices for unit price
      _navPrices = await ApiService.getNavPrices();
      if (_navPrices.isNotEmpty) {
        _unitPrice =
            (_navPrices.first['navPerUnit'] ??
                    _navPrices.first['nav'] ??
                    _navPrices.first['price'] ??
                    0)
                .toDouble();
      }

      // Get ALL funds and filter to OPEN/ACTIVE
      _allFunds = await ApiService.getFunds();
      _funds = _allFunds.where((fund) {
        final fundStatus = fund['fundStatus'] ?? fund['status'];
        if (fundStatus == null) return true;
        if (fundStatus is Map) {
          final statusCode =
              fundStatus['statusCode'] ?? fundStatus['code'] ?? '';
          return statusCode.toString().toUpperCase() == 'OPEN' ||
              statusCode.toString().toUpperCase() == 'ACTIVE';
        }
        if (fundStatus is String) {
          return fundStatus.toUpperCase() == 'OPEN' ||
              fundStatus.toUpperCase() == 'ACTIVE';
        }
        return true;
      }).toList();

      if (_funds.isNotEmpty) {
        _selectedFundId = _funds[0]['id'];
      }

      // Get investor accounts
      _investorAccounts = await ApiService.getInvestorAccounts();

      // Find matching account for current user
      for (var account in _investorAccounts) {
        int linkedUserId = account['investor']?['linkedUser']?['id'] ?? -1;
        if (linkedUserId == _userData?['id']) {
          _selectedFromAccountId = account['id'];
          break;
        }
      }

      // If no matching account, use first one
      if (_selectedFromAccountId == null && _investorAccounts.isNotEmpty) {
        _selectedFromAccountId = _investorAccounts[0]['id'];
      }

      print('✅ Transfer data loaded successfully');
      print('Balance: $_formattedBalance');
      print('NAV: $_unitPrice');
      print('Selected Fund ID: $_selectedFundId');
      print('From Account ID: $_selectedFromAccountId');
    } catch (e) {
      print('❌ Error loading transfer data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isDataLoading = false;
        });
      }
    }
  }

  void _updateCalculations(String amount) {
    setState(() {
      _enteredAmount = double.tryParse(amount) ?? 0;
    });
  }

  double get _unitsToTransfer {
    if (_unitPrice > 0 && _enteredAmount > 0) {
      return _enteredAmount / _unitPrice;
    }
    return 0;
  }

  double get _calculatedFees {
    return _enteredAmount * _transferFeeRate;
  }

  double get _totalAmount {
    return _enteredAmount + _calculatedFees;
  }

  String _formatCurrency(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return 'TZS ${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _formatNumber(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return num.toStringAsFixed(2);
  }

  Future<void> _handleTransfer() async {
    if (_toAccountController.text.isEmpty) {
      _showError('Please enter destination account number');
      return;
    }

    if (_amountController.text.isEmpty || _enteredAmount <= 0) {
      _showError('Please enter amount to transfer');
      return;
    }

    if (_totalAmount > _availableBalance) {
      _showError('Insufficient balance. Available: $_formattedBalance');
      return;
    }

    if (_selectedFundId == null) {
      _showError('Please select a fund');
      return;
    }

    if (_selectedFromAccountId == null) {
      _showError('Please select source account');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      print('📊 Transfer Request:');
      print('   From Account ID: $_selectedFromAccountId');
      print('   To Account: ${_toAccountController.text}');
      print('   Fund ID: $_selectedFundId');
      print('   Amount: TZS $_enteredAmount');
      print('   Fee: TZS $_calculatedFees');
      print('   Units: $_unitsToTransfer');

      // CALL REAL BACKEND API - Create Transfer
      final transfer = await ApiService.createTransfer(
        fundId: _selectedFundId!,
        fromAccountId: _selectedFromAccountId!,
        toAccountNumber: _toAccountController.text.trim(),
        amount: _enteredAmount,
        units: _unitsToTransfer,
      );

      print('✅ Transfer created: ID = ${transfer['id']}');

      // Try to approve the transfer
      try {
        final transferId = transfer['id'];
        await ApiService.approveTransfer(transferId);
        print('✅ Transfer approved: ID = $transferId');
      } catch (e) {
        print('⚠️ Could not approve transfer: $e');
      }

      if (mounted) {
        _amountController.clear();
        _toAccountController.clear();
        _showSuccessDialog();
      }
    } catch (e) {
      _handleTransferError(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _handleTransferError(String errorMessage) {
    print('❌ Transfer error: $errorMessage');

    if (errorMessage.contains('account') ||
        errorMessage.contains('not found')) {
      _showError(
        'Destination account not found. Please check the account number.',
      );
    } else if (errorMessage.contains('insufficient') ||
        errorMessage.contains('balance')) {
      _showError('Insufficient balance for this transfer.');
    } else if (errorMessage.contains('KYC')) {
      _showError('KYC verification required. Please complete your profile.');
    } else if (errorMessage.contains('400')) {
      _showError('Unable to process transfer. Please check your information.');
    } else {
      _showError('Transfer failed. Please try again or contact support.');
    }
  }

  void _showError(String message) {
    MicroInteractions.showPremiumSnackbar(
      context: context,
      message: message,
      backgroundColor: AppTheme.darkPurple,
      icon: Icons.error_rounded,
    );
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.green.shade300, Colors.green.shade600],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withOpacity(0.3),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 40),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Transfer Initiated',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.accentRed.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.accentRed.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Text(
                '${_unitsToTransfer.toStringAsFixed(4)} Units',
                style: const TextStyle(
                  color: AppTheme.accentRed,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'TZS ${_formatNumber(_enteredAmount)}',
              style: const TextStyle(
                color: AppTheme.textWhite,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.primaryPurple.withOpacity(0.5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withOpacity(0.1),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: AppTheme.hintText,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Transfer to: ${_toAccountController.text}',
                    style: TextStyle(
                      color: AppTheme.hintText,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: MicroInteractions.hoverGlow(
              glowColor: AppTheme.accentRed,
              onTap: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: MicroInteractions.rippleButton(
                borderRadius: BorderRadius.circular(14),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.accentRed, Colors.orange],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentRed.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Done',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryPurple,
        elevation: 0,
        leading: MicroInteractions.hoverGlow(
          glowColor: AppTheme.accentRed.withOpacity(0.2),
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.darkPurple,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withOpacity(0.1),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: AppTheme.textWhite,
            ),
          ),
        ),
        title: const Text(
          'Unit Transfers',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppTheme.accentRed,
        backgroundColor: AppTheme.darkPurple,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Transfer Header Card
                MicroInteractions.glassShimmerCard(
                  borderRadius: 20,
                  baseColor: AppTheme.darkPurple,
                  context: context,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        MicroInteractions.pulseIndicator(
                          pulseColor: AppTheme.accentRed.withOpacity(0.3),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppTheme.accentRed.withOpacity(0.15),
                                  Colors.transparent,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppTheme.accentRed.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.swap_horiz_rounded,
                              color: AppTheme.accentRed,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isDataLoading ? 'Loading...' : _userName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textWhite,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Transfer units between accounts',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.hintText,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Select Fund
                _buildSectionLabel('SELECT FUND'),
                const SizedBox(height: 8),
                _buildFundDropdown(),
                const SizedBox(height: 20),

                // From Account
                _buildSectionLabel('FROM ACCOUNT'),
                const SizedBox(height: 8),
                _buildAccountDropdown(),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: Colors.green.shade300,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isDataLoading
                            ? 'Loading...'
                            : 'Available: $_formattedBalance',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.hintText,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // To Account
                _buildSectionLabel('TO ACCOUNT'),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _toAccountController,
                    style: const TextStyle(
                      color: AppTheme.textWhite,
                      fontSize: 15,
                    ),
                    onChanged: (value) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Enter Account Number',
                      hintStyle: TextStyle(
                        color: AppTheme.hintText,
                        fontSize: 15,
                      ),
                      filled: true,
                      fillColor: AppTheme.darkPurple,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: AppTheme.accentRed,
                          width: 2,
                        ),
                      ),
                      prefixIcon: Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.accentRed.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_search_rounded,
                          color: AppTheme.accentRed,
                          size: 20,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Enter Amount
                _buildSectionLabel('AMOUNT TO TRANSFER (TZS)'),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(
                      color: AppTheme.textWhite,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    onChanged: _updateCalculations,
                    decoration: InputDecoration(
                      hintText: 'Enter Amount',
                      hintStyle: TextStyle(
                        color: AppTheme.hintText,
                        fontSize: 16,
                      ),
                      filled: true,
                      fillColor: AppTheme.darkPurple,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: AppTheme.accentRed,
                          width: 2,
                        ),
                      ),
                      prefixIcon: Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.accentRed.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.payments_rounded,
                          color: AppTheme.accentRed,
                          size: 20,
                        ),
                      ),
                      suffixIcon: _enteredAmount > 0 && _unitPrice > 0
                          ? Container(
                              margin: const EdgeInsets.all(8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accentRed.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '≈ ${_unitsToTransfer.toStringAsFixed(2)} units',
                                style: TextStyle(
                                  color: AppTheme.accentRed,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Calculations Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppTheme.darkPurple,
                        AppTheme.darkPurple.withOpacity(0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.05),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildCalculationRow(
                        'Unit Price',
                        _isDataLoading
                            ? 'Loading...'
                            : _formatCurrency(_unitPrice),
                        Icons.trending_up_rounded,
                      ),
                      const SizedBox(height: 16),
                      _buildCalculationRow(
                        'Transfer Fee (1%)',
                        _enteredAmount > 0
                            ? _formatCurrency(_calculatedFees)
                            : 'TZS 0',
                        Icons.receipt_rounded,
                      ),
                      const SizedBox(height: 16),
                      _buildCalculationRow(
                        'Total Amount',
                        _enteredAmount > 0
                            ? _formatCurrency(_totalAmount)
                            : 'TZS 0',
                        Icons.calculate_rounded,
                      ),
                      const SizedBox(height: 16),
                      Divider(color: Colors.white.withOpacity(0.1), height: 1),
                      const SizedBox(height: 16),
                      _buildCalculationRow(
                        'Units to Transfer',
                        _enteredAmount > 0
                            ? '${_unitsToTransfer.toStringAsFixed(4)} Units'
                            : '0.0000 Units',
                        Icons.swap_horiz_rounded,
                        isBold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Transfer Button
                MicroInteractions.hoverGlow(
                  glowColor: AppTheme.accentRed,
                  onTap: _isLoading ? () {} : _handleTransfer,
                  child: MicroInteractions.rippleButton(
                    borderRadius: BorderRadius.circular(16),
                    onPressed: (_isLoading || _isDataLoading)
                        ? null
                        : _handleTransfer,
                    child: Container(
                      width: double.infinity,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.accentRed, Colors.orange],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accentRed.withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'TRANSFER UNITS',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Secure Transaction Text
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.blue.withOpacity(0.1),
                          Colors.transparent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.blue.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.security_rounded,
                          size: 14,
                          color: Colors.blue.shade300,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Secure institutional-grade transfer',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.blue.shade300,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.hintText,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildFundDropdown() {
    if (_isDataLoading || _funds.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.accentRed.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.trending_up_rounded,
                color: AppTheme.accentRed,
                size: 18,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              _isDataLoading ? 'Loading funds...' : 'No funds available',
              style: const TextStyle(color: AppTheme.hintText, fontSize: 15),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedFundId,
          isExpanded: true,
          icon: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.accentRed,
            ),
          ),
          dropdownColor: AppTheme.darkPurple,
          style: const TextStyle(
            color: AppTheme.textWhite,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          items: _funds.map((fund) {
            if (fund is Map<String, dynamic>) {
              return DropdownMenuItem<int>(
                value: fund['id'],
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.trending_up_rounded,
                        size: 14,
                        color: AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        fund['fundName'] ??
                            fund['name'] ??
                            'Fund ${fund['id']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              return DropdownMenuItem<int>(
                value: _funds.indexOf(fund),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.trending_up_rounded,
                        size: 14,
                        color: AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        fund.toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }
          }).toList(),
          onChanged: (value) => setState(() => _selectedFundId = value),
        ),
      ),
    );
  }

  Widget _buildAccountDropdown() {
    if (_isDataLoading || _investorAccounts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.accentRed.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.account_balance_rounded,
                color: AppTheme.accentRed,
                size: 18,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              _isDataLoading ? 'Loading accounts...' : 'No accounts available',
              style: const TextStyle(color: AppTheme.hintText, fontSize: 15),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedFromAccountId,
          isExpanded: true,
          icon: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.accentRed,
            ),
          ),
          dropdownColor: AppTheme.darkPurple,
          style: const TextStyle(
            color: AppTheme.textWhite,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          items: _investorAccounts.map((account) {
            if (account is Map<String, dynamic>) {
              return DropdownMenuItem<int>(
                value: account['id'],
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.account_balance_rounded,
                        size: 14,
                        color: AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        account['accountNumber'] ??
                            account['accountName'] ??
                            'Account ${account['id']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              return DropdownMenuItem<int>(
                value: _investorAccounts.indexOf(account),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.account_balance_rounded,
                        size: 14,
                        color: AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        account.toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }
          }).toList(),
          onChanged: (value) => setState(() => _selectedFromAccountId = value),
        ),
      ),
    );
  }

  Widget _buildCalculationRow(
    String label,
    String value,
    IconData icon, {
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accentRed.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 14, color: AppTheme.accentRed),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.hintText,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isBold ? AppTheme.accentRed : AppTheme.textWhite,
          ),
        ),
      ],
    );
  }
}
