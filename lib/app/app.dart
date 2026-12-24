import 'package:flutter/material.dart';

import '../core/ble/ble_service.dart';
import '../core/theme/nexora_theme.dart';
import '../features/auth/data/in_memory_auth_repository.dart';
import '../features/auth/domain/auth_models.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/network/data/in_memory_network_repository.dart';
import '../features/network/domain/network_models.dart';
import 'app_shell.dart';

class NexoraApp extends StatefulWidget {
  const NexoraApp({
    super.key,
    this.bleService,
    this.authRepository,
    this.networkRepository,
  });

  final BleService? bleService;
  final AuthRepository? authRepository;
  final NetworkRepository? networkRepository;

  @override
  State<NexoraApp> createState() => _NexoraAppState();
}

class _NexoraAppState extends State<NexoraApp> {
  late final BleService _bleService;
  late final AuthRepository _authRepository;
  late final NetworkRepository _networkRepository;
  late final bool _ownsAuthRepository;
  late final bool _ownsNetworkRepository;

  @override
  void initState() {
    super.initState();
    _bleService = widget.bleService ?? MethodChannelBleService();
    _ownsAuthRepository = widget.authRepository == null;
    _ownsNetworkRepository = widget.networkRepository == null;
    _authRepository = widget.authRepository ?? InMemoryAuthRepository();
    _networkRepository =
        widget.networkRepository ?? InMemoryNetworkRepository();
  }

  @override
  void dispose() {
    if (_ownsAuthRepository) {
      _authRepository.dispose();
    }
    if (_ownsNetworkRepository) {
      _networkRepository.dispose();
    }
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
            authRepository: _authRepository,
            networkRepository: _networkRepository,
            user: user,
          );
        },
      ),
    );
  }
}
