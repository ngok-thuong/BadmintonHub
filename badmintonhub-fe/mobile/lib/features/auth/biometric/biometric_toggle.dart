// Settings → Bảo mật: "Mở khoá bằng <label>" (F01 UC-01-09). Disabled with the reason when the device is
// unsupported / not enrolled / weak-only; re-checked when the app comes back from system settings.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_providers.dart';
import 'biometric_capability.dart';
import 'biometric_providers.dart';
import 'biometric_ui.dart';

class BiometricToggleRow extends ConsumerStatefulWidget {
  const BiometricToggleRow({super.key});
  @override
  ConsumerState<BiometricToggleRow> createState() => _BiometricToggleRowState();
}

class _BiometricToggleRowState extends ConsumerState<BiometricToggleRow> with WidgetsBindingObserver {
  BiometricStatus? _status;
  bool _enabled = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(); // enrolled later in system settings
  }

  Future<void> _load() async {
    final ctrl = ref.read(authControllerProvider.notifier);
    final st = await ref.read(biometricServiceProvider).status().catchError((_) => BiometricStatus.unsupported);
    if (!mounted) return; // left the screen while the platform answered
    final on = await ctrl.biometricEnabled();
    if (mounted) {
      setState(() {
        _status = st;
        _enabled = on;
      });
    }
  }

  Future<void> _set(bool on) async {
    final st = _status;
    if (_busy || st == null || (on && !st.available)) return;
    final l = context.l10n;
    final label = biometricLabel(context, st.kind);
    final ctrl = ref.read(authControllerProvider.notifier);
    setState(() => _busy = true);
    try {
      if (on) {
        final r = await ctrl.enableBiometric(enableTexts(context));
        if (!mounted) return;
        switch (r) {
          case BiometricPromptResult.success:
            HapticFeedback.lightImpact();
            setState(() => _enabled = true);
            showRallyToast(context, l.bioEnabledToast(label), icon: biometricIcon(st.kind));
          case BiometricPromptResult.cancelled:
            break; // stay off, no error
          case BiometricPromptResult.temporaryLockout || BiometricPromptResult.permanentLockout:
            showRallyToast(context, r == BiometricPromptResult.temporaryLockout ? l.bioTempLockout : l.bioPermLockout, icon: Symbols.lock_clock_rounded);
          default:
            showRallyToast(context, l.bioEnableFailed, icon: Symbols.error_rounded);
        }
      } else {
        await ctrl.disableBiometric();
        if (!mounted) return;
        setState(() => _enabled = false);
        showRallyToast(context, l.bioDisabledToast(label), icon: Symbols.lock_open_rounded);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final st = _status;
    final kind = st?.kind ?? BiometricKind.generic;
    final reason = st == null ? null : unavailableReason(context, st.availability);
    final usable = st != null && st.available;
    return InkWell(
      key: const Key('biometric_toggle_row'),
      onTap: usable ? () => _set(!_enabled) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            IconTile(icon: biometricIcon(kind), bg: AppColors.court100, fg: AppColors.court600, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.bioUnlockWith(biometricLabel(context, kind)),
                    style: AppText.bodyStrong.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: usable ? null : AppColors.muted),
                  ),
                  Text(reason ?? l.bioToggleSub, key: const Key('biometric_toggle_sub'), style: AppText.small),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RallyToggle(key: const Key('biometric_toggle'), value: _enabled && usable, onChanged: usable && !_busy ? _set : null),
          ],
        ),
      ),
    );
  }
}
