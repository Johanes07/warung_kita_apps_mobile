import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StoreSettings extends ChangeNotifier {
  static final StoreSettings instance = StoreSettings._internal();
  StoreSettings._internal();

  static const _keyStoreName = 'store_name';
  static const _keyStorePhone = 'store_phone';
  static const _keyStoreAddress = 'store_address';
  static const _keyReceiptFooter = 'receipt_footer';

  String _storeName = 'TOKO RIZKI';
  String _storePhone = '0813-8155-8027';
  String _storeAddress = '';
  String _receiptFooter = 'Terima kasih telah berbelanja!';

  String get storeName => _storeName;
  String get storePhone => _storePhone;
  String get storeAddress => _storeAddress;
  String get receiptFooter => _receiptFooter;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _storeName = prefs.getString(_keyStoreName) ?? 'TOKO RIZKI';
    _storePhone = prefs.getString(_keyStorePhone) ?? '0813-8155-8027';
    _storeAddress = prefs.getString(_keyStoreAddress) ?? '';
    _receiptFooter =
        prefs.getString(_keyReceiptFooter) ?? 'Terima kasih telah berbelanja!';
    notifyListeners();
  }

  Future<void> save({
    required String storeName,
    required String storePhone,
    required String storeAddress,
    required String receiptFooter,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmedName = storeName.trim();
    final trimmedPhone = storePhone.trim();
    final trimmedAddress = storeAddress.trim();
    final trimmedFooter = receiptFooter.trim();

    _storeName = trimmedName.isEmpty ? 'TOKO RIZKI' : trimmedName;
    _storePhone = trimmedPhone;
    _storeAddress = trimmedAddress;
    _receiptFooter = trimmedFooter.isEmpty
        ? 'Terima kasih telah berbelanja!'
        : trimmedFooter;

    await prefs.setString(_keyStoreName, _storeName);
    await prefs.setString(_keyStorePhone, _storePhone);
    await prefs.setString(_keyStoreAddress, _storeAddress);
    await prefs.setString(_keyReceiptFooter, _receiptFooter);

    notifyListeners();
  }
}
