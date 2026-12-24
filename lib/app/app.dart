import 'package:flutter/material.dart';

import '../core/ble/ble_service.dart';
import '../core/theme/nexora_theme.dart';
import 'app_shell.dart';

class NexoraApp extends StatelessWidget {
  const NexoraApp({super.key, this.bleService});

  final BleService? bleService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NEXORA',
      debugShowCheckedModeBanner: false,
      theme: NexoraTheme.dark(),
      home: NexoraAppShell(
        bleService: bleService ?? MethodChannelBleService(),
      ),
    );
  }
}
