import 'dart:async' show runZonedGuarded;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart';
import 'crm_core.dart';
import 'customer_repository.dart';
import 'subscription_service.dart';
import 'supabase_config.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      runApp(ErrorApp(error: details.exceptionAsString()));
    };

    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        anonKey: SupabaseConfig.anonKey,
      );
    } catch (error) {
      runApp(ErrorApp(error: error.toString()));
      return;
    }

    runApp(const TamasYarProApp());
  }, (error, stackTrace) {
    FlutterError.presentError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    runApp(ErrorApp(error: error.toString()));
  });
}

class ErrorApp extends StatelessWidget {
  const ErrorApp({required this.error, super.key});

  final String error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('خطا در راه‌اندازی برنامه'),
                  const SizedBox(height: 12),
                  SelectableText(error, textDirection: TextDirection.ltr),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TamasYarProApp extends StatelessWidget {
  const TamasYarProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'تماس‌یار پرو',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0F766E),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: AuthGate(),
      ),
    );
  }
}

/// اگر لاگین نباشد → صفحه ورود؛ اگر باشد → بررسی اشتراک
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = AuthService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _auth.authStateChanges,
      builder: (context, snapshot) {
        final session = Supabase.instance.client.auth.currentSession;
        if (session == null) {
          return const LoginScreen();
        }
        return const AccessGate();
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = AuthService();
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  bool _isRegister = false;
  bool _usePhone = true; // true = موبایل، false = ایمیل
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _idCtrl.text.trim();
    final pass = _passCtrl.text;
    if (id.isEmpty || pass.length < 6) {
      setState(() => _error = 'اطلاعات را کامل وارد کنید (رمز حداقل ۶ کاراکتر)');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_isRegister) {
        if (_usePhone) {
          await _auth.signUpWithPhone(
            phone: id,
            password: pass,
            fullName: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
          );
        } else {
          await _auth.signUpWithEmail(
            email: id,
            password: pass,
            fullName: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
          );
        }
      } else {
        if (_usePhone) {
          await _auth.signInWithPhone(phone: id, password: pass);
        } else {
          await _auth.signInWithEmail(email: id, password: pass);
        }
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'خطا: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),
              Icon(Icons.phone_in_talk_rounded, size: 64, color: scheme.primary),
              const SizedBox(height: 12),
              Text(
                'تماس‌یار پرو',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                _isRegister ? 'ساخت حساب جدید' : 'ورود به حساب',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 28),

              // انتخاب موبایل یا ایمیل
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('موبایل'), icon: Icon(Icons.phone)),
                  ButtonSegment(value: false, label: Text('ایمیل'), icon: Icon(Icons.email)),
                ],
                selected: {_usePhone},
                onSelectionChanged: (s) => setState(() {
                  _usePhone = s.first;
                  _idCtrl.clear();
                }),
              ),
              const SizedBox(height: 20),

              if (_isRegister) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'نام (اختیاری)',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              TextField(
                controller: _idCtrl,
                keyboardType: _usePhone ? TextInputType.phone : TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: _usePhone ? 'شماره موبایل' : 'ایمیل',
                  hintText: _usePhone ? '0912...' : 'you@email.com',
                  border: const OutlineInputBorder(),
                  prefixIcon: Icon(_usePhone ? Icons.phone_android : Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'رمز عبور',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],

              const SizedBox(height: 24),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isRegister ? 'ثبت‌نام' : 'ورود'),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                          _isRegister = !_isRegister;
                          _error = null;
                        }),
                child: Text(
                  _isRegister
                      ? 'قبلاً حساب دارید؟ ورود'
                      : 'حساب ندارید؟ ثبت‌نام',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AccessGate extends StatefulWidget {
  const AccessGate({super.key});

  @override
  State<AccessGate> createState() => _AccessGateState();
}

class _AccessGateState extends State<AccessGate> {
  SubscriptionStatus? _status;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final status = await SubscriptionService.getStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_status == null || !_status!.isAllowed) {
      return PaywallScreen(status: _status!, onUnlocked: _check);
    }
    return SellerHomeScreen(status: _status!);
  }
}

