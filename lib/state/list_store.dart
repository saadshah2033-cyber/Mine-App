import 'package:material_ui/material_ui.dart';

import '../core/errors/app_exception.dart';

/// Lightweight observable cache of a repository's records.
///
/// Screens listen with [ListenableBuilder]; every write goes through [run],
/// which reloads the list so all screens (including Home) stay in sync.
class ListStore<T> extends ChangeNotifier {
  ListStore(this._loader);

  final Future<List<T>> Function() _loader;

  List<T> items = const [];
  bool loading = true;
  String? error;

  Future<void> refresh() async {
    try {
      items = await _loader();
      error = null;
    } catch (e) {
      error = friendlyError(e, 'Could not load your data.');
    }
    loading = false;
    notifyListeners();
  }

  /// Runs a write, then refreshes. Throws [AppException] on failure.
  Future<void> run(Future<void> Function() op) async {
    try {
      await op();
    } catch (e) {
      throw AppException(friendlyError(e));
    } finally {
      await refresh();
    }
  }
}
