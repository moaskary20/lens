import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/support_header_button.dart';
import 'package:lens/core/widgets/upload_progress_meter.dart';
import 'package:lens/features/auth/register_catalog.dart';

class RegisterScaffold extends StatelessWidget {
  const RegisterScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.step,
    required this.total,
    required this.child,
    required this.onContinue,
    this.busy = false,
    this.error,
    this.onBack,
    this.continueLabel,
    this.uploadProgress,
  });

  final String title;
  final String subtitle;
  final int step;
  final int total;
  final Widget child;
  final VoidCallback? onContinue;
  final bool busy;
  final String? error;
  final VoidCallback? onBack;
  final String? continueLabel;
  final double? uploadProgress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  IconButton(
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const Expanded(child: BrandHeader()),
                  const SupportHeaderButton(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: RegisterStepper(current: step, total: total),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      LensLocalizations.text(title),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      LensLocalizations.text(subtitle),
                      style: const TextStyle(
                        color: Color(0xFFB0ABA3),
                        fontSize: 14.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 22),
                    child,
                    if (error != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        LensLocalizations.text(error!),
                        style: const TextStyle(
                          color: Color(0xFFFF6B6B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: [
                  if (busy && uploadProgress != null)
                    UploadProgressMeter(progress: uploadProgress!),
                  SizedBox(
                height: 54,
                width: double.infinity,
                child: FilledButton(
                  onPressed: busy ? null : onContinue,
                  style: FilledButton.styleFrom(
                    backgroundColor: LensColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: LensColors.primary.withValues(
                      alpha: 0.5,
                    ),
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: busy
                      ? (uploadProgress != null
                            ? Text(
                                uploadPercentLabel(uploadProgress!),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ))
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              LensLocalizations.text(continueLabel ?? 'Continue'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 26,
                              ),
                            ),
                          ],
                        ),
                ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisterStepper extends StatelessWidget {
  const RegisterStepper({
    super.key,
    required this.current,
    required this.total,
  });

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < total; index++) ...[
          if (index > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: index <= current
                    ? LensColors.primary
                    : const Color(0xFF2A2A2E),
              ),
            ),
          _StepDot(
            number: index + 1,
            state: index < current
                ? _StepState.done
                : (index == current ? _StepState.active : _StepState.todo),
          ),
        ],
      ],
    );
  }
}

enum _StepState { todo, active, done }

class _StepDot extends StatelessWidget {
  const _StepDot({required this.number, required this.state});

  final int number;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final active = state != _StepState.todo;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? LensColors.primary : const Color(0xFF141210),
        shape: BoxShape.circle,
        border: Border.all(
          color: active ? LensColors.primary : const Color(0xFF2E2A26),
        ),
      ),
      child: state == _StepState.done
          ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
          : Text(
              '$number',
              style: TextStyle(
                color: active ? Colors.white : const Color(0xFF8E8B84),
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
    );
  }
}

class RegisterField extends StatelessWidget {
  const RegisterField({
    super.key,
    required this.controller,
    required this.hint,
    this.icon,
    this.secret = false,
    this.keyboard,
    this.suffix,
    this.maxLines = 1,
    this.maxLength,
    this.digitsOnly = false,
    this.borderColor,
  });

  final TextEditingController controller;
  final String hint;
  final IconData? icon;
  final bool secret;
  final TextInputType? keyboard;
  final Widget? suffix;
  final int maxLines;
  final int? maxLength;
  final bool digitsOnly;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: secret,
      keyboardType: keyboard,
      maxLines: maxLines,
      minLines: maxLines,
      maxLength: maxLength,
      inputFormatters: [if (digitsOnly) FilteringTextInputFormatter.digitsOnly],
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: LensLocalizations.text(hint),
        hintStyle: const TextStyle(
          color: Color(0xFF8E8B84),
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: icon == null
            ? null
            : Icon(icon, color: const Color(0xFF8E8B84)),
        suffixIcon: suffix,
        counterText: '',
        filled: true,
        fillColor: const Color(0xE6121214),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(maxLines > 1 ? 22 : 99),
          borderSide: BorderSide(color: borderColor ?? const Color(0xFF2A2A2E)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(maxLines > 1 ? 22 : 99),
          borderSide: BorderSide(color: borderColor ?? LensColors.primary),
        ),
      ),
    );
  }
}

class RegisterChoiceChips extends StatelessWidget {
  const RegisterChoiceChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.hint = 'Select',
  });

  final List<CatalogOption> options;
  final String? selected;
  final ValueChanged<String> onSelect;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return RegisterDropdown(
      value: selected,
      options: options,
      hint: hint,
      onChanged: (value) {
        if (value != null) {
          onSelect(value);
        }
      },
    );
  }
}

