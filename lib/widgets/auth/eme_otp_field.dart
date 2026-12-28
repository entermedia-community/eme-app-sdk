import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One-time-code input with one box per digit.
///
/// Typing a digit moves to the next box and backspace moves back. A whole code
/// can be pasted (or autofilled) into any box, also when it is formatted like
/// `123 456` or `123-456`. Colors come from the app's theme.
///
/// To empty the field, for example after a wrong code, give it a new [key].
class EmeOtpField extends StatefulWidget {
  const EmeOtpField({
    super.key,
    this.length = 6,
    this.onChanged,
    this.onCompleted,
    this.onInvalidPaste,
    this.autofocus = true,
    this.enabled = true,
    this.hasError = false,
    this.digitLabel = _defaultDigitLabel,
  });

  final int length;

  /// Called with the digits entered so far.
  final ValueChanged<String>? onChanged;

  /// Called when every box is filled, by typing or by pasting.
  final ValueChanged<String>? onCompleted;

  /// Called when the pasted text is not a code of [length] digits. The boxes
  /// keep what they had.
  final VoidCallback? onInvalidPaste;

  final bool autofocus;
  final bool enabled;
  final bool hasError;

  /// Screen reader label of a box, given its 1-based position and [length].
  final String Function(int position, int length) digitLabel;

  static String _defaultDigitLabel(int position, int length) =>
      'Digit $position of $length';

  @override
  State<EmeOtpField> createState() => _EmeOtpFieldState();
}

class _EmeOtpFieldState extends State<EmeOtpField> {
  static final _digit = RegExp(r'^\d$');

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(
      widget.length,
      (index) => FocusNode(onKeyEvent: (_, event) => _onKey(index, event)),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _notify() {
    final code = _controllers.map((c) => c.text).join();
    widget.onChanged?.call(code);
    if (code.length == widget.length) widget.onCompleted?.call(code);
  }

  void _advanceFrom(int index) {
    if (index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else {
      _focusNodes[index].unfocus();
    }
  }

  void _paste(String text) {
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != widget.length) {
      widget.onInvalidPaste?.call();
      return;
    }
    for (var i = 0; i < widget.length; i++) {
      _controllers[i].text = digits[i];
    }
    FocusScope.of(context).unfocus();
    _notify();
  }

  /// What the user inserted, or '' when text was only removed.
  static String _inserted(TextEditingValue before, TextEditingValue after) {
    final selection = before.selection;
    if (selection.isValid) {
      final head = selection.textBefore(before.text);
      final tail = selection.textAfter(before.text);
      if (after.text.length >= head.length + tail.length &&
          after.text.startsWith(head) &&
          after.text.endsWith(tail)) {
        return after.text.substring(
          head.length,
          after.text.length - tail.length,
        );
      }
    }
    return after.text.length < before.text.length ? '' : after.text;
  }

  /// Every edit goes through here, so a box never holds more than one digit.
  /// Moving focus and filling other boxes waits for a microtask, because a
  /// formatter runs in the middle of the edit.
  TextInputFormatter _formatter(int index) =>
      TextInputFormatter.withFunction((before, after) {
        if (before.text == after.text) return after;
        void later(VoidCallback action) => scheduleMicrotask(() {
          if (mounted) action();
        });

        final inserted = _inserted(before, after);
        if (inserted.isEmpty) {
          // Soft keyboards delete without sending a backspace key event.
          later(() {
            if (index > 0) _focusNodes[index - 1].requestFocus();
            _notify();
          });
          return after;
        }
        if (inserted.length > 1) {
          later(() => _paste(inserted));
          return before;
        }
        if (!_digit.hasMatch(inserted)) return before;
        later(() {
          _advanceFrom(index);
          _notify();
        });
        return TextEditingValue(
          text: inserted,
          selection: const TextSelection.collapsed(offset: 1),
        );
      });

  /// Runs before the text field's own key handling, which ignores backspace in
  /// an empty box.
  KeyEventResult _onKey(int index, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowLeft && index > 0) {
      _focusNodes[index - 1].requestFocus();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight && index < widget.length - 1) {
      _focusNodes[index + 1].requestFocus();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      if (_controllers[index].text.isNotEmpty) {
        _controllers[index].clear();
      } else if (index > 0) {
        _controllers[index - 1].clear();
      } else {
        return KeyEventResult.ignored;
      }
      if (index > 0) _focusNodes[index - 1].requestFocus();
      _notify();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    final idle = widget.hasError ? scheme.error : scheme.outline;
    final active = widget.hasError ? scheme.error : scheme.primary;

    // Digits read left to right in every language.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < widget.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 52),
                child: Semantics(
                  label: widget.digitLabel(i + 1, widget.length),
                  child: TextField(
                    controller: _controllers[i],
                    focusNode: _focusNodes[i],
                    autofocus: widget.autofocus && i == 0,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    // The box that receives the code when the OS offers it.
                    autofillHints: i == 0
                        ? const [AutofillHints.oneTimeCode]
                        : null,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    inputFormatters: [_formatter(i)],
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: border(idle),
                      enabledBorder: border(idle),
                      focusedBorder: border(active, 2),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
