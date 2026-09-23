import 'dart:io';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
// الحزم الجديدة لاختيار الملفات وعرض الـ PDF
import 'package:file_picker/file_picker.dart';
import '../widgets/document_viewer_screen.dart';

class EditBusinessProfileScreen extends StatefulWidget {
  const EditBusinessProfileScreen({super.key});

  @override
  State<EditBusinessProfileScreen> createState() =>
      _EditBusinessProfileScreenState();
}

class _EditBusinessProfileScreenState extends State<EditBusinessProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _managerNameController = TextEditingController();
  final TextEditingController _managerPhoneController = TextEditingController();
  final TextEditingController _workersController = TextEditingController();
  final TextEditingController _capacityController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isFetchingLocation = false;

  // صورة البروفايل (تظل كصورة)
  File? _profileImage;
  String? _profileImageUrl;

  // المستندات الرسمية (قد تكون صور أو PDF)
  File? _crFile;
  File? _taxFile;
  File? _addressFile;

  String? _crFileUrl;
  String? _taxFileUrl;
  String? _addressFileUrl;

  double? _latitude;
  double? _longitude;
  String? _addressText;

  // ==========================================
  // ألوان التصميم الفخم (Dark Neon)
  // ==========================================
  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _fetchBusinessData();
  }

  @override
  void dispose() {
    _managerNameController.dispose();
    _managerPhoneController.dispose();
    _workersController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _fetchBusinessData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        DocumentSnapshot doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;
          if (data.containsKey('business_details')) {
            final businessData =
                data['business_details'] as Map<String, dynamic>;
            if (mounted) {
              setState(() {
                _managerNameController.text =
                    businessData['manager_name'] ?? '';
                _managerPhoneController.text =
                    businessData['manager_phone'] ?? '';
                _workersController.text = businessData['workers_count'] ?? '';
                _capacityController.text = businessData['capacity'] ?? '';

                _profileImageUrl = businessData['profile_image_url'];
                _crFileUrl = businessData['cr_file_url'];
                _taxFileUrl = businessData['tax_file_url'];
                _addressFileUrl = businessData['address_file_url'];

                _latitude = businessData['latitude'];
                _longitude = businessData['longitude'];
                _addressText = businessData['address_text'];
              });
            }
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('editBusinessProfile.fetchError'.tr())),
          );
        }
      }
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('editBusinessProfile.locationServiceDisabled'.tr());
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('editBusinessProfile.locationPermissionDenied'.tr());
        }
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'editBusinessProfile.locationPermissionDeniedForever'.tr(),
        );
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty && mounted) {
        Placemark place = placemarks[0];
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
          _addressText = '${place.subLocality ?? ''}، ${place.locality ?? ''}'
              .trim();
          if (_addressText == '،') {
            _addressText =
                place.administrativeArea ??
                'editBusinessProfile.unknownLocation'.tr();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  // اختيار صورة البروفايل (تقتصر على الصور)
  Future<void> _pickProfileImage() async {
    final pickedFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
    );
    if (pickedFile != null && mounted) {
      setState(() {
        _profileImage = File(pickedFile.path);
      });
    }
  }

  // ==========================================
  // اختيار المستندات (يدعم PDF و الصور)
  // ==========================================
  Future<void> _pickDocument(String type) async {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );

    if (file != null && file.path != null && mounted) {
      setState(() {
        File selectedFile = File(file.path!);
        if (type == 'cr') _crFile = selectedFile;
        if (type == 'tax') _taxFile = selectedFile;
        if (type == 'address') _addressFile = selectedFile;
      });
    }
  }

  // ==========================================
  // عرض المستند المرفوع داخل التطبيق (In-App Viewer)
  // ==========================================
  void _viewDocument(String title, File? localFile, String? remoteUrl) {
    DocumentViewerScreen.open(
      context,
      title: title,
      localFile: localFile,
      remoteUrl: remoteUrl,
    );
  }

  Future<String?> _uploadFileToStorage(
    File file,
    String folderName,
    String uid,
  ) async {
    try {
      String fileName = DateTime.now().millisecondsSinceEpoch.toString();
      String extension = file.path.split('.').last;
      Reference ref = FirebaseStorage.instance.ref().child(
        'business_docs/$uid/$folderName/$fileName.$extension',
      );
      UploadTask uploadTask = ref.putFile(file);
      TaskSnapshot snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<void> _saveBusinessData() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      try {
        if (_profileImage != null) {
          _profileImageUrl =
              await _uploadFileToStorage(_profileImage!, 'profile', user.uid) ??
              _profileImageUrl;
        }
        if (_crFile != null) {
          _crFileUrl =
              await _uploadFileToStorage(_crFile!, 'documents', user.uid) ??
              _crFileUrl;
        }
        if (_taxFile != null) {
          _taxFileUrl =
              await _uploadFileToStorage(_taxFile!, 'documents', user.uid) ??
              _taxFileUrl;
        }
        if (_addressFile != null) {
          _addressFileUrl =
              await _uploadFileToStorage(
                _addressFile!,
                'documents',
                user.uid,
              ) ??
              _addressFileUrl;
        }

        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'business_details': {
            'manager_name': _managerNameController.text.trim(),
            'manager_phone': _managerPhoneController.text.trim(),
            'workers_count': _workersController.text.trim(),
            'capacity': _capacityController.text.trim(),
            'profile_image_url': _profileImageUrl,
            'cr_file_url': _crFileUrl,
            'tax_file_url': _taxFileUrl,
            'address_file_url': _addressFileUrl,
            'latitude': _latitude,
            'longitude': _longitude,
            'address_text': _addressText,
            'last_updated': FieldValue.serverTimestamp(),
          },
        }, SetOptions(merge: true));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'editBusinessProfile.saveSuccess'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              backgroundColor: neonYellow,
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('editBusinessProfile.saveError'.tr()),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'editBusinessProfile.appBarTitle'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: neonYellow))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              physics: const BouncingScrollPhysics(),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: _pickProfileImage,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                color: cardDark,
                                shape: BoxShape.circle,
                                border: Border.all(color: neonYellow, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: neonYellow.withValues(alpha: 0.1),
                                    blurRadius: 15,
                                  ),
                                ],
                                image: _profileImage != null
                                    ? DecorationImage(
                                        image: FileImage(_profileImage!),
                                        fit: BoxFit.cover,
                                      )
                                    : (_profileImageUrl != null
                                          ? DecorationImage(
                                              image: NetworkImage(
                                                _profileImageUrl!,
                                              ),
                                              fit: BoxFit.cover,
                                            )
                                          : null),
                              ),
                              child:
                                  _profileImage == null &&
                                      _profileImageUrl == null
                                  ? Icon(
                                      Icons.storefront_rounded,
                                      size: 50,
                                      color: textDim,
                                    )
                                  : null,
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: neonYellow,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.black,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    Text(
                      'editBusinessProfile.adminOperationalDataSection'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      'editBusinessProfile.managerNameHint'.tr(),
                      Icons.person_rounded,
                      _managerNameController,
                    ),
                    const SizedBox(height: 12),
                    _buildTextField(
                      'editBusinessProfile.managerPhoneHint'.tr(),
                      Icons.phone_rounded,
                      _managerPhoneController,
                      isPhone: true,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            'editBusinessProfile.workersCountHint'.tr(),
                            Icons.people_alt_rounded,
                            _workersController,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            'editBusinessProfile.capacityHint'.tr(),
                            Icons.speed_rounded,
                            _capacityController,
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 30),
                    Text(
                      'editBusinessProfile.officialDocumentsSection'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // استخدام واجهة اختيار/عرض المستندات الجديدة
                    _buildDocumentUploader(
                      'editBusinessProfile.crDocument'.tr(),
                      Icons.description_rounded,
                      _crFile,
                      _crFileUrl,
                      'cr',
                    ),
                    const SizedBox(height: 12),
                    _buildDocumentUploader(
                      'editBusinessProfile.taxDocument'.tr(),
                      Icons.request_quote_rounded,
                      _taxFile,
                      _taxFileUrl,
                      'tax',
                    ),
                    const SizedBox(height: 12),
                    _buildDocumentUploader(
                      'editBusinessProfile.addressDocument'.tr(),
                      Icons.home_work_rounded,
                      _addressFile,
                      _addressFileUrl,
                      'address',
                    ),

                    const SizedBox(height: 30),
                    Text(
                      'editBusinessProfile.locationSection'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: _getCurrentLocation,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: cardDark,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _addressText != null
                                ? neonYellow.withValues(alpha: 0.3)
                                : Colors.white.withValues(alpha: 0.05),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _addressText != null
                                    ? neonYellow.withValues(alpha: 0.1)
                                    : bgDark,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: _addressText != null
                                    ? neonYellow
                                    : textDim,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'editBusinessProfile.locationTitle'.tr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _addressText ??
                                        'editBusinessProfile.locationSubtitle'
                                            .tr(),
                                    style: TextStyle(
                                      color: _addressText != null
                                          ? Colors.white70
                                          : textDim,
                                      fontSize: 12,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (_isFetchingLocation)
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: neonYellow,
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Icon(
                                _addressText != null
                                    ? Icons.check_circle_rounded
                                    : Icons.my_location_rounded,
                                size: 18,
                                color: _addressText != null
                                    ? neonYellow
                                    : textDim,
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveBusinessData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: neonYellow,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                'editBusinessProfile.saveButton'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTextField(
    String hint,
    IconData icon,
    TextEditingController controller, {
    bool isNumber = false,
    bool isPhone = false,
  }) {
    return TextFormField(
      controller: controller,
      style: const TextStyle(color: Colors.white),
      keyboardType: isPhone
          ? TextInputType.phone
          : (isNumber ? TextInputType.number : TextInputType.text),
      textDirection: isPhone || isNumber
          ? TextDirection.ltr
          : TextDirection.rtl,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: textDim, fontSize: 13),
        prefixIcon: Icon(icon, color: textDim, size: 20),
        filled: true,
        fillColor: cardDark,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'editBusinessProfile.requiredField'.tr();
        }
        return null;
      },
    );
  }

  // ==========================================
  // واجهة المستندات المحدثة (إرفاق + عرض)
  // ==========================================
  Widget _buildDocumentUploader(
    String title,
    IconData icon,
    File? localFile,
    String? remoteUrl,
    String type,
  ) {
    bool hasFile = localFile != null || remoteUrl != null;
    String fileExt =
        localFile?.path.split('.').last.toUpperCase() ??
        (remoteUrl != null && remoteUrl.contains('.pdf') ? 'PDF' : 'DOC');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasFile
              ? neonYellow.withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.05),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: hasFile ? neonYellow : textDim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: Colors.white,
                  ),
                ),
                if (hasFile) ...[
                  const SizedBox(height: 4),
                  Text(
                    'editBusinessProfile.fileFormat'.tr(
                      namedArgs: {'ext': fileExt},
                    ),
                    style: TextStyle(color: textDim, fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
          if (hasFile) ...[
            // زر العرض
            GestureDetector(
              onTap: () => _viewDocument(title, localFile, remoteUrl),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: bgDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.visibility_rounded, size: 14, color: neonYellow),
                    const SizedBox(width: 4),
                    Text(
                      'editBusinessProfile.view'.tr(),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          // زر الرفع/التغيير
          GestureDetector(
            onTap: () => _pickDocument(type),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: hasFile ? neonYellow.withValues(alpha: 0.1) : bgDark,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    hasFile ? Icons.edit_rounded : Icons.upload_file_rounded,
                    size: 14,
                    color: hasFile ? neonYellow : textDim,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    hasFile
                        ? 'editBusinessProfile.change'.tr()
                        : 'editBusinessProfile.attachImage'.tr(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: hasFile ? neonYellow : textDim,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
