import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_exception.dart';
import '../features/settings/models/settings_models.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class SettingsState {
  const SettingsState({
    this.settings = const UserSettingsModel(),
    this.guestPreferences = const GuestPreferencesModel(),
    this.activeSessions = const [],
    this.isLoading = false,
    this.isSaving = false,
    this.error,
  });

  final UserSettingsModel settings;
  final GuestPreferencesModel guestPreferences;
  final List<ActiveSessionModel> activeSessions;
  final bool isLoading;
  final bool isSaving;
  final String? error;

  SettingsState copyWith({
    UserSettingsModel? settings,
    GuestPreferencesModel? guestPreferences,
    List<ActiveSessionModel>? activeSessions,
    bool? isLoading,
    bool? isSaving,
    String? error,
    bool clearError = false,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,
      guestPreferences: guestPreferences ?? this.guestPreferences,
      activeSessions: activeSessions ?? this.activeSessions,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    final repo = ref.read(settingsRepositoryProvider);
    final auth = ref.watch(authProvider);
    final guestPrefs = repo.getGuestPreferences();

    if (auth.isAuthenticated) {
      Future.microtask(load);
      return SettingsState(
        settings: repo.getCachedSettings(),
        guestPreferences: guestPrefs,
      );
    }

    return SettingsState(
      settings: const UserSettingsModel(),
      guestPreferences: guestPrefs,
    );
  }

  Future<void> load() async {
    if (!ref.read(authProvider).isAuthenticated || state.isLoading) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(settingsRepositoryProvider);
      final results = await Future.wait([
        repo.fetchSettings(),
        repo.fetchActiveSessions(),
      ]);
      state = state.copyWith(
        settings: results[0] as UserSettingsModel,
        activeSessions: results[1] as List<ActiveSessionModel>,
        isLoading: false,
      );
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
    }
  }

  Future<void> updateGuestPreferences(GuestPreferencesModel next) async {
    state = state.copyWith(guestPreferences: next);
    await ref.read(settingsRepositoryProvider).saveGuestPreferences(next);
  }

  Future<bool> update(UserSettingsModel next) async {
    if (!ref.read(authProvider).isAuthenticated) return false;
    final prev = state.settings;
    state = state.copyWith(settings: next, isSaving: true, clearError: true);
    try {
      final updated =
          await ref.read(settingsRepositoryProvider).updateSettings(next);
      state = state.copyWith(settings: updated, isSaving: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(settings: prev, isSaving: false, error: e.message);
      return false;
    }
  }

  Future<bool> revokeSession(String sessionId) async {
    if (!ref.read(authProvider).isAuthenticated) return false;
    try {
      await ref.read(settingsRepositoryProvider).revokeSession(sessionId);
      state = state.copyWith(
        activeSessions:
            state.activeSessions.where((s) => s.id != sessionId).toList(),
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(error: e.message);
      return false;
    }
  }
}
