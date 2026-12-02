import 'admin_config.dart';
import 'admin_screens.dart';
import 'app_theme.dart';
import 'door_screens.dart';
import 'reusable_widgets.dart';
import 'user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isAdmin = AdminConfig.isAdminUid(uid);
    final pages = <Widget>[
      HomePage(profile: widget.profile),
      EventLogPage(profile: widget.profile),
      const QrScannerPage(),
      ProfilePage(profile: widget.profile),
      if (isAdmin) const AdminPage(),
    ];

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'HOME',
      ),
      const NavigationDestination(
        icon: Icon(Icons.event_note_outlined),
        selectedIcon: Icon(Icons.event_note_rounded),
        label: 'EVENT LOG',
      ),
      const NavigationDestination(
        icon: Icon(Icons.qr_code_scanner_rounded),
        label: 'SCAN QR',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'PROFILE',
      ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'ADMIN',
        ),
    ];

    return Scaffold(
      body: SafeArea(child: IndexedStack(index: _index, children: pages)),
      bottomNavigationBar: NavigationBar(
        height: 72,
        selectedIndex: _index,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.navy.withValues(alpha: 0.10),
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: destinations,
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [AppColors.navyDark, AppColors.navy]),
            ),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('SSC DOOR OPENING / CLOSING', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                const SizedBox(height: 10),
                Text('Welcome, ${profile.name.isEmpty ? 'User' : profile.name}', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text('${profile.role.toUpperCase()}  •  ${profile.badge.isEmpty ? 'Badge not set' : profile.badge}', style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _CategoryCard(title: 'MALL', subtitle: 'Mall opened doors', icon: Icons.storefront_rounded, color: AppColors.blue, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DoorCollectionPage(category: 'MALL', profile: profile)))),
              const SizedBox(height: 12),
              _CategoryCard(title: 'HYPER', subtitle: 'Hypermarket opened doors', icon: Icons.local_mall_rounded, color: AppColors.opened, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DoorCollectionPage(category: 'HYPER', profile: profile)))),
              const SizedBox(height: 20),
              const SectionHeader(title: 'OPERATIONS'),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _QuickStat(icon: Icons.lock_open_rounded, label: 'Opened', streamStatus: 'opened')),
                const SizedBox(width: 12),
                Expanded(child: _QuickStat(icon: Icons.lock_rounded, label: 'Closed', streamStatus: 'closed')),
              ]),
            ]),
          ),
        ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.title, required this.subtitle, required this.icon, required this.color, required this.onTap});
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Container(width: 58, height: 58, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: color, size: 30)),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: AppColors.muted))])),
            const Icon(Icons.arrow_forward_rounded, color: AppColors.navy),
          ]),
        ),
      ),
    );
  }
}

class _QuickStat extends StatelessWidget {
  const _QuickStat({required this.icon, required this.label, required this.streamStatus});
  final IconData icon;
  final String label;
  final String streamStatus;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('doors').where('status', isEqualTo: streamStatus).snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.hasData ? snapshot.data!.docs.length : 0;
        final color = streamStatus == 'opened' ? AppColors.opened : AppColors.closed;
        return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color), const SizedBox(height: 12), Text('$count', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)), Text(label, style: const TextStyle(color: AppColors.muted))])));
      },
    );
  }
}

