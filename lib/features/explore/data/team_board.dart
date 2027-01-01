import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_config.dart';
import '../domain/teams.dart';

class TeamBoard {
  const TeamBoard(this.userId);

  final String userId;

  SupabaseClient get _client {
    if (!SupabaseConfig.isInitialized ||
        Supabase.instance.client.auth.currentUser?.id != userId) {
      throw StateError('Team Finder needs a signed-in account.');
    }
    return Supabase.instance.client;
  }

  Future<List<Team>> load(int offset) async {
    final data = await _client.rpc<List<dynamic>>(
      'team_board',
      params: {'p_offset': offset},
    );
    return data
        .map((row) => Team.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> act(Map<String, dynamic> params) async {
    await _client.rpc('team_action', params: params);
  }
}
