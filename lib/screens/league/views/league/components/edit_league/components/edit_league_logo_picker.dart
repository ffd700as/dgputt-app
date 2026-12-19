import 'dart:io';

import 'package:dgputt/design_system/app_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

typedef OnImagePicked = void Function(File? imageFile);

class LeagueLogoPicker extends StatefulWidget {
  final String? currentImagePath;
  final OnImagePicked onImagePicked;

  const LeagueLogoPicker({
    super.key,
    this.currentImagePath,
    required this.onImagePicked,
  });

  @override
  State<LeagueLogoPicker> createState() => _LeagueLogoPickerState();
}

class _LeagueLogoPickerState extends State<LeagueLogoPicker> {
  File? _pickedImageFile;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickLogoImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
    );
    if (pickedFile != null) {
      setState(() {
        _pickedImageFile = File(pickedFile.path);
      });
      widget.onImagePicked(_pickedImageFile);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget displayImage;

    if (_pickedImageFile != null) {
      displayImage = Image.file(
        _pickedImageFile!,
        width: 69,
        height: 69,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.error);
        },
      );
    } else if (widget.currentImagePath != null &&
        widget.currentImagePath!.isNotEmpty) {
      displayImage = Image.network(
        widget.currentImagePath!,
        width: 69,
        height: 69,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.error);
        },
      );
    } else {
      displayImage = Image.asset('assets/images/dgp_logo.png', height: 69);
    }

    return Container(
      // Same outline as the text fields in the edit league form.
      decoration: BoxDecoration(
        color: context.appColors.surface,
        border: Border.all(
          color: context.appColors.textPrimary.withValues(alpha: 0.2),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(50),
              child: displayImage,
            ),
            AppButton.outlined(
              icon: Icons.image,
              label: 'Pick Image',
              onPressed: _pickLogoImage,
            ),
          ],
        ),
      ),
    );
  }
}
