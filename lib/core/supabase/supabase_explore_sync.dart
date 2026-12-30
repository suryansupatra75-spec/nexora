import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/explore/domain/explore_models.dart';
import 'supabase_profile_sync.dart';

/// Mirrors Opportunity Radar reads/writes to Supabase PostgreSQL under RLS.
class SupabaseExploreSync {
  SupabaseExploreSync({required this.client});

  final SupabaseClient client;

  Future<List<Opportunity>> fetchActiveOpportunities() async {
    try {
      final rows = await client
          .from('opportunities')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(50);
      final list = <Opportunity>[];
      for (final row in rows) {
        final id = row['id'] as String?;
        final authorId = row['author_id'] as String?;
        final title = row['title'] as String?;
        if (id == null || authorId == null || title == null) continue;
        final rawTags = row['tags'];
        final createdAtRaw = row['created_at'] as String?;
        list.add(
          Opportunity(
            id: id,
            authorId: authorId,
            authorName: 'NEXORA Member',
            kind: row['kind'] == 'offer'
                ? OpportunityKind.offer
                : OpportunityKind.need,
            category: (row['category'] as String?) ?? 'General',
            title: title,
            description: (row['description'] as String?) ?? '',
            tags: rawTags is List
                ? rawTags.whereType<String>().toList(growable: false)
                : const <String>[],
            visibleNearby: (row['visible_nearby'] as bool?) ?? true,
            createdAt: DateTime.tryParse(createdAtRaw ?? '') ?? DateTime.now(),
          ),
        );
      }
      return list;
    } catch (error) {
      debugPrint('Supabase fetchActiveOpportunities failed: $error');
      return const <Opportunity>[];
    }
  }

  Future<void> createOpportunity({
    required String authorId,
    required OpportunityKind kind,
    required String category,
    required String title,
    required String description,
    required List<String> tags,
    required bool visibleNearby,
  }) async {
    if (!isValidUuid(authorId)) return;
    try {
      await client.from('opportunities').insert(<String, dynamic>{
        'author_id': authorId,
        'kind': kind == OpportunityKind.offer ? 'offer' : 'need',
        'category': category.trim(),
        'title': title.trim(),
        'description': description.trim(),
        'tags': tags,
        'visible_nearby': visibleNearby,
        'is_active': true,
      });
    } catch (error) {
      debugPrint('Supabase createOpportunity failed: $error');
    }
  }

  Future<void> deleteOpportunity(String opportunityId) async {
    if (!isValidUuid(opportunityId)) return;
    try {
      await client.from('opportunities').delete().eq('id', opportunityId);
    } catch (error) {
      debugPrint('Supabase deleteOpportunity failed: $error');
    }
  }

  Future<void> setInterest({
    required String currentUserId,
    required String opportunityId,
    required bool interested,
  }) async {
    if (!isValidUuid(currentUserId) || !isValidUuid(opportunityId)) return;
    try {
      if (interested) {
        await client.from('opportunity_interests').upsert(
          <String, dynamic>{
            'opportunity_id': opportunityId,
            'user_id': currentUserId,
          },
          ignoreDuplicates: true,
        );
      } else {
        await client
            .from('opportunity_interests')
            .delete()
            .eq('opportunity_id', opportunityId)
            .eq('user_id', currentUserId);
      }
    } catch (error) {
      debugPrint('Supabase setInterest failed: $error');
    }
  }
}
