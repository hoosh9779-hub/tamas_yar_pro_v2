import 'package:supabase_flutter/supabase_flutter.dart';
import 'crm_core.dart';

class CustomerRepository {
  final _client = Supabase.instance.client;

  String? get _uid => _client.auth.currentUser?.id;

  Future<List<Customer>> load() async {
    final uid = _uid;
    if (uid == null) return [];

    final rows = await _client
        .from('customers')
        .select()
        .eq('user_id', uid)
        .order('updated_at', ascending: false);

    return (rows as List)
        .map((r) => _fromRow(Map<String, dynamic>.from(r)))
        .toList();
  }

  Future<void> saveAll(List<Customer> customers) async {
    final uid = _uid;
    if (uid == null) return;

    // ساده‌ترین روش امن: هر مشتری را upsert می‌کنیم
    for (final c in customers) {
      await upsert(c);
    }
  }

  Future<void> upsert(Customer c) async {
    final uid = _uid;
    if (uid == null) throw Exception('وارد حساب نشده‌اید');

    await _client.from('customers').upsert({
      'id': c.id,
      'user_id': uid,
      'name': c.name,
      'phone': c.phone,
      'company': c.company,
      'region': c.region,
      'stage': c.stage.name,
      'estimated_value': c.estimatedValue,
      'is_starred': c.isStarred,
      'logs': c.logs.map((l) => l.toJson()).toList(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> remove(String id) async {
    final uid = _uid;
    if (uid == null) return;
    await _client.from('customers').delete().eq('id', id).eq('user_id', uid);
  }

  Customer _fromRow(Map<String, dynamic> row) {
    final stageName = row['stage'] as String? ?? 'newLead';
    final stage = DealStage.values.firstWhere(
      (e) => e.name == stageName,
      orElse: () => DealStage.newLead,
    );
    final rawLogs = row['logs'];
    List<InteractionLog> logs = [];
    if (rawLogs is List) {
      logs = rawLogs
          .whereType<Map>()
          .map((e) => InteractionLog.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    return Customer(
      id: row['id'] as String,
      name: row['name'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      company: row['company'] as String? ?? '',
      region: row['region'] as String? ?? '',
      stage: stage,
      estimatedValue: (row['estimated_value'] as num?)?.toInt() ?? 0,
      isStarred: row['is_starred'] as bool? ?? false,
      logs: logs,
    );
  }
}
