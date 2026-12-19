import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_rounds/all_rounds_content.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_rounds/all_rounds_header_row.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:material_ui/material_ui.dart';

class AllRounds extends StatelessWidget {
  final List<String> dst;
  final bool initiallyExpanded;
  const AllRounds({
    super.key,
    required this.dst,
    this.initiallyExpanded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        maintainState: false,
        initiallyExpanded: initiallyExpanded,
        title: const ListHeader(text: 'All Rounds'),
        childrenPadding: const EdgeInsets.symmetric(
          horizontal: 8.0,
          vertical: 4.0,
        ),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AllRoundsHeaderRow(),
              const SizedBox(height: 4),
              AllRoundsContent(dst: dst),
            ],
          ),
        ],
      ),
    );
  }
}
