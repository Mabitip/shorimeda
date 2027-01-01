import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/local_media_helper.dart';
import '../../../core/utils/validators.dart';
import '../../../models/category_model.dart';
import '../../../models/product_model.dart';
import '../models/product_location_model.dart';
import 'product_image_gallery.dart';

class ProductFormResult {
  const ProductFormResult({
    required this.title,
    required this.description,
    required this.categoryId,
    required this.listingType,
    required this.rentPeriod,
    this.securityDeposit,
    this.minimumRentalDuration = '',
    this.maximumRentalDuration = '',
    this.rentalTerms = '',
    this.deliveryOptions = 'Pickup & Delivery',
    this.availabilityStatus = 'available',
    required this.price,
    required this.condition,
    required this.locationDetails,
    required this.sizes,
    required this.colors,
    required this.brand,
    required this.material,
    required this.quantity,
    required this.targetAudience,
    required this.productType,
    required this.sellerPhone,
    required this.images,
  });

  final String title;
  final String description;
  final String categoryId;
  final ListingType listingType;
  final String rentPeriod;
  final double? securityDeposit;
  final String minimumRentalDuration;
  final String maximumRentalDuration;
  final String rentalTerms;
  final String deliveryOptions;
  final String availabilityStatus;
  final double price;
  final String condition;
  final ProductLocationModel locationDetails;
  final List<String> sizes;
  final List<String> colors;
  final String brand;
  final String material;
  final int quantity;
  final String targetAudience;
  final String productType;
  final String sellerPhone;
  final List<EditableProductImage> images;
}

/// Reusable product creation & editing form supporting full Habesha marketplace
/// attributes, image compression/reordering, and dedicated Ethiopian location selection.
class ProductForm extends StatefulWidget {
  const ProductForm({
    super.key,
    this.initialTitle = '',
    this.initialDescription = '',
    this.initialCategoryId = 'habesha-kemis',
    this.initialListingType,
    this.initialRentPeriod = 'day',
    this.initialSecurityDepositText = '',
    this.initialMinimumRentalDuration = '1 day',
    this.initialMaximumRentalDuration = '',
    this.initialRentalTerms = '',
    this.initialDeliveryOptions = 'Pickup & Delivery',
    this.initialAvailabilityStatus = 'available',
    this.initialPriceText = '',
    this.initialCondition = 'New',
    this.initialLocation,
    this.initialSizes = const [],
    this.initialColors = const [],
    this.initialBrand = '',
    this.initialMaterial = '',
    this.initialQuantity = 1,
    this.initialTargetAudience = 'Women',
    this.initialProductType = '',
    this.initialSellerPhone = '',
    this.initialImages = const [],
    this.isSubmitting = false,
    this.uploadProgress = 0,
    this.errorText,
    this.submitLabel = 'Publish Product',
    this.secondaryLabel,
    this.onSecondaryPressed,
    required this.onSubmit,
    this.onChanged,
  });

  final String initialTitle;
  final String initialDescription;
  final String initialCategoryId;
  final ListingType? initialListingType;
  final String initialRentPeriod;
  final String initialSecurityDepositText;
  final String initialMinimumRentalDuration;
  final String initialMaximumRentalDuration;
  final String initialRentalTerms;
  final String initialDeliveryOptions;
  final String initialAvailabilityStatus;
  final String initialPriceText;
  final String initialCondition;
  final ProductLocationModel? initialLocation;
  final List<String> initialSizes;
  final List<String> initialColors;
  final String initialBrand;
  final String initialMaterial;
  final int initialQuantity;
  final String initialTargetAudience;
  final String initialProductType;
  final String initialSellerPhone;
  final List<EditableProductImage> initialImages;

  final bool isSubmitting;
  final double uploadProgress;
  final String? errorText;
  final String submitLabel;
  final String? secondaryLabel;
  final void Function(ProductFormResult current)? onSecondaryPressed;
  final void Function(ProductFormResult result) onSubmit;
  final void Function(ProductFormResult current)? onChanged;

  @override
  State<ProductForm> createState() => ProductFormState();
}