class RegisterMultiChips extends StatelessWidget {
  const RegisterMultiChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.hint = 'Select',
  });

  final List<CatalogOption> options;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;
  final String hint;

  String get _summary {
    final labels = options
        .where((item) => selected.contains(item.id))
        .map((item) => LensLocalizations.text(item.label))
        .toList();
    if (labels.isEmpty) {
      return '';
    }
    if (labels.length <= 2) {
      return labels.join(', ');
    }
    return '${labels.take(2).join(', ')} +${labels.length - 2}';
  }

  Future<void> _openPicker(BuildContext context) async {
    var draft = [...selected];
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141210),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final height = MediaQuery.sizeOf(context).height * 0.72;
            return SafeArea(
              child: SizedBox(
                height: height,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A3A3E),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              LensLocalizations.text(hint),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(sheetContext, draft),
                            child: Text(
                              LensLocalizations.text('Done'),
                              style: const TextStyle(
                                color: LensColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          LensLocalizations.text(
                            draft.isEmpty
                                ? 'Select one or more options'
                                : '${draft.length} selected',
                          ),
                          style: const TextStyle(
                            color: Color(0xFF8E8B84),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFF2A2A2E)),
                    Expanded(
                      child: ListView.builder(
                        itemCount: options.length,
                        itemBuilder: (context, index) {
                          final option = options[index];
                          final on = draft.contains(option.id);
                          return ListTile(
                            onTap: () {
                              setSheetState(() {
                                if (on) {
                                  draft = draft
                                      .where((id) => id != option.id)
                                      .toList();
                                } else {
                                  draft = [...draft, option.id];
                                }
                              });
                            },
                            title: Text(
                              LensLocalizations.text(option.label),
                              style: TextStyle(
                                color: on
                                    ? Colors.white
                                    : const Color(0xFFD0CBC3),
                                fontWeight: on
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            trailing: Icon(
                              on
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              color: on
                                  ? LensColors.primary
                                  : const Color(0xFF6F6C66),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (result != null) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openPicker(context),
        borderRadius: BorderRadius.circular(99),
        child: InputDecorator(
          decoration: InputDecoration(
            hintText: LensLocalizations.text(hint),
            hintStyle: const TextStyle(
              color: Color(0xFF8E8B84),
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: const Color(0xE6121214),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 16,
            ),
            suffixIcon: const Icon(
              Icons.expand_more_rounded,
              color: Color(0xFF8E8B84),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(99),
              borderSide: const BorderSide(color: Color(0xFF2A2A2E)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(99),
              borderSide: const BorderSide(color: LensColors.primary),
            ),
          ),
          child: Text(
            summary.isEmpty ? LensLocalizations.text(hint) : summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: summary.isEmpty ? const Color(0xFF8E8B84) : Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterTagField extends StatefulWidget {
  const RegisterTagField({
    super.key,
    required this.values,
    required this.onChanged,
    this.hint = 'Add and press enter',
  });

  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String hint;

  @override
  State<RegisterTagField> createState() => _RegisterTagFieldState();
}

class _RegisterTagFieldState extends State<RegisterTagField> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final value = _input.text.trim();
    if (value.isEmpty || widget.values.contains(value)) {
      return;
    }
    widget.onChanged([...widget.values, value]);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _input,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(
            hintText: LensLocalizations.text(widget.hint),
            hintStyle: const TextStyle(
              color: Color(0xFF8E8B84),
              fontWeight: FontWeight.w500,
            ),
            suffixIcon: IconButton(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded, color: LensColors.primary),
            ),
            filled: true,
            fillColor: const Color(0xE6121214),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(99),
              borderSide: const BorderSide(color: Color(0xFF2A2A2E)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(99),
              borderSide: const BorderSide(color: LensColors.primary),
            ),
          ),
        ),
        if (widget.values.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in widget.values)
                GestureDetector(
                  onTap: () => widget.onChanged(
                    widget.values.where((item) => item != value).toList(),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A120C),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: LensColors.primary),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value,
                          style: const TextStyle(
                            color: LensColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.close_rounded,
                          color: LensColors.primary,
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class RegisterGenderPicker extends StatelessWidget {
  const RegisterGenderPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text('Gender *'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _option('male', 'Man')),
            const SizedBox(width: 8),
            Expanded(child: _option('female', 'Woman')),
          ],
        ),
      ],
    );
  }

  Widget _option(String id, String label) {
    final selected = value == id;
    return Material(
      color: selected ? LensColors.primary : const Color(0xFF1A1A1A),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? LensColors.primary : const Color(0xFF3A3A3E),
        ),
      ),
      child: InkWell(
        key: Key('register-gender-$id'),
        customBorder: const StadiumBorder(),
        onTap: () => onChanged(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(
            LensLocalizations.text(label),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFFB0ABA3),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterDropdown extends StatelessWidget {
  const RegisterDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.hint,
    required this.onChanged,
  });

  final String? value;
  final List<CatalogOption> options;
  final String hint;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = options.any((item) => item.id == value) ? value : null;
    // Bottom-sheet picker stays reliable inside scroll views; native dropdowns often fail to open.
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: options.isEmpty
          ? null
          : () async {
              final picked = await showModalBottomSheet<String>(
                context: context,
                backgroundColor: const Color(0xFF141210),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                builder: (sheetContext) {
                  return SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 10),
                        Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3A3A3E),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              LensLocalizations.text(hint),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: options.length,
                            itemBuilder: (context, index) {
                              final option = options[index];
                              final active = option.id == selected;
                              return ListTile(
                                title: Text(
                                  LensLocalizations.text(option.label),
                                  style: TextStyle(
                                    color: active
                                        ? LensColors.primary
                                        : Colors.white,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                                trailing: active
                                    ? const Icon(
                                        Icons.check_rounded,
                                        color: LensColors.primary,
                                      )
                                    : null,
                                onTap: () =>
                                    Navigator.pop(sheetContext, option.id),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
              if (picked != null) {
                onChanged(picked);
              }
            },
      child: InputDecorator(
        decoration: InputDecoration(
          hintText: LensLocalizations.text(hint),
          hintStyle: const TextStyle(
            color: Color(0xFF8E8B84),
            fontWeight: FontWeight.w500,
          ),
          filled: true,
          fillColor: const Color(0xE6121214),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(99),
            borderSide: const BorderSide(color: Color(0xFF2A2A2E)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(99),
            borderSide: const BorderSide(color: LensColors.primary),
          ),
          suffixIcon: const Icon(
            Icons.expand_more_rounded,
            color: Color(0xFF8E8B84),
          ),
        ),
        child: Text(
          () {
            for (final option in options) {
              if (option.id == selected) {
                return option.label;
              }
            }
            return LensLocalizations.text(hint);
          }(),
          style: TextStyle(
            color: selected == null ? const Color(0xFF8E8B84) : Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class RegisterEmailVerify extends StatefulWidget {
  const RegisterEmailVerify({
    super.key,
    required this.email,
    required this.verified,
    required this.onVerified,
    this.onStatus,
    this.role = 'client',
  });

  final TextEditingController email;
  final bool verified;
  final void Function(String token) onVerified;
  final ValueChanged<String?>? onStatus;
  final String role;

  @override
  State<RegisterEmailVerify> createState() => _RegisterEmailVerifyState();
}

class _RegisterEmailVerifyState extends State<RegisterEmailVerify> {
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _hint;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String get _email => widget.email.text.trim();

  Future<void> _send() async {
    if (_email.isEmpty || !_email.contains('@')) {
      widget.onStatus?.call('Enter a valid email first.');
      return;
    }
    setState(() => _busy = true);
    widget.onStatus?.call(null);
    try {
      final payload = await SessionStore.instance.sendRegisterEmailCode(
        _email,
        role: widget.role,
      );
      if (!mounted) {
        return;
      }
      if (payload['offline'] == true) {
        widget.onVerified('offline');
        setState(() {
          _sent = true;
          _hint = 'Email verified.';
        });
        return;
      }
      setState(() {
        _sent = true;
        _code.clear();
        _hint = payload['message']?.toString() ??
            'We sent a 6-digit code to your email.';
      });
    } catch (error) {
      widget.onStatus?.call(
        error.toString().replaceFirst('Exception: ', '').replaceFirst('ApiException: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      widget.onStatus?.call('Enter the 6-digit code from your email.');
      return;
    }
    setState(() => _busy = true);
    widget.onStatus?.call(null);
    try {
      final token = await SessionStore.instance.verifyRegisterEmailCode(
        email: _email,
        code: code,
      );
      if (!mounted) {
        return;
      }
      widget.onVerified(token);
      setState(() => _hint = 'Email verified.');
    } catch (error) {
      widget.onStatus?.call(
        error.toString().replaceFirst('Exception: ', '').replaceFirst('ApiException: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.verified) {
      return Row(
        children: [
          const Icon(Icons.verified_rounded, color: Color(0xFF7DDE92), size: 20),
          const SizedBox(width: 8),
          Text(
            LensLocalizations.text('Email verified'),
            style: const TextStyle(
              color: Color(0xFF7DDE92),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48,
          width: double.infinity,
          child: OutlinedButton(
            key: const Key('register-email-verify'),
            onPressed: _busy ? null : _send,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: LensColors.primary),
              shape: const StadiumBorder(),
            ),
            child: _busy && !_sent
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(LensLocalizations.text(_sent ? 'Resend code' : 'Verify')),
          ),
        ),
        if (_sent) ...[
          const SizedBox(height: 12),
          RegisterField(
            controller: _code,
            hint: 'OTP code *',
            icon: Icons.pin_outlined,
            keyboard: TextInputType.number,
            digitsOnly: true,
            maxLength: 6,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: FilledButton(
              key: const Key('register-email-confirm'),
              onPressed: _busy ? null : _confirm,
              style: FilledButton.styleFrom(
                backgroundColor: LensColors.primary,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(LensLocalizations.text('Confirm code')),
            ),
          ),
        ],
        if (_hint != null) ...[
          const SizedBox(height: 8),
          Text(
            LensLocalizations.text(_hint!),
            style: const TextStyle(color: Color(0xFFB0ABA3), fontSize: 13),
          ),
        ],
      ],
    );
  }
}
