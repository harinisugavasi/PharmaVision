import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pharma_vision_app/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../theme/app_theme.dart';
import '../../core/ai_service.dart';

class MainLayout extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainLayout({
    super.key,
    required this.navigationShell,
  });

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  final ImagePicker _picker = ImagePicker();
  final AIService _aiService = AIService();

  Future<void> _processImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image == null) return;

      if (!mounted) return;

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Text('Reading your medicine...'),
            ],
          ),
        ),
      );

      final extractedData = await _aiService.extractMedicineInfo(File(image.path));
      
      if (!mounted) return;
      // Close loading dialog
      Navigator.of(context, rootNavigator: true).pop();

      // Navigate to MedicineAddScreen with extracted data
      context.push('/medicine_add', extra: extractedData);

    } catch (e) {
      if (!mounted) return;
      // Close loading dialog
      Navigator.of(context, rootNavigator: true).pop();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to process image: $e')),
      );
    }
  }

  void _showAddMedicineOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: AppTheme.primary),
                title: const Text('Scan / Take Photo'),
                onTap: () {
                  Navigator.pop(context);
                  _processImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: AppTheme.primary),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(context);
                  _processImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit, color: AppTheme.primary),
                title: const Text('Add Manually'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/medicine_add');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _goBranch(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    // We have 3 real branches: home(0), medicines(1), notifications(2)
    // Bottom nav has 5 items: Home(0) | +(1, phantom) | Medicines(2) | Notifications(3)
    // Branch index maps: 0->0, 1->2, 2->3
    int currentIndex = widget.navigationShell.currentIndex;
    // Map branch index to nav bar index (skip the phantom + at position 1)
    int bottomNavIndex;
    if (currentIndex == 0) bottomNavIndex = 0;
    else if (currentIndex == 1) bottomNavIndex = 2;
    else bottomNavIndex = 3;

    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: bottomNavIndex,
          onTap: (index) {
            if (index == 1) {
              // The + button was tapped
              _showAddMedicineOptions(context);
            } else {
              // Map nav index back to branch index
              int branchIndex;
              if (index == 0) branchIndex = 0;
              else if (index == 2) branchIndex = 1;
              else branchIndex = 2; // index == 3 -> notifications branch
              _goBranch(branchIndex);
            }
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppTheme.primary,
          unselectedItemColor: Colors.black87,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: Colors.black87),
          elevation: 0,
          items: [
            BottomNavigationBarItem(
              icon: const Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.home_filled),
              ),
              label: AppLocalizations.of(context)!.navHome,
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: const EdgeInsets.only(bottom: 4.0),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 20),
                ),
              ),
              label: AppLocalizations.of(context)!.navAdd,
            ),
            BottomNavigationBarItem(
              icon: const Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.medication_outlined),
              ),
              label: AppLocalizations.of(context)!.navMedicines,
            ),
            BottomNavigationBarItem(
              icon: const Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.notifications_outlined),
              ),
              label: 'Notifications',
            ),
          ],
        ),
      ),
    );
  }
}
