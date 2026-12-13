import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../admin_screens.dart';
import '../../app_screens.dart' show EventLogPage, ProfilePage;
import '../../models/user_profile.dart';
import '../../qr_generator_screens.dart';
import 'windows_dashboard_page.dart';

class WindowsShell extends StatefulWidget {
  const WindowsShell({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<WindowsShell> createState() => _WindowsShellState();
}

class _WindowsShellState extends State<WindowsShell> {
  String _section = 'Door Management';
  bool _doorManagementExpanded = true;

  void _select(String section) {
    setState(() => _section = section);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5FB),
      body: Row(
        children: [
          _WindowsSidebar(
            selected: _section,
            doorManagementExpanded: _doorManagementExpanded,
            onToggleDoorManagement: () => setState(() {
              _doorManagementExpanded = !_doorManagementExpanded;
            }),
            onSelect: _select,
            onLogout: () async {
              await FirebaseAuth.instance.signOut();
            },
          ),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_section) {
      case 'Live Monitor':
        return _LiveMonitorWindow(profile: widget.profile, onNavigate: _select);
      case 'Manage Doors':
      case 'Door Management':
        return AdminPage(
          key: ValueKey(_section),
          windowsPcAdmin:
              widget.profile.role.trim().toLowerCase() == 'pc_admin',
        );
      case 'QR Generator':
        return QrGeneratorPage(
          onClose: () => _select('Door Management'),
          windowsPcAdmin:
              widget.profile.role.trim().toLowerCase() == 'pc_admin',
        );
      case 'Event Log':
        return EventLogPage(profile: widget.profile);
      case 'Export Excel':
        return EventLogPage(profile: widget.profile);
      case 'Profile':
        return ProfilePage(profile: widget.profile);
      default:
        return AdminPage(
          windowsPcAdmin:
              widget.profile.role.trim().toLowerCase() == 'pc_admin',
        );
    }
  }
}

class _WindowsSidebar extends StatelessWidget {
  const _WindowsSidebar({
    required this.selected,
    required this.doorManagementExpanded,
    required this.onToggleDoorManagement,
    required this.onSelect,
    required this.onLogout,
  });

  final String selected;
  final bool doorManagementExpanded;
  final VoidCallback onToggleDoorManagement;
  final ValueChanged<String> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      color: const Color(0xFF1F3768),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded, color: Colors.white, size: 40),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SSC DoorGuard',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Secure • Monitor • Control',
                          style: TextStyle(
                            color: Color(0xFFC7D2EA),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  _SidebarItem(
                    icon: Icons.desktop_windows_rounded,
                    label: 'Live Monitor',
                    selected: selected == 'Live Monitor',
                    onTap: () => onSelect('Live Monitor'),
                  ),
                  _SidebarExpandable(
                    icon: Icons.door_front_door_outlined,
                    label: 'Door Management',
                    expanded: doorManagementExpanded,
                    selected:
                        selected == 'Door Management' ||
                        const {
                          'Manage Doors',
                          'QR Generator',
                        }.contains(selected),
                    onToggle: onToggleDoorManagement,
                    children: const ['Manage Doors', 'QR Generator'],
                    onSelect: onSelect,
                  ),
                  _SidebarItem(
                    icon: Icons.history_rounded,
                    label: 'Event Log',
                    selected: selected == 'Event Log',
                    onTap: () => onSelect('Event Log'),
                  ),
                  _SidebarItem(
                    icon: Icons.download_rounded,
                    label: 'Export Excel',
                    selected: selected == 'Export Excel',
                    onTap: () => onSelect('Export Excel'),
                  ),
                  _SidebarItem(
                    icon: Icons.person_outline_rounded,
                    label: 'Profile',
                    selected: selected == 'Profile',
                    onTap: () => onSelect('Profile'),
                  ),
                ],
              ),
            ),
            _SidebarItem(
              icon: Icons.logout_rounded,
              label: 'Logout',
              selected: false,
              onTap: onLogout,
              danger: true,
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Center(
                child: Text(
                  'v1.0.3',
                  style: TextStyle(color: Color(0xFFB9C8E2), fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? const Color(0xFFFFCDD2)
        : (selected ? Colors.white : const Color(0xFFD6E0F4));
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: selected ? const Color(0xFF2867DC) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarExpandable extends StatelessWidget {
  const _SidebarExpandable({
    required this.icon,
    required this.label,
    required this.expanded,
    required this.selected,
    required this.onToggle,
    required this.children,
    required this.onSelect,
  });

  final IconData icon;
  final String label;
  final bool expanded;
  final bool selected;
  final VoidCallback onToggle;
  final List<String> children;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: selected ? const Color(0xFF2867DC) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onToggle,
              child: SizedBox(
                height: 42,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        color: selected
                            ? Colors.white
                            : const Color(0xFFD6E0F4),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFD6E0F4),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: selected
                            ? Colors.white
                            : const Color(0xFFD6E0F4),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Column(
                children: [
                  for (final child in children)
                    TextButton(
                      onPressed: () => onSelect(child),
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(34),
                        alignment: Alignment.centerLeft,
                        foregroundColor: const Color(0xFFD6E0F4),
                      ),
                      child: Text(
                        child,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LiveMonitorWindow extends StatelessWidget {
  const _LiveMonitorWindow({required this.profile, required this.onNavigate});
  final UserProfile profile;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return WindowsDashboardPage(profile: profile, onNavigate: onNavigate);
  }
}
