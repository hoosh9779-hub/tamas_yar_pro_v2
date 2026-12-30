import 'dart:convert';

enum DealStage {
  newLead,
  contacted,
  quoted,
  negotiating,
  won,
  lost;

  String get faLabel {
    switch (this) {
      case DealStage.newLead:
        return 'سرنخ جدید';
      case DealStage.contacted:
        return 'تماس گرفته‌شده';
      case DealStage.quoted:
        return 'پیش‌فاکتور ارسال‌شده';
      case DealStage.negotiating:
        return 'در حال مذاکره';
      case DealStage.won:
        return 'خرید قطعی';
      case DealStage.lost:
        return 'ازدست‌رفته';
    }
  }
}

enum CallOutcome {
  noAnswer,
  busy,
  needQuote,
  won,
  lost,
}

class InteractionLog {
  final String id;
  final CallOutcome outcome;
  final String summary;
  final DateTime createdAt;
  final DateTime? nextFollowUp;

  const InteractionLog({
    required this.id,
    required this.outcome,
    required this.summary,
    required this.createdAt,
    this.nextFollowUp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'outcome': outcome.name,
        'summary': summary,
        'createdAt': createdAt.toIso8601String(),
        'nextFollowUp': nextFollowUp?.toIso8601String(),
      };

  factory InteractionLog.fromJson(Map<String, dynamic> json) {
    final outcomeName = json['outcome'] as String? ?? 'noAnswer';
    final outcome = CallOutcome.values.firstWhere(
      (e) => e.name == outcomeName,
      orElse: () => CallOutcome.noAnswer,
    );
    return InteractionLog(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      outcome: outcome,
      summary: json['summary'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      nextFollowUp: json['nextFollowUp'] == null
          ? null
          : DateTime.tryParse(json['nextFollowUp'] as String),
    );
  }
}

class Customer {
  final String id;
  final String name;
  final String phone;
  final String company;
  final String region;
  final DealStage stage;
  final int estimatedValue;
  final bool isStarred;
  final List<InteractionLog> logs;

  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    this.company = '',
    this.region = '',
    this.stage = DealStage.newLead,
    this.estimatedValue = 0,
    this.isStarred = false,
    this.logs = const [],
  });

  InteractionLog? get lastLog => logs.isEmpty ? null : logs.last;

  DateTime? get nextFollowUp {
    final dates = logs
        .map((l) => l.nextFollowUp)
        .whereType<DateTime>()
        .toList()
      ..sort();
    return dates.isEmpty ? null : dates.first;
  }

  bool get isDueOrOverdue {
    final next = nextFollowUp;
    if (next == null || stage == DealStage.won || stage == DealStage.lost) {
      return false;
    }
    return !next.isAfter(DateTime.now().add(const Duration(hours: 2)));
  }

  Customer copyWith({
    String? name,
    String? phone,
    String? company,
    String? region,
    DealStage? stage,
    int? estimatedValue,
    bool? isStarred,
    List<InteractionLog>? logs,
  }) {
    return Customer(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      company: company ?? this.company,
      region: region ?? this.region,
      stage: stage ?? this.stage,
      estimatedValue: estimatedValue ?? this.estimatedValue,
      isStarred: isStarred ?? this.isStarred,
      logs: logs ?? this.logs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': normalizePhone(phone),
        'company': company,
        'region': region,
        'stage': stage.name,
        'estimatedValue': estimatedValue,
        'isStarred': isStarred,
        'logs': logs.map((e) => e.toJson()).toList(),
      };

  factory Customer.fromJson(Map<String, dynamic> json) {
    final stageName = json['stage'] as String? ?? 'newLead';
    final stage = DealStage.values.firstWhere(
      (e) => e.name == stageName,
      orElse: () => DealStage.newLead,
    );
    final rawLogs = (json['logs'] as List<dynamic>? ?? []);
    return Customer(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: json['name'] as String? ?? 'بدون نام',
      phone: normalizePhone(json['phone'] as String? ?? ''),
      company: json['company'] as String? ?? '',
      region: json['region'] as String? ?? '',
      stage: stage,
      estimatedValue: (json['estimatedValue'] as num?)?.toInt() ?? 0,
      isStarred: json['isStarred'] as bool? ?? false,
      logs: rawLogs
          .whereType<Map<String, dynamic>>()
          .map(InteractionLog.fromJson)
          .toList(),
    );
  }

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('0098')) return '+98${digits.substring(4)}';
    if (digits.startsWith('09') && digits.length == 11) {
      return '+98${digits.substring(1)}';
    }
    return digits;
  }
}

class BackupService {
  static const int currentSchemaVersion = 2;

  static String exportJson(List<Customer> customers) {
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'app': 'tamas_yar_pro',
      'customers': customers.map((c) => c.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static List<Customer> mergeImportJson(
    String rawJson,
    List<Customer> existing,
  ) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('ساختار فایل بکاپ نامعتبر است.');
    }

    final version = (decoded['schemaVersion'] as num?)?.toInt() ?? 1;
    final List<dynamic> rawCustomers;
    if (version == 1) {
      rawCustomers = (decoded['items'] as List<dynamic>? ?? []);
    } else {
      rawCustomers = (decoded['customers'] as List<dynamic>? ?? []);
    }

    final mapByKey = <String, Customer>{
      for (final c in existing) _dedupeKey(c): c,
    };

    for (final item in rawCustomers.whereType<Map<String, dynamic>>()) {
      final imported = Customer.fromJson(item);
      final key = _dedupeKey(imported);
      final prev = mapByKey[key];
      if (prev == null) {
        mapByKey[key] = imported;
      } else {
        final mergedLogs = <String, InteractionLog>{
          for (final l in prev.logs) l.id: l,
          for (final l in imported.logs) l.id: l,
        }.values.toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

        mapByKey[key] = prev.copyWith(
          name: imported.name.isNotEmpty ? imported.name : prev.name,
          company: imported.company.isNotEmpty ? imported.company : prev.company,
          region: imported.region.isNotEmpty ? imported.region : prev.region,
          stage: imported.stage,
          estimatedValue: imported.estimatedValue > 0
              ? imported.estimatedValue
              : prev.estimatedValue,
          isStarred: prev.isStarred || imported.isStarred,
          logs: mergedLogs,
        );
      }
    }

    return mapByKey.values.toList();
  }

  static String _dedupeKey(Customer c) {
    final norm = Customer.normalizePhone(c.phone);
    return norm.isNotEmpty ? norm : c.id;
  }
}