class ProductFormState extends State<ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _sizesCtrl;
  late final TextEditingController _colorsCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _materialCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _productTypeCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _depositCtrl;
  late final TextEditingController _minDurCtrl;
  late final TextEditingController _maxDurCtrl;
  late final TextEditingController _termsCtrl;

  late String _categoryId;
  ListingType? _listingType;
  late String _rentPeriod;
  late String _condition;
  late String _targetAudience;
  late String _deliveryOptions;
  late String _availabilityStatus;
  bool _listingTypeError = false;
  late ProductLocationModel _locationDetails;
  late List<EditableProductImage> _images;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _descCtrl = TextEditingController(text: widget.initialDescription);
    _priceCtrl = TextEditingController(text: widget.initialPriceText);
    _sizesCtrl = TextEditingController(text: widget.initialSizes.join(', '));
    _colorsCtrl = TextEditingController(text: widget.initialColors.join(', '));
    _brandCtrl = TextEditingController(text: widget.initialBrand);
    _materialCtrl = TextEditingController(text: widget.initialMaterial);
    _qtyCtrl = TextEditingController(text: '${widget.initialQuantity}');
    _productTypeCtrl = TextEditingController(text: widget.initialProductType);
    _phoneCtrl = TextEditingController(text: widget.initialSellerPhone);
    _depositCtrl = TextEditingController(text: widget.initialSecurityDepositText);
    _minDurCtrl =
        TextEditingController(text: widget.initialMinimumRentalDuration);
    _maxDurCtrl =
        TextEditingController(text: widget.initialMaximumRentalDuration);
    _termsCtrl = TextEditingController(text: widget.initialRentalTerms);

    _categoryId = CategoryModel.canonicalCategories.any(
      (c) => c.id == widget.initialCategoryId,
    )
        ? widget.initialCategoryId
        : CategoryModel.canonicalCategories.first.id;
    _listingType = widget.initialListingType;
    _rentPeriod = const ['hour', 'day', 'week', 'month']
            .contains(widget.initialRentPeriod)
        ? widget.initialRentPeriod
        : 'day';
    _condition = widget.initialCondition;
    _targetAudience = widget.initialTargetAudience;
    _deliveryOptions = widget.initialDeliveryOptions;
    _availabilityStatus = widget.initialAvailabilityStatus;
    _locationDetails = widget.initialLocation ??
        const ProductLocationModel(
          region: 'Addis Ababa',
          city: 'Addis Ababa',
          subCity: 'Bole',
        );
    _images = List<EditableProductImage>.from(widget.initialImages);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _sizesCtrl.dispose();
    _colorsCtrl.dispose();
    _brandCtrl.dispose();
    _materialCtrl.dispose();
    _qtyCtrl.dispose();
    _productTypeCtrl.dispose();
    _phoneCtrl.dispose();
    _depositCtrl.dispose();
    _minDurCtrl.dispose();
    _maxDurCtrl.dispose();
    _termsCtrl.dispose();
    super.dispose();
  }

  void applyExternalValues({
    required String title,
    required String description,
    required String categoryId,
    required ListingType listingType,
    required String rentPeriod,
    String securityDepositText = '',
    String minimumRentalDuration = '1 day',
    String maximumRentalDuration = '',
    String rentalTerms = '',
    String deliveryOptions = 'Pickup & Delivery',
    String availabilityStatus = 'available',
    required String priceText,
    required String condition,
    required ProductLocationModel locationDetails,
    required List<String> sizes,
    required List<String> colors,
    required String brand,
    required String material,
    required int quantity,
    required String targetAudience,
    required String productType,
    required String sellerPhone,
    required List<EditableProductImage> images,
  }) {
    setState(() {
      _titleCtrl.text = title;
      _descCtrl.text = description;
      _categoryId = categoryId;
      _listingType = listingType;
      _rentPeriod = rentPeriod;
      _depositCtrl.text = securityDepositText;
      _minDurCtrl.text = minimumRentalDuration;
      _maxDurCtrl.text = maximumRentalDuration;
      _termsCtrl.text = rentalTerms;
      _deliveryOptions = deliveryOptions;
      _availabilityStatus = availabilityStatus;
      _priceCtrl.text = priceText;
      _condition = condition;
      _locationDetails = locationDetails;
      _sizesCtrl.text = sizes.join(', ');
      _colorsCtrl.text = colors.join(', ');
      _brandCtrl.text = brand;
      _materialCtrl.text = material;
      _qtyCtrl.text = '$quantity';
      _targetAudience = targetAudience;
      _productTypeCtrl.text = productType;
      _phoneCtrl.text = sellerPhone;
      _images = List<EditableProductImage>.from(images);
    });
  }

  ProductFormResult buildResult() {
    final lt = _listingType ?? ListingType.buy;
    final isRent = lt == ListingType.rent;
    return ProductFormResult(
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      categoryId: _categoryId,
      listingType: lt,
      rentPeriod: isRent ? _rentPeriod : '',
      securityDeposit:
          isRent ? double.tryParse(_depositCtrl.text.trim()) : null,
      minimumRentalDuration: isRent ? _minDurCtrl.text.trim() : '',
      maximumRentalDuration: isRent ? _maxDurCtrl.text.trim() : '',
      rentalTerms: isRent ? _termsCtrl.text.trim() : '',
      deliveryOptions: _deliveryOptions,
      availabilityStatus: _availabilityStatus,
      price: double.tryParse(_priceCtrl.text.trim()) ?? 0,
      condition: _condition,
      locationDetails: _locationDetails,
      sizes: _splitCsv(_sizesCtrl.text),
      colors: _splitCsv(_colorsCtrl.text),
      brand: _brandCtrl.text.trim(),
      material: _materialCtrl.text.trim(),
      quantity: int.tryParse(_qtyCtrl.text.trim()) ?? 1,
      targetAudience: _targetAudience,
      productType: _productTypeCtrl.text.trim(),
      sellerPhone: _phoneCtrl.text.trim(),
      images: List<EditableProductImage>.from(_images),
    );
  }

  List<String> _splitCsv(String raw) => raw
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  void _notifyChanged() {
    widget.onChanged?.call(buildResult());
  }

  Future<void> _pickGalleryImages() async {
    final picked = await ImagePicker().pickMultiImage(
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked.isEmpty) return;
    await LocalMediaHelper.registerXFiles(picked);
    if (!mounted) return;
    setState(() {
      _images = [
        ..._images,
        ...picked.map((x) => EditableProductImage.local(x.path)),
      ].take(8).toList();
    });
    _notifyChanged();
  }

  Future<void> _pickCameraImage() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null) return;
    await LocalMediaHelper.registerXFile(picked);
    if (!mounted) return;
    setState(() {
      if (_images.length < 8) {
        _images = [..._images, EditableProductImage.local(picked.path)];
      }
    });
    _notifyChanged();
  }

  Future<void> _selectLocation() async {
    final result = await context.push<ProductLocationModel>(
      '/products/location',
      extra: _locationDetails,
    );
    if (result != null && mounted) {
      setState(() => _locationDetails = result);
      _notifyChanged();
    }
  }

  bool _validateAll() {
    if (_listingType == null) {
      setState(() => _listingTypeError = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please choose whether you want to Rent or Sell this product.',
          ),
        ),
      );
      return false;
    }
    final valid = _formKey.currentState!.validate();
    if (!valid) return false;
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one product image.'),
        ),
      );
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Form(
      key: _formKey,
      onChanged: _notifyChanged,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mandatory first question: Rent or Sell?
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.cardBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _listingTypeError ? palette.error : palette.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'What do you want to do with this product? *',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        selectedColor: palette.primaryAction,
                        label: Center(
                          child: Text(
                            'Rent this product',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _listingType == ListingType.rent
                                  ? Colors.white
                                  : palette.primaryText,
                            ),
                          ),
                        ),
                        selected: _listingType == ListingType.rent,
                        onSelected: (_) {
                          setState(() {
                            _listingType = ListingType.rent;
                            _listingTypeError = false;
                            if (_minDurCtrl.text.trim().isEmpty) {
                              _minDurCtrl.text = '1 day';
                            }
                          });
                          _notifyChanged();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        selectedColor: palette.goldAccent,
                        label: Center(
                          child: Text(
                            'Sell this product',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: _listingType == ListingType.buy
                                  ? ShiromedaColors.deepGreenDark
                                  : palette.primaryText,
                            ),
                          ),
                        ),
                        selected: _listingType == ListingType.buy,
                        onSelected: (_) {
                          setState(() {
                            _listingType = ListingType.buy;
                            _listingTypeError = false;
                          });
                          _notifyChanged();
                        },
                      ),
                    ),
                  ],
                ),
                if (_listingTypeError) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Required: select Rent this product or Sell this product.',
                    style: TextStyle(
                      color: ShiromedaColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          EditableProductImageStrip(
            images: _images,
            onAddFromGallery: _pickGalleryImages,
            onAddFromCamera: _pickCameraImage,
            onRemove: (i) {
              setState(() => _images.removeAt(i));
              _notifyChanged();
            },
            onMakeCover: (i) {
              setState(() {
                final item = _images.removeAt(i);
                _images.insert(0, item);
              });
              _notifyChanged();
            },
            onMoveLeft: (i) {
              if (i <= 0) return;
              setState(() {
                final item = _images.removeAt(i);
                _images.insert(i - 1, item);
              });
              _notifyChanged();
            },
            onMoveRight: (i) {
              if (i >= _images.length - 1) return;
              setState(() {
                final item = _images.removeAt(i);
                _images.insert(i + 1, item);
              });
              _notifyChanged();
            },
          ),
          const SizedBox(height: 18),

          const SizedBox(height: 14),

          TextFormField(
            controller: _titleCtrl,
            decoration: const InputDecoration(
              labelText: 'Product Title *',
              hintText: 'e.g. Handwoven Raya Habesha Kemis',
            ),
            validator: (v) => Validators.requiredField(v, 'Product title'),
          ),
          const SizedBox(height: 14),

          DropdownButtonFormField<String>(
            initialValue: _categoryId,
            decoration: const InputDecoration(labelText: 'Category *'),
            items: CategoryModel.canonicalCategories
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _categoryId = v);
                _notifyChanged();
              }
            },
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _listingType == ListingType.rent
                        ? 'Rental Price (ETB) *'
                        : 'Price (ETB) *',
                    suffixText: 'ETB',
                  ),
                  validator: (v) => Validators.positiveAmount(v, label: 'Price'),
                ),
              ),
              if (_listingType == ListingType.rent) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _rentPeriod,
                    decoration: const InputDecoration(labelText: 'Rental Period *'),
                    items: const [
                      DropdownMenuItem(value: 'hour', child: Text('Hour')),
                      DropdownMenuItem(value: 'day', child: Text('Day')),
                      DropdownMenuItem(value: 'week', child: Text('Week')),
                      DropdownMenuItem(value: 'month', child: Text('Month')),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _rentPeriod = v);
                        _notifyChanged();
                      }
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // Dynamic Rent-specific vs Sell-specific fields
          if (_listingType == ListingType.rent) ...[
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _depositCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Security Deposit (Optional)',
                      hintText: 'e.g. 2500',
                      suffixText: 'ETB',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _minDurCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Min Rental Duration *',
                      hintText: 'e.g. 1 day',
                    ),
                    validator: (v) => _listingType == ListingType.rent
                        ? Validators.requiredField(v, 'Min rental duration')
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _maxDurCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Max Duration (Optional)',
                      hintText: 'e.g. 14 days',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _availabilityStatus,
                    decoration:
                        const InputDecoration(labelText: 'Availability *'),
                    items: const [
                      DropdownMenuItem(
                        value: 'available',
                        child: Text('Available'),
                      ),
                      DropdownMenuItem(
                        value: 'unavailable',
                        child: Text('Unavailable'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _availabilityStatus = v);
                        _notifyChanged();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _termsCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Rental Conditions & Requirements',
                hintText:
                    'e.g. Dry cleaning included, Ethiopian ID required at pickup',
              ),
            ),
            const SizedBox(height: 14),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _condition,
                    decoration: const InputDecoration(labelText: 'Condition *'),
                    items: const [
                      DropdownMenuItem(value: 'New', child: Text('New')),
                      DropdownMenuItem(value: 'Used', child: Text('Used')),
                      DropdownMenuItem(
                        value: 'Handcrafted',
                        child: Text('Handcrafted'),
                      ),
                      DropdownMenuItem(
                        value: 'Like New',
                        child: Text('Like New'),
                      ),
                      DropdownMenuItem(
                        value: 'Gently Used',
                        child: Text('Gently Used'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _condition = v);
                        _notifyChanged();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Quantity / Stock *',
                      hintText: '1',
                    ),
                    validator: (v) {
                      if (_listingType != ListingType.buy) return null;
                      final n = int.tryParse(v?.trim() ?? '');
                      if (n == null || n < 0) return 'Enter valid qty';
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _availabilityStatus,
              decoration: const InputDecoration(labelText: 'Availability *'),
              items: const [
                DropdownMenuItem(value: 'available', child: Text('Available')),
                DropdownMenuItem(
                  value: 'unavailable',
                  child: Text('Unavailable'),
                ),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => _availabilityStatus = v);
                  _notifyChanged();
                }
              },
            ),
            const SizedBox(height: 14),
          ],

          DropdownButtonFormField<String>(
            initialValue: _deliveryOptions,
            decoration:
                const InputDecoration(labelText: 'Delivery / Pickup Options'),
            items: const [
              DropdownMenuItem(
                value: 'Pickup & Delivery',
                child: Text('Pickup & Delivery'),
              ),
              DropdownMenuItem(
                value: 'Pickup Only',
                child: Text('Pickup Only'),
              ),
              DropdownMenuItem(
                value: 'Delivery Available',
                child: Text('Delivery Available'),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() => _deliveryOptions = v);
                _notifyChanged();
              }
            },
          ),
          const SizedBox(height: 14),

          // Dedicated Ethiopian Location Selector Preview Card
          Card(
            child: ListTile(
              onTap: _selectLocation,
              leading: CircleAvatar(
                backgroundColor: palette.greenSoft,
                child: Icon(
                  Icons.location_on_outlined,
                  color: palette.primaryGreen,
                ),
              ),
              title: const Text(
                'Product Location *',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _locationDetails.publicDisplay,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: palette.primaryGreen,
                    ),
                  ),
                  Text(
                    _locationDetails.exposeExactCoordinates
                        ? 'Map pin enabled'
                        : 'Private GPS protected • Public area shown only',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              trailing: const Icon(Icons.edit_location_alt_outlined),
            ),
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _targetAudience,
                  decoration:
                      const InputDecoration(labelText: 'Target Audience'),
                  items: const [
                    DropdownMenuItem(value: 'Women', child: Text('Women')),
                    DropdownMenuItem(value: 'Men', child: Text('Men')),
                    DropdownMenuItem(value: 'Kids', child: Text('Kids')),
                    DropdownMenuItem(value: 'Unisex', child: Text('Unisex')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _targetAudience = v);
                      _notifyChanged();
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _productTypeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product Type',
                    hintText: 'Kemis / Shawl / Ring',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _brandCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Brand / Boutique',
                    hintText: 'Optional',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: _materialCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Material / Fabric',
                    hintText: 'Shemma Cotton / Silver',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _sizesCtrl,
            decoration: const InputDecoration(
              labelText: 'Available Sizes (comma separated)',
              hintText: 'S, M, L, Custom',
            ),
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _colorsCtrl,
            decoration: const InputDecoration(
              labelText: 'Available Colors (comma separated)',
              hintText: 'Ivory, Gold, Emerald',
            ),
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Seller Contact Phone (optional)',
              hintText: '+251911234567',
            ),
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _descCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Description *',
              hintText:
                  'Describe weaving details, fabric quality, sizing, and care...',
              alignLabelWithHint: true,
            ),
            validator: (v) => Validators.requiredField(v, 'Description'),
          ),
          const SizedBox(height: 18),

          if (widget.isSubmitting) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: widget.uploadProgress > 0 ? widget.uploadProgress : null,
                minHeight: 7,
                color: palette.goldAccent,
                backgroundColor: palette.inputBackground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Compressing & uploading (${(widget.uploadProgress * 100).toInt()}%)...',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
          ],

          if (widget.errorText != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.errorSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.errorText!,
                style: TextStyle(color: palette.error),
              ),
            ),
            const SizedBox(height: 12),
          ],

          Row(
            children: [
              if (widget.secondaryLabel != null &&
                  widget.onSecondaryPressed != null) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.isSubmitting
                        ? null
                        : () {
                            if (_validateAll()) {
                              widget.onSecondaryPressed!(buildResult());
                            }
                          },
                    child: Text(widget.secondaryLabel!),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: widget.isSubmitting
                      ? null
                      : () {
                          if (_validateAll()) {
                            widget.onSubmit(buildResult());
                          }
                        },
                  child: Text(widget.submitLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
