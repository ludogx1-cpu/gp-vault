import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../api_constants.dart';
import '../../src/firebase_service.dart';

/// One message in the chat with the player's Shiba.
class PetChatMessage {
  final String id;
  final bool fromShiba;
  final String text;

  const PetChatMessage({required this.id, required this.fromShiba, required this.text});

  factory PetChatMessage.fromJson(Map<String, dynamic> json) => PetChatMessage(
        id: (json['id'] ?? '').toString(),
        fromShiba: json['role'] == 'shiba',
        text: (json['text'] ?? '').toString(),
      );
}

/// How many messages the player has left today, and what the next one costs.
class PetChatAllowance {
  final int freeLeft;
  final int left;
  final int extraCost;
  final int gpaws;

  const PetChatAllowance({required this.freeLeft, required this.left, required this.extraCost, required this.gpaws});

  factory PetChatAllowance.fromJson(Map<String, dynamic> json) {
    int number(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PetChatAllowance(
      freeLeft: number('free_left'),
      left: number('left'),
      extraCost: number('extra_cost'),
      gpaws: number('gpaws'),
    );
  }

  /// Whether another message can be sent now.
  bool get canSend => left > 0 && (freeLeft > 0 || gpaws >= extraCost);

  /// The line under the chat box.
  String get label {
    if (left <= 0) return 'All talked out for today. Come back tomorrow!';
    if (freeLeft > 0) return '$freeLeft free ${freeLeft == 1 ? 'message' : 'messages'} left today';
    if (gpaws < extraCost) return 'No free messages left today. Extra ones cost $extraCost GPAWS, and you have $gpaws.';
    return 'Next message costs $extraCost GPAWS. You have $gpaws.';
  }
}

class PetChatStatus {
  final bool available;
  final List<PetChatMessage> messages;
  final PetChatAllowance allowance;

  const PetChatStatus({required this.available, required this.messages, required this.allowance});
}

class PetChatReply {
  final PetChatMessage message;

  /// Null when nothing was counted, as with the real-help reply.
  final PetChatAllowance? allowance;

  /// True for the real-help reply, which is written by us and not by the AI.
  final bool support;

  const PetChatReply({required this.message, this.allowance, this.support = false});
}

class PetChatException implements Exception {
  final String message;
  const PetChatException(this.message);
}

/// Calls backend/src/routes/petChatRoutes.js. Limits and GPAWS are all decided there.
class PetChatApi {
  const PetChatApi();

  static const int maxLength = 300;

  Future<Map<String, dynamic>> _call(String path, [Map<String, dynamic>? body]) async {
    final http.Response response;
    try {
      final uri = Uri.parse('${ApiConstants.baseUrl}/pet-chat/$path');
      final headers = await getAuthHeaders();
      response = await (body == null ? http.get(uri, headers: headers) : http.post(uri, headers: headers, body: jsonEncode(body)))
          .timeout(const Duration(seconds: 40));
    } catch (_) {
      throw const PetChatException('Could not reach Golden Paw. Check your connection and try again.');
    }
    var data = <String, dynamic>{};
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      // Not from our server; reported below.
    }
    if (response.statusCode != 200 || data['success'] != true) {
      throw PetChatException((data['error'] ?? 'Something went wrong. Please try again.').toString());
    }
    return data;
  }

  Future<PetChatStatus> status() async {
    final data = await _call('status');
    return PetChatStatus(
      available: data['available'] == true,
      messages: [
        for (final m in (data['messages'] as List? ?? const [])) PetChatMessage.fromJson(m as Map<String, dynamic>),
      ],
      allowance: PetChatAllowance.fromJson(data),
    );
  }

  Future<PetChatReply> send(String text) async {
    final data = await _call('message', {'text': text});
    final support = data['support'] == true;
    return PetChatReply(
      message: PetChatMessage.fromJson(data['reply'] as Map<String, dynamic>),
      allowance: support ? null : PetChatAllowance.fromJson(data),
      support: support,
    );
  }

  Future<void> forget() => _call('forget', {});

  Future<void> report(String id) => _call('report', {'id': id});
}
