import 'package:flutter/material.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/place.dart';
import '../../services/admin_service.dart';
import '../../state/admin_state.dart';
import '../../widgets/layout.dart';
import 'admin_widgets.dart';

/// Formulaire de création / modification d'un lieu (F09).
///
/// Tous les champs éditables du document-source sont présents ; les valeurs
/// enregistrées sont envoyées telles quelles au backend, qui met à jour
/// Supabase, régénère les passages RAG générés et l'index en mémoire. Aucun
/// champ n'est prérempli avec des données fictives.
class AdminPlaceFormScreen extends StatefulWidget {
  final AdminState state;
  final Place? place;

  const AdminPlaceFormScreen({super.key, required this.state, this.place});

  @override
  State<AdminPlaceFormScreen> createState() => _AdminPlaceFormScreenState();
}

class _AdminPlaceFormScreenState extends State<AdminPlaceFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _id;
  late final TextEditingController _nameFr;
  late final TextEditingController _nameEn;
  late final TextEditingController _descFr;
  late final TextEditingController _descEn;
  late final TextEditingController _hoursFr;
  late final TextEditingController _hoursEn;
  late final TextEditingController _priceFr;
  late final TextEditingController _priceEn;
  late final TextEditingController _addressFr;
  late final TextEditingController _addressEn;
  late final TextEditingController _rating;
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  late final TextEditingController _tags;
  late final TextEditingController _imageUrl;
  late final TextEditingController _imageCredit;

  String _city = AppConstants.cities.first;
  String _category = AppConstants.categories.first;
  int _priceLevel = 1;
  String? _submitError;
  bool _saving = false;

  bool get _isNew => widget.place == null;

  static String _numText(num? value) => value?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    final place = widget.place;
    _id = TextEditingController(text: place?.id ?? '');
    _nameFr = TextEditingController(text: place?.nameFr ?? '');
    _nameEn = TextEditingController(text: place?.nameEn ?? '');
    _descFr = TextEditingController(text: place?.descriptionFr ?? '');
    _descEn = TextEditingController(text: place?.descriptionEn ?? '');
    _hoursFr = TextEditingController(text: place?.hoursFr ?? '');
    _hoursEn = TextEditingController(text: place?.hoursEn ?? '');
    _priceFr = TextEditingController(text: place?.priceFr ?? '');
    _priceEn = TextEditingController(text: place?.priceEn ?? '');
    _addressFr = TextEditingController(text: place?.addressFr ?? '');
    _addressEn = TextEditingController(text: place?.addressEn ?? '');
    _rating = TextEditingController(
      text: place != null && place.rating > 0 ? _numText(place.rating) : '',
    );
    _latitude = TextEditingController(text: _numText(place?.latitude));
    _longitude = TextEditingController(text: _numText(place?.longitude));
    _tags = TextEditingController(text: (place?.tags ?? const []).join(', '));
    _imageUrl = TextEditingController(text: place?.imageUrl ?? '');
    _imageCredit = TextEditingController(text: place?.imageCredit ?? '');
    if (place != null) {
      if (AppConstants.cities.contains(place.city)) _city = place.city;
      if (AppConstants.categories.contains(place.category)) {
        _category = place.category;
      }
      _priceLevel = place.priceLevel.clamp(0, 3);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _id,
      _nameFr,
      _nameEn,
      _descFr,
      _descEn,
      _hoursFr,
      _hoursEn,
      _priceFr,
      _priceEn,
      _addressFr,
      _addressEn,
      _rating,
      _latitude,
      _longitude,
      _tags,
      _imageUrl,
      _imageCredit,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _parseNumber(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  String? _validateId(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    if (text.length > 80 ||
        !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(text)) {
      return context.trPeek('admin_invalid_id');
    }
    return null;
  }

  String? _validateRequired(String? raw) {
    if ((raw ?? '').trim().isEmpty) {
      return context.trPeek('admin_required_field');
    }
    return null;
  }

  String? _validateNumber(String? raw, {double? min, double? max}) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null ||
        (min != null && value < min) ||
        (max != null && value > max)) {
      return context.trPeek('admin_invalid_number');
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final form = _formKey.currentState;
    if (form != null && !form.validate()) return;

    final payload = <String, dynamic>{
      if (_isNew && _id.text.trim().isNotEmpty) 'id': _id.text.trim(),
      'name_fr': _nameFr.text.trim(),
      'name_en': _nameEn.text.trim().isEmpty ? null : _nameEn.text.trim(),
      'city': _city,
      'category': _category,
      'description_fr': _descFr.text.trim(),
      'description_en': _descEn.text.trim(),
      'hours_fr': _hoursFr.text.trim(),
      'hours_en': _hoursEn.text.trim(),
      'price_fr': _priceFr.text.trim(),
      'price_en': _priceEn.text.trim(),
      'price_level': _priceLevel,
      'address_fr': _addressFr.text.trim(),
      'address_en': _addressEn.text.trim(),
      'rating': _parseNumber(_rating.text),
      'latitude': _parseNumber(_latitude.text),
      'longitude': _parseNumber(_longitude.text),
      'tags': _tags.text
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .toList(),
      'image_url': _imageUrl.text.trim(),
      'image_credit': _imageCredit.text.trim(),
    };

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      await widget.state.savePlace(
        id: _isNew ? null : widget.place!.id,
        payload: payload,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AdminException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = adminErrorText(context, e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = context.trPeek('error_generic');
      });
    }
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled && !_saving,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: maxLines > 1,
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupLabel(title, padding: const EdgeInsets.only(left: 4, bottom: 8)),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final en = context.isEn;
    final busy = _saving;
    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          context.tr(_isNew ? 'admin_new_place' : 'admin_edit_place'),
          maxWidth: AppTheme.formMaxWidth,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.formMaxWidth,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _section(context.tr('admin_section_general'), [
                  _field(
                    controller: _id,
                    label: context.tr('admin_field_id'),
                    hint: _isNew ? context.tr('admin_field_id_hint') : null,
                    enabled: _isNew,
                    validator: _isNew ? _validateId : null,
                  ),
                  _field(
                    controller: _nameFr,
                    label: context.tr('admin_field_name_fr'),
                    validator: _validateRequired,
                  ),
                  _field(
                    controller: _nameEn,
                    label: context.tr('admin_field_name_en'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _city,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.tr('admin_field_city'),
                    ),
                    items: [
                      for (final city in AppConstants.cities)
                        DropdownMenuItem(value: city, child: Text(city)),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _city = value);
                            }
                          },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.tr('admin_field_category'),
                    ),
                    items: [
                      for (final category in AppConstants.categories)
                        DropdownMenuItem(
                          value: category,
                          child: Text(AppConstants.categoryLabel(category, en)),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _category = value);
                            }
                          },
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: _priceLevel,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.tr('admin_field_price_level'),
                    ),
                    items: [
                      for (var level = 0; level <= 3; level++)
                        DropdownMenuItem(
                          value: level,
                          child: Text(AppConstants.priceLevelLabel(level, en)),
                        ),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _priceLevel = value);
                            }
                          },
                  ),
                ]),
                _section(context.tr('admin_section_descriptions'), [
                  _field(
                    controller: _descFr,
                    label: context.tr('admin_field_desc_fr'),
                    maxLines: 4,
                  ),
                  _field(
                    controller: _descEn,
                    label: context.tr('admin_field_desc_en'),
                    maxLines: 4,
                  ),
                ]),
                _section(context.tr('admin_section_practical'), [
                  _field(
                    controller: _hoursFr,
                    label: context.tr('admin_field_hours_fr'),
                  ),
                  _field(
                    controller: _hoursEn,
                    label: context.tr('admin_field_hours_en'),
                  ),
                  _field(
                    controller: _priceFr,
                    label: context.tr('admin_field_price_fr'),
                  ),
                  _field(
                    controller: _priceEn,
                    label: context.tr('admin_field_price_en'),
                  ),
                  _field(
                    controller: _addressFr,
                    label: context.tr('admin_field_address_fr'),
                  ),
                  _field(
                    controller: _addressEn,
                    label: context.tr('admin_field_address_en'),
                  ),
                ]),
                _section(context.tr('admin_section_location'), [
                  _field(
                    controller: _rating,
                    label: context.tr('admin_field_rating'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) =>
                        _validateNumber(value, min: 0, max: 5),
                  ),
                  _field(
                    controller: _latitude,
                    label: context.tr('admin_field_latitude'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) =>
                        _validateNumber(value, min: -90, max: 90),
                  ),
                  _field(
                    controller: _longitude,
                    label: context.tr('admin_field_longitude'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) =>
                        _validateNumber(value, min: -180, max: 180),
                  ),
                  _field(
                    controller: _tags,
                    label: context.tr('admin_field_tags'),
                  ),
                ]),
                _section(context.tr('admin_section_photo'), [
                  _field(
                    controller: _imageUrl,
                    label: context.tr('admin_field_image_url'),
                    keyboardType: TextInputType.url,
                  ),
                  _field(
                    controller: _imageCredit,
                    label: context.tr('admin_field_image_credit'),
                  ),
                ]),
                if (_submitError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.danger.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.danger.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 19,
                          color: AppTheme.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _submitError!,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                FilledButton.icon(
                  onPressed: busy ? null : _save,
                  icon: busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(context.tr('save_button')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
