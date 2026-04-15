enum ConsoleType { ps4, ps5 }

enum BookingMode { timed, open }

class GamingDevice {
  GamingDevice({required this.id, required this.name, required this.type});

  final String id;
  final String name;
  ConsoleType type;
}

class Booking {
  Booking({
    required this.id,
    required this.deviceId,
    required this.consoleType,
    required this.controllers,
    required this.mode,
    required this.startedAt,
    required this.hourlyRateAtStart,
    this.plannedEndAt,
    this.accruedJod = 0,
    this.projectedJodRaw,
    DateTime? lastRateSettleAt,
    DateTime? lastActionAt,
    this.isPaused = false,
  }) : lastRateSettleAt = lastRateSettleAt ?? startedAt,
       lastActionAt = lastActionAt ?? startedAt;

  final String id;
  final String deviceId;
  ConsoleType consoleType;
  int controllers;
  BookingMode mode;
  DateTime startedAt;
  DateTime? plannedEndAt;

  double hourlyRateAtStart;
  double accruedJod;
  double? projectedJodRaw;
  DateTime lastRateSettleAt;
  DateTime lastActionAt;
  bool isPaused;
}

class Product {
  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.initialQuantity,
    required this.currentQuantity,
  });

  final String id;
  String name;
  double price;
  int initialQuantity;
  int currentQuantity;
}

class CartLine {
  CartLine({
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
  });

  final String productId;
  final String name;
  final double unitPrice;
  int quantity;

  double get total => unitPrice * quantity;
}

class SalesInvoice {
  SalesInvoice({
    required this.id,
    required this.number,
    required this.type,
    required this.createdAt,
    required this.total,
    required this.title,
    this.details = '',
  });

  final String id;
  final int number;
  final String type;
  final DateTime createdAt;
  final double total;
  final String title;
  final String details;
}

class ExpenseItem {
  ExpenseItem({
    required this.id,
    required this.name,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double amount;
  final DateTime createdAt;
}

class WithdrawalItem {
  WithdrawalItem({
    required this.id,
    required this.name,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double amount;
  final DateTime createdAt;
}

class ReportSnapshot {
  ReportSnapshot({
    required this.id,
    required this.name,
    required this.savedAt,
    required this.payload,
  });

  final String id;
  final String name;
  final DateTime savedAt;
  final Map<String, dynamic> payload;
}
