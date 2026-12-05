import 'dart:math' show min;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/admin_premium.dart';

/// Admin → Students → Student Photo.
///
/// Lets the admin pick a photo per student, uploads it to the
/// `student-photos` storage bucket (`{student-id}/profile-photo.ext`),
/// and saves the path in the existing `students.photo_url` column —
/// the single source of truth every avatar in the app reads.
class StdPhoto extends StatefulWidget {
  const StdPhoto({super.key});

  @override
  State<StdPhoto> createState() => _StdPhotoState();
}

class _StdPhotoState extends State<StdPhoto>
    with SingleTickerProviderStateMixin {
  final _client = Supabase.instance.client;
  late TabController _tabController;
  final _searchController = TextEditingController();

  static const _bucket = 'student-photos';
  static const _allowedExts = {'jpg', 'jpeg', 'png', 'webp'};

  List<Map<String, dynamic>> _allStudents = [];
  String _searchQuery = '';
  bool _isLoading = true;
  String? _busyStudentId;
  final Set<String> _brokenPaths = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchStudents();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchStudents() async {
    setState(() => _isLoading = true);
    try {
      final data = await _client
          .from('students')
          .select('id, full_name, section, photo_url')
          .order('full_name');
      if (mounted) {
        setState(() {
          _allStudents = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
          _brokenPaths.clear();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _prettySection(String section) {
    if (section == 'sub-junior') return 'Sub Junior';
    if (section.isEmpty) return section;
    return section[0].toUpperCase() + section.substring(1);
  }

  String _photoPath(Map<String, dynamic> s) =>
      (s['photo_url'] ?? '').toString().trim();

  String _publicUrl(String path) =>
      _client.storage.from(_bucket).getPublicUrl(path);

  String _mime(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  /// Center-square crops and downsizes to a small 512px avatar JPG,
  /// so uploads stay tiny and avatars look uniform.
  Uint8List? _makeAvatar(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final side = min(decoded.width, decoded.height);
    final cropped = img.copyCrop(
      decoded,
      x: (decoded.width - side) ~/ 2,
      y: (decoded.height - side) ~/ 2,
      width: side,
      height: side,
    );
    final resized = img.copyResize(cropped, width: 512, height: 512);
    return img.encodeJpg(resized, quality: 85);
  }

  List<Map<String, dynamic>> _visibleFor(String section) {
    final q = _searchQuery.toLowerCase();
    return _allStudents.where((s) {
      if (s['section'] != section) return false;
      if (q.isEmpty) return true;
      return (s['full_name'] ?? '').toString().toLowerCase().contains(q);
    }).toList();
  }

  void _snack(String message, Color color) {
    adminSnack(context, message, color);
  }

  /// Mobile (Android/iOS) → photo gallery.
  /// Web/desktop → file explorer.
  bool get _useGallery =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Step 1: pick an image file, then show preview + Upload/Cancel.
  Future<void> _pickPhoto(Map<String, dynamic> s) async {
    String ext;
    late Uint8List pickedBytes;
    try {
      if (_useGallery) {
        final XFile? image = await ImagePicker()
            .pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (image == null) return; // user canceled
        ext = image.name.split('.').last.toLowerCase();
        pickedBytes = await image.readAsBytes();
      } else {
        // pickFiles (plural): implemented on every platform incl. web.
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
        );
        if (files.isEmpty) return; // user canceled
        final file = files.first;
        final parts = file.name.split('.');
        ext = (parts.length > 1 ? parts.last : '').toLowerCase();
        pickedBytes = await file.readAsBytes();
      }
    } catch (e) {
      _snack('Could not open picker: $e', Canaan.danger);
      return;
    }

    final rawBytes = pickedBytes;
    if (!_allowedExts.contains(ext)) {
      _snack('Please choose a JPG, PNG or WEBP image.', Canaan.warning);
      return;
    }
    if (rawBytes.isEmpty) {
      _snack('Could not read the selected image.', Canaan.danger);
      return;
    }
    // Auto-crop to a small square avatar (512px JPG).
    Uint8List bytes;
    try {
      final avatar = _makeAvatar(rawBytes);
      if (avatar == null) {
        _snack('This file is not a readable image.', Canaan.danger);
        return;
      }
      bytes = avatar;
    } catch (e) {
      _snack('Could not process the selected image.', Canaan.danger);
      return;
    }
    if (!mounted) return;
    _previewDialog(s, bytes, 'jpg');
  }

  void _previewDialog(
      Map<String, dynamic> s, Uint8List bytes, String ext) {
    final name = (s['full_name'] ?? '').toString();
    bool uploading = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          title: Text('Upload Photo',
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700, fontSize: 17)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Fixed-size box: unbounded width here caused
              // "Cannot hit test a render box with no size".
              SizedBox(
                width: 220,
                height: 220,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.memory(bytes, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 12),
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: uploading ? null : () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style:
                      GoogleFonts.poppins(color: Canaan.muted)),
            ),
            ElevatedButton(
              onPressed: uploading
                  ? null
                  : () async {
                      setDialogState(() => uploading = true);
                      final ok = await _uploadPhoto(s, bytes, ext);
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      if (ok && mounted) {
                        _snack('Profile photo updated.',
                            Canaan.teal);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.royal,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: uploading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Text('Upload Photo',
                      style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  /// Step 2: upload to `student-photos/{id}/profile-photo.ext`
  /// and save the path in `students.photo_url`.
  Future<bool> _uploadPhoto(
      Map<String, dynamic> s, Uint8List bytes, String ext) async {
    final studentId = s['id'].toString();
    final oldPath = _photoPath(s);
    final newPath = '$studentId/profile-photo.$ext';
    setState(() => _busyStudentId = studentId);
    try {
      await _client.storage.from(_bucket).uploadBinary(
            newPath,
            bytes,
            fileOptions:
                FileOptions(contentType: _mime(ext), upsert: true),
          );
      // Remove the previous file when the path changed (e.g. jpg → png).
      if (oldPath.isNotEmpty && oldPath != newPath) {
        try {
          await _client.storage.from(_bucket).remove([oldPath]);
        } catch (_) {}
      }
      await _client
          .from('students')
          .update({'photo_url': newPath}).eq('id', studentId);
      await _fetchStudents();
      return true;
    } catch (e) {
      _snack(
          'Upload failed: $e (check the student-photos bucket policies)',
          Canaan.danger);
      return false;
    } finally {
      if (mounted) setState(() => _busyStudentId = null);
    }
  }

  void _confirmRemove(Map<String, dynamic> s) async {
    final yes = await showAdminConfirm(
      context,
      title: 'Remove Profile Photo?',
      message: "Are you sure you want to remove this student's profile photo?",
      confirmLabel: 'Remove Photo',
      danger: true,
    );
    if (yes != true) return;
    await _removePhoto(s, (s['full_name'] ?? '').toString());
  }

  Future<void> _removePhoto(Map<String, dynamic> s, String name) async {
    final studentId = s['id'].toString();
    final path = _photoPath(s);
    setState(() => _busyStudentId = studentId);
    try {
      await _client
          .from('students')
          .update({'photo_url': null}).eq('id', studentId);
      if (path.isNotEmpty) {
        try {
          await _client.storage.from(_bucket).remove([path]);
        } catch (_) {}
      }
      await _fetchStudents();
      _snack('Photo removed. Showing initials again.', Canaan.teal);
    } catch (e) {
      _snack('Could not remove photo. Please try again.', Canaan.danger);
    } finally {
      if (mounted) setState(() => _busyStudentId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Canaan.bg,
      appBar: adminAppBar(
        'Student Photos',
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: const [
            Tab(text: 'Sub Junior'),
            Tab(text: 'Junior'),
            Tab(text: 'Senior'),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: AdminHeader(
              icon: Icons.photo_library_rounded,
              title: 'Student Photos',
              subtitle: 'Manage profile photos for students.',
              accent: Canaan.royal,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: AdminSearchBar(
              controller: _searchController,
              hint: 'Search student',
              onChanged: (v) => setState(() => _searchQuery = v),
              onClear: _searchQuery.isNotEmpty
                  ? () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    }
                  : null,
            ),
          ),
          Expanded(
            child: _isLoading
                ? const AdminLoading()
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _photoGrid('sub-junior'),
                      _photoGrid('junior'),
                      _photoGrid('senior'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _photoGrid(String section) {
    final items = _visibleFor(section);
    if (items.isEmpty) {
      return const SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: AdminEmpty(
          icon: Icons.photo_library_outlined,
          title: 'No students found in this section.',
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 262,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => _photoCard(items[i]),
    );
  }

  Widget _photoCard(Map<String, dynamic> s) {
    final studentId = s['id'].toString();
    final name = (s['full_name'] ?? '').toString();
    final path = _photoPath(s);
    final hasPhoto = path.isNotEmpty;
    final photoBroken = _brokenPaths.contains(path);
    final showPhoto = hasPhoto && !photoBroken;
    final busy = _busyStudentId == studentId;
    final photoUrl = showPhoto ? _publicUrl(path) : '';
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                // Broken image (saved path won't load, e.g. bucket not
                // public): tap the avatar to retry loading it — useful
                // right after fixing bucket policies, no refresh needed.
                onTap: (hasPhoto && photoBroken)
                    ? () => setState(() {
                          _brokenPaths.remove(path);
                        })
                    : null,
                child: PersonAvatar(
                  name: name,
                  photoUrl: photoUrl,
                  radius: 38,
                  color: Canaan.royal,
                  onError: () {
                    setState(() {
                      _brokenPaths.add(path);
                    });
                  },
                ),
              ),
              if (hasPhoto && photoBroken)
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      color: Canaan.warning,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.refresh_rounded,
                        color: Colors.white, size: 14),
                  ),
                ),
              if (hasPhoto)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onTap: busy ? null : () => _confirmRemove(s),
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(
                        color: Canaan.danger,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded,
                          color: Colors.white, size: 14),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Canaan.semi(14)),
          const SizedBox(height: 2),
          Text(_prettySection((s['section'] ?? '').toString()),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Canaan.meta(12)),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: ElevatedButton(
              onPressed: busy ? null : () => _pickPhoto(s),
              style: ElevatedButton.styleFrom(
                backgroundColor: Canaan.royal,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    Canaan.royal.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                elevation: 0,
                padding: EdgeInsets.zero,
              ),
              child: busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Text(hasPhoto ? 'Change Photo' : 'Choose Photo',
                      style: GoogleFonts.poppins(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
