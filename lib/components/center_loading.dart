import 'package:material_ui/material_ui.dart';

class CenterLoading extends StatelessWidget {
  const CenterLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(elevation: 0, toolbarHeight: 40),
      body: const Center(child: CircularProgressIndicator.adaptive()),
    );
  }
}
