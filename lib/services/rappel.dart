import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_donnees;
import 'package:timezone/timezone.dart' as tz;

/// Rappel quotidien de révision : une notification locale, programmée sur
/// le téléphone à l'heure choisie (aucun serveur). Pas disponible sur le
/// web, où une page ne peut pas se réveiller seule.
class ServiceRappel {
  ServiceRappel._();
  static final instance = ServiceRappel._();

  static const _id = 1;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pret = false;

  static bool get disponible =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _preparer() async {
    if (_pret) return;
    tz_donnees.initializeTimeZones();
    // L'app vise les cavaliers français : heure de Paris.
    tz.setLocalLocation(tz.getLocation('Europe/Paris'));
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ));
    _pret = true;
  }

  /// Demande l'autorisation puis programme le rappel chaque jour à [heure].
  /// Renvoie faux si l'autorisation est refusée ou si l'appareil ne permet
  /// pas les rappels.
  Future<bool> activer(int heure) async {
    if (!disponible) return false;
    try {
      await _preparer();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      final autorise = android != null
          ? await android.requestNotificationsPermission() ?? false
          : await ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
      if (!autorise) return false;
      final maintenant = tz.TZDateTime.now(tz.local);
      var date = tz.TZDateTime(tz.local, maintenant.year, maintenant.month, maintenant.day, heure);
      if (!date.isAfter(maintenant)) date = date.add(const Duration(days: 1));
      await _plugin.cancel(_id);
      await _plugin.zonedSchedule(
        _id,
        'C’est l’heure de réviser',
        'Une fiche ou un quiz de quelques minutes garde ta série en vie.',
        date,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'rappel_revision',
            'Rappel de révision',
            channelDescription: 'Un rappel par jour, à l’heure choisie dans l’app.',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return true;
    } catch (erreur) {
      debugPrint('Rappel non programmé : $erreur');
      return false;
    }
  }

  Future<void> desactiver() async {
    if (!disponible) return;
    try {
      await _preparer();
      await _plugin.cancel(_id);
    } catch (erreur) {
      debugPrint('Rappel non annulé : $erreur');
    }
  }
}