class EventLogPage extends StatelessWidget {
  const EventLogPage({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection('door_history')
        .orderBy('timestamp', descending: true);

    return Scaffold(
      appBar: AppBar(title: const Text('Event Log')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return EmptyState(icon: Icons.cloud_off_outlined, title: 'Unable to load event log', message: snapshot.error.toString());
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const EmptyState(icon: Icons.event_note_outlined, title: 'No events', message: 'Door status changes will appear here.');

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final status = data['new_status'] as String? ?? '';
              final timestamp = data['timestamp'];
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Column(children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: status == 'opened' ? AppColors.opened : AppColors.closed, shape: BoxShape.circle)), if (index != docs.length - 1) Container(width: 2, height: 88, color: AppColors.border)]),
                const SizedBox(width: 14),
                Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Text(data['qr_id'] as String? ?? 'Door', style: const TextStyle(fontWeight: FontWeight.w900))), StatusBadge(status: status, compact: true)]), const SizedBox(height: 8), Text('${data['previous_status']} → ${data['new_status']}', style: const TextStyle(color: AppColors.muted)), const SizedBox(height: 6), Text('${data['user_name'] ?? ''} • ${data['user_badge'] ?? ''}', style: const TextStyle(fontSize: 12)), if (timestamp is Timestamp) ...[const SizedBox(height: 6), Text(_format(timestamp.toDate()), style: const TextStyle(fontSize: 12, color: AppColors.muted))]]))))
              ]);
            },
          );
        },
      ),
    );
  }

  String _format(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}  $hour:$minute';
  }
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _processing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleQr(String qrId) async {
    if (_processing) return;
    setState(() => _processing = true);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) throw Exception('Authentication required');

        final doorRef = FirebaseFirestore.instance.collection('doors').doc(qrId);
        final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
        final historyRef = FirebaseFirestore.instance.collection('door_history').doc();

        final doorSnapshot = await transaction.get(doorRef);
        final userSnapshot = await transaction.get(userRef);
        if (!doorSnapshot.exists || !userSnapshot.exists) throw Exception('Door or profile not found');

        final door = doorSnapshot.data()!;
        final profile = userSnapshot.data()!;
        final previous = door['status'] as String?;
        if (profile['active'] != true) {
          throw Exception('User is not authorized');
        }
        if (door['active'] != true) throw Exception('Door is inactive');
        if (door['qr_id'] != qrId) throw Exception('QR ID mismatch');

        final newStatus = previous == 'closed' ? 'opened' : previous == 'opened' ? 'closed' : null;
        if (newStatus == null) throw Exception('Invalid current door status');

        transaction.update(doorRef, {'status': newStatus, 'last_history_id': historyRef.id});
        transaction.set(historyRef, {
          'door_id': door['door_id'],
          'qr_id': door['qr_id'],
          'user_uid': user.uid,
          'user_name': profile['name'] ?? '',
          'user_badge': profile['badge'] ?? '',
          'previous_status': previous,
          'new_status': newStatus,
          'timestamp': FieldValue.serverTimestamp(),
        });
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Door status updated successfully')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              final code = capture.barcodes.firstOrNull;
              final value = code?.rawValue;
              if (value != null && value.isNotEmpty) {
                _handleQr(value);
              }
            },
          ),
          Container(color: Colors.black.withValues(alpha: 0.24)),
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.opened, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'SCAN DOOR QR',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Card(
              color: Colors.white.withValues(alpha: 0.94),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _processing
                      ? 'Updating door status...'
                      : 'Align the QR code inside the frame',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.navy,
                    child: Text(
                      profile.name.isEmpty
                          ? 'U'
                          : profile.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    profile.name.isEmpty ? 'User' : profile.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user?.email ?? '',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                _ProfileRow(
                  label: 'Badge',
                  value: profile.badge.isEmpty ? '—' : profile.badge,
                ),
                const Divider(height: 1),
                _ProfileRow(
                  label: 'Status',
                  value: profile.active ? 'Active' : 'Inactive',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: Color(0xFFF1C4C0)),
            ),
          ),
          const SizedBox(height: 16),
          if (AdminConfig.isAdminUid(user?.uid ?? ''))
            FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminPage()),
                );
              },
              icon: const Icon(Icons.admin_panel_settings_rounded),
              label: const Text('Admin Mode'),
            ),
          if (AdminConfig.isAdminUid(user?.uid ?? ''))
            const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), child: Row(children: [Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted))), Text(value, style: const TextStyle(fontWeight: FontWeight.w800))]));
  }
}