class PaywallScreen extends StatefulWidget {
  final SubscriptionStatus status;
  final VoidCallback onUnlocked;

  const PaywallScreen({super.key, required this.status, required this.onUnlocked});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  final _codeCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _activateWithCode() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    const validCodes = {
      'TAMAS30': 30,
      'TAMAS90': 90,
      'TAMAS365': 365,
      'PRO2026': 30,
    };
    if (!validCodes.containsKey(code)) {
      setState(() => _error = 'کد نامعتبر است');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await SubscriptionService.activateSubscription(days: validCodes[code]!);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onUnlocked();
  }

  Future<void> _buyMonthly() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await Future.delayed(const Duration(milliseconds: 500));
    await SubscriptionService.activateSubscription(days: 30);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Icon(Icons.lock_outline_rounded, size: 72, color: scheme.primary),
              const SizedBox(height: 16),
              Text(
                'دوره آزمایشی تمام شد',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'برای ادامه استفاده، اشتراک تهیه کنید.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: scheme.primary.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    Text('اشتراک ماهانه', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      '۷۹٬۰۰۰ تومان',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: scheme.primary,
                          ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: _busy ? null : _buyMonthly,
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('خرید اشتراک ماهانه'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 16),
              Text('کد فعال‌سازی دارید؟', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 10),
              TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'مثلاً TAMAS30',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _activateWithCode,
                child: const Text('فعال‌سازی با کد'),
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => AuthService().signOut(),
                child: const Text('خروج از حساب'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SellerHomeScreen extends StatefulWidget {
  final SubscriptionStatus status;
  const SellerHomeScreen({super.key, required this.status});

  @override
  State<SellerHomeScreen> createState() => _SellerHomeScreenState();
}

class _SellerHomeScreenState extends State<SellerHomeScreen> {
  final _moneyFmt = NumberFormat('#,###');
  final _repo = CustomerRepository();
  final _auth = AuthService();

  DealStage? _selectedStage;
  bool _focusOnly = false;
  bool _loading = true;
  String? _loadError;
  List<Customer> _customers = [];

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final list = await _repo.load();
      if (!mounted) return;
      setState(() {
        _customers = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'خطا در بارگذاری: $e';
        _loading = false;
      });
    }
  }

  List<Customer> get _visibleCustomers {
    return _customers.where((c) {
      if (_focusOnly && !c.isDueOrOverdue) return false;
      if (_selectedStage != null && c.stage != _selectedStage) return false;
      return true;
    }).toList();
  }

  Future<void> _launchPhone(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Future<void> _launchWhatsApp(String phone) async {
    final clean = phone.replaceAll('+', '');
    final uri = Uri.parse('https://wa.me/$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openQuickLog(Customer customer) async {
    final result = await showModalBottomSheet<InteractionLog>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: QuickLogSheet(customer: customer),
      ),
    );
    if (result == null) return;

    final idx = _customers.indexWhere((c) => c.id == customer.id);
    if (idx == -1) return;

    final updatedLogs = [..._customers[idx].logs, result];
    final nextStage = result.outcome == CallOutcome.won
        ? DealStage.won
        : result.outcome == CallOutcome.lost
            ? DealStage.lost
            : _customers[idx].stage;

    final updated = _customers[idx].copyWith(logs: updatedLogs, stage: nextStage);
    setState(() => _customers[idx] = updated);
    try {
      await _repo.upsert(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا در ذخیره: $e')));
      }
    }
  }

  Future<void> _addCustomer() async {
    final result = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const Directionality(
        textDirection: TextDirection.rtl,
        child: AddCustomerSheet(),
      ),
    );
    if (result == null) return;

    setState(() => _customers = [..._customers, result]);
    try {
      await _repo.upsert(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا در ذخیره: $e')));
      }
    }
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف مشتری'),
          content: Text('آیا از حذف «${customer.name}» مطمئن هستید؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
          ],
        ),
      ),
    );
    if (confirm != true) return;

    setState(() => _customers = _customers.where((c) => c.id != customer.id).toList());
    try {
      await _repo.remove(customer.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطا در حذف: $e')));
      }
    }
  }

  void _showSubscriptionInfo() {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('وضعیت اشتراک'),
          content: Text(widget.status.message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('باشه')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _loadCustomers, child: const Text('تلاش مجدد')),
                TextButton(onPressed: () => _auth.signOut(), child: const Text('خروج')),
              ],
            ),
          ),
        ),
      );
    }

    final pipelineValue = _customers
        .where((c) => c.stage != DealStage.lost)
        .fold<int>(0, (sum, c) => sum + c.estimatedValue);
    final dueCount = _customers.where((c) => c.isDueOrOverdue).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تماس‌یار پرو'),
        actions: [
          if (widget.status.isTrial || widget.status.isSubscribed)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Center(
                child: GestureDetector(
                  onTap: _showSubscriptionInfo,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: widget.status.isTrial
                          ? Colors.orange.withOpacity(0.15)
                          : Colors.green.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      widget.status.isTrial
                          ? '${widget.status.remainingDays} روز آزمایشی'
                          : '${widget.status.remainingDays} روز اشتراک',
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.status.isTrial ? Colors.orange.shade800 : Colors.green.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: _loadCustomers,
            icon: const Icon(Icons.refresh),
            tooltip: 'بروزرسانی',
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'logout') _auth.signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'logout', child: Text('خروج از حساب')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add),
        label: const Text('مشتری جدید'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    title: 'ارزش قیف فروش',
                    value: '${_moneyFmt.format(pipelineValue)} ریال',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    title: 'پیگیری فوری',
                    value: '$dueCount مشتری',
                    highlighted: dueCount > 0,
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Focus Mode'),
                  selected: _focusOnly,
                  onSelected: (v) => setState(() => _focusOnly = v),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('همه'),
                  selected: _selectedStage == null,
                  onSelected: (_) => setState(() => _selectedStage = null),
                ),
                ...DealStage.values.map(
                  (stage) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(stage.faLabel),
                      selected: _selectedStage == stage,
                      onSelected: (_) => setState(() => _selectedStage = stage),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _visibleCustomers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text('هنوز مشتری‌ای ثبت نشده', style: TextStyle(color: Colors.grey.shade600)),
                        const SizedBox(height: 8),
                        FilledButton.tonal(onPressed: _addCustomer, child: const Text('افزودن اولین مشتری')),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: _visibleCustomers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final c = _visibleCustomers[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${c.name} • ${c.company}',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                  ),
                                  if (c.isDueOrOverdue) const Chip(label: Text('فوری')),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 20),
                                    onPressed: () => _deleteCustomer(c),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${c.stage.faLabel} | ${_moneyFmt.format(c.estimatedValue)} ریال | ${c.region}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (c.lastLog != null) ...[
                                const SizedBox(height: 8),
                                Text('آخرین ثبت: ${c.lastLog!.summary}'),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  FilledButton.tonalIcon(
                                    onPressed: () => _launchPhone(c.phone),
                                    icon: const Icon(Icons.call, size: 18),
                                    label: const Text('تماس'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => _launchWhatsApp(c.phone),
                                    icon: const Icon(Icons.chat, size: 18),
                                    label: const Text('واتساپ'),
                                  ),
                                  const Spacer(),
                                  IconButton.filled(
                                    onPressed: () => _openQuickLog(c),
                                    icon: const Icon(Icons.bolt),
                                    tooltip: 'ثبت سریع',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class AddCustomerSheet extends StatefulWidget {
  const AddCustomerSheet({super.key});

  @override
  State<AddCustomerSheet> createState() => _AddCustomerSheetState();
}

class _AddCustomerSheetState extends State<AddCustomerSheet> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _regionCtrl = TextEditingController();
  final _valueCtrl = TextEditingController();
  DealStage _stage = DealStage.newLead;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _companyCtrl.dispose();
    _regionCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نام و شماره تلفن الزامی است')),
      );
      return;
    }
    final value = int.tryParse(_valueCtrl.text.replaceAll(RegExp(r'[,،\s]'), '')) ?? 0;
    final customer = Customer(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      phone: Customer.normalizePhone(phone),
      company: _companyCtrl.text.trim(),
      region: _regionCtrl.text.trim(),
      stage: _stage,
      estimatedValue: value,
    );
    Navigator.pop(context, customer);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('افزودن مشتری جدید', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'نام *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'شماره موبایل *',
                  hintText: '0912...',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _companyCtrl,
                decoration: const InputDecoration(labelText: 'شرکت / فروشگاه', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _regionCtrl,
                decoration: const InputDecoration(labelText: 'منطقه', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _valueCtrl,
                decoration: const InputDecoration(labelText: 'ارزش تخمینی (ریال)', border: OutlineInputBorder()),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<DealStage>(
                value: _stage,
                decoration: const InputDecoration(labelText: 'مرحله فروش', border: OutlineInputBorder()),
                items: DealStage.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(s.faLabel)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _stage = v);
                },
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _submit, child: const Text('ذخیره مشتری')),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final bool highlighted;

  const _MetricCard({required this.title, required this.value, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlighted ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class QuickLogSheet extends StatefulWidget {
  final Customer customer;
  const QuickLogSheet({super.key, required this.customer});

  @override
  State<QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<QuickLogSheet> {
  CallOutcome _outcome = CallOutcome.needQuote;
  int _followUpHours = 48;
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  String _outcomeLabel(CallOutcome o) {
    switch (o) {
      case CallOutcome.noAnswer:
        return 'پاسخ نداد';
      case CallOutcome.busy:
        return 'مشغول';
      case CallOutcome.needQuote:
        return 'نیاز به قیمت';
      case CallOutcome.won:
        return 'خرید قطعی';
      case CallOutcome.lost:
        return 'رد شد';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ثبت سریع تماس • ${widget.customer.name}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CallOutcome.values.map((o) {
                return ChoiceChip(
                  label: Text(_outcomeLabel(o)),
                  selected: _outcome == o,
                  onSelected: (_) {
                    setState(() {
                      _outcome = o;
                      if (o == CallOutcome.busy) _followUpHours = 2;
                      if (o == CallOutcome.noAnswer) _followUpHours = 24;
                      if (o == CallOutcome.needQuote) _followUpHours = 48;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'یادداشت ۱ خطی (اختیاری)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('پیگیری بعدی:'),
                const SizedBox(width: 10),
                DropdownButton<int>(
                  value: _followUpHours,
                  items: const [
                    DropdownMenuItem(value: 2, child: Text('+۲ ساعت')),
                    DropdownMenuItem(value: 24, child: Text('فردا')),
                    DropdownMenuItem(value: 48, child: Text('۴۸ ساعت بعد')),
                    DropdownMenuItem(value: 168, child: Text('هفته آینده')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _followUpHours = v);
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final summary = _noteCtrl.text.trim().isEmpty ? _outcomeLabel(_outcome) : _noteCtrl.text.trim();
                  final log = InteractionLog(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    outcome: _outcome,
                    summary: summary,
                    createdAt: DateTime.now(),
                    nextFollowUp: (_outcome == CallOutcome.won || _outcome == CallOutcome.lost)
                        ? null
                        : DateTime.now().add(Duration(hours: _followUpHours)),
                  );
                  Navigator.pop(context, log);
                },
                child: const Text('ذخیره و به‌روزرسانی قیف'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
