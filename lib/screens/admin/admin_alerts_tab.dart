import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../api_constants.dart';
import '../../src/firebase_service.dart';

/// Things the owner needs to look at: withdrawals over the daily limit and
/// USDT deposits that could not be matched to a player.
class AdminAlertsTab extends StatefulWidget {
  const AdminAlertsTab({super.key});

  @override
  State<AdminAlertsTab> createState() => _AdminAlertsTabState();
}

class _AdminAlertsTabState extends State<AdminAlertsTab> {
  bool _showDone = false;
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _alerts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    var error = '';
    var alerts = <Map<String, dynamic>>[];
    try {
      final response = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/admin/alerts?status=${_showDone ? 'done' : 'open'}'),
        headers: await getAuthHeaders(),
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 200) {
        alerts = List<Map<String, dynamic>>.from(data['alerts'] as List);
      } else {
        error = (data['error'] ?? 'Could not load alerts').toString();
      }
    } catch (_) {
      error = 'Could not reach the server. Try again in a moment.';
    }
    if (!mounted) return;
    setState(() {
      _alerts = alerts;
      _error = error;
      _loading = false;
    });
  }

  Future<void> _markDone(String id) async {
    var ok = false;
    try {
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/admin/alerts/${Uri.encodeComponent(id)}/done'),
        headers: await getAuthHeaders(),
      );
      ok = response.statusCode == 200;
    } catch (_) {
      // Reported below.
    }
    if (!mounted) return;
    if (ok) {
      setState(() => _alerts.removeWhere((a) => a['id'] == id));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the alert. Please try again.')),
      );
    }
  }

  String _when(String? iso) {
    final t = DateTime.tryParse(iso ?? '')?.toLocal();
    if (t == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Open'), icon: Icon(Icons.notifications_active)),
                  ButtonSegment(value: true, label: Text('Done'), icon: Icon(Icons.history)),
                ],
                selected: {_showDone},
                onSelectionChanged: (s) {
                  setState(() => _showDone = s.first);
                  _load();
                },
              ),
              const Spacer(),
              IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _load),
            ],
          ),
        ),
        Expanded(child: _buildList()),
      ],
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty) {
      return Center(child: Text(_error, style: const TextStyle(color: Colors.redAccent)));
    }
    if (_alerts.isEmpty) {
      return Center(
        child: Text(_showDone ? 'Nothing here yet.' : 'No open alerts. 🎉',
            style: const TextStyle(color: Colors.grey)),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _alerts.length,
      itemBuilder: (context, i) {
        final alert = _alerts[i];
        final address = alert['address']?.toString() ?? '';
        final attempts = alert['attempts'] is num ? (alert['attempts'] as num).toInt() : 1;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_when(alert['timestamp'] as String?),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(height: 6),
                SelectableText(alert['message']?.toString() ?? '', style: const TextStyle(fontSize: 15)),
                if (address.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText('Sending to: $address', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
                if (attempts > 1) Text('Tried $attempts times that day', style: const TextStyle(fontSize: 12)),
                if (!_showDone)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Mark as done'),
                      onPressed: () => _markDone(alert['id'].toString()),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
