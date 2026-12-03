import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide FormField;

import '../auth/auth_service.dart';
import '../utils/error_handler.dart';
import 'form_model.dart';
import 'product_message_model.dart';
import 'tutorial_model.dart';

enum ChatType { users, servers, mcp }

/// Conversation / Thread Model representing chat items in list views
class ChatModel {
  final String? channelId;
  final String username;
  final String displayName;
  final String lastMessage;
  final String time;
  final int unreadCount;
  final Color avatarColor;
  final bool isOnline;
  final String? avatarInitials;
  final String? avatarUrl;
  final ChatType type;

  const ChatModel({
    this.channelId,
    required this.username,
    required this.displayName,
    required this.lastMessage,
    required this.time,
    this.unreadCount = 0,
    required this.avatarColor,
    this.isOnline = false,
    this.avatarInitials,
    this.avatarUrl,
    this.type = ChatType.users,
  });

  ChatModel copyWith({
    String? channelId,
    String? username,
    String? displayName,
    String? lastMessage,
    String? time,
    int? unreadCount,
    Color? avatarColor,
    bool? isOnline,
    String? avatarInitials,
    String? avatarUrl,
    ChatType? type,
  }) {
    return ChatModel(
      channelId: channelId ?? this.channelId,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      lastMessage: lastMessage ?? this.lastMessage,
      time: time ?? this.time,
      unreadCount: unreadCount ?? this.unreadCount,
      avatarColor: avatarColor ?? this.avatarColor,
      isOnline: isOnline ?? this.isOnline,
      avatarInitials: avatarInitials ?? this.avatarInitials,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      type: type ?? this.type,
    );
  }

  factory ChatModel.fromJson(Map<String, dynamic> json) {
    final rawFirst = json['firstname'].toString();
    final rawLast = json['lastname'].toString();
    final displayName = '$rawFirst $rawLast'.trim();

    final rawLastMsg = json['lastmessage'];
    String lastMsgText = '';
    String timeText = '';
    if (rawLastMsg is Map<String, dynamic>) {
      lastMsgText = rawLastMsg['message']?.toString() ?? '';
      timeText = formatChatDate(rawLastMsg['date']);
    } else if (rawLastMsg is String) {
      lastMsgText = rawLastMsg;
    }
    if (lastMsgText.isEmpty) {
      lastMsgText = json['lastMessage']?.toString() ?? '';
    }

    final unread =
        (json['unreadmessagecount'] ?? json['unreadCount'] as num?)?.toInt() ??
        0;

    final portrait = (json['assetportrait'])?.toString();

    final initials =
        json['avatarInitials'] as String? ??
        (displayName.isNotEmpty
            ? displayName
                  .trim()
                  .split(RegExp(r'\s+'))
                  .take(2)
                  .map((part) => part.isNotEmpty ? part[0].toUpperCase() : '')
                  .join()
            : null);

    final colorInt = json['avatarColor'] as int?;
    final color = colorInt != null
        ? Color(colorInt)
        : _generateColor(displayName);

    return ChatModel(
      channelId: json['channel'],
      username: json['username'],
      displayName: displayName,
      lastMessage: lastMsgText,
      time: timeText,
      unreadCount: unread,
      avatarColor: color,
      isOnline: json['isOnline'] as bool? ?? false,
      avatarInitials: initials,
      avatarUrl: portrait,
      type: ChatType.users,
    );
  }

  static Color _generateColor(String key) {
    const colors = [
      Color(0xFF0284C7),
      Color(0xFF8B5CF6),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
      Color(0xFF6366F1),
      Color(0xFF14B8A6),
    ];
    if (key.isEmpty) return colors[0];
    return colors[key.hashCode.abs() % colors.length];
  }

