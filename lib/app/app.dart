import 'package:flutter/material.dart';

import '../core/ble/ble_service.dart';
import '../core/media/media_picker_service.dart';
import '../core/storage/local_store.dart';
import '../core/theme/nexora_theme.dart';
import '../features/auth/data/in_memory_auth_repository.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/explore/data/in_memory_explore_repository.dart';
import '../features/explore/domain/explore_models.dart';
import '../features/network/data/in_memory_network_repository.dart';
import '../features/network/domain/network_models.dart';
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
    _authRepository = widget.authRepository ?? InMemoryAuthRepository();
    _networkRepository =
        widget.networkRepository ?? InMemoryNetworkRepository();
    _exploreRepository =
        widget.exploreRepository ?? InMemoryExploreRepository();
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
    return MaterialApp(
      title: 'NEXORA',
      debugShowCheckedModeBanner: false,
      theme: NexoraTheme.dark(),
      home: StreamBuilder<AuthUser?>(
        stream: _authRepository.authStateChanges,
        initialData: _authRepository.currentUser,
        builder: (context, snapshot) {
          final user = snapshot.data;
          if (user == null) {
            return WelcomeScreen(authRepository: _authRepository);
          }
          return NexoraAppShell(
            bleService: _bleService,
            localStore: _localStore,
            authRepository: _authRepository,
            networkRepository: _networkRepository,
            exploreRepository: _exploreRepository,
            user: user,
            mediaPickerService: _mediaPickerService,
          );
        },
      ),
    );
  }
}
