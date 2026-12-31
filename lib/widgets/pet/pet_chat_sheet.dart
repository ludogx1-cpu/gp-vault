import 'package:flutter/material.dart';
import 'package:gp_faucet/src/brand_colors.dart';

import '../../screens/book_of_dog/dogbook_widgets.dart' show dogbookConfirm;
import 'pet_chat_api.dart';

/// The chat with the player's own Shiba, shown as a bottom sheet.
class PetChatSheet extends StatefulWidget {
  final String petName;
  final PetChatStatus status;
  final PetChatApi api;

  const PetChatSheet({super.key, required this.petName, required this.status, this.api = const PetChatApi()});

  @override
  State<PetChatSheet> createState() => _PetChatSheetState();
}

class _PetChatSheetState extends State<PetChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late List<PetChatMessage> _messages = [...widget.status.messages];
  late PetChatAllowance _allowance = widget.status.allowance;
  final Set<String> _reported = {};
  final Set<String> _support = {};
  bool _waiting = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _toEnd();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (_waiting || text.isEmpty) return;
    final mine = PetChatMessage(id: 'sending-${_messages.length}', fromShiba: false, text: text);
    setState(() {
      _messages.add(mine);
      _waiting = true;
      _error = '';
    });
    _input.clear();
    _toEnd();
    try {
      final reply = await widget.api.send(text);
      if (!mounted) return;
      setState(() {
        _messages.add(reply.message);
        if (reply.support) _support.add(reply.message.id);
        _allowance = reply.allowance ?? _allowance;
      });
    } on PetChatException catch (e) {
      if (!mounted) return;
      // Hand the words back so nothing has to be typed again.
      setState(() {
        _messages.remove(mine);
        _error = e.message;
      });
      if (_input.text.isEmpty) _input.text = text;
    } finally {
      if (mounted) {
        setState(() => _waiting = false);
        _toEnd();
      }
    }
  }

  Future<void> _forget() async {
    final sure = await dogbookConfirm(
      context,
      'Forget this chat?',
      '${widget.petName} will forget these messages. This can\'t be undone.',
      'Forget',
    );
    if (!sure) return;
    try {
      await widget.api.forget();
      if (mounted) setState(() => _messages = []);
    } on PetChatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _report(PetChatMessage message) async {
    final sure = await dogbookConfirm(
      context,
      'Report this reply?',
      'We\'ll send this reply, and your message before it, to the Golden Paw team to look at.',
      'Report',
    );
    if (!sure) return;
    try {
      await widget.api.report(message.id);
      if (mounted) setState(() => _reported.add(message.id));
    } on PetChatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtle = isDark ? Colors.white70 : Colors.black54;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Chat with ${widget.petName}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: isDark ? kGold : kGold.shade800),
                    onPressed: _messages.isEmpty || _waiting ? null : _forget,
                    child: const Text('Forget our chat'),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Replies are written by AI, so they can be wrong. Please don\'t share personal details.',
                style: TextStyle(fontSize: 12, color: subtle),
              ),
            ),
            const Divider(),
            Expanded(
              child: _messages.isEmpty && !_waiting
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('Say hello to ${widget.petName}! 🐾', style: TextStyle(color: subtle)),
                      ),
                    )
                  : ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      children: [
                        for (final m in _messages) _bubble(m, isDark, subtle),
                        if (_waiting)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text('${widget.petName} is thinking...',
                                style: TextStyle(fontStyle: FontStyle.italic, color: subtle)),
                          ),
                      ],
                    ),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error, style: TextStyle(color: isDark ? Colors.red.shade200 : Colors.red.shade800)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: _allowance.canSend,
                      maxLength: PetChatApi.maxLength,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Message ${widget.petName}',
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send',
                    style: IconButton.styleFrom(backgroundColor: kGold, foregroundColor: Colors.black),
                    onPressed: _waiting || !_allowance.canSend ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(_allowance.label,
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: subtle)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(PetChatMessage m, bool isDark, Color subtle) {
    final reported = _reported.contains(m.id);
    final background = !m.fromShiba ? kGold : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06));
    return Align(
      alignment: m.fromShiba ? Alignment.centerLeft : Alignment.centerRight,
      child: Column(
        crossAxisAlignment: m.fromShiba ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 420),
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
            child: SelectableText(m.text,
                style: TextStyle(color: m.fromShiba ? (isDark ? Colors.white : Colors.black87) : Colors.black)),
          ),
          // The real-help reply is ours, not the AI's, so there is nothing to report.
          if (m.fromShiba && !_support.contains(m.id))
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: subtle,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: reported ? null : () => _report(m),
              child: Text(reported ? 'Reported. Thank you.' : 'Report', style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
