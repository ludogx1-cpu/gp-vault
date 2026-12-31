import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gp_faucet/src/brand_colors.dart';

import 'pet_chat_api.dart';
import 'pet_chat_sheet.dart';

/// "Talk to Biscuit" on the pet card. Shows only while the server says the AI
/// chat is switched on and this month's spending limit has not been reached.
class PetChatButton extends StatefulWidget {
  final String petName;
  final PetChatApi api;

  const PetChatButton({super.key, required this.petName, this.api = const PetChatApi()});

  @override
  State<PetChatButton> createState() => _PetChatButtonState();
}

class _PetChatButtonState extends State<PetChatButton> {
  bool _available = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_status());
  }

  Future<PetChatStatus?> _status() async {
    try {
      final status = await widget.api.status();
      if (mounted) setState(() => _available = status.available);
      return status;
    } on PetChatException {
      return null;
    }
  }

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    final status = await _status();
    if (!mounted) return;
    setState(() => _opening = false);
    if (status == null || !status.available) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('${widget.petName} is having a rest from chatting. Please try again later.')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => PetChatSheet(petName: widget.petName, status: status, api: widget.api),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: Colors.black),
        onPressed: _opening ? null : _open,
        icon: const Icon(Icons.chat_bubble_outline, size: 16),
        label: Text('Talk to ${widget.petName}', overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
