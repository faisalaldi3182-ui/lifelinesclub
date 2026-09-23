import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class AdminCouponsScreen extends StatefulWidget {
  const AdminCouponsScreen({super.key});

  @override
  State<AdminCouponsScreen> createState() => _AdminCouponsScreenState();
}

class _AdminCouponsScreenState extends State<AdminCouponsScreen> {
  bool _isProcessing = false;
  bool _isSavedToDB = false;
  List<Map<String, dynamic>> _generatedCoupons = [];

  // ==========================================
  // 1. توليد الأكواد بقيمة 5 ريال (معاينة فقط)
  // ==========================================
  void _generatePreviewCoupons(int count, double value) {
    setState(() {
      _isProcessing = true;
      _generatedCoupons.clear();
      _isSavedToDB = false;
    });

    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random();
    List<Map<String, dynamic>> localList = [];

    for (int i = 0; i < count; i++) {
      String randomCode = String.fromCharCodes(
        Iterable.generate(
          8,
          (_) => chars.codeUnitAt(rnd.nextInt(chars.length)),
        ),
      );
      String finalCode = 'LFC-$randomCode';

      localList.add({
        'code': finalCode,
        'discount_amount': value,
        'description': 'كارت خصم بقيمة $value ريال',
        'is_used': false,
      });
    }

    setState(() {
      _generatedCoupons = localList;
      _isProcessing = false;
    });

    _showSnackBar(
      'adminCoupons.previewGenerated'.tr(
        namedArgs: {'count': count.toString(), 'value': value.toString()},
      ),
      Colors.blue,
    );
  }

  // ==========================================
  // 2. الحفظ في الفايربيز
  // ==========================================
  Future<void> _saveToDatabase() async {
    if (_generatedCoupons.isEmpty) return;

    setState(() => _isProcessing = true);

    try {
      final collection = FirebaseFirestore.instance.collection(
        'single_use_coupons',
      );
      WriteBatch batch = FirebaseFirestore.instance.batch();

      int batchCount = 0;

      for (int i = 0; i < _generatedCoupons.length; i++) {
        var coupon = _generatedCoupons[i];
        DocumentReference docRef = collection.doc(coupon['code']);

        batch.set(docRef, {
          'code': coupon['code'],
          'discount_amount': coupon['discount_amount'],
          'description': coupon['description'],
          'is_used': coupon['is_used'],
          'created_at': FieldValue.serverTimestamp(),
        });

        batchCount++;

        if (batchCount == 500 || i == _generatedCoupons.length - 1) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          batchCount = 0;
        }
      }

      if (mounted) {
        setState(() {
          _isSavedToDB = true;
        });
      }

      _showSnackBar('adminCoupons.savedSuccess'.tr(), Colors.green);
    } catch (e) {
      _showSnackBar(
        'adminCoupons.saveError'.tr(namedArgs: {'error': e.toString()}),
        Colors.red,
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ==========================================
  // 3. تصدير كملف CSV بـ 3 أعمدة (الكود، QR، الحالة)
  // ==========================================
  Future<void> _exportAndSaveFile() async {
    if (_generatedCoupons.isEmpty) {
      _showSnackBar('adminCoupons.noCouponsToExport'.tr(), Colors.orange);
      return;
    }

    setState(() => _isProcessing = true);

    try {
      String csvData = "Code,QR_Data,Status\n";
      for (var coupon in _generatedCoupons) {
        csvData += "${coupon['code']},${coupon['code']},متاح\n";
      }

      final directory = await getTemporaryDirectory();
      final String fileName =
          'Coupons_${DateTime.now().millisecondsSinceEpoch}.csv';
      final String filePath = '${directory.path}/$fileName';

      final File file = File(filePath);
      await file.writeAsString(csvData);

      await Share.shareXFiles([
        XFile(filePath),
      ], text: 'adminCoupons.shareText'.tr());
    } catch (e) {
      _showSnackBar(
        'adminCoupons.exportError'.tr(namedArgs: {'error': e.toString()}),
        Colors.red,
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7F9),
      appBar: AppBar(
        title: Text(
          'adminCoupons.title'.tr(),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded, color: Colors.blue),
            tooltip: 'adminCoupons.exportTooltip'.tr(),
            onPressed: _isProcessing ? null : _exportAndSaveFile,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        // القيمة 5 ريال بناءً على طلبك
                        onPressed: _isProcessing
                            ? null
                            : () => _generatePreviewCoupons(50, 5.0),
                        icon: const Icon(Icons.autorenew_rounded, size: 18),
                        label: Text('adminCoupons.generateButton'.tr()),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade200,
                          foregroundColor: Colors.black,
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_generatedCoupons.isNotEmpty && !_isSavedToDB) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isProcessing ? null : _saveToDatabase,
                      icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                      label: Text(
                        'adminCoupons.saveToDbButton'.tr(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (_isProcessing)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: Colors.black),
              ),
            ),

          if (!_isProcessing && _generatedCoupons.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 80,
                      color: Colors.grey.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'adminCoupons.emptyTitle'.tr(),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'adminCoupons.emptySubtitle'.tr(),
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (!_isProcessing && _generatedCoupons.isNotEmpty)
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.85,
                ),
                itemCount: _generatedCoupons.length,
                itemBuilder: (context, index) {
                  final code = _generatedCoupons[index]['code'];
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _isSavedToDB
                            ? Colors.green.shade200
                            : Colors.grey.shade200,
                        width: _isSavedToDB ? 2 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        QrImageView(
                          data: code,
                          version: QrVersions.auto,
                          size: 100.0,
                          backgroundColor: Colors.white,
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
