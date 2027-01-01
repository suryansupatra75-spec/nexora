import '../core/storage/offline_bundle.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../core/ble/ble_service.dart';
import '../core/config/supabase_config.dart';
import '../core/media/media_picker_service.dart';
import '../core/storage/local_store.dart';
import '../core/supabase/supabase_explore_sync.dart';
import '../core/supabase/supabase_network_sync.dart';
import '../core/theme/nexora_theme.dart';
import '../core/theme/appearance.dart';
import '../core/widgets/nexora_logo.dart';
import '../features/auth/data/in_memory_auth_repository.dart';
import '../features/auth/data/supabase_auth_repository.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/auth/presentation/onboarding_flow_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/explore/data/in_memory_explore_repository.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/network/data/in_memory_network_repository.dart';
import '../features/network/domain/network_models.dart';
import '../features/network/data/connection_memories.dart';
import 'app_shell.dart';

class NexoraApp extends StatefulWidget {
  const NexoraApp({
    super.key,
    this.bleService,
    this.localStore,
    this.authRepository,
    this.networkRepository,
    this.exploreRepository,
    this.mediaPickerService,
  });

  final BleService? bleService;
  final LocalStore? localStore;
  final AuthRepository? authRepository;
  final NetworkRepository? networkRepository;
  final ExploreRepository? exploreRepository;
  final MediaPickerService? mediaPickerService;

  @override
  State<NexoraApp> createState() => _NexoraAppState();
}

class _NexoraAppState extends State<NexoraApp> {
  late final BleService _bleService;
  late final LocalStore _localStore;
  late final AuthRepository _authRepository;
  late final NetworkRepository _networkRepository;
  late final ExploreRepository _exploreRepository;
  late final MediaPickerService _mediaPickerService;
  late final bool _ownsAuthRepository;
  late final bool _ownsNetworkRepository;
  late final bool _ownsExploreRepository;
  bool _restoring = false;
  bool _onboardingSeen = true;
  ThemeMode _mode = ThemeMode.system;
  bool _modeSelected = false;
  Future<void> _saving = Future.value();

  Future<void> _loadMode() async {
    try {
      final saved = await _localStore.readJson('appearance');
      if (!mounted || _modeSelected) return;
      final mode = ThemeMode.values.firstWhere(
        (item) => item.name == saved?['mode'],
        orElse: () => ThemeMode.system,
      );
      if (_mode != mode) setState(() => _mode = mode);
    } catch (_) {
      // A missing or corrupt preference follows Android's current setting.
    }
  }

