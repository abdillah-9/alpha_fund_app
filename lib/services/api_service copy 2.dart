import 'dart:convert';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class ApiService {
  static const String baseUrl = 'http://209.74.88.70:8080';

  static late Dio _dio;
  static late CookieJar _cookieJar;

  // =============================================
  // POLLING / AUTO-REFRESH SYSTEM
  // =============================================

  static Timer? _pollingTimer;
  static final List<void Function()> _listeners = [];
  static const int _pollInterval = 5; // seconds

  /// Subscribe to automatic data refresh notifications
  static void addListener(void Function() listener) {
    _listeners.add(listener);
    _startPolling();
  }

  /// Unsubscribe from automatic data refresh
  static void removeListener(void Function() listener) {
    _listeners.remove(listener);
    if (_listeners.isEmpty) {
      _stopPolling();
    }
  }

  static void _startPolling() {
    if (_pollingTimer != null) return;
    print('🔄 Auto-refresh started (every $_pollInterval seconds)');
    _pollingTimer = Timer.periodic(Duration(seconds: _pollInterval), (_) {
      print('🔄 Auto-refreshing data...');
      for (final listener in List.from(_listeners)) {
        listener();
      }
    });
  }

  static void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    print('🔄 Auto-refresh stopped');
  }

  // =============================================
  // SESSION EXPIRY HANDLER
  // =============================================

  static void Function()? _onSessionExpired;
  static bool _isHandlingExpiry = false;

  static void setSessionExpiredCallback(void Function() callback) {
    _onSessionExpired = callback;
  }

  static void _handleSessionExpired() {
    print(
      '🔒 _handleSessionExpired called, _isHandlingExpiry: $_isHandlingExpiry',
    );
    if (_isHandlingExpiry) {
      print('🔒 Already handling expiry, skipping');
      return;
    }
    _isHandlingExpiry = true;

    print('🔒 Session expired - auto logout');

    // Stop polling immediately
    _listeners.clear();
    _stopPolling();

    // Do cleanup
    _doLogoutCleanup();
  }

  static Future<void> _doLogoutCleanup() async {
    print('🔒 _doLogoutCleanup started');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await _cookieJar.deleteAll();
      print('🔒 Cleanup done');
    } catch (e) {
      print('🔒 Cleanup error: $e');
    }

    print('🔒 About to call _onSessionExpired callback');
    print('🔒 _onSessionExpired is null? ${_onSessionExpired == null}');

    _onSessionExpired?.call();
    _isHandlingExpiry = false;
    print('🔒 Callback called, reset _isHandlingExpiry');
  }

  // =============================================
  // INIT
  // =============================================

  static Future<void> init() async {
    final directory = await getApplicationDocumentsDirectory();
    _cookieJar = PersistCookieJar(
      storage: FileStorage(directory.path),
      ignoreExpires: true,
    );

    _dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        validateStatus: (status) => status! < 500,
      ),
    );

    _dio.interceptors.add(CookieManager(_cookieJar));

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          print('📡 Request: ${options.method} ${options.path}');
          return handler.next(options);
        },
        onResponse: (response, handler) {
          print('📡 Response: ${response.statusCode}');
          // ✅ Check 401 in response too!
          if (response.statusCode == 401) {
            print('🔒 401 detected in response');
            _handleSessionExpired();
          }
          return handler.next(response);
        },
        onError: (error, handler) {
          print('❌ Error: ${error.message}');
          if (error.response != null) {
            print('   Status: ${error.response?.statusCode}');
            // ✅ Check 401 in error too
            if (error.response?.statusCode == 401) {
              _handleSessionExpired();
            }
          }
          return handler.next(error);
        },
      ),
    );

    print('✅ Dio initialized with CookieJar');
  }

  // Debug method to check cookies
  static Future<void> printCookies() async {
    final cookies = await _cookieJar.loadForRequest(Uri.parse(baseUrl));
    if (cookies.isEmpty) {
      print('🍪 No cookies stored');
    } else {
      print('🍪 Stored cookies:');
      for (var cookie in cookies) {
        print('   ${cookie.name}=${cookie.value}');
      }
    }
  }

  // =============================================
  // AUTHENTICATION APIs
  // =============================================

  static Future<Map<String, dynamic>> login(
    String identifier,
    String password,
  ) async {
    print('=' * 60);
    print('🔐 LOGIN REQUEST');
    print('=' * 60);

    final url = '/api/mobile/auth/login';
    print('📡 POST $url');

    final body = {'identifier': identifier, 'password': password};
    print('📡 Request Body: ${jsonEncode(body)}');

    try {
      final response = await _dio.post(url, data: body);

      print('📡 Login Response Status: ${response.statusCode}');
      print('📡 Response Headers: ${response.headers}');

      await printCookies();

      print('📡 Response Body: ${response.data}');

      if (response.statusCode == 200) {
        final data = response.data;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', jsonEncode(data));
        await prefs.setBool('is_logged_in', true);

        print('✅ Login successful for user: ${data['fullName']}');
        print('=' * 60);

        _startPolling();

        return data;
      } else {
        throw Exception('Login failed: ${response.statusCode}');
      }
    } on DioException catch (e) {
      print('❌ Login error: ${e.message}');
      if (e.response != null) {
        print('   Response: ${e.response?.data}');
      }
      rethrow;
    } catch (e) {
      print('❌ Login error: $e');
      rethrow;
    }
  }

  static Future<void> logout() async {
    print('=' * 60);
    print('🚪 LOGOUT REQUEST');

    try {
      final url = '/api/mobile/auth/logout';
      await _dio.post(url);
      print('📡 Logout successful');
    } catch (e) {
      print('Error during logout: $e');
    }

    await _cookieJar.deleteAll();
    print('🍪 All cookies cleared');

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    _listeners.clear();
    _stopPolling();

    print('=' * 60);
  }

  static Future<Map<String, dynamic>> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString('user_data');
    if (userData != null) {
      return jsonDecode(userData);
    }
    throw Exception('User not logged in');
  }

  // =============================================
  // TRANSACTION APIs
  // =============================================

  static Future<List<dynamic>> getHoldings() async {
    final url = '/api/transaction/holdings';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      print('📡 Response: ${response.statusCode}');

      if (response.statusCode == 200) {
        print('✅ Holdings fetched successfully');
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      } else if (response.statusCode == 401) {
        print('⚠️ Session expired - please login again');
        return [];
      } else {
        return [];
      }
    } catch (e) {
      print('❌ Error getting holdings: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getUnitLedger({int limit = 5}) async {
    final url = '/api/transaction/unit-ledger?limit=$limit';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return [];
    } catch (e) {
      print('❌ Error getting unit ledger: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getInvestmentInstruments() async {
    final url = '/api/transaction/investment-instruments';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return [];
    } catch (e) {
      print('❌ Error getting investment instruments: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getNavPrices() async {
    final url = '/api/transaction/nav-prices';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return [];
    } catch (e) {
      print('❌ Error getting NAV prices: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getFunds() async {
    final url = '/api/foundation/funds';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return [];
    } catch (e) {
      print('❌ Error getting funds: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> getFund(int fundId) async {
    final url = '/api/foundation/funds/$fundId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to load fund');
    } catch (e) {
      print('❌ Error getting fund: $e');
      rethrow;
    }
  }

  // =============================================
  // INVESTOR APIs
  // =============================================

  static Future<Map<String, dynamic>> getInvestor(int investorId) async {
    final url = '/api/investor/investors/$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to load investor');
    } catch (e) {
      print('❌ Error getting investor: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getInvestorAccount(int accountId) async {
    final url = '/api/investor/investor-accounts/$accountId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to load account');
    } catch (e) {
      print('❌ Error getting investor account: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getKycProgress(int investorId) async {
    final url = '/api/investor/investors/$investorId/kyc-progress';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return {'completedPercent': 0};
    } catch (e) {
      print('❌ Error getting KYC progress: $e');
      return {'completedPercent': 0};
    }
  }

  static Future<List<dynamic>> getInvestorDocuments(int investorId) async {
    final url = '/api/investor/investor-documents?investorId=$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        return response.data;
      }
      return [];
    } catch (e) {
      print('❌ Error getting investor documents: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getPortfolioPositions() async {
    final url = '/api/transaction/portfolio-positions';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting portfolio positions: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getNavPriceHistory({int days = 365}) async {
    final url = '/api/transaction/nav-prices?days=$days';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting NAV price history: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> updateInvestor(
    int investorId,
    Map<String, dynamic> data,
  ) async {
    final url = '/api/investor/investors/$investorId';
    print('📡 PUT $url');

    try {
      final response = await _dio.put(url, data: data);
      if (response.statusCode == 200) {
        return response.data;
      }
      throw Exception('Failed to update investor');
    } catch (e) {
      print('❌ Error updating investor: $e');
      rethrow;
    }
  }

  static Future<void> uploadDocument({
    required int investorId,
    required int documentTypeId,
    required String filePath,
    required String documentName,
  }) async {
    final url = '/api/investor/investor-documents';
    print('📡 POST $url');

    try {
      FormData formData = FormData.fromMap({
        'investorId': investorId.toString(),
        'documentTypeId': documentTypeId.toString(),
        'documentName': documentName,
        'file': await MultipartFile.fromFile(filePath),
      });

      final response = await _dio.post(
        url,
        data: formData,
        options: Options(headers: {'Content-Type': 'multipart/form-data'}),
      );

      print('📡 Response: ${response.statusCode}');
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Failed to upload document: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error uploading document: $e');
      rethrow;
    }
  }

  static Future<void> deleteDocument(int documentId) async {
    final url = '/api/investor/investor-documents/$documentId';
    print('📡 DELETE $url');

    try {
      final response = await _dio.delete(url);
      if (response.statusCode != 200 && response.statusCode != 204) {
        throw Exception('Failed to delete document: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error deleting document: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getDocumentTypes() async {
    final url = '/api/investor/document-types';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting document types: $e');
      return [];
    }
  }

  static Future<List<dynamic>> getInvestorAccounts() async {
    final url = '/api/investor/investor-accounts';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting investor accounts: $e');
      return [];
    }
  }

  // =============================================
  // INVESTOR BANK ACCOUNTS API
  // =============================================

  static Future<List<dynamic>> getInvestorBankAccounts(int investorId) async {
    final url = '/api/investor/investor-bank-accounts?investorId=$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting bank accounts: $e');
      return [];
    }
  }

  // =============================================
  // INVESTOR NOMINEES API
  // =============================================

  static Future<List<dynamic>> getInvestorNominees(int investorId) async {
    final url = '/api/investor/investor-nominees?investorId=$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          print('✅ Found ${data.length} nominees');
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting nominees: $e');
      return [];
    }
  }

  // =============================================
  // INVESTOR IDENTIFICATIONS API
  // =============================================

  static Future<List<dynamic>> getInvestorIdentifications(
    int investorId,
  ) async {
    final url = '/api/investor/investor-identifications?investorId=$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          print('✅ Found ${data.length} identifications');
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting identifications: $e');
      return [];
    }
  }

  // =============================================
  // INVESTOR CONTACTS API
  // =============================================

  static Future<List<dynamic>> getInvestorContacts(int investorId) async {
    final url = '/api/investor/investor-contacts?investorId=$investorId';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          print('✅ Found ${data.length} contacts');
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting contacts: $e');
      return [];
    }
  }

  // =============================================
  // SUBSCRIPTION (DEPOSIT) APIs
  // =============================================

  static Future<Map<String, dynamic>> createSubscription({
    required int fundId,
    required int investorAccountId,
    required double amount,
    String? paymentMethod,
    String? reference,
  }) async {
    final url = '/api/transaction/subscriptions';
    print('📡 POST $url');

    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final transactionRef =
        'SUB-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(6)}';

    final body = {
      'fund': {'id': fundId},
      'investorAccount': {'id': investorAccountId},
      'subscriptionAmount': amount,
      'amountSubscribed': amount,
      'amount': amount,
      'subscriptionDate': nowIso,
      'tradeDate': nowIso,
      'transactionDate': nowIso,
      'dealingDate': nowIso,
      'transactionReference': transactionRef,
      'reference': reference ?? transactionRef,
      if (paymentMethod != null) 'paymentMethod': paymentMethod,
    };

    print('📡 Body: ${jsonEncode(body)}');

    try {
      final response = await _dio.post(url, data: body);
      print('📡 Response: ${response.statusCode}');
      print('📡 Response Body: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      } else {
        final errorMsg = response.data is Map
            ? response.data['message'] ?? response.data
            : response.data;
        throw Exception(
          'Failed to create subscription: ${response.statusCode} - ${errorMsg}',
        );
      }
    } catch (e) {
      print('❌ Error creating subscription: $e');
      rethrow;
    }
  }

  static Future<void> approveSubscription(int subscriptionId) async {
    final url = '/api/transaction/subscriptions/$subscriptionId/approve';
    print('📡 POST $url');

    try {
      final response = await _dio.post(url);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception(
          'Failed to approve subscription: ${response.statusCode}',
        );
      }
    } catch (e) {
      print('❌ Error approving subscription: $e');
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> depositFunds({
    required int fundId,
    required int investorAccountId,
    required double amount,
  }) async {
    final subscription = await createSubscription(
      fundId: fundId,
      investorAccountId: investorAccountId,
      amount: amount,
    );

    final subscriptionId = subscription['id'];
    print('✅ Subscription created: ID = $subscriptionId');

    try {
      await approveSubscription(subscriptionId);
      print('✅ Subscription approved: ID = $subscriptionId');
    } catch (e) {
      print('⚠️ Could not approve subscription (might be auto-approved): $e');
    }

    return subscription;
  }

  // =============================================
  // REDEMPTION (WITHDRAWAL) APIs
  // =============================================

  static Future<Map<String, dynamic>> createRedemption({
    required int fundId,
    required int investorAccountId,
    required double amount,
    int? bankAccountId,
    String? paymentMethod,
  }) async {
    final url = '/api/transaction/redemptions';
    print('📡 POST $url');

    double navPrice = 1.0;
    try {
      final navPrices = await getNavPrices();
      if (navPrices.isNotEmpty) {
        navPrice =
            (navPrices[0]['navPerUnit'] ??
                    navPrices[0]['nav'] ??
                    navPrices[0]['price'] ??
                    1.0)
                .toDouble();
      }
    } catch (e) {
      print('⚠️ Could not get NAV price, using default: $e');
    }

    double units = amount / navPrice;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final transactionRef =
        'RED-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(6)}';

    final body = {
      'fund': {'id': fundId},
      'investorAccount': {'id': investorAccountId},
      'redemptionAmount': amount,
      'amountRedeemed': amount,
      'amount': amount,
      'unitsRedeemed': units,
      'units': units,
      'navPerUnit': navPrice,
      'redemptionDate': nowIso,
      'tradeDate': nowIso,
      'transactionDate': nowIso,
      'dealingDate': nowIso,
      'transactionReference': transactionRef,
      'reference': transactionRef,
      if (paymentMethod != null) 'paymentMethod': paymentMethod,
      if (bankAccountId != null) 'investorBankAccount': {'id': bankAccountId},
    };

    print('📡 Body: ${jsonEncode(body)}');

    try {
      final response = await _dio.post(url, data: body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to create redemption: ${response.statusCode}');
    } catch (e) {
      print('❌ Error creating redemption: $e');
      rethrow;
    }
  }

  static Future<void> approveRedemption(int redemptionId) async {
    final url = '/api/transaction/redemptions/$redemptionId/approve';
    print('📡 POST $url');

    try {
      final response = await _dio.post(url);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Failed to approve redemption: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error approving redemption: $e');
      rethrow;
    }
  }

  // =============================================
  // TRANSFER APIs
  // =============================================

  static Future<Map<String, dynamic>> createTransfer({
    required int fundId,
    required int fromAccountId,
    required String toAccountNumber,
    required double amount,
    required double units,
    String? reference,
  }) async {
    final url = '/api/transaction/transfers';
    print('📡 POST $url');

    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final transactionRef =
        'TRF-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(6)}';

    final body = {
      'fund': {'id': fundId},
      'fromAccount': {'id': fromAccountId},
      'toAccountNumber': toAccountNumber,
      'transferAmount': amount,
      'units': units,
      'transferDate': nowIso,
      'transactionReference': transactionRef,
      'reference': reference ?? transactionRef,
    };

    print('📡 Body: ${jsonEncode(body)}');

    try {
      final response = await _dio.post(url, data: body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data;
      }
      throw Exception('Failed to create transfer: ${response.statusCode}');
    } catch (e) {
      print('❌ Error creating transfer: $e');
      rethrow;
    }
  }

  static Future<void> approveTransfer(int transferId) async {
    final url = '/api/transaction/transfers/$transferId/approve';
    print('📡 POST $url');

    try {
      final response = await _dio.post(url);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Failed to approve transfer: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error approving transfer: $e');
      rethrow;
    }
  }

  static Future<List<dynamic>> getTransferHistory({int limit = 20}) async {
    final url = '/api/transaction/transfers?limit=$limit';
    print('📡 GET $url');

    try {
      final response = await _dio.get(url);
      if (response.statusCode == 200) {
        final data = response.data;
        if (data is List) {
          return data;
        }
        return [data];
      }
      return [];
    } catch (e) {
      print('❌ Error getting transfer history: $e');
      return [];
    }
  }

  // =============================================
  // FORGOT PASSWORD APIs
  // =============================================

  static Future<void> forgotPassword(String email) async {
    final url = '/api/auth/forgot-password/request';
    print('📡 POST $url');

    try {
      final response = await _dio.post(
        url,
        data: {
          'email': email,
          'resetBaseUrl': 'https://alphafund.co.tz/auth/reset-password',
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Failed to send reset link');
      }
    } catch (e) {
      print('❌ Forgot password error: $e');
      rethrow;
    }
  }

  static Future<void> resetPassword(
    String token,
    String password,
    String confirmPassword,
  ) async {
    final url = '/api/auth/forgot-password/reset';
    print('📡 POST $url');

    try {
      final response = await _dio.post(
        url,
        data: {
          'token': token,
          'password': password,
          'confirmPassword': confirmPassword,
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Invalid or expired token');
      }
    } catch (e) {
      print('❌ Reset password error: $e');
      rethrow;
    }
  }

  /* SOlve session in mobile */
  static void injectSessionCookie(String jsessionId) {
    final cookie = Cookie('JSESSIONID', jsessionId);
    cookie.path = '/';
    cookie.domain = 'alphafund.co.tz';
    cookie.httpOnly = false;

    _cookieJar.saveFromResponse(Uri.parse(baseUrl), [cookie]);
    print('✅ Injected JSESSIONID: $jsessionId');
  }
}
