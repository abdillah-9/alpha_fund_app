import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';
import 'deposit_fund_screen.dart';

class UnitPricesScreen extends StatefulWidget {
  const UnitPricesScreen({super.key});

  @override
  State<UnitPricesScreen> createState() => _UnitPricesScreenState();
}

class _UnitPricesScreenState extends State<UnitPricesScreen> {
  bool _isLoading = true;
  List<dynamic> _allNavPrices = [];
  List<dynamic> _availableFunds = [];
  int? _selectedFundId;

  // Current NAV values for selected fund
  String _fundName = 'All Funds';
  String _currentNav = '0';
  String _navChange = '0';
  bool _isPositiveChange = true;
  String _lastUpdate = 'Loading...';
  String _marketStatus = 'Loading...';

  // Price history
  List<Map<String, dynamic>> _priceHistory = [];

  @override
  void initState() {
    super.initState();
    _loadData();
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
      _allNavPrices = await ApiService.getNavPrices();
      if (mounted) {
        setState(() {
          _loadFundData();
          _marketStatus = _isMarketOpen()
              ? 'Market is Open'
              : 'Market is Closed';
        });
      }
    } catch (e) {
      print('Auto-refresh unit prices error: $e');
    }
  }

  Future<void> _loadData() async {
    print('========== LOADING UNIT PRICES DATA ==========');
    setState(() {
      _isLoading = true;
    });

    try {
      // Get all NAV prices
      _allNavPrices = await ApiService.getNavPrices();
      print('Total NAV Prices loaded: ${_allNavPrices.length}');

      // Get all active funds
      final allFunds = await ApiService.getFunds();
      print('All funds from API: ${allFunds.length}');

      // Build available funds list - NO "All Funds" option
      _availableFunds = [];

      for (var fund in allFunds) {
        final fundStatus = fund['fundStatus'] ?? '';
        final isActive = fundStatus.toString().toUpperCase() == 'ACTIVE';
        if (isActive) {
          _availableFunds.add({
            'id': fund['id'],
            'fundName': fund['fundName'] ?? 'Fund ${fund['id']}',
          });
        }
      }

      // Select first fund by default if available
      if (_availableFunds.isNotEmpty && _selectedFundId == null) {
        _selectedFundId = _availableFunds[0]['id'];
      }

      // Load data for selected fund
      _loadFundData();

      _marketStatus = _isMarketOpen() ? 'Market is Open' : 'Market is Closed';

      print('✅ Unit prices data loaded successfully!');
    } catch (e) {
      print('❌ Error loading unit prices: $e');
      _useFallbackData();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _loadFundData() {
    // Filter NAV prices by selected fund
    final filteredNavPrices = _selectedFundId == null
        ? _allNavPrices
        : _allNavPrices.where((nav) {
            final fundId = nav['fund']?['id'] ?? nav['fundId'];
            return fundId == _selectedFundId;
          }).toList();

    print(
      'Filtered NAV prices for fund $_selectedFundId: ${filteredNavPrices.length}',
    );

    // Update fund name
    if (_selectedFundId == null) {
      _fundName = 'All Funds';
    } else {
      final selectedFund = _availableFunds.firstWhere(
        (f) => f['id'] == _selectedFundId,
        orElse: () => null,
      );
      _fundName = selectedFund?['fundName'] ?? 'Selected Fund';
    }

    if (filteredNavPrices.isEmpty) {
      // No data for this fund
      _currentNav = 'N/A';
      _navChange = '0.00';
      _isPositiveChange = true;
      _lastUpdate = 'No data available';
      _priceHistory = [];
      return;
    }

    // Get the latest NAV (first in list - most recent)
    final latestNav = filteredNavPrices[0];

    // Extract NAV value
    double currentNavValue =
        (latestNav['navPerUnit'] ?? latestNav['nav'] ?? latestNav['price'] ?? 0)
            .toDouble();

    _currentNav = _formatNavPrice(currentNavValue);

    // Calculate change if we have previous NAV
    if (filteredNavPrices.length > 1) {
      final previousNav = filteredNavPrices[1];
      double previousValue =
          (previousNav['navPerUnit'] ??
                  previousNav['nav'] ??
                  previousNav['price'] ??
                  0)
              .toDouble();

      if (previousValue > 0) {
        double change =
            ((currentNavValue - previousValue) / previousValue) * 100;
        _isPositiveChange = change >= 0;
        _navChange = change.abs().toStringAsFixed(2);
      } else {
        _navChange = '0.00';
        _isPositiveChange = true;
      }
    } else {
      _navChange = '0.00';
      _isPositiveChange = true;
    }

    // Format the date
    if (latestNav['navDate'] != null) {
      _lastUpdate = _formatDateTime(latestNav['navDate']);
    } else if (latestNav['date'] != null) {
      _lastUpdate = _formatDateTime(latestNav['date']);
    } else {
      _lastUpdate =
          'Today, ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    }

    // Build price history (last 5 NAV entries for selected fund)
    _priceHistory = [];
    int count = 0;
    for (var nav in filteredNavPrices) {
      if (count >= 5) break;

      final navValue = (nav['navPerUnit'] ?? nav['nav'] ?? nav['price'] ?? 0)
          .toDouble();
      final navDate = nav['navDate'] ?? nav['date'] ?? 'Unknown';

      _priceHistory.add({
        'date': _formatNavDate(navDate),
        'buyPrice': _formatNavPrice(navValue),
        'sellPrice': _formatNavPrice(navValue * 0.995), // 0.5% spread
        'isLatest': count == 0,
      });
      count++;
    }

    print(
      '✅ Built ${_priceHistory.length} price history items for ${_fundName}',
    );
  }

  void _useFallbackData() {
    _fundName = 'No Data Available';
    _currentNav = 'N/A';
    _navChange = '0.00';
    _isPositiveChange = true;
    _lastUpdate = 'No data available';
    _marketStatus = 'Market is Closed';
    _priceHistory = [];
  }

  String _formatNavPrice(dynamic value) {
    if (value == 0 || value == null) return 'N/A';
    double num = value.toDouble();
    // Use up to 6 decimal places, trim trailing zeros
    String formatted = num.toStringAsFixed(6);
    formatted = formatted.replaceAll(
      RegExp(r'0+$'),
      '',
    ); // Remove trailing zeros
    formatted = formatted.replaceAll(RegExp(r'\.$'), ''); // Remove trailing dot
    // Add comma formatting for thousands
    final parts = formatted.split('.');
    parts[0] = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return parts.length > 1 ? '${parts[0]}.${parts[1]}' : parts[0];
  }

  String _formatDateTime(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final hour = date.hour > 12
          ? date.hour - 12
          : (date.hour == 0 ? 12 : date.hour);
      final minute = date.minute.toString().padLeft(2, '0');
      final ampm = date.hour >= 12 ? 'PM' : 'AM';
      return 'Today, $hour:$minute $ampm';
    } catch (e) {
      return dateString;
    }
  }

  String _formatNavDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return dateString;
    }
  }

  bool _isMarketOpen() {
    final now = DateTime.now();
    if (now.weekday >= 1 && now.weekday <= 5) {
      if (now.hour >= 9 && now.hour < 16) {
        return true;
      }
    }
    return false;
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
          'Unit Prices',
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
                // Fund Selector
                _buildFundSelector(),
                const SizedBox(height: 20),

                // Header Card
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
                              Icons.show_chart_rounded,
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
                                _fundName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textWhite,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'FUND PERFORMANCE',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.accentRed,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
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

                // Current NAV Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1a237e), Color(0xFF0d47a1)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withOpacity(0.1),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Current NAV',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _isLoading ? 'Loading...' : _currentNav,
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_currentNav != 'N/A')
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                (_isPositiveChange ? Colors.green : Colors.red)
                                    .withOpacity(0.2),
                                Colors.transparent,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color:
                                  (_isPositiveChange
                                          ? Colors.green
                                          : Colors.red)
                                      .withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isPositiveChange
                                    ? Icons.trending_up_rounded
                                    : Icons.trending_down_rounded,
                                size: 16,
                                color: _isPositiveChange
                                    ? Colors.green.shade300
                                    : Colors.red.shade300,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isLoading
                                    ? '...'
                                    : '${_isPositiveChange ? '+' : ''}$_navChange%',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: _isPositiveChange
                                      ? Colors.green.shade300
                                      : Colors.red.shade300,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Last Update Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppTheme.darkPurple,
                        AppTheme.darkPurple.withOpacity(0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.05),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.accentRed.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.update_rounded,
                              color: AppTheme.accentRed,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Last Update',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.hintText,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isLoading ? 'Loading...' : _lastUpdate,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textWhite,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              (_marketStatus == 'Market is Open'
                                      ? Colors.green
                                      : Colors.red)
                                  .withOpacity(0.15),
                              Colors.transparent,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color:
                                (_marketStatus == 'Market is Open'
                                        ? Colors.green
                                        : Colors.red)
                                    .withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            MicroInteractions.pulseIndicator(
                              pulseColor:
                                  (_marketStatus == 'Market is Open'
                                          ? Colors.green
                                          : Colors.red)
                                      .withOpacity(0.3),
                              isPulsing: _marketStatus == 'Market is Open',
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _marketStatus == 'Market is Open'
                                      ? Colors.green
                                      : Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _isLoading ? 'Loading...' : _marketStatus,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _marketStatus == 'Market is Open'
                                    ? Colors.green.shade300
                                    : Colors.red.shade300,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Pricing History Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Pricing History',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textWhite,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (_priceHistory.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppTheme.accentRed.withOpacity(0.15),
                              Colors.transparent,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.accentRed.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.history_rounded,
                              size: 12,
                              color: AppTheme.accentRed,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Last ${_priceHistory.length} Days',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.accentRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Table Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.darkPurple,
                        AppTheme.darkPurple.withOpacity(0.9),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.05),
                      width: 1,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Date',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.hintText,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'NAV',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.hintText,
                            letterSpacing: 0.5,
                          ),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Price History Items
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: CircularProgressIndicator(
                        color: AppTheme.accentRed,
                      ),
                    ),
                  )
                else if (_priceHistory.isEmpty)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.all(32),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.darkPurple,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.show_chart_rounded,
                            size: 48,
                            color: AppTheme.hintText.withOpacity(0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _selectedFundId == null
                                ? 'Select a specific fund to view NAV prices'
                                : 'No NAV data available for ${_fundName}',
                            style: const TextStyle(
                              color: AppTheme.hintText,
                              fontSize: 14,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ..._priceHistory.map((item) {
                    return _buildPriceHistoryItem(
                      date: item['date'] ?? 'Unknown',
                      buyPrice: item['buyPrice'] ?? '0',
                      sellPrice: item['sellPrice'] ?? '0',
                      isLatest: item['isLatest'] ?? false,
                    );
                  }),
                const SizedBox(height: 32),

                // Invest Now Button
                MicroInteractions.hoverGlow(
                  glowColor: AppTheme.accentRed,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DepositFundScreen(),
                      ),
                    );
                  },
                  child: MicroInteractions.rippleButton(
                    borderRadius: BorderRadius.circular(16),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DepositFundScreen(),
                        ),
                      );
                    },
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
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'INVEST NOW',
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
                const SizedBox(height: 16),

                // Disclaimer
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.orange.withOpacity(0.1),
                          Colors.transparent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.orange.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.info_rounded,
                          size: 14,
                          color: Colors.orange.shade300,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Past performance is not indicative of future results',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.orange.shade300,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ✅ Fund Selector Dropdown (No "All Funds" option)
  Widget _buildFundSelector() {
    if (_isLoading || _availableFunds.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int?>(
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
          items: _availableFunds.map((fund) {
            final fundId = fund['id'];
            final fundName = fund['fundName'] ?? 'Unknown Fund';

            return DropdownMenuItem<int?>(
              value: fundId,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.trending_up_rounded,
                      size: 14,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(fundName, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedFundId = value;
              _loadFundData();
            });
          },
        ),
      ),
    );
  }

  Widget _buildPriceHistoryItem({
    required String date,
    required String buyPrice,
    required String sellPrice,
    required bool isLatest,
  }) {
    return MicroInteractions.hoverGlow(
      glowColor: isLatest
          ? Colors.green.withOpacity(0.1)
          : Colors.white.withOpacity(0.03),
      onTap: () {},
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isLatest
                ? Colors.green.withOpacity(0.3)
                : Colors.white.withOpacity(0.05),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Row(
                children: [
                  if (isLatest)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 4,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Colors.green.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        date,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textWhite,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isLatest
                              ? Colors.green.withOpacity(0.1)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isLatest ? 'Latest' : 'Historical',
                          style: TextStyle(
                            fontSize: 10,
                            color: isLatest
                                ? Colors.green.shade300
                                : AppTheme.hintText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Text(
                buyPrice,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textWhite,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
