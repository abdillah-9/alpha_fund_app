class UserData {
  final int id;
  final String username;
  final String fullName;
  final String email;

  UserData({
    required this.id,
    required this.username,
    required this.fullName,
    required this.email,
  });

  factory UserData.fromJson(Map<String, dynamic> json) {
    return UserData(
      id: json['id'],
      username: json['username'] ?? '',
      fullName: json['fullName'] ?? json['full_name'] ?? '',
      email: json['email'] ?? '',
    );
  }
}

class InvestorAccount {
  final int id;
  final String accountNumber;
  final double totalBalance;
  final double totalUnits;
  final double capitalGain;
  final int fundId;
  final String fundName;

  InvestorAccount({
    required this.id,
    required this.accountNumber,
    required this.totalBalance,
    required this.totalUnits,
    required this.capitalGain,
    required this.fundId,
    required this.fundName,
  });

  factory InvestorAccount.fromJson(Map<String, dynamic> json) {
    return InvestorAccount(
      id: json['id'],
      accountNumber: json['accountNumber'] ?? json['account_number'] ?? '',
      totalBalance: (json['totalBalance'] ?? json['total_balance'] ?? 0)
          .toDouble(),
      totalUnits: (json['totalUnits'] ?? json['total_units'] ?? 0).toDouble(),
      capitalGain: (json['capitalGain'] ?? json['capital_gain'] ?? 0)
          .toDouble(),
      fundId: json['fundId'] ?? json['fund_id'] ?? 0,
      fundName: json['fundName'] ?? json['fund_name'] ?? 'Alpha Capital Fund',
    );
  }
}

class Transaction {
  final int id;
  final String type;
  final double amount;
  final double units;
  final String status;
  final DateTime date;

  Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.units,
    required this.status,
    required this.date,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id'],
      type: json['type'] ?? 'UNKNOWN',
      amount: (json['amount'] ?? 0).toDouble(),
      units: (json['units'] ?? 0).toDouble(),
      status: json['status'] ?? 'PENDING',
      date: DateTime.parse(
        json['transactionDate'] ??
            json['createdAt'] ??
            DateTime.now().toIso8601String(),
      ),
    );
  }
}