  static String formatChatDate(dynamic dateVal) {
    if (dateVal == null) return '';
    if (dateVal is DateTime) {
      return _formatDateTime(dateVal);
    }
    final str = dateVal.toString().trim();
    if (str.isEmpty || str == 'null') return '';

    final numVal = num.tryParse(str);
    if (numVal != null) {
      try {
        final millis = numVal > 100000000000
            ? numVal.toInt()
            : (numVal * 1000).toInt();
        return _formatDateTime(DateTime.fromMillisecondsSinceEpoch(millis));
      } catch (_) {}
    }

    final parsed = DateTime.tryParse(str);
    if (parsed != null) {
      return _formatDateTime(parsed);
    }

    return str;
  }

  static String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final local = dt.toLocal();
    final diff = now.difference(local);

    if (diff.inDays == 0 && now.day == local.day) {
      final hour = local.hour > 12
          ? local.hour - 12
          : (local.hour == 0 ? 12 : local.hour);
      final period = local.hour >= 12 ? 'PM' : 'AM';
      final minute = local.minute.toString().padLeft(2, '0');
      return '$hour:$minute $period';
    } else if (diff.inDays == 1 || (diff.inDays < 2 && now.day != local.day)) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return weekdays[local.weekday - 1];
    } else {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[local.month - 1]} ${local.day}';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'channel': channelId,
      'username': username,
      'displayName': displayName,
      'lastMessage': lastMessage,
      'time': time,
      'unreadCount': unreadCount,
      'avatarColor': avatarColor.toARGB32(),
      'isOnline': isOnline,
      if (avatarInitials != null) 'avatarInitials': avatarInitials,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'type': type.name,
    };
  }
}

/// Enum determining how a chat message should be rendered in UI
enum MessageRenderType {
  welcome,
  text,
  form,
  asset,
  delta,
  product,
  // Tutorials (see TutorialQuestion): a multiple choice question, the tutor's
  // verdict on the answer, the end of the tutorial, the tutor's free-text
  // reply, and the hidden progress update.
  question,
  answereval,
  agentcomment,
  end,
  progressupdate;

  bool get isAsset => this == MessageRenderType.asset;
  bool get isWelcome => this == MessageRenderType.welcome;
  bool get isText => this == MessageRenderType.text;
  bool get isDelta => this == MessageRenderType.delta;
  bool get isProduct => this == MessageRenderType.product;
  bool get isForm => this == MessageRenderType.form;
  bool get isQuestion => this == MessageRenderType.question;
  bool get isAnswerEval => this == MessageRenderType.answereval;
  bool get isAgentComment => this == MessageRenderType.agentcomment;
  bool get isEnd => this == MessageRenderType.end;
  bool get isProgressUpdate => this == MessageRenderType.progressupdate;

  factory MessageRenderType.fromName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return MessageRenderType.text;
    }
    final clean = name.toLowerCase().trim();
    return MessageRenderType.values.firstWhere(
      (element) => element.name.toLowerCase() == clean,
      orElse: () => MessageRenderType.text,
    );
  }
}

/// Where an agent reply is in its work, from `agentcontextvalues.messagestatus`.
/// The server sets it on messages that are built up while the agent works
/// (My EME chat). A message without one is an ordinary, finished message.
enum MessageStatus {
  /// The agent is busy (thinking, running a tool) and has no text coming yet.
  working,

  /// Reply text is arriving.
  streaming,

  /// Finished.
  done,

  /// Failed; the message says why.
  error;

  /// True while more of the message is still to come.
  bool get isActive => this == working || this == streaming;

  static MessageStatus? tryParse(String? name) {
    final clean = name?.toLowerCase().trim();
    if (clean == null || clean.isEmpty) return null;
    for (final status in MessageStatus.values) {
      if (status.name == clean) return status;
    }
    return null;
  }
}

