import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/api_service.dart';

class AllTransactionsScreen extends StatefulWidget {
  final int? selectedFundId;
  final String? selectedFundName;

  const AllTransactionsScreen({
    super.key,
    this.selectedFundId,
    this.selectedFundName,
  });

  @override
  State<AllTransactionsScreen> createState() => _AllTransactionsScreenState();
}

class _AllTransactionsScreenState extends State<AllTransactionsScreen> {
  bool _isLoading = true;
  List<dynamic> _allTransactions = [];
  List<dynamic> _filteredTransactions = [];
  String _filter = 'ALL'; // ALL, DEPOSIT, WITHDRAWAL

  @override
  void initState() {
    super.initState();
    _loadTransactions();
    // ✅ Subscribe to auto-refresh
    ApiService.addListener(_onAutoRefresh);
  }

  @override
  void dispose() {
    // ✅ Unsubscribe
    ApiService.removeListener(_onAutoRefresh);
    super.dispose();
  }

  // ✅ Add this method
  Future<void> _onAutoRefresh() async {
    try {
      _allTransactions = await ApiService.getUnitLedger(limit: 100);
      if (mounted) {
        setState(() {
          _applyFilters();
        });
      }
    } catch (e) {
      print('Auto-refresh transactions error: $e');
    }
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoading = true;
    });

    try {
      _allTransactions = await ApiService.getUnitLedger(limit: 100);
      print('All transactions loaded: ${_allTransactions.length}');
      _applyFilters();
    } catch (e) {
      print('Error loading transactions: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ✅ Get transaction type from entryType or structure
  String _getTransactionType(Map<String, dynamic> transaction) {
    // Check entryType field first (from unit-ledger)
    final entryType = transaction['entryType'] ?? transaction['type'];
    if (entryType == 'SUBSCRIPTION' || entryType == 'REDEMPTION') {
      return entryType;
    }
    // Fallback to checking nested objects
    if (transaction['subscription'] != null) {
      return 'SUBSCRIPTION';
    } else if (transaction['redemption'] != null) {
      return 'REDEMPTION';
    }
    return 'UNKNOWN';
  }

  // ✅ Fixed: Get amount — check transaction-level 'amount' first
  double _getTransactionAmount(Map<String, dynamic> transaction) {
    // The amount is directly on the transaction object from unit-ledger
    if (transaction['amount'] != null) {
      return (transaction['amount'] ?? 0).toDouble();
    }
    // Fallbacks
    if (transaction['subscription'] != null) {
      return (transaction['subscription']['amountSubscribed'] ??
              transaction['subscription']['amount'] ??
              0)
          .toDouble();
    } else if (transaction['redemption'] != null) {
      return (transaction['redemption']['netAmountPayable'] ??
              transaction['redemption']['grossAmount'] ??
              transaction['redemption']['amount'] ??
              0)
          .toDouble();
    }
    return 0;
  }

  // ✅ Get units from transaction
  double _getTransactionUnits(Map<String, dynamic> transaction) {
    // Check transaction-level units first
    if (transaction['units'] != null) {
      return (transaction['units'] ?? 0).toDouble();
    }
    if (transaction['subscription'] != null) {
      return (transaction['subscription']['unitsAllocated'] ?? 0).toDouble();
    } else if (transaction['redemption'] != null) {
      return (transaction['redemption']['unitsRedeemed'] ?? 0).toDouble();
    }
    return 0;
  }

  // ✅ Get fund name from transaction
  String _getTransactionFundName(Map<String, dynamic> transaction) {
    final fund = transaction['account']?['fund'];
    if (fund != null) {
      return fund['fundName'] ?? '';
    }
    return '';
  }

  // ✅ Get status from transaction
  String _getTransactionStatus(Map<String, dynamic> transaction) {
    if (transaction['subscription'] != null) {
      return transaction['subscription']['transactionStatus']?['statusName'] ??
          'COMPLETED';
    } else if (transaction['redemption'] != null) {
      return transaction['redemption']['transactionStatus']?['statusName'] ??
          'COMPLETED';
    }
    return transaction['status'] ?? 'COMPLETED';
  }

  void _applyFilters() {
    // First filter by fund if selected
    List<dynamic> transactions = _allTransactions;

    if (widget.selectedFundId != null) {
      transactions = transactions.where((t) {
        final fundId =
            t['account']?['fund']?['id'] ??
            t['subscription']?['fund']?['id'] ??
            t['redemption']?['fund']?['id'];
        return fundId == widget.selectedFundId;
      }).toList();
      print(
        'Filtered by fund ${widget.selectedFundId}: ${transactions.length} transactions',
      );
    }

    // Then filter by transaction type
    if (_filter == 'DEPOSIT') {
      transactions = transactions
          .where((t) => _getTransactionType(t) == 'SUBSCRIPTION')
          .toList();
    } else if (_filter == 'WITHDRAWAL') {
      transactions = transactions
          .where((t) => _getTransactionType(t) == 'REDEMPTION')
          .toList();
    }

    setState(() {
      _filteredTransactions = transactions;
    });
  }

  String _formatTransactionType(Map<String, dynamic> transaction) {
    String type = _getTransactionType(transaction);
    switch (type) {
      case 'SUBSCRIPTION':
        return 'Deposit';
      case 'REDEMPTION':
        return 'Withdrawal';
      default:
        return 'Transaction';
    }
  }

  String _formatTransactionAmount(Map<String, dynamic> transaction) {
    double amount = _getTransactionAmount(transaction);
    String type = _getTransactionType(transaction);

    if (type == 'SUBSCRIPTION') {
      return '+ ${_formatCurrency(amount)}';
    } else if (type == 'REDEMPTION') {
      return '- ${_formatCurrency(amount)}';
    }
    return _formatCurrency(amount);
  }

  String _formatCurrency(double amount) {
    return 'TZS ${amount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  Color _getTransactionColor(Map<String, dynamic> transaction) {
    String type = _getTransactionType(transaction);
    if (type == 'SUBSCRIPTION') return Colors.green;
    if (type == 'REDEMPTION') return Colors.red;
    return Colors.blue;
  }

  IconData _getTransactionIcon(Map<String, dynamic> transaction) {
    String type = _getTransactionType(transaction);
    if (type == 'SUBSCRIPTION') return Icons.arrow_downward_rounded;
    if (type == 'REDEMPTION') return Icons.arrow_upward_rounded;
    return Icons.trending_up_rounded;
  }

  // ✅ Fixed: Use createdAt first (has real time), fallback to transactionDate
  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Today, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      } else if (difference.inDays == 1) {
        return 'Yesterday, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      } else {
        return '${date.day}/${date.month}/${date.year}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      }
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryPurple,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textWhite),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            const Text(
              'All Transactions',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (widget.selectedFundName != null &&
                widget.selectedFundName != 'All Funds')
              Text(
                widget.selectedFundName!,
                style: TextStyle(color: AppTheme.accentRed, fontSize: 12),
              ),
          ],
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: _buildFilterChips(),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadTransactions,
        color: AppTheme.accentRed,
        backgroundColor: AppTheme.darkPurple,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : _filteredTransactions.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history,
                      size: 64,
                      color: AppTheme.hintText.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _filter == 'ALL'
                          ? 'No transactions yet'
                          : 'No ${_filter.toLowerCase()} transactions',
                      style: TextStyle(color: AppTheme.hintText, fontSize: 16),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _filteredTransactions.length,
                itemBuilder: (context, index) {
                  final transaction = _filteredTransactions[index];
                  final type = _formatTransactionType(transaction);
                  final amount = _formatTransactionAmount(transaction);
                  final color = _getTransactionColor(transaction);
                  final icon = _getTransactionIcon(transaction);
                  // ✅ Use createdAt first (has real time)
                  final dateStr =
                      transaction['createdAt'] ??
                      transaction['transactionDate'] ??
                      '';
                  final time = _formatDate(dateStr);
                  final units = _getTransactionUnits(transaction);
                  final fundName = _getTransactionFundName(transaction);
                  final status = _getTransactionStatus(transaction);

                  return _buildTransactionItem(
                    icon: icon,
                    title: type,
                    time: time,
                    amount: amount,
                    status: status,
                    color: color,
                    units: units,
                    fundName: fundName,
                  );
                },
              ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          _buildFilterChip('ALL', 'ALL'),
          const SizedBox(width: 8),
          _buildFilterChip('DEPOSIT', 'DEPOSIT'),
          const SizedBox(width: 8),
          _buildFilterChip('WITHDRAWAL', 'WITHDRAWAL'),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String filterValue) {
    final isSelected = _filter == filterValue;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : AppTheme.hintText,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filter = filterValue;
          _applyFilters();
        });
      },
      backgroundColor: AppTheme.darkPurple,
      selectedColor: AppTheme.accentRed,
      checkmarkColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected
              ? AppTheme.accentRed
              : AppTheme.hintText.withOpacity(0.3),
        ),
      ),
    );
  }

  Widget _buildTransactionItem({
    required IconData icon,
    required String title,
    required String time,
    required String amount,
    required String status,
    required Color color,
    required double units,
    required String fundName,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [color.withOpacity(0.2), color.withOpacity(0.05)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.3), width: 1),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (fundName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    fundName,
                    style: TextStyle(fontSize: 11, color: AppTheme.accentRed),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  time,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
                if (units > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${units.toStringAsFixed(4)} Units',
                    style: TextStyle(fontSize: 10, color: AppTheme.hintText),
                  ),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                amount,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 9,
                    color: color,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