  void _selectMode(ThemeMode next) {
    _modeSelected = true;
    setState(() => _mode = next);
    final store = _localStore;
    _saving = _saving.then((_) async {
      try {
        await store.writeJson('appearance', {'mode': next.name});
      } catch (_) {
        // Keep the selection active for this session if storage fails.
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _bleService = widget.bleService ?? MethodChannelBleService();
    _localStore = widget.localStore ?? MethodChannelLocalStore();
    _mediaPickerService =
        widget.mediaPickerService ?? MethodChannelMediaPickerService();
    _ownsAuthRepository = widget.authRepository == null;
    _ownsNetworkRepository = widget.networkRepository == null;
    _ownsExploreRepository = widget.exploreRepository == null;

    final pendingRestores = <Future<void>>[_loadMode()];

    final useSupabase =
        SupabaseConfig.isConfigured && SupabaseConfig.isInitialized;
    final networkSync = useSupabase
        ? SupabaseNetworkSync(client: Supabase.instance.client)
        : null;
    final exploreSync = useSupabase
        ? SupabaseExploreSync(client: Supabase.instance.client)
        : null;

    InMemoryNetworkRepository? localNetwork;
    InMemoryExploreRepository? localExplore;

    if (_ownsNetworkRepository) {
      localNetwork = InMemoryNetworkRepository(
        localStore: _localStore,
        remoteSync: networkSync,
        remoteUserIdProvider: () => _authRepository.currentUser?.id,
      );
      _networkRepository = localNetwork;
      pendingRestores.add(localNetwork.restore());
    } else {
      _networkRepository = widget.networkRepository!;
    }

    if (_ownsExploreRepository) {
      localExplore = InMemoryExploreRepository(
        localStore: _localStore,
        remoteSync: exploreSync,
      );
      _exploreRepository = localExplore;
      pendingRestores.add(localExplore.restore());
    } else {
      _exploreRepository = widget.exploreRepository!;
    }

    if (_ownsAuthRepository) {
      if (SupabaseConfig.isConfigured && SupabaseConfig.isInitialized) {
        _authRepository = SupabaseAuthRepository(
          client: Supabase.instance.client,
          onSignOut: _handleSignOutCleanup,
          onDeleteAccount: _handleDeleteAccountCleanup,
        );
      } else {
        final localAuth = InMemoryAuthRepository(
          localStore: _localStore,
          onSignOut: _handleSignOutCleanup,
          onDeleteAccount: _handleDeleteAccountCleanup,
        );
        _authRepository = localAuth;
        pendingRestores.add(localAuth.restoreSession());
      }
    } else {
      _authRepository = widget.authRepository!;
    }

    // Keep app startup instant: only local storage blocks the splash spinner.
    // Remote Supabase hydration runs silently in the background.
    if (useSupabase) {
      if (localNetwork != null) {
        localNetwork.hydrateRemote();
      }
      if (localExplore != null) {
        localExplore.hydrateRemote();
      }
    }

    if (_ownsAuthRepository && pendingRestores.isNotEmpty) {
      _restoring = true;
      _onboardingSeen = false;
      pendingRestores.add(_loadOnboardingSeen());
      Future.wait(pendingRestores).whenComplete(() {
        if (mounted) setState(() => _restoring = false);
      });
    }
  }

  Future<void> _loadOnboardingSeen() async {
    try {
      final json = await _localStore.readJson('onboarding_state');
      if (json != null && json['seen'] == true) {
        _onboardingSeen = true;
      }
    } catch (_) {
      _onboardingSeen = true;
    }
  }

  Future<void> _completeOnboarding() async {
    setState(() => _onboardingSeen = true);
    try {
      await _localStore.writeJson('onboarding_state', {'seen': true});
    } catch (_) {}
  }

  Future<void> _handleSignOutCleanup() async {
    await OfflineVault.purge('');
    try {
      await _bleService.stopDiscovery();
    } catch (_) {}
    try {
      await _bleService.clearPeerAvatars();
    } catch (_) {}
    await _localStore.delete('nearby_cache');
    await _networkRepository.reset();
    await _exploreRepository.reset(clearStorage: false);
  }

  Future<void> _handleDeleteAccountCleanup() async {
    await OfflineVault.purge('');
    final uid = _authRepository.currentUser?.id;
    if (uid != null) {
      await _localStore.delete(profileStorageKey(uid));
      await _localStore.delete(connectionMemoryKey(uid));
      await _localStore.delete(nearbyStorageKey(uid));
    }
    await _localStore.delete('my_profile');
    try {
      await _bleService.stopDiscovery();
    } catch (_) {}
    try {
      await _bleService.clearPeerAvatars();
    } catch (_) {}
    try {
      await _mediaPickerService.clearAllMedia();
    } catch (_) {}
    await _localStore.delete('nearby_cache');
    await _networkRepository.reset();
    await _exploreRepository.reset(clearStorage: true);
  }

  @override
  void dispose() {
    if (_ownsAuthRepository) _authRepository.dispose();
    if (_ownsNetworkRepository) _networkRepository.dispose();
    if (_ownsExploreRepository) _exploreRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Appearance(
      mode: _mode,
      select: _selectMode,
      child: MaterialApp(
        themeMode: _mode,
        darkTheme: NexoraTheme.dark(),
        themeAnimationDuration: Duration.zero,
        title: 'NEXORA',
        debugShowCheckedModeBanner: false,
        theme: NexoraTheme.editorial(),
        home: _restoring
            ? const SplashScreen()
            : StreamBuilder<AuthUser?>(
                stream: _authRepository.authStateChanges,
                initialData: _authRepository.currentUser,
                builder: (context, snapshot) {
                  final user = snapshot.data;
                  if (user == null) {
                    if (!_onboardingSeen) {
                      return OnboardingFlowScreen(
                        onComplete: _completeOnboarding,
                      );
                    }
                    return WelcomeScreen(authRepository: _authRepository);
                  }
                  return NexoraEntrance(
                    key: ValueKey(user.id),
                    child: NexoraAppShell(
                      bleService: _bleService,
                      localStore: _localStore,
                      authRepository: _authRepository,
                      networkRepository: _networkRepository,
                      exploreRepository: _exploreRepository,
                      user: user,
                      mediaPickerService: _mediaPickerService,
                    ),
                  );
                },
              ),
      ),
    );
  }
}
