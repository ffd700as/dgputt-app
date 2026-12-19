import 'package:material_ui/material_ui.dart';

class LeagueLoading extends StatelessWidget {
  const LeagueLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: const Center(child: CircularProgressIndicator.adaptive()),
    );
  }
}
