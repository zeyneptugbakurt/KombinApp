import 'package:material_ui/material_ui.dart';

import '../../services/follow_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/user_avatar.dart';
import 'profile_screen.dart';

/// Takipçiler / Takip edilenler listesini açar.
void openFollowList(
  BuildContext context,
  String uid,
  String username, {
  required bool followers,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => FollowListScreen(
        uid: uid,
        username: username,
        startWithFollowers: followers,
      ),
    ),
  );
}

class FollowListScreen extends StatelessWidget {
  final String uid;
  final String username;
  final bool startWithFollowers;
  const FollowListScreen({
    super.key,
    required this.uid,
    required this.username,
    this.startWithFollowers = true,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: startWithFollowers ? 0 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text('@$username'),
          bottom: const PillTabBar(
            tabs: [
              Tab(text: 'Takipçiler'),
              Tab(text: 'Takip'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _PeopleList(uid: uid, followers: true),
            _PeopleList(uid: uid, followers: false),
          ],
        ),
      ),
    );
  }
}

class _PeopleList extends StatelessWidget {
  final String uid;
  final bool followers;
  const _PeopleList({required this.uid, required this.followers});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<(String, String)>>(
      stream: FollowService().people(uid, followers: followers),
      builder: (context, s) {
        if (s.hasError) return Center(child: Text('Hata: ${s.error}'));
        if (!s.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = s.data!;
        if (list.isEmpty) {
          return Center(
            child: Text(
              followers ? 'Henüz takipçi yok.' : 'Henüz kimse takip edilmiyor.',
              style: const TextStyle(color: AppColors.muted),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final (id, name) = list[i];
            return Container(
              decoration: AppDeco.card(r: 20),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                leading: UserAvatar(uid: id, name: name, radius: 20),
                title: Text(
                  '@$name',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.muted,
                ),
                onTap: () => openProfile(context, id, name),
              ),
            );
          },
        );
      },
    );
  }
}
