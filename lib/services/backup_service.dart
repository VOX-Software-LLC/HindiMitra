import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../store/app_store.dart';
import 'cloud.dart';
import 'cloud_accounts.dart';
import '../l10n.dart';

/// What the last full backup of an account holds.
class BackupInfo {
  final DateTime? savedAt;
  final int learners, parents;
  const BackupInfo(this.savedAt, this.learners, this.parents);
}

/// The state of the automatic full backup, for the parent screens.
class BackupStatus {
  final bool busy;
  final DateTime? lastBackup;
  final String? error;
  const BackupStatus({this.busy = false, this.lastBackup, this.error});
}

/// A full backup of everything on this device (see
/// [AppStore.exportSnapshot]) to the signed-in parent account:
/// - `parents/{uid}/backup/meta`: when it was saved, how many parts
/// - `parents/{uid}/backup/part{n}`: the backup as JSON text, in parts that
///   stay well under Firestore's 1 MB document limit
///
/// Every change is backed up a little later while a complete account (email
/// and phone) is signed in. Signing in on another device restores it.
class BackupService {
  static const _partChars = 200000;
  static const _delay = Duration(seconds: 20);
  static const _wait = Duration(seconds: 20);

  static final status = ValueNotifier<BackupStatus>(const BackupStatus());

  static AppStore? _s;
  static Timer? _timer;
  static String? _lastSent;
  static String? _lastUid;

  static CollectionReference<Map<String, dynamic>> _dir(String uid) =>
      Cloud.db.collection('parents').doc(uid).collection('backup');

  static void start(AppStore s) {
    if (!Cloud.ready || _s != null) return;
    _s = s;
    s.addListener(_schedule);
    CloudAccounts.changes.listen((_) => _schedule());
  }

  /// Waits for changes to settle, but never more than [_maxWait] while the
  /// app is busy (a child practising changes the store every few seconds).
  static void _schedule() {
    final now = DateTime.now();
    if (_timer?.isActive ?? false) {
      if (now.difference(_pendingSince!) >= _maxWait) return;
      _timer!.cancel();
    } else {
      _pendingSince = now;
    }
    _timer = Timer(_delay, () => backupNow());
  }

  static const _maxWait = Duration(minutes: 2);
  static DateTime? _pendingSince;

  /// The account the data on this device belongs to, when it can back up.
  static String? get _uid {
    final u = CloudAccounts.user;
    final s = _s;
    if (s == null || !CloudAccounts.isComplete(u) || s.accountUid != u!.uid) return null;
    return u.uid;
  }

  /// Uploads the backup now (unchanged data is not sent again unless
  /// [force]). Errors show in [status]; it is retried after the next change.
  static Future<void> backupNow({bool force = false}) async {
    _timer?.cancel();
    final uid = _uid;
    final s = _s;
    if (uid == null || s == null) return;
    final text = json.encode(s.exportSnapshot());
    if (!force && text == _lastSent && uid == _lastUid) return;
    status.value = BackupStatus(busy: true, lastBackup: status.value.lastBackup);
    try {
      final parts = <String>[for (int i = 0; i < text.length; i += _partChars)
          text.substring(i, i + _partChars > text.length ? text.length : i + _partChars)];
      final dir = _dir(uid);
      final old = await dir.doc('meta').get().timeout(_wait);
      final oldParts = (old.data()?['parts'] as num?)?.toInt() ?? 0;
      final batch = Cloud.db.batch();
      for (int i = 0; i < parts.length; i++) {
        batch.set(dir.doc('part$i'), {'data': parts[i]});
      }
      for (int i = parts.length; i < oldParts; i++) {
        batch.delete(dir.doc('part$i'));
      }
      batch.set(dir.doc('meta'), {
        'version': 1, 'parts': parts.length, 'chars': text.length,
        'learners': s.learners.length, 'parents': s.parents.where((p) => !p.contactOnly).length,
        'savedAt': FieldValue.serverTimestamp(), 'savedAtIso': DateTime.now().toUtc().toIso8601String(),
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      });
      await batch.commit().timeout(_wait);
      _lastSent = text;
      _lastUid = uid;
      status.value = BackupStatus(lastBackup: DateTime.now());
    } on TimeoutException {
      // Firestore keeps the writes and sends them once back online.
      status.value = BackupStatus(lastBackup: status.value.lastBackup, error: t('backup.offlineWillRetry'));
    } catch (e) {
      debugPrint('Backup failed: $e');
      status.value = BackupStatus(lastBackup: status.value.lastBackup, error: t('backup.backupFailed'));
    }
  }

  /// The account's last backup, or null when it has none.
  static Future<BackupInfo?> fetchInfo(String uid) async {
    try {
      final d = await _dir(uid).doc('meta').get(const GetOptions(source: Source.server)).timeout(_wait);
      final j = d.data();
      if (j == null || ((j['parts'] as num?) ?? 0) == 0) return null;
      final at = j['savedAt'] is Timestamp ? (j['savedAt'] as Timestamp).toDate() : DateTime.tryParse(j['savedAtIso'] ?? '');
      return BackupInfo(at?.toLocal(), (j['learners'] as num?)?.toInt() ?? 0, (j['parents'] as num?)?.toInt() ?? 0);
    } on TimeoutException {
      throw CloudError(t('cloudAccounts.noConnectionCheckTheInternet'));
    } on FirebaseException catch (e) {
      throw CloudError(e.message ?? e.code);
    }
  }

  /// Replaces everything on this device with the account's backup.
  static Future<void> restore(AppStore s, String uid) async {
    try {
      final dir = _dir(uid);
      final meta = await dir.doc('meta').get(const GetOptions(source: Source.server)).timeout(_wait);
      final n = (meta.data()?['parts'] as num?)?.toInt() ?? 0;
      final parts = await Future.wait([
        for (int i = 0; i < n; i++) dir.doc('part$i').get(const GetOptions(source: Source.server)).timeout(_wait),
      ]);
      final text = parts.map((p) => p.data()?['data'] as String? ?? '').join();
      final snap = json.decode(text) as Map<String, dynamic>;
      await s.importSnapshot(snap, uid: uid);
      _lastSent = json.encode(s.exportSnapshot());
      _lastUid = uid;
      status.value = BackupStatus(lastBackup: DateTime.now());
    } on TimeoutException {
      throw CloudError(t('cloudAccounts.noConnectionCheckTheInternet'));
    } on FirebaseException catch (e) {
      throw CloudError(e.message ?? e.code);
    } on FormatException {
      throw CloudError(t('backup.backupDamaged'));
    }
  }
}
