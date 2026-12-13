import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_screen.dart';
import 'package:flutter/material.dart';

class TdToolsEntrance extends StatelessWidget {
  const TdToolsEntrance({super.key});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TdToolsScreen()),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [Icon(Icons.admin_panel_settings), Text('TD')],
      ),
    );
  }
}
