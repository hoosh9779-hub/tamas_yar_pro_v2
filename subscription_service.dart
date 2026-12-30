import 'package:shared_preferences/shared_preferences.dart';

/// مدیریت دوره آزمایشی ۳۰ روزه و اشتراک
class SubscriptionService {
  static const _keyFirstLaunch = 'first_launch_date';
  static const _keySubscribedUntil = 'subscribed_until';
  static const trialDays = 30;

  static Future<SubscriptionStatus> getStatus() async {
    final prefs = await SharedPreferences.getInstance();

    // تاریخ اولین اجرا
    final firstLaunchStr = prefs.getString(_keyFirstLaunch);
    DateTime firstLaunch;
    if (firstLaunchStr == null) {
      firstLaunch = DateTime.now();
      await prefs.setString(_keyFirstLaunch, firstLaunch.toIso8601String());
    } else {
      firstLaunch = DateTime.tryParse(firstLaunchStr) ?? DateTime.now();
    }

    final trialEnd = firstLaunch.add(const Duration(days: trialDays));
    final now = DateTime.now();

    // اشتراک فعال؟
    final subscribedUntilStr = prefs.getString(_keySubscribedUntil);
    DateTime? subscribedUntil;
    if (subscribedUntilStr != null) {
      subscribedUntil = DateTime.tryParse(subscribedUntilStr);
    }

    final hasActiveSubscription =
        subscribedUntil != null && subscribedUntil.isAfter(now);

    if (hasActiveSubscription) {
      final remaining = subscribedUntil!.difference(now).inDays;
      return SubscriptionStatus(
        isAllowed: true,
        isTrial: false,
        isSubscribed: true,
        remainingDays: remaining > 0 ? remaining : 0,
        message: 'اشتراک فعال • $remaining روز باقی‌مانده',
      );
    }

    if (now.isBefore(trialEnd)) {
      final remaining = trialEnd.difference(now).inDays;
      return SubscriptionStatus(
        isAllowed: true,
        isTrial: true,
        isSubscribed: false,
        remainingDays: remaining,
        message: 'دوره آزمایشی • $remaining روز باقی‌مانده',
      );
    }

    // دوره آزمایشی تمام شده
    return SubscriptionStatus(
      isAllowed: false,
      isTrial: false,
      isSubscribed: false,
      remainingDays: 0,
      message: 'دوره آزمایشی به پایان رسیده',
    );
  }

  /// فعال‌سازی اشتراک برای تعداد روز مشخص (فعلاً برای تست و فروش دستی)
  static Future<void> activateSubscription({int days = 30}) async {
    final prefs = await SharedPreferences.getInstance();
    final until = DateTime.now().add(Duration(days: days));
    await prefs.setString(_keySubscribedUntil, until.toIso8601String());
  }

  /// فقط برای تست: ریست کردن همه چیز
  static Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyFirstLaunch);
    await prefs.remove(_keySubscribedUntil);
  }
}

class SubscriptionStatus {
  final bool isAllowed;
  final bool isTrial;
  final bool isSubscribed;
  final int remainingDays;
  final String message;

  const SubscriptionStatus({
    required this.isAllowed,
    required this.isTrial,
    required this.isSubscribed,
    required this.remainingDays,
    required this.message,
  });
}