String? _nonEmpty(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

class AgentContextValues {
  final MessageRenderType messageRenderType;
  final String? content;
  final Asset? asset;
  final ProductMessageModel? product;
  bool? interactive = false;

  /// Tutorial state the server echoes on every tutor message; the client
  /// sends it back to ask for the next step.
  final String? tutorialId;
  final String? sectionId;
  final String? componentId;

  /// The text of a tutorial's `componentcontent`; the message body of a
  /// text or asset step is the raw template, not this.
  final String? componentContent;
  final TutorialQuestion? question;

  /// Set on `answereval` messages: the learner's pick and whether it was right.
  final String? selectedOption;
  final TutorialConfidence? confidence;
  final bool? isCorrect;

  /// Set while the agent builds this message up; see [MessageStatus].
  final MessageStatus? messageStatus;

  final Map<String, dynamic> raw;

  AgentContextValues({
    this.messageRenderType = MessageRenderType.text,
    this.content,
    this.asset,
    this.product,
    this.interactive = false,
    this.tutorialId,
    this.sectionId,
    this.componentId,
    this.componentContent,
    this.question,
    this.selectedOption,
    this.confidence,
    this.isCorrect,
    this.messageStatus,
    Map<String, dynamic>? raw,
  }) : raw = Map.unmodifiable(raw ?? const <String, dynamic>{});

  void setInteractive(bool interactive) {
    this.interactive = interactive;
  }

  /// A copy with a different [messageStatus] (null clears it).
  AgentContextValues withStatus(MessageStatus? status) => AgentContextValues(
    messageRenderType: messageRenderType,
    content: content,
    asset: asset,
    product: product,
    interactive: interactive,
    tutorialId: tutorialId,
    sectionId: sectionId,
    componentId: componentId,
    componentContent: componentContent,
    question: question,
    selectedOption: selectedOption,
    confidence: confidence,
    isCorrect: isCorrect,
    messageStatus: status,
    raw: raw,
  );

  factory AgentContextValues.fromJson(Map<String, dynamic> json) {
    String? rawMessageRenderType = json['messagerendertype']
        ?.toString()
        .toLowerCase();

    var messageRenderType = MessageRenderType.fromName(rawMessageRenderType);

    ProductMessageModel? product;
    if (json['product'] != null && json['product'] is Map<String, dynamic>) {
      product = ProductMessageModel.fromJson(
        json['product'] as Map<String, dynamic>,
      );
    }

    List<FormField> formFields = [];

    dynamic rawForm = json['form'] ?? json['formfields'] ?? json['fields'];
    if (rawForm is String && rawForm.trim().isNotEmpty) {
      try {
        rawForm = jsonDecode(rawForm);
      } catch (_) {}
    }

    if (rawForm is List) {
      for (var item in rawForm) {
        if (item is Map) {
          formFields.add(FormField.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    if (formFields.isNotEmpty &&
        (messageRenderType == MessageRenderType.text ||
            messageRenderType.isForm)) {
      messageRenderType = MessageRenderType.form;
    }

    return AgentContextValues(
      messageRenderType: messageRenderType,
      asset: json['asset'] != null ? Asset.fromJson(json['asset']) : null,
      product: product,
      interactive:
          formFields.isNotEmpty ||
          json['interactive'] == "yes" ||
          json['interactive'] == true,
      tutorialId: _nonEmpty(json['tutorialid']),
      sectionId: _nonEmpty(json['sectionid']),
      componentId: _nonEmpty(json['componentid']),
      componentContent: _nonEmpty(json['componentcontent']),
      question: json['question'] is Map
          ? TutorialQuestion.fromJson(
              Map<String, dynamic>.from(json['question'] as Map),
            )
          : null,
      selectedOption: _nonEmpty(json['selectedoption']),
      confidence: TutorialConfidence.tryParse(_nonEmpty(json['confidence'])),
      isCorrect: json['iscorrect'] == null
          ? null
          : bool.tryParse(json['iscorrect'].toString()),
      messageStatus: MessageStatus.tryParse(_nonEmpty(json['messagestatus'])),
      raw: json,
    );
  }
}

class ChatMessage {
  final String messageId;
  final String channel;
  final String userId;
  final String? message;
  final List<dynamic> deltaOps;
  final List<FormField> formFields;

  /// Text for a form message's submit button (`submitLabel`), if the
  /// server set one.
  final String? formSubmitLabel;

  /// True once the form was submitted (`submitted` in the message JSON): the
  /// server then keeps each field's `value`, and apps show those values as
  /// text instead of the form.
  final bool formSubmitted;
  final String? command;

  /// Number of a streamed patch (1, 2, 3...) of one message id, so a client can
  /// tell it missed one. Null on messages that are not patches.
  final int? seq;
  final String? replyToId;
  final String? messageType;
  final DateTime createdAt;
  final AgentContextValues? agentContextValues;
  final ProductMessageModel? product;

  ChatMessage({
    required this.messageId,
    required this.channel,
    required this.userId,
    this.message,
    this.command,
    this.seq,
    this.replyToId,
    this.messageType = 'message',
    List<dynamic>? deltaOps,
    List<FormField>? formFields,
    this.formSubmitLabel,
    this.formSubmitted = false,
    required this.createdAt,
    this.agentContextValues,
    this.product,
  }) : deltaOps = (deltaOps != null && deltaOps.isNotEmpty)
           ? deltaOps
           : (deltaOps ?? const []),
       formFields = (formFields != null && formFields.isNotEmpty)
           ? formFields
           : (formFields ?? const []);

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    // parse date
    DateTime? parsedCreatedAt;
    final rawCreatedAt = json['date'] ?? json['createdat'];
    if (rawCreatedAt is String) {
      parsedCreatedAt =
          DateTime.tryParse(rawCreatedAt)?.toLocal() ??
          DateTime.now().toLocal();
    } else if (rawCreatedAt is num) {
      parsedCreatedAt = DateTime.fromMillisecondsSinceEpoch(
        rawCreatedAt.toInt(),
      ).toLocal();
    } else {
      parsedCreatedAt = DateTime.now().toLocal();
    }

    // decode context values
    final rawAgentContext = json['agentcontextvalues'];
    Map<String, dynamic> decodedContext = {};
    if (rawAgentContext != null &&
        rawAgentContext.toString().trim().isNotEmpty) {
      if (rawAgentContext is Map) {
        decodedContext = Map<String, dynamic>.from(rawAgentContext);
      } else {
        try {
          final decoded = jsonDecode(rawAgentContext.toString());
          if (decoded is Map) {
            decodedContext = Map<String, dynamic>.from(decoded);
          }
        } catch (e, stack) {
          debugPrint('Error decoding agentcontextvalues: $e');
          AppErrorHandler.recordNonFatal(
            e,
            stack,
            reason: 'Error decoding agentcontextvalues in ChatMessage.fromJson',
            customKeys: {'rawAgentContext': rawAgentContext.toString()},
          );
        }
      }
    }

    // Support root-level form or messagerendertype if not present in agentcontextvalues
    if (json['form'] != null && decodedContext['form'] == null) {
      decodedContext['form'] = json['form'];
    }
    if (json['messagerendertype'] != null &&
        decodedContext['messagerendertype'] == null) {
      decodedContext['messagerendertype'] = json['messagerendertype'];
    }

    // Parse message field (which may be a JSON string containing ops, form key)
    final rawMessage = json['message'];
    String? messageString;
    dynamic messageJson;

    if (rawMessage is Map) {
      messageJson = rawMessage;
      try {
        messageString = jsonEncode(rawMessage);
      } catch (_) {
        messageString = rawMessage.toString();
      }
    } else if (rawMessage != null) {
      messageString = rawMessage.toString();
      final trimmed = messageString.trim();
      if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
        try {
          messageJson = jsonDecode(trimmed);
        } catch (_) {}
      }
    }

    List<dynamic> deltaOps = [];
    List<FormField> formFields = [];

    if (messageJson is Map) {
      // 1. Check ops/delta in message JSON
      dynamic rawOps = messageJson['ops'];
      if (rawOps is List) {
        deltaOps = List<dynamic>.from(rawOps);
      } else if (messageJson['delta'] != null) {
        dynamic rawDelta = messageJson['delta'];
        if (rawDelta is Map && rawDelta['ops'] is List) {
          deltaOps = List<dynamic>.from(rawDelta['ops']);
        } else if (rawDelta is String && rawDelta.trim().isNotEmpty) {
          try {
            final decodedDelta = jsonDecode(rawDelta);
            if (decodedDelta is Map && decodedDelta['ops'] is List) {
              deltaOps = List<dynamic>.from(decodedDelta['ops']);
            } else if (decodedDelta is List) {
              deltaOps = List<dynamic>.from(decodedDelta);
            }
          } catch (_) {}
        }
      }

      // 2. Check form in message JSON
      dynamic rawForm =
          messageJson['form'] ??
          messageJson['formfields'] ??
          messageJson['fields'];
      if (rawForm is String && rawForm.trim().isNotEmpty) {
        try {
          rawForm = jsonDecode(rawForm);
        } catch (_) {}
      }
      if (rawForm is List) {
        for (var item in rawForm) {
          if (item is Map) {
            formFields.add(FormField.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
    } else if (messageJson is List) {
      if (messageJson.isNotEmpty &&
          messageJson.first is Map &&
          (messageJson.first as Map).containsKey('insert')) {
        deltaOps = List<dynamic>.from(messageJson);
      }
    }

    // If formFields is empty, check decodedContext as fallback
    if (formFields.isEmpty) {
      dynamic rawContextForm =
          decodedContext['form'] ??
          decodedContext['formfields'] ??
          decodedContext['fields'];
      if (rawContextForm is String && rawContextForm.trim().isNotEmpty) {
        try {
          rawContextForm = jsonDecode(rawContextForm);
        } catch (_) {}
      }
      if (rawContextForm is List) {
        for (var item in rawContextForm) {
          if (item is Map) {
            formFields.add(FormField.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
    }

    // Sync message json keys to decodedContext if not present
    if (formFields.isNotEmpty && decodedContext['form'] == null) {
      decodedContext['form'] = messageJson is Map ? messageJson['form'] : null;
    }
    if (deltaOps.isNotEmpty && decodedContext['delta'] == null) {
      decodedContext['delta'] = jsonEncode({'ops': deltaOps});
    }

    AgentContextValues agentContextValues = AgentContextValues.fromJson(
      decodedContext,
    );

    String? submitLabelOf(dynamic source) {
      if (source is! Map) return null;
      final raw = (source['submitLabel'] ?? source['submitlabel'])?.toString();
      return raw == null || raw.trim().isEmpty ? null : raw.trim();
    }

    final formSubmitted =
        messageJson is Map &&
        (messageJson['submitted'] == true ||
            messageJson['submitted']?.toString() == 'true');

    final formSubmitLabel =
        submitLabelOf(messageJson) ??
        submitLabelOf(decodedContext) ??
        submitLabelOf(json);

    // parse product
    ProductMessageModel? parsedProduct;
    if (json['product'] != null && json['product'] is Map<String, dynamic>) {
      parsedProduct = ProductMessageModel.fromJson(
        json['product'] as Map<String, dynamic>,
      );
    } else {
      parsedProduct = agentContextValues.product;
    }

    final rawMessageType =
        json['messagetype']?.toString() ??
        (parsedProduct != null ? 'product' : 'message');

    return ChatMessage(
      messageId:
          (json['messageid'] ??
                  json['id'] ??
                  DateTime.now().millisecondsSinceEpoch.toString())
              .toString(),
      channel: (json['channel'] ?? '').toString(),
      userId: (json['user'] ?? json['userid'] ?? '').toString(),
      message: messageString ?? '',
      command: json['command']?.toString(),
      seq: json['seq'] is num
          ? (json['seq'] as num).toInt()
          : int.tryParse(json['seq']?.toString() ?? ''),
      replyToId: (json['replytoid'] ?? json['replyToId'])?.toString(),
      messageType: rawMessageType,
      deltaOps: deltaOps,
      formFields: formFields,
      formSubmitLabel: formSubmitLabel,
      formSubmitted: formSubmitted,
      createdAt: parsedCreatedAt,
      agentContextValues: agentContextValues,
      product: parsedProduct,
    );
  }

  Map<String, dynamic> toJson() {
    String? effectiveMessage = message;
    if ((effectiveMessage == null || effectiveMessage.isEmpty) &&
        (deltaOps.isNotEmpty || formFields.isNotEmpty)) {
      final map = <String, dynamic>{};
      if (deltaOps.isNotEmpty) {
        map['ops'] = deltaOps;
      }
      if (formFields.isNotEmpty) {
        map['form'] = formFields.map((e) => e.toJson()).toList();
        if (formSubmitLabel != null) map['submitLabel'] = formSubmitLabel;
        if (formSubmitted) map['submitted'] = true;
      }
      effectiveMessage = jsonEncode(map);
    }

    final map = <String, dynamic>{
      'messageid': messageId,
      'channel': channel,
      'userid': userId,
      'message': ?effectiveMessage,
      if (command != null) 'command': command,
      if (seq != null) 'seq': seq,
      if (replyToId != null) 'replytoid': replyToId,
      if (messageType != null) 'messagetype': messageType,
      'createdat': createdAt.toIso8601String(),
      if (product != null) 'product': product?.toJson(),
    };
    return map;
  }

  bool get isMessageRemoved => command == 'messageremoved';
  bool get isKeepAlive => command == 'keepalive';

  /// Add this message's ops to the end of the message with the same id.
  bool get isAppend => command == 'messageappend';

  /// Swap the message with the same id for this one's ops.
  bool get isReplace => command == 'messagereplace';

  /// A piece of a message that is being built up, not a message of its own.
  bool get isPatch => isAppend || isReplace;

  /// Where the agent is with this message; null for an ordinary message.
  MessageStatus? get messageStatus => agentContextValues?.messageStatus;

  /// The message this one's patch produces when applied on top of it: the ops
  /// are added ([isAppend]) or swapped ([isReplace]), and the status moves on.
  /// It is a whole message again (no command), numbered with the patch's
  /// [seq] so the next patch can be checked against it.
  ChatMessage applyPatch(ChatMessage patch) {
    final ops = patch.isAppend
        ? <dynamic>[...deltaOps, ...patch.deltaOps]
        : List<dynamic>.of(patch.deltaOps);
    return ChatMessage(
      messageId: messageId,
      channel: channel,
      userId: userId,
      message: jsonEncode({'ops': ops}),
      seq: patch.seq,
      replyToId: replyToId,
      messageType: messageType,
      deltaOps: ops,
      formFields: formFields,
      formSubmitLabel: formSubmitLabel,
      formSubmitted: formSubmitted,
      createdAt: createdAt,
      agentContextValues: (agentContextValues ?? AgentContextValues())
          .withStatus(patch.messageStatus),
      product: product,
    );
  }

  String get text {
    final type = messageRenderType;
    if (type.isQuestion && question != null) return question!.question;
    final content = contextValues.componentContent;
    if (content != null && (type.isText || type.isAsset)) return content;

    if (deltaOps.isNotEmpty) {
      final textBuilder = StringBuffer();
      for (var op in deltaOps) {
        if (op is Map && op['insert'] is String) {
          textBuilder.write(op['insert']);
        }
      }
      final str = textBuilder.toString();
      if (str.isNotEmpty) return str;
    }

    if (formFields.isNotEmpty) {
      final formBuilder = StringBuffer();
      for (var field in formFields) {
        formBuilder.write('${field.label}: ${field.value}\n');
      }
      final str = formBuilder.toString();
      if (str.isNotEmpty) return str;
    }

    return message ?? '';
  }

  bool get isUser =>
      userId == 'user' ||
      userId == 'me' ||
      (AuthService.userId != null &&
          AuthService.userId!.isNotEmpty &&
          userId == AuthService.userId);
  bool get isAI => !isUser;
  String get sender => isUser ? 'user' : 'ai';

  AgentContextValues get contextValues =>
      agentContextValues ?? AgentContextValues();

  MessageRenderType get messageRenderType {
    if (product != null ||
        messageType == 'product' ||
        agentContextValues?.product != null) {
      return MessageRenderType.product;
    }
    if (messageType == 'asset' ||
        agentContextValues?.messageRenderType == MessageRenderType.asset) {
      return MessageRenderType.asset;
    }
    if (messageType == 'welcome' ||
        agentContextValues?.messageRenderType == MessageRenderType.welcome) {
      return MessageRenderType.welcome;
    }
    if (formFields.isNotEmpty ||
        messageType == 'form' ||
        agentContextValues?.messageRenderType == MessageRenderType.form) {
      return MessageRenderType.form;
    }
    if (deltaOps.isNotEmpty ||
        messageType == 'delta' ||
        agentContextValues?.messageRenderType == MessageRenderType.delta) {
      return MessageRenderType.delta;
    }
    if (agentContextValues != null &&
        agentContextValues!.messageRenderType != MessageRenderType.text) {
      return agentContextValues!.messageRenderType;
    }
    if (messageType != null && messageType != 'message') {
      return MessageRenderType.fromName(messageType);
    }
    return MessageRenderType.text;
  }

  Asset? get asset => contextValues.asset;
  TutorialQuestion? get question => contextValues.question;

  bool get interactive =>
      formFields.isNotEmpty || (contextValues.interactive ?? false);
  set interactive(bool newInteractive) {
    contextValues.interactive = newInteractive;
  }

  ChatMessage copyWith({
    String? messageId,
    String? channel,
    String? userId,
    String? message,
    String? command,
    int? seq,
    String? replyToId,
    String? messageType,
    List<dynamic>? deltaOps,
    List<FormField>? formFields,
    String? formSubmitLabel,
    bool? formSubmitted,
    DateTime? createdAt,
    AgentContextValues? agentContextValues,
    ProductMessageModel? product,
  }) {
    return ChatMessage(
      messageId: messageId ?? this.messageId,
      channel: channel ?? this.channel,
      userId: userId ?? this.userId,
      message: message ?? this.message,
      command: command ?? this.command,
      seq: seq ?? this.seq,
      replyToId: replyToId ?? this.replyToId,
      messageType: messageType ?? this.messageType,
      deltaOps: deltaOps ?? this.deltaOps,
      formFields: formFields ?? this.formFields,
      formSubmitLabel: formSubmitLabel ?? this.formSubmitLabel,
      formSubmitted: formSubmitted ?? this.formSubmitted,
      createdAt: createdAt ?? this.createdAt,
      agentContextValues: agentContextValues ?? this.agentContextValues,
      product: product ?? this.product,
    );
  }
}

class Asset {
  final String id;
  final String thumbnail;
  final String url;
  final String mediaType;

  Asset({
    required this.id,
    required this.thumbnail,
    required this.url,
    required this.mediaType,
  });

  factory Asset.fromJson(Map<String, dynamic> json) {
    return Asset(
      id: (json['id'] ?? '').toString(),
      thumbnail: (json['thumbnail'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      mediaType: (json['mediatype'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'thumbnail': thumbnail,
      'url': url,
      'mediatype': mediaType,
    };
  }
}
