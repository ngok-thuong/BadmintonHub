// App-bar avatar that opens /me: the signed-in user's initials, the CANON "TK" in the signed-out preview.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../auth/data/auth_providers.dart' show authControllerProvider;
import '../../data/session_api.dart' show signedInProvider;
import '../../data/session_models.dart' show initialsOf;

/// Initials for "me": from the account name when signed in (never the sample player).
final meInitialsProvider = Provider<String>((ref) {
  if (!ref.watch(signedInProvider)) return 'TK';
  final name = ref.watch(authControllerProvider.select((s) => s.user?.fullName)) ?? '';
  return name.trim().isEmpty ? '' : initialsOf(name);
});

class MeAvatarButton extends ConsumerWidget {
  const MeAvatarButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => GestureDetector(
    onTap: () => context.go('/me'),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: RallyAvatar(initials: ref.watch(meInitialsProvider), me: true, size: AvatarSize.sm),
    ),
  );
}
