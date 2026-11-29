import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../theme.dart';
import 'shop_widgets.dart';

/// The customer's saved delivery addresses (same address book as Food) and the one chosen now.
class ShopAddressBook extends ChangeNotifier {
  List<Map<String, dynamic>> list = <Map<String, dynamic>>[];
  int? selectedId;
  bool loaded = false;

  Map<String, dynamic>? get selected {
    for (final a in list) {
      if ((a['addressId'] as num?)?.toInt() == selectedId) return a;
    }
    return null;
  }

  Future<void> load() async {
    try {
      final r = await BusApi.get('/food/addresses');
      final out = <Map<String, dynamic>>[];
      if (r is List) {
        for (final e in r) {
          if (e is Map) out.add(Map<String, dynamic>.from(e));
        }
      }
      list = out;
      if (selected == null) {
        Map<String, dynamic>? pick;
        for (final a in out) {
          if (a['isDefault'] == true) pick = a;
        }
        pick ??= out.isEmpty ? null : out.first;
        selectedId = pick == null ? null : (pick['addressId'] as num).toInt();
      }
    } catch (_) {}
    loaded = true;
    notifyListeners();
  }

  void select(int id) {
    selectedId = id;
    notifyListeners();
  }
}

final ShopAddressBook shopAddresses = ShopAddressBook();

String _s(dynamic v) => (v ?? '').toString().trim();

/// "Delivering to Home - 12, Main street" card. Tap to choose / add an address.
class ShopAddressCard extends StatelessWidget {
  const ShopAddressCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopAddresses, app]),
      builder: (c, _) {
        final a = shopAddresses.selected;
        return GestureDetector(
          onTap: () async {
            if (!await requireLogin(context, whyEn: 'Please login to choose your delivery address.', whyTa: 'டெலிவரி முகவரியை தேர்வு செய்ய உள்நுழையவும்.')) return;
            if (!shopAddresses.loaded) await shopAddresses.load();
            if (context.mounted) showShopAddressSheet(context);
          },
          child: shopBox(
            padding: const EdgeInsets.all(12),
            color: kTintSoft,
            radius: 18,
            child: Row(children: [
              Container(width: 34, height: 34, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.location_on_rounded, size: 17, color: Colors.white)),
              const SizedBox(width: 10),
              Expanded(
                child: a == null
                    ? Text(app.tr('Add delivery address', 'டெலிவரி முகவரியை சேர்க்கவும்'), style: ts(13, weight: FontWeight.w800, color: kBrand))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(app.tr('Delivering to ${_s(a['label']).isEmpty ? 'Home' : _s(a['label'])}', '${_s(a['label']).isEmpty ? 'வீடு' : _s(a['label'])} முகவரிக்கு'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)),
                        Text(_s(a['addressLine']), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, color: kMuted)),
                      ]),
              ),
              Text(app.tr('Change', 'மாற்று'), style: ts(11, weight: FontWeight.w800, color: kBrand)),
            ]),
          ),
        );
      },
    );
  }
}

void showShopAddressSheet(BuildContext context) {
  final label = TextEditingController(text: 'Home');
  final name = TextEditingController();
  final phone = TextEditingController();
  final line = TextEditingController();
  final land = TextEditingController();
  var adding = shopAddresses.list.isEmpty;
  var saving = false;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      Widget field(TextEditingController ctl, String hint, {TextInputType? type, int lines = 1}) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: ctl,
              keyboardType: type,
              maxLines: lines,
              style: ts(14),
              decoration: InputDecoration(isDense: true, hintText: hint, hintStyle: ts(13, color: kMuted), filled: true, fillColor: kTintSoft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine))),
            ),
          );
      return shopScale(
        c,
        Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(adding ? app.tr('New address', 'புதிய முகவரி') : app.tr('Deliver to', 'டெலிவரி முகவரி'), style: ts(17, weight: FontWeight.w800))),
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 34, height: 34, decoration: const BoxDecoration(color: kTint, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 18))),
                ]),
                const SizedBox(height: 14),
                if (!adding) ...[
                  for (final a in shopAddresses.list)
                    GestureDetector(
                      onTap: () {
                        shopAddresses.select((a['addressId'] as num).toInt());
                        Navigator.pop(c);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: a['addressId'] == shopAddresses.selectedId ? kTintSoft : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: a['addressId'] == shopAddresses.selectedId ? kBrand : kLine, width: a['addressId'] == shopAddresses.selectedId ? 1.6 : 1)),
                        child: Row(children: [
                          Icon(a['addressId'] == shopAddresses.selectedId ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: kBrand, size: 20),
                          const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(a['label']).isEmpty ? app.tr('Address', 'முகவரி') : _s(a['label']), style: ts(13.5, weight: FontWeight.w800)), Text(_s(a['addressLine']), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11.5, color: kMuted))])),
                        ]),
                      ),
                    ),
                  GestureDetector(
                    onTap: () => setS(() => adding = true),
                    child: Container(padding: const EdgeInsets.symmetric(vertical: 12), alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid)), child: Text('+ ${app.tr('Add new address', 'புதிய முகவரி சேர்')}', style: ts(12.5, weight: FontWeight.w800, color: kBrand))),
                  ),
                ] else ...[
                  field(label, app.tr('Label (Home / Work)', 'பெயர் (வீடு / அலுவலகம்)')),
                  field(name, app.tr('Contact name', 'பெயர்')),
                  field(phone, app.tr('Contact phone', 'தொலைபேசி'), type: TextInputType.phone),
                  field(line, app.tr('Door no, street, area', 'கதவு எண், தெரு, பகுதி'), lines: 2),
                  field(land, app.tr('Landmark (optional)', 'அடையாளம் (விருப்பம்)')),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: saving
                        ? null
                        : () async {
                            if (line.text.trim().length < 5) {
                              shopMsg(c, app.tr('Please type the full address.', 'முழு முகவரியை எழுதவும்.'));
                              return;
                            }
                            setS(() => saving = true);
                            try {
                              final r = await BusApi.post('/food/addresses', <String, dynamic>{
                                'label': label.text.trim(),
                                'contactName': name.text.trim(),
                                'contactPhone': phone.text.trim(),
                                'addressLine': line.text.trim(),
                                'landmark': land.text.trim(),
                                'isDefault': shopAddresses.list.isEmpty,
                              });
                              if (r is Map && r['addressId'] != null) shopAddresses.selectedId = (r['addressId'] as num).toInt();
                              await shopAddresses.load();
                              if (c.mounted) Navigator.pop(c);
                            } catch (e) {
                              setS(() => saving = false);
                              if (c.mounted) shopMsg(c, BusApi.friendly(e));
                            }
                          },
                    child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16)), child: Text(saving ? '...' : app.tr('Save address', 'முகவரியை சேமி'), style: ts(15, weight: FontWeight.w800, color: Colors.white))),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );
    }),
  );
}
