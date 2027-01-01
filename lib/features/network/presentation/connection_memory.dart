import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/storage/local_store.dart';
import '../data/connection_memories.dart';

/// Load once per route, including for long lists of connections.
class MemoryIndex extends StatefulWidget {
  const MemoryIndex({
    super.key,
    required this.accountId,
    required this.builder,
    this.store,
  });

  final String accountId;
  final LocalStore? store;
  final Widget Function(Map<String, ConnectionMemory>) builder;

  @override
  State<MemoryIndex> createState() => _MemoryIndexState();
}

class _MemoryIndexState extends State<MemoryIndex> with WidgetsBindingObserver {
  late Future<Map<String, ConnectionMemory>> _notes;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _read();
    WidgetsBinding.instance.addObserver(this);
    ConnectionMemories.revision.addListener(_refresh);
  }

  void _read() {
    _notes = ConnectionMemories(widget.accountId, store: widget.store).read();
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _refresh);
  }

  void _refresh() => setState(_read);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void didUpdateWidget(MemoryIndex oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.accountId != widget.accountId ||
        oldWidget.store != widget.store) {
      _read();
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    ConnectionMemories.revision.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<Map<String, ConnectionMemory>>(
        key: ValueKey(widget.accountId),
        future: _notes,
        builder: (_, snapshot) => widget.builder(snapshot.data ?? const {}),
      );
}

class ConnectionMemoryCard extends StatelessWidget {
  const ConnectionMemoryCard({
    super.key,
    required this.accountId,
    required this.peerId,
    this.store,
  });

  final String accountId;
  final String peerId;
  final LocalStore? store;

  @override
  Widget build(BuildContext context) => MemoryIndex(
        accountId: accountId,
        store: store,
        builder: (notes) {
          final memory = notes[peerId];
          final date = memory?.followUp;
          return Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline_rounded),
              title: const Text('Connection memory'),
              subtitle: Text(
                date != null
                    ? 'Follow up · ${MaterialLocalizations.of(context).formatMediumDate(date)}'
                    : memory == null
                        ? 'Add a private note or follow-up'
                        : 'Private note on this device',
              ),
              trailing: const Icon(Icons.edit_note_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => _MemoryEditor(
                    memory: memory,
                    peerId: peerId,
                    repository: ConnectionMemories(accountId, store: store),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _MemoryEditor extends StatefulWidget {
  const _MemoryEditor({
    required this.memory,
    required this.peerId,
    required this.repository,
  });

  final ConnectionMemory? memory;
  final String peerId;
  final ConnectionMemories repository;

  @override
  State<_MemoryEditor> createState() => _MemoryEditorState();
}

class _MemoryEditorState extends State<_MemoryEditor> {
  late String _place = widget.memory?.place ?? '';
  late String _discussion = widget.memory?.discussion ?? '';
  late String _promise = widget.memory?.promise ?? '';
  late DateTime? _date = widget.memory?.followUp;
  bool _busy = false;
  String? _error;

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final chosen = await showDatePicker(
      context: context,
      firstDate: today,
      initialDate: _date == null || _date!.isBefore(today) ? today : _date,
      lastDate: DateTime(today.year + 10, 12, 31),
    );
    if (mounted && chosen != null) setState(() => _date = chosen);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete private note?'),
        content: const Text(
          'The note and follow-up will be removed from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await _save(null);
  }

  Future<void> _save(ConnectionMemory? memory) async {
    if (memory != null && memory.isEmpty) {
      setState(() => _error = 'Add a note or choose a follow-up date.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.repository.save(widget.peerId, memory);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save on this device. Please try again.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = _date;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connection memory'),
        actions: [
          if (widget.memory != null)
            IconButton(
              tooltip: 'Delete note',
              onPressed: _busy ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Only you can see this note on this device. Follow-ups appear in Network.',
          ),
          const SizedBox(height: 20),
          TextFormField(
            decoration: const InputDecoration(labelText: 'Where you met'),
            initialValue: _place,
            onChanged: (value) => _place = value,
            maxLength: 120,
            textInputAction: TextInputAction.next,
          ),
          TextFormField(
            decoration: const InputDecoration(labelText: 'What you discussed'),
            initialValue: _discussion,
            onChanged: (value) => _discussion = value,
            maxLength: 1000,
            minLines: 2,
            maxLines: 5,
          ),
          TextFormField(
            decoration: const InputDecoration(labelText: 'What you promised'),
            initialValue: _promise,
            onChanged: (value) => _promise = value,
            maxLength: 300,
            maxLines: 2,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: Text(
              date == null
                  ? 'Set follow-up date'
                  : MaterialLocalizations.of(context).formatMediumDate(date),
            ),
            onTap: _busy ? null : _pickDate,
            trailing: date == null
                ? null
                : IconButton(
                    tooltip: 'Clear follow-up',
                    onPressed:
                        _busy ? null : () => setState(() => _date = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _busy
                ? null
                : () => _save(
                      ConnectionMemory(
                        place: _place.trim(),
                        discussion: _discussion.trim(),
                        promise: _promise.trim(),
                        followUp: _date,
                      ),
                    ),
            child: Text(_busy ? 'Saving…' : 'Save note'),
          ),
        ],
      ),
    );
  }
}
