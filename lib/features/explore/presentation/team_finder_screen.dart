import 'package:flutter/material.dart';

import '../../../core/widgets/state_cards.dart';
import '../data/team_board.dart';
import '../domain/explore_models.dart';
import '../domain/teams.dart';

enum _View { all, radar, mine }

class TeamFinderScreen extends StatefulWidget {
  const TeamFinderScreen({
    super.key,
    required this.userId,
    required this.repository,
    this.board,
  });

  final String userId;
  final ExploreRepository repository;
  final TeamBoard? board;

  @override
  State<TeamFinderScreen> createState() => _TeamFinderScreenState();
}

class _TeamFinderScreenState extends State<TeamFinderScreen> {
  late final _board = widget.board ?? TeamBoard(widget.userId);
  final _teams = <String, Team>{};
  var _view = _View.all;
  var _busy = false;
  var _failed = false;
  var _more = false;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false, Map<String, dynamic>? action}) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    var wrote = false;
    try {
      if (action != null) {
        await _board.act(action);
        wrote = true;
      }
      final offset = more ? _offset : 0;
      final rows = await _board.load(offset);
      if (!mounted) return;
      if (!more) _teams.clear();
      for (final row in rows) {
        _teams[row.id] = row;
      }
      _offset = offset + rows.length;
      _more = rows.length == 40;
      _failed = false;
    } catch (_) {
      if (!mounted) return;
      _failed = true;
      if (action != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              wrote
                  ? 'Saved. Refresh to reload your teams.'
                  : 'Could not confirm this change. Refresh and check the role.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _compose({Team? team, String? role}) async {
    final action = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => _TeamForm(team: team, role: role),
      ),
    );
    if (action != null && mounted) {
      setState(() => _view = _View.mine);
      await _load(action: action);
    }
  }

  Future<void> _decide(
    Team team,
    String action, [
    TeamApplication? person,
  ]) async {
    final label = action == 'close'
        ? 'Delete this listing and all applications?'
        : '${action[0].toUpperCase()}${action.substring(1)} ${person!.name} · ${person.role}?';
    if (await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(label),
            content: action == 'accept'
                ? const Text('Other applicants for this role will be declined.')
                : null,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ==
        true) {
      await _load(
        action: {
          'p_action': action,
          'p_team': team.id,
          if (person != null) 'p_person': person.person,
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team Finder'),
        actions: [
          IconButton(
            tooltip: 'Refresh teams',
            onPressed: _busy ? null : () => _load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: StreamBuilder<void>(
        stream: widget.repository.changes,
        builder: (context, _) {
          final peers = widget.repository.radarPeerIds;
          final teams = _teams.values.where(
            (t) => switch (_view) {
              _View.radar => peers.contains(t.owner),
              _View.mine => t.involves(widget.userId),
              _View.all => true,
            },
          );
          return RefreshIndicator(
            onRefresh: () => _load(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : () => _compose(),
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Start a team'),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final view in _View.values)
                      ChoiceChip(
                        label: Text(
                          ['All', 'Seen nearby', 'My teams'][view.index],
                        ),
                        selected: view == _view,
                        onSelected: (_) => setState(() => _view = view),
                      ),
                  ],
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_failed)
                  NexoraStateCard(
                    icon: Icons.cloud_off,
                    title: 'Team board unavailable',
                    message: 'Check your connection and sign in to refresh.',
                    actionLabel: 'Try again',
                    onAction: () => _load(),
                  )
                else if (!_busy && teams.isEmpty)
                  const NexoraStateCard(
                    icon: Icons.groups_outlined,
                    title: 'No teams here yet',
                    message: 'Start a project and list the roles you need.',
                  ),
                for (final team in teams) _card(team),
                if (_more)
                  TextButton(
                    onPressed: _busy ? null : () => _load(more: true),
                    child: const Text('Load more teams'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _card(Team team) {
    final owner = team.owner == widget.userId;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(team.title, style: Theme.of(context).textTheme.titleLarge),
            Text(owner ? 'Your team' : 'Led by ${team.name}'),
            const SizedBox(height: 8),
            Text(team.brief),
            for (final role in team.roles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(role),
                trailing: team.filled.contains(role)
                    ? const Text('Filled')
                    : owner || team.applications.isNotEmpty
                        ? const Text('Open')
                        : OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _compose(team: team, role: role),
                            child: const Text('Apply'),
                          ),
              ),
            for (final person in team.applications) ...[
              const Divider(),
              Text(
                '${owner ? person.name : 'You'} · ${person.role} · ${person.status}',
              ),
              SelectableText(person.pitch),
              Wrap(
                children: [
                  if (owner && person.status == 'pending') ...[
                    TextButton(
                      onPressed:
                          _busy ? null : () => _decide(team, 'accept', person),
                      child: const Text('Accept'),
                    ),
                    TextButton(
                      onPressed:
                          _busy ? null : () => _decide(team, 'decline', person),
                      child: const Text('Decline'),
                    ),
                  ],
                  if (!owner)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _decide(team, 'withdraw', person),
                      child: const Text('Withdraw'),
                    ),
                ],
              ),
            ],
            if (owner)
              TextButton(
                onPressed: _busy ? null : () => _decide(team, 'close'),
                child: const Text('Delete listing'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeamForm extends StatefulWidget {
  const _TeamForm({this.team, this.role});

  final Team? team;
  final String? role;

  @override
  State<_TeamForm> createState() => _TeamFormState();
}

class _TeamFormState extends State<_TeamForm> {
  final _key = GlobalKey<FormState>();
  String _title = '', _body = '', _roles = '';

  @override
  Widget build(BuildContext context) {
    final create = widget.team == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(create ? 'Start a team' : 'Apply for ${widget.role}'),
      ),
      body: Form(
        key: _key,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              create
                  ? 'Signed-in members will see this listing and your display name.'
                  : 'Only the team lead will see your name and application. Include a way to reach you. One application per team.',
            ),
            const SizedBox(height: 16),
            if (create) ...[
              TextFormField(
                decoration: const InputDecoration(labelText: 'Team name'),
                maxLength: 70,
                onChanged: (s) => _title = s.trim(),
                validator: (_) =>
                    _title.length < 3 ? 'Use at least 3 characters' : null,
              ),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: 'Roles, separated by commas',
                ),
                maxLength: 302,
                onChanged: (s) => _roles = s,
                validator: (_) => Team.parseRoles(_roles) == null
                    ? 'Use 1–8 distinct roles, 2–36 characters each'
                    : null,
              ),
            ],
            TextFormField(
              decoration: InputDecoration(
                labelText: create ? 'What are you building?' : 'Your pitch',
              ),
              maxLines: 4,
              maxLength: create ? 500 : 300,
              onChanged: (s) => _body = s.trim(),
              validator: (_) =>
                  _body.length < (create ? 10 : 3) ? 'Add more detail' : null,
            ),
            FilledButton(
              onPressed: () {
                if (!_key.currentState!.validate()) return;
                Navigator.pop(context, <String, dynamic>{
                  'p_action': create ? 'create' : 'apply',
                  'p_body': _body,
                  if (create) ...{
                    'p_title': _title,
                    'p_roles': Team.parseRoles(_roles),
                  } else ...{
                    'p_team': widget.team!.id,
                    'p_role': widget.role,
                  },
                });
              },
              child: Text(create ? 'Publish team' : 'Send application'),
            ),
          ],
        ),
      ),
    );
  }
}
